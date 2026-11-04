#!/usr/bin/env bash
# First-time setup of a fresh Oracle Cloud ARM instance, run once on the box as root. Safe to
# run again: every step checks before it changes anything. Rebuilding a lost box is this, then
# a restore (README.md, "Restore drill"), then a deploy.
#
#   scp -r deploy ubuntu@<box>:scopa-deploy && ssh ubuntu@<box> sudo scopa-deploy/provision.sh
#
# Ubuntu 22.04/24.04 (the "ubuntu" user, iptables) or Oracle Linux 8/9 ("opc", firewalld).
# Set LITESTREAM_VERSION= (empty) to skip Litestream.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
LITESTREAM_VERSION=${LITESTREAM_VERSION-0.3.13}
[ "$(id -u)" = 0 ] || { echo "run as root (sudo)" >&2; exit 1; }
[ "$(uname -m)" = aarch64 ] || echo "warning: this is $(uname -m), the binary is built for aarch64" >&2

if command -v apt-get >/dev/null; then family=debian; elif command -v dnf >/dev/null; then family=rhel; else
    echo "neither apt nor dnf here" >&2; exit 1
fi

install_packages() {
    if [ $family = debian ]; then
        apt-get update -q
        apt-get install -yq sqlite3 zstd curl ca-certificates gnupg debian-keyring debian-archive-keyring apt-transport-https
        if ! command -v caddy >/dev/null; then
            curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
            curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt > /etc/apt/sources.list.d/caddy-stable.list
            apt-get update -q && apt-get install -yq caddy
        fi
    else
        dnf install -y sqlite zstd curl ca-certificates 'dnf-command(copr)'
        command -v caddy >/dev/null || { dnf copr enable -y @caddy/caddy && dnf install -y caddy; }
    fi
}

install_litestream() {
    [ -n "$LITESTREAM_VERSION" ] || return 0
    command -v litestream >/dev/null && return 0
    local tarball="litestream-v$LITESTREAM_VERSION-linux-arm64.tar.gz"
    curl -fsSL -o "/tmp/$tarball" "https://github.com/benbjohnson/litestream/releases/download/v$LITESTREAM_VERSION/$tarball"
    tar -xzf "/tmp/$tarball" -C /usr/bin litestream
    rm -f "/tmp/$tarball"
}

make_user_and_directories() {
    id scopa >/dev/null 2>&1 || useradd --system --home-dir /var/lib/scopa --shell /usr/sbin/nologin scopa
    install -d -m 0750 -o scopa -g scopa /var/lib/scopa /var/lib/scopa/backups
    install -d -m 0750 -o root -g scopa /etc/scopa
    install -d -m 0755 /usr/local/lib/scopa
    [ -f /etc/scopa/scopa.toml ] || install -m 0640 -o root -g scopa "$here/../scopa.toml" /etc/scopa/scopa.toml
    if [ ! -f /etc/scopa/scopa.env ]; then
        # The proxy's secret, made here and never written anywhere else; copy it into the proxy
        # Worker with `wrangler secret put PROXY_SECRET`.
        printf 'SCOPA_PROXY_SECRET=%s\n' "$(head -c 32 /dev/urandom | base64 | tr -d '/+=')" > /etc/scopa/scopa.env
        chown root:scopa /etc/scopa/scopa.env && chmod 0640 /etc/scopa/scopa.env
    fi
    [ -f /etc/scopa/litestream.env ] || install -m 0640 -o root -g scopa /dev/null /etc/scopa/litestream.env
    install -m 0644 "$here/README.md" /etc/scopa/README.md
}

install_units() {
    install -m 0644 "$here/scopa-server.service" "$here/scopa-backup.service" "$here/scopa-backup.timer" /etc/systemd/system/
    install -m 0755 "$here/scopa-backup.sh" /usr/local/lib/scopa/scopa-backup.sh
    install -d /etc/systemd/journald.conf.d && install -m 0644 "$here/journald-scopa.conf" /etc/systemd/journald.conf.d/scopa.conf
    if [ -n "$LITESTREAM_VERSION" ]; then
        install -m 0644 "$here/litestream.service" /etc/systemd/system/litestream.service
        [ -f /etc/litestream.yml ] || install -m 0644 "$here/litestream.yml" /etc/litestream.yml
    fi
    [ -f /etc/caddy/Caddyfile.orig ] || cp -p /etc/caddy/Caddyfile /etc/caddy/Caddyfile.orig 2>/dev/null || true
    grep -q scopa-server /etc/caddy/Caddyfile 2>/dev/null || install -m 0644 "$here/Caddyfile" /etc/caddy/Caddyfile
    install -d -o caddy -g caddy /var/log/caddy
    systemctl daemon-reload
    systemctl restart systemd-journald
    systemctl enable scopa-server.service scopa-backup.timer
    systemctl start scopa-backup.timer
}

# Oracle's images refuse everything but SSH on the box itself as well as in the security list.
open_firewall() {
    if [ $family = rhel ] && command -v firewall-cmd >/dev/null; then
        firewall-cmd --permanent --add-service=http --add-service=https
        firewall-cmd --reload
        return
    fi
    for port in 443 80; do
        iptables -C INPUT -p tcp -m state --state NEW --dport $port -j ACCEPT 2>/dev/null && continue
        local reject
        reject=$(iptables -L INPUT --line-numbers -n | awk '/REJECT/ { print $1; exit }')
        iptables -I INPUT "${reject:-1}" -p tcp -m state --state NEW --dport $port -j ACCEPT
    done
    command -v netfilter-persistent >/dev/null && netfilter-persistent save
}

install_packages
install_litestream
make_user_and_directories
install_units
open_firewall

cat <<'NEXT'

Provisioned. Still to do by hand (README.md, "First-time setup"):
  1. /etc/caddy/Caddyfile: your domain; the origin certificate in /etc/caddy/cloudflare-origin.{pem,key}
     (chown root:caddy, chmod 0640), then: systemctl reload caddy
  2. /etc/scopa/scopa.toml: public_url and the DECIDE keys
  3. /etc/scopa/litestream.env and /etc/litestream.yml, then: systemctl enable --now litestream
  4. From the Mac: SCOPA_HOST=<this box> Rust/scopa-server/deploy/deploy.sh
NEXT

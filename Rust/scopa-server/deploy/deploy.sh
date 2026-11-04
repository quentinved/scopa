#!/usr/bin/env bash
# Builds scopa-server for the box, copies it over, keeps a copy of the database, swaps the
# binary, restarts, and checks health; on a failed check the previous binary goes back.
#
#   SCOPA_HOST=ubuntu@203.0.113.10 ./deploy.sh      # or an alias from ~/.ssh/config
#
# Optional:
#   SCOPA_SSH_OPTS="-i ~/.ssh/scopa"   extra ssh/scp options
#   SCOPA_PUBLIC_URL=https://scopa.example.com   also check health through Cloudflare
#   SCOPA_SKIP_BUILD=1                 deploy the binary already built
#   CARGO_BUILD_JOBS=4                 the default; the Mac is shared
# Needs: zig and cargo-zigbuild (brew install zig; cargo install cargo-zigbuild).
set -euo pipefail

host=${SCOPA_HOST:?set SCOPA_HOST to the box SSH destination, e.g. ubuntu@203.0.113.10}
ssh_opts=(${SCOPA_SSH_OPTS:-})
here=$(cd "$(dirname "$0")" && pwd)
rust=$(cd "$here/../.." && pwd)
target=aarch64-unknown-linux-gnu
binary="$rust/target/$target/release/scopa-server"

if [ "${SCOPA_SKIP_BUILD:-}" != 1 ]; then
    echo "building for $target (glibc 2.28, so Oracle Linux 8+ and Ubuntu 20.04+)"
    (cd "$rust" && CARGO_BUILD_JOBS=${CARGO_BUILD_JOBS:-4} cargo zigbuild --release --locked \
        --target "$target.2.28" -p scopa-server)
fi
file "$binary" | grep -q "ARM aarch64" || { echo "$binary is not an aarch64 Linux binary" >&2; exit 1; }
version=$(git -C "$rust" describe --always --dirty 2>/dev/null || echo unknown)
echo "deploying $version ($(du -h "$binary" | cut -f1)) to $host"

scp "${ssh_opts[@]}" -q "$binary" "$host:/tmp/scopa-server.new"
ssh "${ssh_opts[@]}" "$host" sudo sh -s <<'REMOTE'
set -eu
install -m 0755 -o root -g root /tmp/scopa-server.new /usr/local/bin/scopa-server.next
rm -f /tmp/scopa-server.new
# A copy taken before the new binary's migrations run at its start.
if [ -f /var/lib/scopa/scopa.db ]; then
    sudo -u scopa /usr/local/bin/scopa-server.next --config /etc/scopa/scopa.toml \
        backup "/var/lib/scopa/backups/pre-deploy-$(date -u +%Y%m%dT%H%M%SZ).db"
fi
if [ -f /usr/local/bin/scopa-server ]; then cp -p /usr/local/bin/scopa-server /usr/local/bin/scopa-server.previous; fi
mv /usr/local/bin/scopa-server.next /usr/local/bin/scopa-server
systemctl restart scopa-server
REMOTE

healthy() {
    ssh "${ssh_opts[@]}" "$host" curl -fsS --max-time 3 http://127.0.0.1:8080/v1/health >/dev/null 2>&1
}
for _ in $(seq 1 30); do
    if healthy; then
        if [ -n "${SCOPA_PUBLIC_URL:-}" ]; then
            curl -fsS --max-time 5 "$SCOPA_PUBLIC_URL/v1/health" >/dev/null && echo "healthy through $SCOPA_PUBLIC_URL"
        fi
        echo "deployed $version"
        exit 0
    fi
    sleep 1
done

echo "health check failed; putting the previous binary back" >&2
ssh "${ssh_opts[@]}" "$host" sudo sh -s <<'REMOTE'
set -eu
journalctl -u scopa-server -n 30 --no-pager || true
if [ -f /usr/local/bin/scopa-server.previous ]; then
    cp -p /usr/local/bin/scopa-server.previous /usr/local/bin/scopa-server
    systemctl restart scopa-server
fi
REMOTE
exit 1

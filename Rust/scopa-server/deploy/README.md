# scopa-server on the Oracle Cloud ARM box

One binary, one SQLite file, Caddy in front, Cloudflare in front of Caddy. Everything here
uses `scopa.example.com` for the domain: replace it everywhere once it is decided. No real
host, key or secret is in this directory, and none should be.

| File | Goes to | What |
|---|---|---|
| `provision.sh` | run once as root | packages, the `scopa` user, directories, firewall, units |
| `deploy.sh` | run on the Mac | build for aarch64, copy, back up, swap, restart, health check, roll back on failure |
| `scopa-server.service` | `/etc/systemd/system/` | the server, as `scopa`, hardened |
| `Caddyfile` | `/etc/caddy/Caddyfile` | TLS, WebSocket passthrough, 14 days of access logs |
| `scopa-backup.{sh,service,timer}` | `/usr/local/lib/scopa/`, `/etc/systemd/system/` | nightly `VACUUM INTO` + zstd, 30 kept |
| `litestream.{yml,service}` | `/etc/litestream.yml`, `/etc/systemd/system/` | the WAL streamed to OCI Object Storage |
| `journald-scopa.conf` | `/etc/systemd/journald.conf.d/scopa.conf` | logs kept 14 days |
| `../scopa.toml` | `/etc/scopa/scopa.toml` | settings; the `DECIDE` keys first |

Secrets live only on the box: `/etc/scopa/scopa.env` (`SCOPA_PROXY_SECRET`, made by
`provision.sh`) and `/etc/scopa/litestream.env` (the Object Storage key).

## First-time setup

### 1. The instance (OCI console)

1. **Upgrade the tenancy to Pay As You Go** (Billing → Upgrade). Always Free instances that
   look idle are reclaimed, and a quiet game server can look idle. Within the free limits it
   still bills nothing.
2. Compute → Instances → Create: shape **VM.Standard.A1.Flex, 2 OCPU / 12 GB** (the rest of
   the free 4/24 stays for staging or Belote), image **Ubuntu 24.04** (or Oracle Linux 9),
   boot volume 50 GB, your SSH public key. Note the user: `ubuntu` on Ubuntu, `opc` on
   Oracle Linux. If A1 capacity is "out of host capacity", retry later or another AD.
3. Networking → Reserved public IPs → reserve one and attach it to the instance's VNIC, so
   a rebuilt box keeps the address Cloudflare points at.

### 2. The security list (OCI console)

VCN → Security Lists → the subnet's list. Ingress rules, stateful:

- TCP 22 from **your own address only** (`<your ip>/32`).
- TCP 443 and TCP 80 from **each Cloudflare range** (<https://www.cloudflare.com/ips-v4> and
  `-v6`; today 15 IPv4 and 7 IPv6 ranges, the same list as in the `Caddyfile`).
- Nothing else. Delete the default `0.0.0.0/0` rule for 22 once yours works.

Egress stays open: the server fetches Apple's Game Center certificates, Litestream writes to
Object Storage, and the box fetches updates.

### 3. DNS and the certificate (Cloudflare)

1. DNS → Add record: `A scopa → <reserved IP>`, **Proxied** (orange cloud). If IPv6 is on
   the VCN, an `AAAA` too.
2. SSL/TLS → Overview: **Full (strict)**.
3. SSL/TLS → Origin Server → Create Certificate: RSA, hostnames `scopa.example.com`, 15
   years. Keep the certificate and key for step 5; they never go in the repository.
4. Network: WebSockets **on** (the default). Rules that rewrite or cache `/v1/*` must stay
   off: every answer there is per player.

### 4. Provision

```sh
scp -r Rust/scopa-server/deploy Rust/scopa-server/scopa.toml ubuntu@<box>:   # lands as ~/deploy and ~/scopa.toml
ssh ubuntu@<box> sudo deploy/provision.sh
```

It installs Caddy, sqlite3, zstd and Litestream, creates the `scopa` user, `/etc/scopa` and `/var/lib/scopa/backups`, opens
80 and 443 in the box's own firewall (Oracle's Ubuntu images `REJECT` everything but SSH in
iptables; Oracle Linux uses firewalld), installs the units and enables the nightly backup.

### 5. Caddy and the settings (on the box)

```sh
sudoedit /etc/caddy/cloudflare-origin.pem    # paste the origin certificate
sudoedit /etc/caddy/cloudflare-origin.key    # and its key
sudo chown root:caddy /etc/caddy/cloudflare-origin.* && sudo chmod 0640 /etc/caddy/cloudflare-origin.*
sudoedit /etc/caddy/Caddyfile                # scopa.example.com → the real domain
sudo systemctl reload caddy
sudoedit /etc/scopa/scopa.toml               # public_url, and every DECIDE key
sudo cat /etc/scopa/scopa.env                # the proxy secret, for step 7 of the cutover
```

### 6. First deploy (on the Mac)

```sh
brew install zig && cargo install cargo-zigbuild    # once
SCOPA_HOST=ubuntu@<box> SCOPA_PUBLIC_URL=https://scopa.example.com Rust/scopa-server/deploy/deploy.sh
```

It builds `aarch64-unknown-linux-gnu` against glibc 2.28 (about 2 minutes here, a 7.5 MB
binary), copies it, takes a `VACUUM INTO` copy of the database if there is one, swaps the
binary (keeping the last one as `/usr/local/bin/scopa-server.previous`), restarts, and
waits for `/v1/health`. On failure it prints the last log lines and puts the previous binary
back. Migrations run when the server starts; a rolled-back binary ignores migrations newer
than itself, which is safe because they are additive only.

Check from anywhere:

```sh
curl https://scopa.example.com/v1/health                 # {"ok":true}
curl https://scopa.example.com/.well-known/apple-app-site-association
```

### 7. Backups

- **Nightly copy:** `scopa-backup.timer` at 03:30 UTC writes
  `/var/lib/scopa/backups/scopa-<time>.db.zst` and keeps 30 days.
  `systemctl list-timers scopa-backup.timer` shows the next run;
  `sudo systemctl start scopa-backup` takes one now.
- **Litestream:** Object Storage → create a bucket `scopa-backups` (private). Identity →
  your user → Customer Secret Keys → Generate; then on the box:
  ```sh
  printf 'LITESTREAM_ACCESS_KEY_ID=%s\nLITESTREAM_SECRET_ACCESS_KEY=%s\n' '<key id>' '<secret>' | sudo tee /etc/scopa/litestream.env >/dev/null
  sudoedit /etc/litestream.yml      # NAMESPACE (Tenancy details → Object storage namespace) and REGION
  sudo systemctl enable --now litestream
  journalctl -u litestream -n 20    # "write snapshot" then "wal segment written"
  ```
- **Monthly, off Oracle:** from the Mac, so losing the account does not lose the backups:
  `scp ubuntu@<box>:/var/lib/scopa/backups/latest.db.zst ~/Backups/scopa/$(date +%Y-%m).db.zst`
  (the file is readable by `scopa` only: `ssh <box> sudo cat …/latest.db.zst > …` works too).
- **Before every deploy:** `deploy.sh` keeps `pre-deploy-<time>.db` beside the others.

### 8. Restore drill (once per milestone)

```sh
# From Litestream, to a scratch file:
sudo -u scopa litestream restore -config /etc/litestream.yml -o /tmp/restored.db /var/lib/scopa/scopa.db
# Or from a nightly copy:
sudo -u scopa sh -c 'zstd -dc /var/lib/scopa/backups/latest.db.zst > /tmp/restored.db'
sqlite3 /tmp/restored.db 'PRAGMA integrity_check; SELECT COUNT(*) FROM players; SELECT MAX(seq) FROM ledger_entries;'
# Serve it on a side port for a minute, and ask it something:
sudo -u scopa env SCOPA_DATABASE=/tmp/restored.db SCOPA_LISTEN=127.0.0.1:8081 SCOPA_METRICS_LISTEN= \
    timeout 20 /usr/local/bin/scopa-server --config /etc/scopa/scopa.toml serve &
sleep 2; curl -s http://127.0.0.1:8081/v1/ranked/board | head -c 300; wait
rm /tmp/restored.db
```

To actually restore: `sudo systemctl stop scopa-server litestream`, move the bad file aside,
put the restored one at `/var/lib/scopa/scopa.db` (owner `scopa`), start both.

## Running it

```sh
journalctl -u scopa-server -f                 # JSON lines; RUST_LOG=debug in the unit logs every request
curl -s 127.0.0.1:9090/metrics                # on the box only: sockets, tables, queue, presence, errors
sudo systemctl restart scopa-server           # open tables come back, phones reconnect
sudo cp -p /usr/local/bin/scopa-server.previous /usr/local/bin/scopa-server && sudo systemctl restart scopa-server   # roll back
```

**Coupons and friend codes** were added with `Tools/coupons.sh` and `Tools/friend-codes.sh`
through wrangler. After cutover the same tables are here; the scripts' SQL runs unchanged
against the box, for example:

```sh
ssh <box> sudo -u scopa sqlite3 /var/lib/scopa/scopa.db \
  "INSERT INTO friend_codes (code, owner, pack, denari, created_at) VALUES ('ROMANE', 'Romane', 'reliquia', 0, strftime('%Y-%m-%dT%H:%M:%SZ','now'))"
```

(sqlite3 and the server share the file safely in WAL mode.) Pointing the scripts' `d1()`
function at `ssh <box> sudo -u scopa sqlite3 -json /var/lib/scopa/scopa.db` is the
follow-up.

An external uptime check (any free monitor) should hit `https://scopa.example.com/v1/health`.

## Cutover: from the Worker to this server (M2)

Pick a quiet hour: live tables and queue entries on the Worker are lost (phones on a table
fall back to their own error handling; the next search starts fresh).

1. **Prove the proxy first** (`Server/proxy/README.md`): `scopa-proxy` on workers.dev,
   pointed at this server; HTTP and a relay game through it.
2. **Bring D1 level.** Compare `npx wrangler@4 d1 execute scopa --remote --command "SELECT
   name, sql FROM sqlite_master"` with `Server/schema.sql`. `import-d1` levels the known
   gaps itself (001/004/014's columns, 012 then 015 for the campaign, and 016, 017, 018 and 019
   as migrations 0003, 0004, 0005 and 0006) and refuses an export whose schema it cannot bring level,
   so this is a check, not a chore.
3. **Freeze writes.** Nothing in the old Worker can be paused without deploying it, which
   this plan never does, so the freeze is just speed: steps 4–8 back to back, in minutes.
   Anything posted in between is lost (a daily result posted twice is ignored anyway).
4. **Export**, on the Mac, outside the repository:
   ```sh
   cd Server && npx wrangler@4 d1 export scopa --remote --output ~/scopa-d1.sql
   ```
5. **Import**, on the box:
   ```sh
   scp ~/scopa-d1.sql <box>:/tmp/
   ssh <box> 'sudo systemctl stop scopa-server && sudo -u scopa /usr/local/bin/scopa-server \
       --config /etc/scopa/scopa.toml import-d1 /tmp/scopa-d1.sql --into /var/lib/scopa/scopa.db --force \
       && sudo systemctl start scopa-server && rm /tmp/scopa-d1.sql'
   ```
   It prints what it levelled and the rows per table; check the counts against D1's
   (`SELECT COUNT(*) FROM players`, `ratings`, `ledger_entries`). Delete `~/scopa-d1.sql`.
6. **Smoke test** the box directly: `curl https://scopa.example.com/v1/players/<a real
   gamePlayerID>/rank` matches what the Worker answered a minute ago.
7. **Flip the Worker** to the proxy: in `Server/proxy`, set `NEW_HOST` in
   `wrangler.cutover.toml`, `npx wrangler@4 secret put PROXY_SECRET --config
   wrangler.cutover.toml` (the box's `SCOPA_PROXY_SECRET`), then `npx wrangler@4 deploy
   --config wrangler.cutover.toml`. From that moment the Worker's address forwards here.
8. **Watch** `journalctl -u scopa-server -f` and the metrics; play a ranked game and a
   friend table on an App Store build (1.4 or 1.5).
9. **Undo**, if needed: `npx wrangler@4 rollback` in `Server/proxy` with the cutover config
   puts the old Worker back, on D1 as it was at step 4 (anything written to the box since
   is not copied back).

Retire the proxy once traffic from builds below 1.6 is near zero (`X-Scopa-Client` is
logged with each request at debug level, and new builds send it).

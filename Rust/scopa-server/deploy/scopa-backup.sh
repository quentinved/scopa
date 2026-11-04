#!/bin/sh
# A consistent copy of the live database (VACUUM INTO, safe while it serves), compressed, and
# thirty days of them kept. Litestream streams the WAL on top of this; these are the files a
# restore drill and the monthly copy off Oracle use.
set -eu
dir=/var/lib/scopa/backups
mkdir -p "$dir"
stamp=$(date -u +%Y-%m-%dT%H%M%SZ)
/usr/local/bin/scopa-server --config /etc/scopa/scopa.toml backup "$dir/scopa-$stamp.db"
zstd -q -T1 -19 --rm "$dir/scopa-$stamp.db"
ln -sf "scopa-$stamp.db.zst" "$dir/latest.db.zst"
find "$dir" -name 'scopa-*.db.zst' -mtime +30 -delete
find "$dir" -name 'pre-deploy-*.db*' -mtime +30 -delete

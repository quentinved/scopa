#!/bin/sh
# Pushes the App Store listing from Tools/StoreMetadata/copy.swift to App Store Connect.
#
# Needs the same App Store Connect API key as Tools/seed-achievements.sh, read from .env
# (`whisper-secrets pull`) or the environment.
#
# `--check` checks every locale against Apple's limits and the keyword rules, offline.
#
# SCOPA_SUPPORT_URL overrides the support link, SCOPA_CONTACT_PHONE adds the review
# contact number, and SCOPA_VERSION=1.0.1 opens that version when the app is live and none
# is being prepared. Nothing here submits the app for review.
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/Tools/asc-env.sh"
bundle=${SCOPA_BUNDLE_ID:-com.quentinvedrenne.scopa}
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
swiftc -O -swift-version 5 \
    -target arm64-apple-macos14.0 \
    -o "$build/push-metadata" \
    "$root/Tools/ASC/Client.swift" \
    "$root/Tools/StoreMetadata/copy.swift" \
    "$root/Tools/StoreMetadata/main.swift"
if [ "${1:-}" = "--check" ]; then
    "$build/push-metadata" --check
else
    "$build/push-metadata" "$bundle"
fi

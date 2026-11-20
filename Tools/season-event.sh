#!/bin/sh
# A month's ranked season as an App Store in-app event, left as a draft for you to submit.
# Run it once a month, a week or more before the 1st; it never submits for review.
#
#   Tools/season-event.sh 2027-01            what it would create, read only
#   Tools/season-event.sh 2027-01 --apply    create the draft (safe to run twice)
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/Tools/asc-env.sh"
bundle=${SCOPA_BUNDLE_ID:-com.quentinvedrenne.scopa}
art="$root/Artwork/InAppEvents"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
swiftc -O -swift-version 5 \
    -target arm64-apple-macos14.0 \
    -o "$build/season-event" \
    "$root/Tools/ASC/Client.swift" \
    "$root/Tools/SeasonEvent/main.swift"
"$build/season-event" "$bundle" "$1" "$art/season-card.png" "$art/season-details.png" "${2:-}"

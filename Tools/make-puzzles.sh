#!/bin/sh
# Writes Scopa/Content/puzzles.json: a year of daily puzzles, one a day from Monday
# 2026-11-09, found in seeded bot games and solved exactly. See Tools/PuzzleGen.
#
#   ./Tools/make-puzzles.sh            # 12000 games, about two minutes
#   ./Tools/make-puzzles.sh 4000       # fewer games: fewer three-move lines to pick from
#
# The file is what ships, and Android and the server read it too. A change to the rules, the
# bots or the filters reshuffles every day picked, so once a day has been given out, rerun
# only with KEEP set past it: KEEP=2027-01-01 carries every day before then over unchanged.
# SHOW_DAYS=7 prints the first week written, to check by hand.
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root/Tools/PuzzleGen"
# Testable, as Rust/golden-gen is: the exact search and the hard bot's opinions are internal.
nice swift build -c release -Xswiftc -enable-testing
nice .build/release/puzzle-gen "${1:-12000}" "$root/Scopa/Content/puzzles.json"

# Content

The game's content, written once and read by every client: the iPhone (bundled from here, decoded by
`Scopa/Game/ContentFile.swift`), Android (copied into the APK's `assets/content/` by the build's
`contentAssets` task; JVM tests read this folder directly) and, later, the Rust server. Logic stays in
code. What a thing *is* (its rules, its art) is code; what it is *set to* lives here.

| File | Holds | Read by |
|---|---|---|
| `campaign.json` | The road: every region's title, tagline key, house rule or mode, star gate, pack and prize, and its six tables (place, opponent, pips, target, seats, clock, primiera, house rules, deficit, open hands, torneo rivals, a partner other than Hugo, il baro (the bots see your hand), the hour the table is lit at, and an optional line for the table's card). | `CampaignPlan.swift` / `game/campaign/CampaignPlan.kt` |
| `releases.json` | What's new: each version's pages (art, title key, body key), its gift if any, and the welcome gift. | `Releases.swift` / `books/Releases.kt` |
| `puzzles.json` | The daily puzzle, one a day for a year from 2026-11-09: a last-deal position with both hands face up (cards as `7d`, rank then the suit's Italian initial), the goal, every move to the end of the round (`7d` laid, `7d:3c+4b` taking), and how many of your moves are asked. Generated: never edit it, run `Tools/make-puzzles.sh`. | `DailyPuzzle.swift`; Android not yet |

`note` fields are design notes for whoever edits the file. No reader decodes them.

A What's new page with `"only": "ios"` is about something Android does not have yet: Android skips
it, iOS reads past the field.

## Words

A tagline, a table's `line` or a page's title and body is a String Catalog key: the English text itself, looked up in
`Scopa/Localizable.xcstrings`. No Swift literal names those keys any more, so in the catalog each one is
marked `"extractionState" : "manual"`. Xcode then never flags it stale or drops it in a cleanup. To add
one, add the entry by hand (Xcode: + in the catalog, or copy a neighbour), fill in `fr`, `it`, `es`, `de` and `pt-BR` (`Tools/check-strings.sh` names a missing one), and
keep it manual. Place and opponent names are shown as they are, in every language, and need no entry.
Android's tests fail if a key is missing, untranslated or not manual.

## Campaign: changing or adding tables

Ids are written down against players' stars: never change or reuse a shipped stage id.

- **Change a table** (opponent, pips, target, rules, a twist): edit its line. Leave out anything that is
  the default (`duel`, no clock, `mostSevens`, no house rules, no deficit, closed hands, one game, no
  `line`). A `line` is a joke about the place, shown in italics on the table's card, and a catalog key
  like a tagline. An opponent can be anyone, not only the bot cast: the third road's bosses are locals
  (Nonna Pina, La Bora, Nessuno…). Hugo is your partner at a `teams` table, so he is its opponent
  only when the table seats somebody else with you (`"partner": "Baciccia"`). `"baro": true` shows
  the bots your hand (iPhone only so far), and `"hour": "night"` (`morning`, `day`, `golden`,
  `evening`) lights the table for that hour whatever the clock, unless the settings turn the hour off.
- **Add tables**: a region is exactly six tables. The map, the finale (the sixth), the stage numbers the
  ladder's board posts and the gates all count on it, and both apps refuse a file that breaks it. So
  tables come a region at a time, added **at the end** of the road (the board counts tables by number):
  1. A region entry with its six tables, `starsToOpen` set by the road's rule (two thirds of all the
     stars before it: the region's index × 12), a `pack`, and a `prize` off the shop's shelves
     (`{"mark": …}`, `{"cornice": …}`, `{"tapis": …}`, `{"felt": …}` or `{"skin": …}`, by the item's raw
     value), one nothing else on the road gives.
  2. Its tagline in the catalog, as above.
  3. Code on both platforms, because a region is drawn: a case in `CampaignRegion` (`Campaign.swift`,
     `Campaign.kt`) with its ground colours, and its engravings on the map screens.
  4. The server: the board's road length (`Ladder.road` in `Ladder+Campaign.swift`, a hundred and
     thirty-eight today), the Worker's and the Rust server's `STAGES`, and a migration widening their checks.
     The Worker goes out before the app, or it misreads the new road.
  5. The prize card's headline (`CampaignPrizeCard`, both platforms) if the new region is the road's end.
- **Check it**: `./Tools/android.sh test 'com.quentinvedrenne.scopa.game.campaign.*'` reads the file
  exactly as both apps do; the iPhone stops at launch, with the reason, on a file it cannot use.

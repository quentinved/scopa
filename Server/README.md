# Scopa ladder

One Cloudflare Worker and one D1 database. It records how everybody did on the daily
deal and answers "where do I stand today?". The app works without it; with it, the
lobby card can say "#12 of 340".

Nothing here costs anything at Scopa's scale: the free tiers cover about a hundred
thousand requests a day, and a daily deal is one request.

## Deploy (first time)

```sh
npm install -g wrangler@latest          # the machine has an old 2.x
cd Server
wrangler login
wrangler d1 create scopa                # copy the database_id into wrangler.toml
wrangler d1 execute scopa --remote --file schema.sql
wrangler deploy                         # prints https://scopa-ladder.<you>.workers.dev
```

Tables need a Durable Object, which the first `wrangler deploy` after this creates from the
migration in `wrangler.toml`. They are SQLite-backed, which is the kind the free plan
gives, and wrangler must be 3.x or newer to understand `new_sqlite_classes`.

Then set `Ladder.baseURL` in the app (Scopa/Game/Ladder.swift) to that URL.

## The house

Ranked is a table of four: whoever the eight-second search finds, and the house in the chairs
left over — one real opponent leaves two house seats, nobody leaves three. Only real players
are rated; the house is scenery the ladder never hears about.

What decides the price is not whether the house is at the table, since it always is, but
whether two phones can hold each other to the result. A real player on each side is settled by
both reports and paid the full ladder rates. Everything else — a table you were left alone at,
and a duo, whose two friends share a side and can be beaten only by the house — is a house
game: 25 a win, 5 a loss, and fifteen a day counted at all. House games never build a win streak
or break one; a streak is something taken off people.
`migrations/002-house-games.sql` adds the table that counts them.

## Leagues and runs

An even table pays 20, so a division is five wins and a league fifteen; a table of any size
is capped at 40. On top of that a run pays 2 for every win in a row past the first, up to
10, and one loss to a real player ends it. `ratings.streak` holds it, and
`migrations/004-streaks.sql` adds the column. A season's reset gives it back with the
divisions.

A loss that ends a run of two or more leaves it to keep until the player's next game: the app
offers an ad, and `/v1/ranked/keep-run` puts the run back while the loss stands. A run is kept
once; broken again, it is gone. `migrations/014-keep-run.sql` adds the columns.

## Seasons

A season is a calendar month in UTC. A rating carries the season it belongs to; the first
read or write in a new month puts what the player finished with into `season_finishes` and
brings the rating back to the bottom of the league they reached: leagues are kept,
divisions are given back. The app hands the player their denari for that finish and posts
`/v1/ranked/claim` so nothing pays twice.

A database created before seasons needs one migration:

```sh
wrangler d1 execute scopa --remote --file migrations/001-seasons.sql
```

Rows already in `ratings` carry no season, and adopt the current one without being reset:
the month seasons ship is nobody's season to lose.

## The account

A player's phone and their iPad are the same player. What travels is their preferences and
the cosmetics they are wearing, the counters behind their achievements and level, their
album, the week's challenge, and their purse. What does not: `deviceID`, which is a device's
own name for itself; the ladder's cached answers, which are re-asked anyway; and the guards
that stop a finished game being counted twice, which are a record of what one device has
already done.

Keyed on the Game Center `gamePlayerID`, the same id the ladder keys on, and **not** on
iCloud. Since iOS 16 the two can be different accounts, and the one a player recognises as
themselves in a game is the name on the board. It also means the account works for a player
whose devices are on different Apple Accounts, which iCloud syncing could not do.

The Worker never looks inside either half. Merging a profile means knowing what a felt is
and what a win is worth, and that knowledge lives in the app — writing it here as well would
be a second place for the economy to be wrong. So the split is:

- **The profile** is one opaque JSON blob with a revision. A write names the revision it was
  merged from and is refused with `409` if that is no longer current; the answer to a `409`
  carries everything needed to merge again and retry. The merge itself is
  `Packages/Scopa/Sources/ScopaProfile`, which is commutative and idempotent on every field
  so that syncing twice means syncing once — preferences by the later clock, counters by the
  larger, collections by union.
- **The purse** is a ledger of keyed entries and needs no revisions at all. Every entry names
  itself, so two devices writing at once is a union: `INSERT OR IGNORE` on
  `(player_id, key)`. A device reads forward from the last `seq` it saw. This is what
  `LedgerEntry.key` was always for.

`migrations/005-accounts.sql` adds both tables.

### What it costs to be wrong

Two devices that each play a game while apart come back with one game between them rather
than two: counters merge by the larger. It errs downwards, and for a count of wins that is
the right way round. Packs waiting to be opened go the other way — they are spent, not
collected, so they take the latest word rather than the largest. Merging those by the larger
would hand back a pack already opened on the other device, and a pack opened twice is its
cards, its denari and whatever it turned up off the shelves, twice. Losing a pack is the
side to be wrong on.

Denari are never wrong either way, because the ledger dedupes.

- `POST /v1/profile/read` — `{since, identity}`. Returns `{rev, profile, ledger, since, more}`.
- `POST /v1/profile/write` — `{rev, profile, ledger, since, identity}`. `profile` may be null
  to write only the ledger. Returns the same shape, or `409` with it when `rev` is stale.

## Test locally

```sh
npm test            # verifies the Game Center signature path with a locally made certificate
wrangler dev        # runs the Worker on localhost with a local D1
```

## Routes

- `POST /v1/daily` — a day's result plus a Game Center identity signature. Refused unless
  the signature verifies for this bundle id. One result per player per day; a second is
  ignored, not replaced. Returns the player's standing.
- `GET /v1/daily/<day>?player=<gamePlayerID>` — the top fifty and, if asked, that player's rank.
- `POST /v1/ranked/house` — a ranked game against the house, which only one phone can ever
  report. Taken on trust: +25 a win, −5 a loss, and only the first ten a day counted at all,
  so the day is what limits it rather than the price.
- `POST /v1/ranked/keep-run` — `{gameID, identity}`: the run that game broke, put back after
  an ad. Taken on trust like the house; a second call changes nothing. Answers with the rank,
  whose `keepableRun` (`{gameID, run}` or null) is what the app may offer.
- `POST /v1/ranked/claim` — a finished season marked as paid, signed like the rest. The
  denari live on the phone; this is the tick that stops a second phone paying them again.
- `GET /v1/health`

### Friend codes

A code each friend of the house hands out, worth a gift to whoever types it into Settings: a
pack left waiting in the album, denari, or both, set per code. A player uses one code in their
life, whoever's it was, so the count behind a code is how many people that friend brought.
Signed, because that one-per-player rule is the whole point of the count.

- `POST /v1/codes/redeem` — `{code, identity}`. Case, spaces and accents are forgiven.
  Returns `{owner, pack, denari, fresh}`; `fresh` is false when the player had already used
  this same code, and the app pays only when it is true. `404` for no such code, `409 {owner}`
  when the player already used somebody else's.

The codes live in D1 rather than here, so the friends' names stay out of the repository:

```sh
wrangler d1 execute scopa --remote --file migrations/008-friend-codes.sql   # once
../Tools/friend-codes.sh add ROMANE Romane          # worth a reliquia pack
../Tools/friend-codes.sh add HUGO Hugo 1000         # worth 1000 denari
../Tools/friend-codes.sh                            # how many used each code
../Tools/friend-codes.sh who ROMANE                 # who, and when
```

### Coupons

A code the house hands out, typed in the shop under "Have a code?": a launch, an apology, a
post somewhere. Worth any mix of denari, packs left waiting in the album, and things off the
shop's shelves by catalogue id — never anything that changes how the cards fall. Each
player takes a coupon once, and may take as many different ones as there are. A coupon may
run out on a date, after so many players, or when it is switched off by hand. The shop's
one field takes friend codes too: it tries a coupon first, then a friend's code.

- `POST /v1/coupons/redeem` — `{code, device, identity}`. Forgiven like a friend code.
  Returns `{code, denari, packs, items}`. Every refusal names itself in `error`: `404
  "unknown code"`, `410 "expired"` (past its date, or disabled), `410 "used up"`, and `409
  "already redeemed"`. That last one carries the reward again, but only to the `device` that
  took it: that phone may never have heard the first answer, and its purse is keyed
  `coupon/<CODE>`, so paying there again pays nothing twice. On any other phone it would.

```sh
wrangler d1 execute scopa --remote --file migrations/009-coupons.sql     # once
../Tools/coupons.sh create NATALE --denari 500 --pack velluto --item felt.notte \
    --uses 100 --expires 2026-12-31 --note "Christmas post"
../Tools/coupons.sh list              # every coupon, how many took it, whether it works
../Tools/coupons.sh who NATALE        # who, and when
../Tools/coupons.sh disable NATALE    # stop it now (enable puts it back)
../Tools/coupons.sh items             # the cosmetic ids --item takes
```

The script checks tiers, ids, numbers and dates before it writes, prints what it is about to
write, and asks. `--local` runs it against the database `wrangler dev` uses instead.

### The campaign

How far each player's road has reached, and who is sitting at each table of the map. Taken
on trust like the weekly challenge: only the post is signed, and both numbers only climb.
A face is the seat mark, livery and cornice the player wears, as the app's raw values.

- `POST /v1/campaign` — `{road?, stage, stars, mark?, livery?, cornice?, identity}`. `stage`
  is the table reached (1–144), `stars` the total (at most three per table reached). Returns
  the player's place, `{played, rank, percentile}`. `road` is how many tables the app counts
  (144, 138, 120, 114, 60 or 36; anything else is the old 30), here and on the reads below:
  rows are kept on the 144 road, and a shorter road reads every table past its end as its last.
- `GET /v1/campaign/board?player=` — `{top, you}`: fifty rows of `{id, name, stage, stars,
  mark, livery, cornice}`, most stars first, then the furthest road, then who got there first.
- `POST /v1/campaign/board/friends` — `{player, friends}`. The same, among those ids only.
- `POST /v1/campaign/stages` — `{player?, friends?}`. `{stages: [{stage, count, faces}]}`
  for every table somebody sits at, the reader left out: up to three faces each, friends
  first and then the latest to arrive, and `count` for everyone there.

```sh
wrangler d1 execute scopa --remote --file migrations/010-campaign.sql   # once
```

Piemonte made the road thirty-six tables, with every table from Napoli on six further along.
`migrations/012-campaign-piemonte.sql` renumbers the rows already posted and widens the
checks; run it with the app release that brings Piemonte:

```sh
wrangler d1 execute scopa --remote --file migrations/012-campaign-piemonte.sql   # once
```

The second road (sixty tables), the third (114), La Superba (120), the fourth road (138) and
Le Feste (144) were added at the end, so every table keeps its number and `015`, `016`, `017`,
`018` and `019` only widen the checks. Run each once, in order, before deploying the Worker that counts that far,
which goes out before the app release that does:

```sh
wrangler d1 execute scopa --remote --file migrations/015-campaign-second-road.sql   # once
wrangler d1 execute scopa --remote --file migrations/016-campaign-third-road.sql    # once, after 015
wrangler d1 execute scopa --remote --file migrations/017-campaign-superba.sql       # once, after 016
wrangler d1 execute scopa --remote --file migrations/018-campaign-fourth-road.sql   # once, after 017
wrangler d1 execute scopa --remote --file migrations/019-campaign-feste.sql         # once, after 018
```

### Tables

A table two friends meet at, kept here rather than by Game Center. One Durable Object per
open table, hibernating, so a room waiting for somebody to arrive costs nothing. Nothing
is signed, so a room works for players who have never signed in to Game Center, and across
a build from Xcode and a build from TestFlight, which Game Center does not.

- `POST /v1/rooms` — `{host, name, capacity}`. Returns `{code, link}`. The code is four
  characters of an alphabet with no O/0 and no I/1, because it gets read down the phone.
- `GET /v1/rooms/<code>` — `{open, host, seated, capacity, players}`, or 404. What the join
  screen asks before it commits, so a mistyped code is answered rather than spun on.
- `GET /v1/rooms/<code>/socket?player=&name=` — the web socket the game runs over. Frames
  up are `{to, data}` where `to` is `all`, `host` or `p:<player id>`; frames down are
  `{type: "welcome" | "relay" | "joined" | "left", …}`. `data` is one of the app's
  envelopes, as a string. The Worker never opens it: the rules of Scopa live in the app.

Rooms are swept thirty minutes after the last person leaves, and twelve hours after they
were opened whatever is happening in them.

### Invitations

- `GET /.well-known/apple-app-site-association` — the file iOS reads to let Scopa open our
  links. Must be served from the same domain as the links, unsigned, with no redirect.
- `GET /j/<code>` — the page behind an invitation link. On an iPhone with Scopa installed
  iOS opens the app instead and nobody sees it; it is what everybody else gets.

Both need the domain in the app's Associated Domains entitlement
(`Scopa/Scopa.entitlements`) and the team id in `src/invite.ts` to match the real one.
There is no App Store link on the page until the id is pasted into `APP_STORE` there.

## Trust

The signature is Apple's, made on the device by Game Center, over
`playerID + bundleID + timestamp + salt`. The Worker fetches Apple's certificate from the
`publicKeyURL` in the request (only `*.apple.com` over https is accepted), pulls the
public key out of it, and verifies. Signatures older than an hour are refused. The
score itself is still what the app says it is: a modified app could post a false margin.
Stopping that means replaying the recorded game on the server, which is the next step
if it ever matters, and the `GameRecord` the app already keeps is exactly what it needs.

## What comes after

The same Worker is where mirror-match results, wager escrow between strangers and a
friends graph would live. Each is a table and a route; nothing here has to change.

The relay is also where a ranked queue would run: two people who both want a game are a
room the Worker can make for them, without both having to be searching in the same second.

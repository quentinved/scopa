# November's season: what to give

Proposal, 2026-11-03. Nothing here is built. The season runs from 1 November 00:00 UTC to
1 December.

**What a season gives today**
- League pay at the end (100 → 2,200 denari, +500 for a Campione).
- The road's stops and packs (`DivisionGifts`, `GrandGifts`).
- A medal and an app icon per league, kept for good (`LadderPrizes`).

**The gaps**
- Nothing from a given month stays with you, and no season feels like its month.
- The top gets a tag and 500 denari.
- The Android friend, who has no ranked until M5, gets nothing.

None of the ideas below adds a pass, a task track or a lobby button. Each one says where it
lives.

**Scale:** a game pays about 20–35 denari, a deck costs 300–550, and a Bottega pack 300.

---

## 1. The season's coin

*en* The season's coin · *fr* La pièce de la saison · *it* La moneta della stagione.
The cabinet: *en* The coin cabinet · *fr* Le médaillier · *it* Il monetiere.

**What you see**
- **The tenth game.** Your tenth ranked game of the season strikes the month's coin. House
  games count. A toast says *November's coin is struck*, and a Bottega pack waits in the
  album.
- **The metal** is your league's, and the coin is re-struck as you climb.
- **The face** carries the month's emblem. November: a chestnut leaf and its burr. Later: a
  comet for December, the Befana's broom for January.
- **Collect.** A small press stamps the coin on the season card beside the denari.
- **The cabinet** keeps one coin per season, in the metal you finished in. The card can
  also share a postcard of it: *November 2026 · Gold II · 32 wins*.

**Why it fits**
- Metal on the object, built by accretion: six months in, the row tells your story.
- It reaches everyone who plays, not just the top, and denari are coins.
- The cabinet never shows an empty slot, so a missed month is a shorter row, not FOMO.

**Lives in:** the road sheet's "Seasons" section and the season card.

**Gives:** one Bottega a month and a keepsake.

**Effort:** iOS M. Android: later, with ranked. Server: none.
- The finish already carries `season`, `games` and `standing`.
- Coins are zero-denari ledger lines (`season/<yyyy-mm>/coin/<league>`), so they sync.
- Optional: a Worker read of `season_finishes` (S) could backfill September and October.

**Before the Rust server:** yes.

**Risks**
- The season card is already tall when a Campione line is on it.
- Twelve emblems is a year of small engravings: commit to two, draw the rest monthly.

## 2. St Martin's summer

*en* St Martin's summer · *fr* L'été de la Saint-Martin · *it* L'estate di San Martino.

The tagline is each language's own proverb:
- *it:* "dura tre giorni e un pochinino"
- *fr:* "trois jours et un brin"
- *en:* "three days and a bit"

**What you see:** for the week holding the 11th (9–15 November), the week's challenge is San
Martino's.
- **The card** wears chestnut leaves.
- **The goals** are three, a normal week's size: *Sweep up the leaves: 40 scope*, *Take the
  settebello 15 times*, *Win the day's deal 5 times*.
- **The week's laurel** is woven of vine leaves.
- **The prize:** finishing all three gives **Foglie**, a new sweep effect (see 3). The usual
  denari still come with it.
- **Every November after:** owners of Foglie get a Velluto instead. Missing it costs a year,
  not the thing.

**Why it fits**
- *Scopa* means broom, and November is when you sweep the leaves.
- It reuses the weekly challenge whole: the same goals for everybody, counted offline, and
  already on Android (`WeeklyChallenge.kt`). The Android friend gets it on day one.

**Lives in:** the lobby's existing weekly card.

**Gives:** an earned, never-sold flourish.

**How:** a new `Scopa/Content/feste.json` holds the dates, goals (existing goal kinds only),
wreath and prize. Both apps read it, and later the server does too. It is the start of a
house calendar: Natale, the Befana and Carnevale can each get a week that returns every year.

**Effort:** iOS S for the override and the wreath, M for the flourish. Android S–M. Server
none (the weekly board stores only a count and a goal).

**Before the Rust server:** yes.

**Risks**
- **Timing.** It needs a build live by about 8 November. Otherwise run it from 16 to
  22 November as **La Castagnata** (chestnuts last all autumn) and keep San Martino for 2027.
- **The 4+ rating.** San Martino is also the new-wine feast. Keep to leaves, chestnuts and
  the warm spell, not the glass, so the "no alcohol references" answer stays honest.
- **Armistice Day.** The 11th is Armistice Day in France and the UK, so the copy never says
  "celebrate the 11th".

## 3. The autumn line

Two pieces are earned. Three are sold, and once released they stay on sale: nothing leaves on
the 30th.

| Piece | Kind | How | Tile line (en / fr / it) |
|---|---|---|---|
| **Foglie** | Sweep effect: russet leaves gust over the cloth and the broom takes them off with the band | Earned (2) | "Leaves. The broom finally has a job" / "Des feuilles. Le balai sert enfin à quelque chose" / "Foglie. Qualcuno doveva pur spazzare" |
| **Mantello** | Badge colour: cloak red, pale lining | Earned (7) | "Half a cloak. He kept the other half" / "Un demi-manteau. Il a gardé l'autre moitié" / "Mezzo mantello. L'altra metà se l'è tenuta lui" |
| **Castagno** | Cloth: an all-over repeat of chestnut leaves and burrs on russet, no hem | 240 | "Chestnut leaves. Mind the burrs" / "Feuilles de châtaignier. Gare aux bogues" / "Foglie di castagno. Occhio ai ricci" (burrs, and the hedgehog) |
| **Pampini** | Card back: vine leaves and tendrils | 150 | "Vine leaves. The harvest is in" / "Des pampres. Les vendanges sont rentrées" / "Pampini. La vendemmia è fatta" |
| **Nebbia** | Song: a slow guitar-and-accordion waltz, from SoundForge | 260 | "A foggy waltz. Nobody saw you lose" / "Une valse dans le brouillard. Personne ne vous a vu perdre" / "Un valzer nella nebbia. Nessuno ti ha visto perdere" |

**Why it fits**
- The season gets a look you can wear.
- The sold pieces give the denari from bags and the no-ads gift somewhere to go.
- Foglie is the prestige piece because other players see it. Older builds fall back to the
  plain band (`flourish(ofSeat:)`).

**Effort:** iOS M; Android M (each piece is redrawn in Compose); server none.

**Risks**
- The art is the cost.
- The flourish must keep October's sweep-lag lessons (GPU canvas, shadow on the slab only).
- The copy must never play on *scopare*.

## 4. The Scudetto and the Albo d'oro

Italian in every language, like Gran Maestro.

**What you see**
- **The Scudetto.** The season's first-placed Gran Maestro (a Campione, so 300 points or
  more) wears a small shield pinned to their seat badge for the whole of the next season. It
  is drawn in emerald, cream and terracotta, the house's own tricolour, and passes on the
  1st. It is the patch an Italian champion wears for a year.
- **Le stelle.** Every season finished as a Campione adds a small gold star over the Gran
  Maestro medal's laurel, kept for good. At ten they become one large *stella*.
- **The Albo d'oro** ("Roll of honour" / "Palmarès"). Every season's Campioni by name, with
  the Scudetto holder at the head of each month. Names only, never ratings.

**Why it fits**
- It is honour, not money: the 500 is unchanged, so fairness against everyone else is
  untouched.
- The stars stay inside the laurel's existing reach, never wider. The owner once called a
  mark "way too big… cropping things".

**Lives in**
- **The shield:** the seat, the board row and the match-found moment.
- **The Albo:** the foot of the Gran Maestro tab, and under Gran Maestro on the road sheet,
  so everyone sees where the road ends.

**Effort:** iOS M; Android later; server S.
- `GET /v1/ranked/albo`, built once per finished season. `finishedGrand` already unions
  `season_finishes` with the rows not yet rolled over, so no cron job is needed.
- `scudetto: true` in the rank answer. The holder's phone sends the shield in its dress,
  like the livery.

**Before the Rust server:** yes, and M1 ports it.

**Risks**
- It needs 1.5, its Worker deploy and migration 015 live. If Gran Maestro isn't live in
  November, the first Scudetto is worn in January.
- A small tier may mean one name every month: a dynasty, and honest.
- A dead heat shares the place.
- A modified app could draw the shield, as it could draw any cosmetic.

## 5. The month's derby

*en* The month's derby · *fr* Le derby du mois · *it* Il derby del mese.

**What you see**
- In *Your record*, each friend's row gains this month's score.
- The summary says *November derby: you lead Marco 3–1*.
- On the 1st the month closes. Every friend you out-won (three games or more together) gets
  a small cup by their name, and the cups add up.
- Your first game together in the new month opens with *You took October's derby, 7–5*.

**Why it fits**
- It grows the rivals page the owner liked.
- It works at every table with people: Nearby, codes, Game Center, ranked, offline.

**Lives in:** *Your record* and one summary line.

**Gives:** cups only. The record is local and unpoliced, so it must never pay denari.

**Effort:** iOS S; Android S (`RecordBook.kt`); server none.

**Before the Rust server:** yes, and it has no date.

**Risks**
- Two phones can disagree after a game one of them missed.
- The same friend over Nearby and Game Center is still two rivals.

## 6. The surprise: the Golden Broom

*en* The Golden Broom · *fr* Le Balai d'or (a wink to the app's first name) · *it* La Scopa
d'oro.

**What you see**
- **One broom** exists in the whole game. Whoever holds it wears it as a small pin on their
  badge.
- **Taking it.** Beat the holder in a 1v1 ranked game against a person and it's yours. A
  Bronze can take it off a Gran Maestro.
- **Where it's told.** The match-found moment says *Hugo holds the Golden Broom*, and the
  summary says *The Golden Broom is yours*.
- **The first holder** is whoever wins the first people game after the update. It can arrive
  unannounced.
- **Season end.** The last holder of each season joins the Albo d'oro.
- **Keeping it moving.** After 48 hours without a people game it goes back on the hook, and
  the next person to beat a person takes it. The same two accounts can pass it at most once
  a day.

**Why it fits**
- It is the game's own name, in gold.
- It gives anyone a story, and puts something other than rating at stake in a people game.

**Gives:** honour only. Paying the holder would reward hiding.

**Effort:** iOS S–M; Android later; server M (a holder row and moves log, the transfer when
people results settle, `broom` in the rank answer and board).

**Before the Rust server:** possible, but better with M5, when the server settles results
itself.

**Risks**
- People results are phone-reported today, so a faked win steals it.
- With tens of players at peak, it will spend nights on the hook.
- The pin must not grow the badge, and it outranks the week's laurel.

## 7. Martino drops by

*en* Martino drops by · *fr* Martino passe à table · *it* Passa Martino.

**What you see**
- **The guest.** During the festa week, about one Quick game in eight, Hugo's chair is taken
  by **Martino**: the same tin head, in a red cloak. He is still a bot, with the BOT tag, at
  the strength you chose.
- **Win or lose,** he cuts his cloak in two and leaves you half: the **Mantello** badge
  colour. Beat him and he leaves it all: Mantello and a Velluto.
- **On the 11th** he deals the day's deal for everyone. Only the face and the name change,
  so the cards and the board stay fair.
- **Every November** he comes back.

**Why it fits**
- The legend played straight: he shares whatever happens.
- It is a surprise at the table itself.
- It works offline and on Android (`BotFace.kt`, `QuickTable.kt`).

**Effort:** iOS S–M; Android S–M; server none.

**Before the Rust server:** yes.

**Risks**
- Draw him as folklore: a cloak, no halo, no church.
- The livery has to read at chip size.
- The guest roll must leave Quick game's seating alone.

---

## Considered and left out

- **A season task list with rewards along it:** a battle pass by another name.
- **The Palio:** it needs cross-play (M6).
- **Double points at the season's start:** it would change the ladder's fairness and the
  Worker's maths.
- **A November album volume:** volumes open in order and their odds are simulated.
- **Items withdrawn at month's end:** FOMO.
- **Hearts:** already advised against.

## At a glance

| | For | Gives | iOS | Android | Server | Before Rust |
|---|---|---|---|---|---|---|
| 1 Coin | every ranked player | Bottega, coin | M | later | none (S backfill) | yes |
| 2 San Martino | everyone, Android too | Foglie | S–M | S–M | none | yes |
| 3 Autumn line | everyone | 2 earned, 3 sold | M | M | none | yes |
| 4 Scudetto, Albo | Gran Maestri | honour | M | later | S | yes |
| 5 Derby | friends | cups | S | S | none | yes |
| 6 Golden Broom | anyone in ranked | honour | S–M | later | M | after M5 |
| 7 Martino | everyone, Android too | Mantello, Velluto | S–M | S–M | none | yes |

## Recommended for this season

Two builds: one for the festa week, one before the 30th.

**1. St Martin's summer, with Foglie and the Castagno cloth.** The one date-bound idea, and
the one that reaches Android and offline players. The owner needs to:
- Decide whether a build can be live by about 8 November. If not, run it as La Castagnata,
  16–22 November.
- Give art direction for Foglie and the Castagno repeat.
- Approve Castagno at 240.
- Confirm the festa stays off wine.

**2. Martino drops by.** Same build, same art week; it gives the festa a face. The owner
needs to:
- Agree to a saint as a guest, drawn as folklore.
- Approve one Quick game in eight, plus the 11th's deal.
- Approve the Mantello look.
- Confirm that a loss still earns half the cloak. I recommend it.

**3. The season's coin.** For every ranked player. It lands when November closes, so it can
come in the second build. The owner needs to:
- Approve November's emblem, and commit to drawing one a month.
- Confirm 10 games and a Bottega.
- Decide whether to backfill September and October.

**4. The Scudetto and the Albo d'oro.** For the top, with a small Worker change, and first
written on 1 December. The owner needs to:
- Confirm 1.5, its Worker deploy and migration 015 are live this month.
- Decide between first place only (recommended) and all ten Campioni.
- Agree to stars kept for good.
- Say whether "Scudetto" is too much football for the house.

**Later:** the derby (any time, small) and the rest of the autumn line. The Golden Broom goes
with the Rust server's M5, once results stop being phone-reported.

//! The Swift package's tests of the bots, the search, the coach, the review and the hand,
//! ported one for one.

mod common;

use std::collections::BTreeSet;

use Rank::*;
use Suit::*;
use common::*;
use scopa_rules::coach::{self, Note, Standing as CoachStanding};
use scopa_rules::domain::{deck, review, rules, search};
use scopa_rules::*;

fn view(hand: Vec<Card>, table: Vec<Card>) -> PlayerView {
    two_view(hand, table, 20, 0, Some(vec![vec![], vec![]]), 3)
}

fn bot_move(view: &PlayerView, level: BotLevel) -> Option<Move> {
    let mut rng = SeededGenerator::new(7);
    Bot::with_level(level).choose(view, &mut rng)
}

// MARK: Bot choices

#[test]
fn bot_choices() {
    let table = vec![cl(Four), cl(Three)];
    for level in [BotLevel::Normal, BotLevel::Hard] {
        let sweep = bot_move(&view(vec![c(Seven, Cups), c(Four, Cups)], table.clone()), level).unwrap();
        assert_eq!(sweep.card, c(Seven, Cups));
        assert_eq!(sweep.captures.iter().collect::<CardSet>(), table.iter().collect());
        let seven =
            bot_move(&view(vec![c(Seven, Cups), cl(King)], vec![Card::SETTEBELLO, c(King, Cups), cl(Two)]), level);
        assert_eq!(seven.unwrap().captures, vec![Card::SETTEBELLO]);
    }
    assert!(
        !bot_move(&view(vec![cl(Ace), cl(King)], vec![c(Ace, Cups)]), BotLevel::Normal).unwrap().captures.is_empty()
    );
    let lay = bot_move(&view(vec![Card::SETTEBELLO, cl(King), c(Six, Cups)], vec![cl(Two)]), BotLevel::Normal).unwrap();
    assert_eq!(lay, Move::lay(0, cl(King)));
    let safe =
        bot_move(&view(vec![c(Ace, Swords), c(Knight, Swords)], vec![cl(Four), cl(Five)]), BotLevel::Normal).unwrap();
    assert_eq!(safe.card, c(Knight, Swords));
    assert_eq!(
        bot_move(&two_view(vec![cl(Ace)], vec![], 20, 1, Some(vec![vec![], vec![]]), 3), BotLevel::Normal),
        None
    );
}

/// Plays a game between bots, through the rules, and returns the winning side.
fn bot_game(seats: usize, seed: u64) -> Option<usize> {
    let mut rng = SeededGenerator::new(seed);
    let mut state = GameState::new(GameConfiguration::with_players(players(seats)).unwrap(), 0);
    let bot = Bot::default();
    for _ in 0..2_000 {
        match &state.phase {
            Phase::AwaitingDeal | Phase::RoundOver(_) => state = rules::start_round(&state, &mut rng).0,
            Phase::Playing => {
                let seat = state.round.as_ref().unwrap().turn_seat;
                let chosen = bot.choose(&state.view(seat), &mut rng)?;
                state = rules::apply(&chosen, &state).unwrap().0;
            }
            Phase::Finished { winner_side } => return Some(*winner_side),
        }
    }
    None
}

#[test]
fn every_table_size_plays_legally_to_the_end() {
    for seats in 2..=4 {
        for seed in 1..=10 {
            assert!(bot_game(seats, seed).is_some(), "{seats} seats, seed {seed}");
        }
    }
}

#[test]
fn holds_its_own_against_the_plain_greedy_move() {
    let mut wins = 0;
    for seed in 1..=80u64 {
        let mut rng = SeededGenerator::new(seed);
        let mut state = GameState::new(two(), 0);
        let bot_seat = (seed % 2) as usize;
        while !state.is_finished() {
            if state.phase == Phase::Playing {
                let seat = state.round.as_ref().unwrap().turn_seat;
                let view = state.view(seat);
                let chosen = if seat == bot_seat {
                    Bot::default().choose(&view, &mut rng)
                } else {
                    automatic_move_for_view(&view)
                };
                state = rules::apply(&chosen.unwrap(), &state).unwrap().0;
            } else {
                state = rules::start_round(&state, &mut rng).0;
            }
        }
        if state.winner_side() == Some(bot_seat) {
            wins += 1;
        }
    }
    assert!(wins >= 30, "won only {wins} of 80");
}

/// One round on a given deck, seat 0 played by `zero` and seat 1 by `one`.
fn round_on(deck: &[Card], zero: BotStrength, one: BotStrength, seed: u64) -> Vec<i32> {
    let mut rng = SeededGenerator::new(seed);
    let config =
        GameConfiguration::new(players(2), TableOptions { target_score: 999, ..TableOptions::default() }).unwrap();
    let mut state = rules::deal(deck, &GameState::new(config, 0)).0;
    let bots = [Bot::new(zero), Bot::new(one)];
    while state.phase == Phase::Playing {
        let seat = state.round.as_ref().unwrap().turn_seat;
        let chosen = bots[seat].choose(&state.view(seat), &mut rng).unwrap();
        state = rules::apply(&chosen, &state).unwrap().0;
    }
    state.scores
}

/// Every deal played twice, once from each side, and both bots' points added up.
fn duplicate(a: BotStrength, b: BotStrength, deals: u64) -> (i32, i32) {
    let (mut a_total, mut b_total) = (0, 0);
    for seed in 1..=deals {
        let mut shuffle = SeededGenerator::new(seed.wrapping_mul(7919));
        let deck = rules::shuffled_deck(None, &mut shuffle);
        let first = round_on(&deck, a, b, seed);
        a_total += first[0];
        b_total += first[1];
        let second = round_on(&deck, b, a, seed.wrapping_add(1000));
        b_total += second[0];
        a_total += second[1];
    }
    (a_total, b_total)
}

fn duel(first: BotStrength, second: BotStrength, games: u64) -> usize {
    (1..=games)
        .filter(|seed| {
            let mut rng = SeededGenerator::new(*seed);
            let mut state = GameState::new(two(), 0);
            let first_seat = (seed % 2) as usize;
            let bots =
                if first_seat == 0 { [Bot::new(first), Bot::new(second)] } else { [Bot::new(second), Bot::new(first)] };
            while !state.is_finished() {
                if state.phase == Phase::Playing {
                    let seat = state.round.as_ref().unwrap().turn_seat;
                    let chosen = bots[seat].choose(&state.view(seat), &mut rng).unwrap();
                    state = rules::apply(&chosen, &state).unwrap().0;
                } else {
                    state = rules::start_round(&state, &mut rng).0;
                }
            }
            state.winner_side() == Some(first_seat)
        })
        .count()
}

#[test]
fn hard_outplays_normal_on_the_same_cards() {
    let (hard, normal) = duplicate(BotLevel::Hard.strength(), BotLevel::Normal.strength(), 4);
    assert!(hard >= normal + 5, "hard {hard} – {normal} normal over eight rounds");
}

#[test]
fn normal_outplays_easy() {
    let wins = duel(BotLevel::Normal.strength(), BotLevel::Easy.strength(), 40);
    assert!(wins >= 24, "the normal bot won only {wins} of 40");
}

#[test]
fn the_search_declines_a_view_it_cannot_count() {
    let mut rng = SeededGenerator::new(1);
    let uncountable = view(vec![cl(Ace), cl(King)], vec![c(Ace, Cups)]);
    assert!(search::worlds(&uncountable, &mut rng).is_empty());
    assert!(Bot::with_level(BotLevel::Hard).choose(&uncountable, &mut rng).is_some());
}

#[test]
fn every_world_is_one_this_seat_could_be_sitting_in() {
    let mut rng = SeededGenerator::new(9);
    let mut state = rules::start_round(&GameState::new(two(), 0), &mut rng).0;
    for _ in 0..5 {
        let seat = state.round.as_ref().unwrap().turn_seat;
        let chosen = Bot::default().choose(&state.view(seat), &mut rng).unwrap();
        state = rules::apply(&chosen, &state).unwrap().0;
    }
    let seat = state.round.as_ref().unwrap().turn_seat;
    let view = state.view(seat);
    let worlds = search::worlds(&view, &mut rng);
    assert!(!worlds.is_empty());
    for world in worlds {
        let round = world.round.unwrap();
        assert_eq!(round.hands[seat], view.hand);
        assert_eq!(round.table, view.table);
        assert_eq!(round.captures, view.captured_by_side);
        let everything: CardSet =
            [round.hands.concat(), round.table, round.captures.concat(), round.stock].concat().iter().collect();
        assert_eq!(everything.len(), deck::STANDARD.len());
    }
}

#[test]
fn the_last_hand_of_a_round_for_two_is_solved_rather_than_guessed() {
    let mut rng = SeededGenerator::new(4);
    let mut state = rules::start_round(&GameState::new(two(), 0), &mut rng).0;
    while state.phase == Phase::Playing && !state.round.as_ref().unwrap().stock.is_empty() {
        let seat = state.round.as_ref().unwrap().turn_seat;
        let chosen = Bot::default().choose(&state.view(seat), &mut rng).unwrap();
        state = rules::apply(&chosen, &state).unwrap().0;
    }
    assert_eq!(state.phase, Phase::Playing);
    let view = state.view(state.round.as_ref().unwrap().turn_seat);
    assert_eq!(search::world_count(&view), 1);
    let worlds = search::worlds(&view, &mut rng);
    assert_eq!(worlds.len(), 1);
    let sets = |state: &GameState| {
        state.round.as_ref().unwrap().hands.iter().map(|hand| hand.iter().collect::<CardSet>()).collect::<Vec<_>>()
    };
    assert_eq!(sets(&worlds[0]), sets(&state));
    assert!(search::effort(&view, 1, 3).depth >= (view.stock_count + view.cards_in_play()) as i64);
}

// MARK: The house ladder

#[test]
fn the_house_never_gets_easier_and_never_jumps() {
    for step in 0..BotStrength::TOP_STEP {
        let (here, next) = (BotStrength::house(step, 0), BotStrength::house(step + 1, 0));
        assert!(next.follows >= here.follows && !next.searches, "step {step}");
        assert!(next.follows - here.follows <= 0.05, "step {step} jumped");
    }
    let bronze = BotStrength::house_in(League::Bronze);
    assert!(!bronze.searches && bronze.follows < BotLevel::Easy.strength().follows);
    let top = BotStrength::house(BotStrength::TOP_STEP, 0);
    assert!(!top.is_exact() && top.follows < BotLevel::Normal.strength().follows);
    let diamond = BotStrength::house(BotStrength::HOUSE_BENDS_UNTIL, 0);
    assert!((diamond.follows - 0.80).abs() < 0.001);
    assert_eq!(BotStrength::house(5, 0), BotStrength::new(false, 0.5 + 0.45 * 5.0 / 17.0));
    let calm = BotStrength::house(14, 0);
    assert!(BotStrength::house(14, 1).follows < calm.follows);
    assert!(BotStrength::house(14, 3).follows < BotStrength::house(14, 2).follows);
    assert_eq!(BotStrength::house(14, 9), BotStrength::house(14, 3));
    assert!(BotStrength::house(0, 3).follows > 0.0);
    assert_eq!(BotStrength::house(-3, 0), BotStrength::house(0, 0));
    assert_eq!(BotStrength::house(99, 0), BotStrength::house(BotStrength::TOP_STEP, 0));
    let gran = BotStrength::house_in(League::GranMaestro);
    let maestro_one = BotStrength::house(BotStrength::TOP_STEP - 1, 0);
    assert_eq!(gran, top);
    assert!(gran.follows > maestro_one.follows && gran.follows - maestro_one.follows <= 0.05);
}

#[test]
fn a_league_up_outplays_the_league_below() {
    for (up, below) in [(4, 1), (7, 4)] {
        let (a, b) = duplicate(BotStrength::house(up, 0), BotStrength::house(below, 0), 24);
        assert!(a >= b + 25, "step {up} {a} – {b} step {below}");
    }
    let (a, b) = duplicate(BotStrength::house(13, 0), BotStrength::house(7, 0), 96);
    assert!(a >= b + 30, "Diamond II {a} – {b} Gold II");
    let (a, b) = duplicate(BotStrength::house(BotStrength::TOP_STEP, 0), BotStrength::house(0, 0), 12);
    assert!(a >= b + 10, "Gran Maestro {a} – {b} Bronze");
}

#[test]
fn the_bot_lays_what_the_hand_it_sees_cannot_sweep() {
    let open_view = |open_hands: bool| {
        let mine = vec![c(Six, Swords), c(Three, Swords)];
        let table = vec![cl(Ace)];
        let theirs = vec![cl(Four), c(King, Coins), c(King, Cups)];
        let used: CardSet = [mine.clone(), table.clone(), theirs.clone()].concat().iter().collect();
        let rest: Vec<Card> = deck::STANDARD.iter().filter(|card| !used.contains(**card)).copied().collect();
        let config =
            GameConfiguration::new(players(2), TableOptions { target_score: 7, open_hands, ..TableOptions::default() })
                .unwrap();
        playing(config, round(rest, table, vec![mine, theirs], 0)).view(0)
    };
    let bot = Bot::new(BotStrength::new(false, 1.0));
    let mut rng = SeededGenerator::new(5);
    assert_eq!(bot.choose(&open_view(false), &mut rng).unwrap().card, c(Three, Swords));
    assert_eq!(bot.choose(&open_view(true), &mut rng).unwrap().card, c(Six, Swords));
    let mut rng = SeededGenerator::new(2);
    let open = open_view(true);
    let worlds = search::worlds(&open, &mut rng);
    assert!(!worlds.is_empty());
    assert!(
        worlds.iter().all(|world| Some(&world.round.as_ref().unwrap().hands[1]) == open.opponents[0].hand.as_ref())
    );
}

// MARK: Coach

fn counsel(view: &PlayerView, card: Card) -> Counsel {
    coach::counsel(card, view).unwrap()
}

#[test]
fn the_coach_on_your_hand() {
    let hand = vec![c(Seven, Cups), cl(King), cl(Two)];
    let counsels = coach::hand(&view(hand.clone(), vec![cl(Four), cl(Three)]));
    assert_eq!(counsels.iter().map(|counsel| counsel.card).collect::<Vec<_>>(), hand);

    let table = vec![cl(Four), cl(Three)];
    let sweep = counsel(&view(vec![c(Seven, Cups), cl(King)], table.clone()), c(Seven, Cups));
    assert!(sweep.sweeps && sweep.standing == CoachStanding::Best && sweep.reasons[0] == Note::Sweeps);

    let bigger = counsel(&view(vec![c(Seven, Cups)], vec![cl(Four), cl(Three), cl(Two)]), c(Seven, Cups));
    assert_eq!(bigger.captures.iter().collect::<CardSet>(), [cl(Four), cl(Three)].iter().collect());

    let seven =
        counsel(&view(vec![c(Seven, Cups), cl(King)], vec![Card::SETTEBELLO, c(King, Cups), cl(Two)]), c(Seven, Cups));
    assert!(seven.reasons.contains(&Note::TakesSettebello) && seven.reasons.contains(&Note::TakesCoins(1)));

    let lay = counsel(&view(vec![c(Two, Cups), cl(King)], vec![cl(Five), cl(Six)]), c(Two, Cups));
    assert!(lay.captures.is_empty() && lay.reasons[0] == Note::NothingMatches);

    let position = view(vec![Card::SETTEBELLO, c(King, Swords)], vec![cl(Two), cl(Three)]);
    assert!(counsel(&position, c(King, Swords)).reasons.contains(&Note::CheapestToLose));
    let given = counsel(&position, Card::SETTEBELLO);
    assert!(given.warnings.contains(&Note::GivesTheSettebello) && given.standing == CoachStanding::Costly);

    let open = counsel(&view(vec![c(Ace, Swords), c(Knight, Swords)], vec![cl(Four), cl(Five)]), c(Ace, Swords));
    assert!(open.warnings.contains(&Note::LeavesASweep(King)) && open.standing == CoachStanding::Costly);

    let kings: Vec<Card> = Suit::ALL.iter().map(|suit| Card::new(King, *suit)).collect();
    let counted = two_view(
        vec![c(Ace, Swords), c(Knight, Swords)],
        vec![cl(Four), cl(Five)],
        20,
        0,
        Some(vec![kings, vec![]]),
        3,
    );
    assert!(!counsel(&counted, c(Ace, Swords)).warnings.iter().any(|note| matches!(note, Note::LeavesASweep(_))));

    let last = two_view(vec![c(Three, Cups)], vec![cl(Three), cl(King), cl(Six)], 0, 0, Some(vec![vec![], vec![]]), 0);
    let last = counsel(&last, c(Three, Cups));
    assert!(last.reasons.contains(&Note::OnlyMove) && last.reasons.contains(&Note::TakesTheLeftovers) && !last.sweeps);

    assert_eq!(
        counsel(&view(vec![cl(King)], vec![cl(Two)]), cl(King)).reasons,
        vec![Note::OnlyMove, Note::NothingMatches]
    );
    assert!(coach::hand(&view(vec![], vec![cl(Four)])).is_empty());
}

#[test]
fn the_coach_on_their_move() {
    let reading = coach::reading(c(Seven, Cups), &[Card::SETTEBELLO], false, &view(vec![cl(King)], vec![cl(Two)]));
    assert!(reading.notes.contains(&Note::TakesSettebello) && reading.notes.contains(&Note::TakesCoins(1)));
    let reading = coach::reading(c(Seven, Cups), &[cl(Four), cl(Three)], true, &view(vec![cl(King)], vec![]));
    assert_eq!(reading.notes[0], Note::Sweeps);
    let reading = coach::reading(c(Three, Coins), &[], false, &view(vec![cl(King)], vec![c(Three, Coins), cl(Knave)]));
    assert!(reading.notes.contains(&Note::NothingMatches) && reading.notes.contains(&Note::GivesACoin));
    let reading =
        coach::reading(c(Four, Coins), &[], false, &view(vec![c(Seven, Cups), cl(King)], vec![cl(Four), cl(Three)]));
    let answer = reading.answer.unwrap();
    assert!(answer.card == c(Seven, Cups) && answer.sweeps);
    let quiet = two_view(vec![c(Seven, Cups)], vec![cl(Four)], 20, 1, Some(vec![vec![], vec![]]), 3);
    assert_eq!(coach::reading(cl(Four), &[], false, &quiet).answer, None);
}

#[test]
fn counting_what_is_left() {
    let seat = view(vec![cl(King)], vec![]);
    assert_eq!(seat.unseen(Two), 4);
    let seat = two_view(
        vec![c(Three, Cups), c(Three, Coins)],
        vec![c(Three, Swords)],
        20,
        0,
        Some(vec![vec![c(Seven, Cups)], vec![c(Seven, Coins), c(Seven, Swords)]]),
        3,
    );
    assert_eq!(seat.unseen(Three), 1);
    assert_eq!(seat.unseen(Seven), 1);
    let aces: Vec<Card> = Suit::ALL.iter().map(|suit| Card::new(Ace, *suit)).collect();
    let seat = two_view(vec![aces[0]], vec![aces[1]], 20, 0, Some(vec![vec![aces[2]], vec![aces[3]]]), 3);
    assert_eq!(seat.unseen(Ace), 0);
    assert_eq!(view(vec![c(Five, Cups)], vec![]).unseen(Five), 3);
}

// MARK: Review

fn judge(mv: Move, view: PlayerView) -> Verdict {
    review::judge(&mv, view, 0, 1, &Bot::default()).verdict
}

fn uncounted(hand: Vec<Card>, table: Vec<Card>) -> PlayerView {
    two_view(hand, table, 20, 0, None, 3)
}

#[test]
fn verdicts() {
    let v = uncounted(vec![c(Seven, Cups), c(Four, Cups)], vec![cl(Four), cl(Three)]);
    assert_eq!(judge(Move::take(0, c(Seven, Cups), vec![cl(Four), cl(Three)]), v), Verdict::Scopa);
    let v = uncounted(vec![c(Seven, Cups), c(Knight, Cups)], vec![cl(Four), cl(Three)]);
    assert_eq!(judge(Move::lay(0, c(Knight, Cups)), v), Verdict::MissedScopa);
    assert_eq!(
        judge(Move::lay(0, Card::SETTEBELLO), uncounted(vec![Card::SETTEBELLO, c(Two, Cups)], vec![cl(Knave)])),
        Verdict::SettebelloGiven
    );
    let v = uncounted(vec![c(Seven, Cups), c(Two, Cups)], vec![Card::SETTEBELLO, cl(Two)]);
    assert_eq!(judge(Move::take(0, c(Two, Cups), vec![cl(Two)]), v), Verdict::SettebelloMissed);
    assert_eq!(
        judge(Move::lay(0, c(Knight, Cups)), uncounted(vec![c(Six, Cups), c(Knight, Cups)], vec![cl(Six), cl(Two)])),
        Verdict::MissedTake
    );
    assert_eq!(judge(Move::lay(0, cl(Ace)), uncounted(vec![cl(Ace)], vec![cl(King)])), Verdict::Forced);
    let table = vec![c(Four, Coins), c(Five, Coins), c(Four, Swords), c(Five, Swords)];
    let v = uncounted(vec![c(Knight, Cups)], table);
    assert_eq!(
        judge(Move::take(0, c(Knight, Cups), vec![c(Four, Swords), c(Five, Swords)]), v),
        Verdict::TookTheWrongCards
    );
    assert_eq!(
        judge(Move::lay(0, c(Three, Coins)), uncounted(vec![c(Three, Coins), c(Three, Clubs)], vec![])),
        Verdict::GaveAwayAGoodCard
    );
    assert_eq!(
        judge(
            Move::lay(0, c(Three, Swords)),
            uncounted(vec![c(Three, Swords), c(King, Swords)], vec![cl(Four), cl(Two)])
        ),
        Verdict::ExposedTable
    );
    let v = uncounted(vec![c(Seven, Cups), cl(King)], vec![Card::SETTEBELLO, c(King, Cups), cl(Two)]);
    assert_eq!(judge(Move::take(0, c(Seven, Cups), vec![Card::SETTEBELLO]), v), Verdict::Settebello);
}

fn careless(state: &GameState) -> Move {
    let round = state.round.as_ref().unwrap();
    let hand = &round.hands[round.turn_seat];
    if let Some(lay) =
        hand.iter().find(|card| rules::capture_options(**card, &round.table, HouseRules::NONE).is_empty())
    {
        return Move::lay(round.turn_seat, *lay);
    }
    let options = rules::capture_options(hand[0], &round.table, HouseRules::NONE);
    let smallest =
        options.iter().fold(&options[0], |best, option| if option.len() < best.len() { option } else { best });
    Move::take(round.turn_seat, hand[0], smallest.clone())
}

fn whole_game(seats: usize, seed: u64, mut choose: impl FnMut(&GameState) -> Move) -> GameRecord {
    let config = table(seats, TableOptions { teams: seats == 4, ..TableOptions::default() });
    let mut session = GameSession::new(config, 0, SeededGenerator::new(seed));
    while !session.state().is_finished() {
        session.start_round();
        while session.state().phase == Phase::Playing {
            let chosen = choose(session.state());
            session.play(chosen).unwrap();
        }
    }
    session.record().clone()
}

#[test]
fn a_game_played_by_the_bot_is_all_praise() {
    let mut rng = SeededGenerator::new(21);
    let record = whole_game(2, 8, |state| {
        Bot::default().choose(&state.view(state.round.as_ref().unwrap().turn_seat), &mut rng).unwrap()
    });
    let review = review::review(&record, None, None);
    for seat in 0..2 {
        let summary = review.summary(seat, None);
        assert_eq!(summary.accuracy, 100);
        assert!(summary.lessons.is_empty() && summary.lesson_count() == 0);
    }
}

#[test]
fn a_careless_game_has_lessons_round_by_round() {
    let record = whole_game(2, 8, careless);
    let review = review::review(&record, None, None);
    let summary = review.summary(0, None);
    assert!(summary.accuracy < 100 && !summary.lessons.is_empty());
    assert!(summary.lessons.windows(2).all(|pair| pair[0].gap >= pair[1].gap));
    assert!(
        review
            .moves
            .iter()
            .all(|judged| judged.view.seat == judged.seat && judged.view.hand.contains(&judged.r#move.card))
    );

    let rounds: BTreeSet<usize> = review.moves_for_seat(0).iter().map(|judged| judged.round).collect();
    assert!(rounds.len() > 1);
    let per_round: Vec<Summary> = rounds.iter().map(|round| review.summary(0, Some(*round))).collect();
    for (round, summary) in rounds.iter().zip(&per_round) {
        assert!(summary.lessons.iter().all(|judged| judged.round == *round));
        assert!(summary.highlights.iter().all(|judged| judged.round == *round));
    }
    assert_eq!(per_round.iter().map(Summary::lesson_count).sum::<usize>(), summary.lesson_count());
    assert_eq!(per_round.iter().map(Summary::praise_count).sum::<usize>(), summary.praise_count());
    assert!(per_round.iter().any(|round| round.accuracy != summary.accuracy));

    let seat_zero = BTreeSet::from([0]);
    let mine = review::review(&record, Some(&seat_zero), None);
    assert!(mine.moves.iter().all(|judged| judged.seat == 0));
    assert_eq!(mine.moves, review.moves_for_seat(0).into_iter().cloned().collect::<Vec<_>>());

    let other = whole_game(2, 12, |state| automatic_move(state).unwrap());
    let first = GameRecord { rounds: record.rounds[..1].to_vec(), ..record.clone() };
    let earlier = review::review(&first, Some(&seat_zero), None);
    assert_eq!(
        review::review(&other, Some(&seat_zero), Some(&earlier)).moves,
        review::review(&other, Some(&seat_zero), None).moves
    );
    let theirs = review::review(&first, Some(&BTreeSet::from([1])), None);
    assert_eq!(review::review(&record, Some(&seat_zero), Some(&theirs)).moves, mine.moves);
}

#[test]
fn a_game_is_reviewed_the_same_way_every_time_and_the_hard_bot_is_spotless() {
    let record = whole_game(2, 11, |state| automatic_move(state).unwrap());
    assert_eq!(review::review(&record, None, None).moves, review::review(&record, None, None).moves);

    let mut rng = SeededGenerator::new(4);
    let record = whole_game(2, 6, |state| {
        Bot::with_level(BotLevel::Hard).choose(&state.view(state.round.as_ref().unwrap().turn_seat), &mut rng).unwrap()
    });
    let review = review::review(&record, None, None);
    let mut spotless = 0;
    for seat in 0..2 {
        let summary = review.summary(seat, None);
        assert!(summary.lesson_count() <= 1, "the hard bot was given {} lessons", summary.lesson_count());
        assert!(summary.accuracy >= 98, "the hard bot was marked at {}%", summary.accuracy);
        if summary.lessons.is_empty() {
            spotless += 1;
            assert!(summary.accuracy >= 99);
        }
    }
    assert!(spotless > 0);
}

#[test]
fn a_cancelled_review_keeps_what_it_read() {
    let record = whole_game(2, 8, careless);
    let reads = std::cell::Cell::new(0);
    let partial = review::review_until(&record, None, None, &|| {
        reads.set(reads.get() + 1);
        reads.get() > 10
    });
    assert_eq!(partial.read(), 10);
    let whole = review::review(&record, None, Some(&partial));
    assert_eq!(whole.moves, review::review(&record, None, None).moves);
}

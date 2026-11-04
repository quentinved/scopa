//! The Swift package's own tests of the rules, the house rules, the table modes and the
//! ladder, ported one for one.

mod common;

use Rank::*;
use Suit::*;
use common::*;
use scopa_rules::domain::{daily_deal, deck, ranking, rules, scoring};
use scopa_rules::*;

// MARK: CaptureOptions

#[test]
fn single_match_beats_sums() {
    let table = [c(Seven, Coins), cl(Three), cl(Four)];
    assert_eq!(rules::capture_options(c(Seven, Cups), &table, HouseRules::NONE), vec![vec![c(Seven, Coins)]]);
}

#[test]
fn all_sums_are_offered() {
    let table = [cl(Ace), cl(Two), cl(Three), c(Four, Coins), c(Four, Cups)];
    let options: Vec<CardSet> = rules::capture_options(cl(Five), &table, HouseRules::NONE)
        .iter()
        .map(|option| option.iter().collect())
        .collect();
    assert_eq!(options.len(), 3);
    for expected in [[cl(Ace), c(Four, Coins)], [cl(Ace), c(Four, Cups)], [cl(Two), cl(Three)]] {
        assert!(options.contains(&expected.iter().collect()));
    }
}

#[test]
fn no_capture_when_nothing_fits() {
    assert!(rules::capture_options(cl(Two), &[cl(King), cl(Five)], HouseRules::NONE).is_empty());
    assert!(rules::capture_options(cl(Ace), &[], HouseRules::NONE).is_empty());
}

// MARK: Scores

#[test]
fn primiera_takes_best_per_suit() {
    let cards = [c(Seven, Coins), c(King, Coins), c(Six, Cups), c(Ace, Swords)];
    assert_eq!(scoring::primiera(&cards), 21 + 18 + 16);
}

#[test]
fn most_sevens_counts_sevens_only() {
    let a = vec![c(Seven, Coins), c(Seven, Cups)];
    let b = vec![c(Six, Coins), c(Ace, Cups), c(Six, Swords), c(Ace, Clubs)];
    let classic =
        scoring::score(&[a.clone(), b.clone()], &[0, 0], PrimieraRule::Classic, TieRule::Classic, HouseRules::NONE);
    assert_eq!(classic.winner(ScoreCategory::Primiera), Some(1));
    let sevens = scoring::score(&[a.clone(), b], &[0, 0], PrimieraRule::MostSevens, TieRule::Classic, HouseRules::NONE);
    assert_eq!(sevens.winner(ScoreCategory::Primiera), Some(0));
    assert_eq!(sevens.tallies[&ScoreCategory::Primiera], vec![2, 0]);
    assert_eq!(sevens.primiera_cards, vec![a, vec![]]);
}

#[test]
fn ties_award_nothing() {
    let a = vec![c(Seven, Coins), c(Two, Cups)];
    let b = vec![c(Six, Coins), c(Two, Swords)];
    let score = scoring::score(&[a, b], &[1, 0], PrimieraRule::Classic, TieRule::Classic, HouseRules::NONE);
    assert_eq!(score.category_winners.get(&ScoreCategory::Cards), Some(&None));
    assert_eq!(score.category_winners.get(&ScoreCategory::Coins), Some(&None));
    assert_eq!(score.winner(ScoreCategory::Settebello), Some(0));
    assert_eq!(score.winner(ScoreCategory::Primiera), Some(0));
    assert_eq!(score.points, vec![3, 0]);
}

#[test]
fn shared_ties_pay_everybody_level() {
    let a = vec![c(Seven, Coins), c(Two, Cups)];
    let b = vec![c(Six, Coins), c(Two, Swords)];
    let score = scoring::score(&[a, b], &[1, 0], PrimieraRule::Classic, TieRule::Shared, HouseRules::NONE);
    assert_eq!(score.points, vec![5, 2]);
    assert_eq!(score.category_winners.get(&ScoreCategory::Cards), Some(&None));
    assert_eq!(score.category_points[&ScoreCategory::Cards], vec![1, 1]);
    assert_eq!(score.category_points[&ScoreCategory::Coins], vec![1, 1]);
    assert_eq!(score.category_points[&ScoreCategory::Settebello], vec![1, 0]);
    assert_eq!(score.points_for(ScoreCategory::Primiera, 0), 1);
}

#[test]
fn shared_ties_pay_nobody_for_nothing() {
    let score = scoring::score(
        &[vec![c(Seven, Cups)], vec![c(Seven, Swords)]],
        &[0, 0],
        PrimieraRule::Classic,
        TieRule::Shared,
        HouseRules::NONE,
    );
    assert_eq!(score.category_points[&ScoreCategory::Coins], vec![0, 0]);
    assert_eq!(score.category_points[&ScoreCategory::Settebello], vec![0, 0]);
    assert_eq!(score.points, vec![2, 2]);
}

#[test]
fn the_table_carries_its_tie_rule() {
    let config = table(2, TableOptions { ties: TieRule::Shared, ..TableOptions::default() });
    let restored: GameConfiguration = serde_json::from_str(&serde_json::to_string(&config).unwrap()).unwrap();
    assert_eq!(restored.ties, TieRule::Shared);
    assert_eq!(two().ties, TieRule::Classic);
}

#[test]
fn tallies_explain_every_category() {
    let a = vec![c(Seven, Coins), c(Two, Cups), c(King, Swords)];
    let b = vec![c(Six, Coins), c(Two, Swords)];
    let score = scoring::score(&[a, b], &[0, 0], PrimieraRule::Classic, TieRule::Classic, HouseRules::NONE);
    assert_eq!(score.tallies[&ScoreCategory::Cards], vec![3, 2]);
    assert_eq!(score.tallies[&ScoreCategory::Coins], vec![1, 1]);
    assert_eq!(score.tallies[&ScoreCategory::Settebello], vec![1, 0]);
    assert_eq!(score.tallies[&ScoreCategory::Primiera], vec![21 + 12 + 10, 18 + 12]);
}

// MARK: Playing

fn two_player_state() -> GameState {
    playing(
        two(),
        round(
            vec![],
            vec![cl(Three), cl(Four), c(King, Cups)],
            vec![vec![c(Seven, Coins), cl(Ace)], vec![cl(King), cl(Two)]],
            1,
        ),
    )
}

#[test]
fn capture_is_mandatory() {
    let (after_king, _) = rules::apply(&Move::take(1, cl(King), vec![c(King, Cups)]), &two_player_state()).unwrap();
    assert_eq!(rules::apply(&Move::lay(0, c(Seven, Coins)), &after_king).unwrap_err(), MoveError::CaptureIsMandatory);
}

#[test]
fn wrong_turn_and_wrong_card_are_rejected() {
    let state = two_player_state();
    assert_eq!(rules::validate(&Move::lay(0, cl(Ace)), &state), Err(MoveError::NotYourTurn { expected_seat: 1 }));
    assert_eq!(rules::validate(&Move::lay(1, cl(Ace)), &state), Err(MoveError::CardNotInHand));
    assert_eq!(rules::validate(&Move::take(1, cl(Two), vec![cl(Three)]), &state), Err(MoveError::InvalidCapture));
}

#[test]
fn scopa_counts_except_on_last_card() {
    let (s, events) = rules::apply(&Move::take(1, cl(King), vec![c(King, Cups)]), &two_player_state()).unwrap();
    assert!(!events.contains(&GameEvent::Scopa { seat: 1 }));
    let (s, events) = rules::apply(&Move::take(0, c(Seven, Coins), vec![cl(Three), cl(Four)]), &s).unwrap();
    assert!(events.contains(&GameEvent::Scopa { seat: 0 }));
    assert_eq!(s.round.as_ref().unwrap().scope, vec![1, 0]);
    let (s, _) = rules::apply(&Move::lay(1, cl(Two)), &s).unwrap();
    let (s, events) = rules::apply(&Move::lay(0, cl(Ace)), &s).unwrap();
    assert!(!events.contains(&GameEvent::Scopa { seat: 0 }));
    assert!(events.contains(&GameEvent::LeftoverSwept { side: 0, cards: vec![cl(Two), cl(Ace)] }));
    let Phase::RoundOver(score) = &s.phase else { panic!("round should be over") };
    assert!(score.points[0] >= 3);
    assert_eq!(s.dealer_seat, 1);
}

// MARK: Full games

#[test]
fn random_game_keeps_forty_cards() {
    for count in 2..=4 {
        for seed in [1u64, 7, 42] {
            let config = table(count, TableOptions { teams: count == 4, ..TableOptions::default() });
            let mut session = GameSession::new(config.clone(), 0, SeededGenerator::new(seed));
            let mut rng = SeededGenerator::new(seed.wrapping_add(1));
            let mut rounds = 0;
            while !session.state().is_finished() {
                session.start_round();
                rounds += 1;
                while session.state().phase == Phase::Playing {
                    let round = session.state().round.clone().unwrap();
                    let card = *rng.random_element(&round.hands[round.turn_seat]).unwrap();
                    let options = rules::capture_options(card, &round.table, HouseRules::NONE);
                    let capture = rng.random_element(&options).cloned().unwrap_or_default();
                    session.play(Move::take(round.turn_seat, card, capture)).unwrap();
                    let after = session.state().round.clone().unwrap();
                    let all: Vec<Card> =
                        [after.stock, after.table, after.hands.concat(), after.captures.concat()].concat();
                    assert_eq!(all.len(), 40);
                    assert_eq!(all.iter().collect::<CardSet>().len(), 40);
                }
                assert!(rounds < 100);
            }
            let final_state = session.state();
            let winner = rules::winner(final_state).unwrap();
            assert!(final_state.scores[winner] >= config.target_score);
            let round = final_state.round.as_ref().unwrap();
            assert!(round.stock.is_empty() && round.table.is_empty());
        }
    }
}

#[test]
fn a_view_knows_when_a_sweep_would_score() {
    let state =
        playing(two(), round(vec![], vec![cl(Three), cl(Four)], vec![vec![c(Seven, Coins)], vec![cl(King)]], 0));
    let view = state.view(0);
    assert!(view.cards_in_play() == 2 && !view.is_on_last_card());
    assert!(view.is_scopa(c(Seven, Coins), &[cl(Three), cl(Four)]));
    assert!(!view.is_scopa(c(Seven, Coins), &[cl(Three)]));
    assert!(!view.is_scopa(c(Seven, Coins), &[]));
    let mut last = state.clone();
    last.round.as_mut().unwrap().hands[1].clear();
    assert!(last.view(0).is_on_last_card());
    assert!(!last.view(0).is_scopa(c(Seven, Coins), &[cl(Three), cl(Four)]));
}

// MARK: Automatic moves

fn auto_state(hand: Vec<Card>, table: Vec<Card>) -> GameState {
    playing(two(), round(vec![c(King, Swords); 6], table, vec![hand, vec![c(King, Cups)]], 0))
}

#[test]
fn a_sweep_is_preferred_over_anything_else() {
    let chosen = automatic_move(&auto_state(vec![cl(Five), c(Seven, Swords)], vec![cl(Two), cl(Three)])).unwrap();
    assert_eq!(chosen.card, cl(Five));
    assert_eq!(chosen.captures.iter().collect::<CardSet>(), [cl(Two), cl(Three)].iter().collect());
}

#[test]
fn the_settebello_is_taken_when_it_is_on_offer() {
    let state =
        auto_state(vec![c(Seven, Cups), c(Two, Swords)], vec![Card::SETTEBELLO, c(Two, Clubs), c(Knight, Cups)]);
    assert_eq!(automatic_move(&state).unwrap().captures, vec![Card::SETTEBELLO]);
}

#[test]
fn with_nothing_to_take_the_least_useful_card_goes_down() {
    let state = auto_state(vec![Card::SETTEBELLO, c(Three, Coins), c(Two, Clubs)], vec![c(King, Swords)]);
    assert_eq!(automatic_move(&state), Some(Move::lay(0, c(Two, Clubs))));
}

#[test]
fn it_always_produces_a_legal_move_and_the_view_agrees() {
    for seed in 1..=20 {
        let mut rng = SeededGenerator::new(seed);
        let (mut state, _) = rules::start_round(&GameState::new(two(), 0), &mut rng);
        while state.phase == Phase::Playing {
            let seat = state.round.as_ref().unwrap().turn_seat;
            let chosen = automatic_move(&state).unwrap();
            assert_eq!(automatic_move_for_view(&state.view(seat)), Some(chosen.clone()));
            state = rules::apply(&chosen, &state).unwrap().0;
        }
    }
    assert_eq!(automatic_move(&GameState::new(two(), 0)), None);
    let mut rng = SeededGenerator::new(4);
    let (state, _) = rules::start_round(&GameState::new(two(), 0), &mut rng);
    let waiting = if state.round.as_ref().unwrap().turn_seat == 0 { 1 } else { 0 };
    assert_eq!(automatic_move_for_view(&state.view(waiting)), None);
}

#[test]
fn the_clock_is_a_table_rule_everyone_can_see() {
    let config = table(2, TableOptions { turn_clock: TurnClock::Relaxed, ..TableOptions::default() });
    assert_eq!(GameState::new(config, 0).view(1).configuration.turn_clock.seconds(), Some(30));
    assert_eq!(TurnClock::Off.seconds(), None);
    assert_eq!(TurnClock::default(), TurnClock::Off);
}

// MARK: Records

#[test]
fn a_record_replays_to_the_same_game() {
    for seats in 2..=4 {
        let config = table(seats, TableOptions { teams: seats == 4, ..TableOptions::default() });
        let mut session = GameSession::new(config, 0, SeededGenerator::new(9));
        while !session.state().is_finished() {
            session.start_round();
            while session.state().phase == Phase::Playing {
                session.play(automatic_move(session.state()).unwrap()).unwrap();
            }
        }
        let record = session.record();
        let replayed = record.replay();
        assert_eq!(replayed.final_state, *session.state());
        assert_eq!(replayed.steps.len(), record.rounds.iter().map(|round| round.moves.len()).sum::<usize>());
        assert!(record.has_moves());
        let back: GameRecord = serde_json::from_str(&serde_json::to_string(record).unwrap()).unwrap();
        assert_eq!(&back, record);
    }
}

#[test]
fn the_deck_deals_the_same_round_again() {
    let mut rng = SeededGenerator::new(5);
    let deck = rules::shuffled_deck(None, &mut rng);
    let state = GameState::new(two(), 0);
    assert_eq!(rules::deal(&deck, &state).0, rules::deal(&deck, &state).0);
    assert_eq!(rules::deal(&deck, &state).0.round.unwrap().table, deck[36..].to_vec());
}

#[test]
fn the_same_day_deals_the_same_deck() {
    let mut a = daily_deal::generator("2026-09-08");
    let mut b = daily_deal::generator("2026-09-08");
    let mut other = daily_deal::generator("2026-09-09");
    assert_eq!(rules::shuffled_deck(None, &mut a), rules::shuffled_deck(None, &mut b));
    assert_ne!(rules::shuffled_deck(None, &mut a), rules::shuffled_deck(None, &mut other));
}

// MARK: House rules

fn house_state(house: HouseRules, hand: Vec<Card>, cards: Vec<Card>) -> GameState {
    playing(
        table(2, TableOptions { house, ..TableOptions::default() }),
        round(vec![c(King, Swords); 6], cards, vec![hand, vec![c(King, Cups)]], 0),
    )
}

#[test]
fn an_ace_takes_the_whole_table() {
    let cards = vec![cl(Five), c(Knave, Cups), c(Ace, Swords)];
    assert_eq!(rules::capture_options(cl(Ace), &cards, [HouseRule::AssoPigliaTutto].into()), vec![cards.clone()]);
    assert_eq!(rules::capture_options(cl(Ace), &cards, HouseRules::NONE), vec![vec![c(Ace, Swords)]]);
    assert!(rules::capture_options(cl(Ace), &[], [HouseRule::AssoPigliaTutto].into()).is_empty());
}

#[test]
fn taking_it_all_with_an_ace_is_no_scopa_but_any_other_sweep_scores() {
    let asso: HouseRules = [HouseRule::AssoPigliaTutto].into();
    let before = house_state(asso, vec![cl(Ace), cl(Two)], vec![cl(Five), cl(King)]);
    let (after, events) = rules::apply(&Move::take(0, cl(Ace), vec![cl(Five), cl(King)]), &before).unwrap();
    assert!(after.round.as_ref().unwrap().table.is_empty());
    assert_eq!(after.round.as_ref().unwrap().scope, vec![0, 0]);
    assert!(!events.contains(&GameEvent::Scopa { seat: 0 }));
    assert!(!before.view(0).is_scopa(cl(Ace), &[cl(Five), cl(King)]));
    let before = house_state(asso, vec![cl(Seven), cl(Two)], vec![cl(Five), c(Two, Cups)]);
    let (after, _) = rules::apply(&Move::take(0, cl(Seven), vec![cl(Five), c(Two, Cups)]), &before).unwrap();
    assert_eq!(after.round.unwrap().scope, vec![1, 0]);
}

#[test]
fn no_ace_is_dealt_face_up_and_classic_decks_shuffle_as_before() {
    let config = table(2, TableOptions { house: [HouseRule::AssoPigliaTutto].into(), ..TableOptions::default() });
    for seed in 1..=200 {
        let mut rng = SeededGenerator::new(seed);
        let (state, _) = rules::start_round(&GameState::new(config.clone(), 0), &mut rng);
        assert!(!state.round.unwrap().table.iter().any(|card| card.rank == Ace));
    }
    let (mut old, mut new) = (SeededGenerator::new(9), SeededGenerator::new(9));
    assert_eq!(rules::shuffled_deck(None, &mut old), rules::shuffled_deck(Some(&two()), &mut new));
}

#[test]
fn scopone_needs_two_teams() {
    let scopone: HouseRules = [HouseRule::Scopone].into();
    assert_eq!(
        GameConfiguration::new(players(4), TableOptions { house: scopone, ..TableOptions::default() }),
        Err(ConfigurationError::ScoponeRequiresTeams)
    );
    assert_eq!(
        GameConfiguration::new(players(2), TableOptions { teams: true, house: scopone, ..TableOptions::default() }),
        Err(ConfigurationError::TeamsRequireFourPlayers)
    );
    assert_eq!(GameConfiguration::with_players(players(5)), Err(ConfigurationError::PlayerCount(5)));
    assert_eq!(
        GameConfiguration::new(players(2), TableOptions { target_score: 0, ..TableOptions::default() }),
        Err(ConfigurationError::InvalidTargetScore)
    );
}

#[test]
fn scopone_deals_the_whole_deck_and_plays_to_forty_cards() {
    let config = table(4, TableOptions { teams: true, house: [HouseRule::Scopone].into(), ..TableOptions::default() });
    let mut rng = SeededGenerator::new(3);
    let (state, _) = rules::start_round(&GameState::new(config, 0), &mut rng);
    let round = state.round.as_ref().unwrap();
    assert!(round.table.is_empty() && round.stock.is_empty());
    assert_eq!(round.hands.iter().map(Vec::len).collect::<Vec<_>>(), vec![10; 4]);
    assert_eq!(state.view(0).hand_number(), 1);

    let config = table(
        4,
        TableOptions { teams: true, house: [HouseRule::Scopone, HouseRule::Napola].into(), ..TableOptions::default() },
    );
    for seed in 1..=10 {
        let mut rng = SeededGenerator::new(seed);
        let (mut state, _) = rules::start_round(&GameState::new(config.clone(), 0), &mut rng);
        while state.phase == Phase::Playing {
            state = rules::apply(&automatic_move(&state).unwrap(), &state).unwrap().0;
        }
        assert_eq!(state.round.unwrap().captures.iter().map(Vec::len).sum::<usize>(), 40);
    }
}

#[test]
fn the_hard_bot_answers_a_ten_card_hand() {
    let config = table(4, TableOptions { teams: true, house: [HouseRule::Scopone].into(), ..TableOptions::default() });
    let mut rng = SeededGenerator::new(5);
    let (state, _) = rules::start_round(&GameState::new(config, 0), &mut rng);
    let seat = state.round.as_ref().unwrap().turn_seat;
    let started = std::time::Instant::now();
    assert!(Bot::with_level(BotLevel::Hard).choose(&state.view(seat), &mut rng).is_some());
    assert!(started.elapsed().as_secs() < 20);
}

#[test]
fn house_scoring() {
    let score = scoring::score(
        &[vec![Card::RE_BELLO], vec![cl(Two)]],
        &[0, 0],
        PrimieraRule::Classic,
        TieRule::Classic,
        [HouseRule::ReBello].into(),
    );
    assert_eq!(score.winner(ScoreCategory::ReBello), Some(0));
    assert_eq!(score.points_for(ScoreCategory::ReBello, 0), 1);

    let run = vec![c(Ace, Coins), c(Two, Coins), c(Three, Coins), c(Four, Coins), c(Six, Coins)];
    assert_eq!(scoring::napola(&run), 4);
    assert_eq!(scoring::napola(&run[..3]), 3);
    assert_eq!(scoring::napola(&[c(Ace, Coins), c(Three, Coins), c(Four, Coins)]), 0);
    assert_eq!(scoring::napola(&deck::STANDARD), 10);
    let score = scoring::score(
        &[vec![cl(Two)], run],
        &[0, 0],
        PrimieraRule::Classic,
        TieRule::Classic,
        [HouseRule::Napola].into(),
    );
    assert_eq!(score.points_for(ScoreCategory::Napola, 1), 4);
    assert_eq!(score.winner(ScoreCategory::Napola), Some(1));

    let score = scoring::score(
        &[vec![Card::RE_BELLO, c(Ace, Coins), c(Two, Coins), c(Three, Coins)], vec![]],
        &[0, 0],
        PrimieraRule::Classic,
        TieRule::Classic,
        HouseRules::NONE,
    );
    assert!(!score.category_winners.contains_key(&ScoreCategory::ReBello));
    assert!(!score.category_winners.contains_key(&ScoreCategory::Napola));
    assert_eq!(score.points, vec![3, 0]);

    let mut state =
        GameState::new(table(2, TableOptions { house: [HouseRule::ReBello].into(), ..TableOptions::default() }), 0);
    state.round = Some(Round {
        stock: vec![],
        table: vec![],
        hands: vec![vec![cl(Two)], vec![]],
        captures: vec![vec![Card::RE_BELLO], vec![cl(Three)]],
        scope: vec![0, 0],
        turn_seat: 0,
        last_capture_side: Some(0),
    });
    state.phase = Phase::Playing;
    let (after, _) = rules::apply(&Move::lay(0, cl(Two)), &state).unwrap();
    let Phase::RoundOver(score) = after.phase else { panic!("round did not end") };
    assert_eq!(score.points_for(ScoreCategory::ReBello, 0), 1);
}

#[test]
fn house_rules_on_the_wire() {
    assert!(!serde_json::to_string(&two()).unwrap().contains("house"));
    let config = table(
        4,
        TableOptions { teams: true, house: [HouseRule::Scopone, HouseRule::Napola].into(), ..TableOptions::default() },
    );
    let text = serde_json::to_string(&config).unwrap();
    assert!(text.contains(r#""house":["napola","scopone"]"#));
    assert_eq!(serde_json::from_str::<GameConfiguration>(&text).unwrap(), config);
    let mut json =
        serde_json::to_value(table(2, TableOptions { house: [HouseRule::ReBello].into(), ..TableOptions::default() }))
            .unwrap();
    json["house"] = serde_json::json!(["reBello", "briscola"]);
    assert_eq!(serde_json::from_value::<GameConfiguration>(json).unwrap().house, [HouseRule::ReBello].into());
}

#[test]
fn players_on_the_wire() {
    let player = Player { flourish: Some("coriandoli".into()), ..Player::new("a", "A") };
    let back: Player = serde_json::from_str(&serde_json::to_string(&player).unwrap()).unwrap();
    assert_eq!(back.flourish.as_deref(), Some("coriandoli"));
    assert!(!serde_json::to_string(&Player::new("a", "A")).unwrap().contains("flourish"));
}

// MARK: Practice deals

#[test]
fn a_stacked_deck_deals_what_it_was_laid_out_with() {
    let table_cards = vec![c(Ace, Coins), c(Two, Cups), c(Three, Swords), c(Four, Clubs)];
    let first =
        vec![vec![c(Five, Coins), c(Six, Coins), c(Seven, Coins)], vec![c(Five, Cups), c(Six, Cups), c(Seven, Cups)]];
    let second = vec![
        vec![c(King, Coins), c(King, Cups), c(King, Swords)],
        vec![c(Knight, Coins), c(Knight, Cups), c(Knight, Swords)],
    ];
    let stacked = deck::stacked(&table_cards, &[first.clone(), second.clone()]);
    assert_eq!(stacked.len(), 16);
    let (state, _) = rules::deal(&stacked, &GameState::new(two(), 0));
    let mut round = state.round.clone().unwrap();
    assert_eq!(round.table, table_cards);
    assert_eq!(round.hands, first);
    rules::deal_hands(&mut round, &state.configuration);
    assert_eq!(round.hands, second);
    assert!(round.stock.is_empty());
}

fn practice_config(deal: &PracticeDeal) -> GameConfiguration {
    table(
        deal.seats,
        TableOptions { teams: deal.teams(), target_score: 1, house: [deal.rule].into(), ..TableOptions::default() },
    )
}

#[test]
fn every_scripted_move_is_legal_and_read_off_the_view() {
    for rule in HouseRule::ALL {
        let deal = rule.practice();
        assert_eq!(deal.rule, rule);
        assert_eq!(deal.moves[0].seat, 1, "seat 1 leads when seat 0 deals");
        let mut session = GameSession::new(practice_config(&deal), 0, SeededGenerator::new(1));
        // Cirulla's hand of nine is declared as it is dealt.
        let dealt = session.start_round_with(deal.deck.clone());
        assert_eq!(dealt[0], GameEvent::Dealt);
        assert_eq!(dealt.len(), if rule == HouseRule::Cirulla { 2 } else { 1 });
        assert_eq!(session.record().rounds[0].deck, deal.deck);
        assert!(session.start_round_with(deal.deck.clone()).is_empty());
        for (index, mv) in deal.moves.iter().enumerate() {
            assert_eq!(deal.played(&session.state().view(0)), index as i64);
            session.play(mv.clone()).unwrap();
        }
    }
}

#[test]
fn practice_deals_do_what_they_teach() {
    let play_out = |rule: HouseRule| {
        let deal = rule.practice();
        let mut session = GameSession::new(practice_config(&deal), 0, SeededGenerator::new(1));
        let mut events = session.start_round_with(deal.deck.clone());
        for mv in &deal.moves {
            events.extend(session.play(mv.clone()).unwrap());
        }
        let score = events.iter().find_map(|event| match event {
            GameEvent::RoundEnded(score) => Some(score.clone()),
            _ => None,
        });
        (session, events, score)
    };
    let (session, _, score) = play_out(HouseRule::Napola);
    assert_eq!(score.unwrap().category_points[&ScoreCategory::Napola], vec![4, 0]);
    assert_eq!(session.state().phase, Phase::Finished { winner_side: 0 });

    let deal = HouseRule::AssoPigliaTutto.practice();
    let (dealt, _) = rules::deal(&deal.deck, &GameState::new(practice_config(&deal), 0));
    assert!(!dealt.round.unwrap().table.iter().any(|card| card.rank == Ace));
    let (session, events, _) = play_out(HouseRule::AssoPigliaTutto);
    assert_eq!(deal.moves[1].captures.len(), 5);
    assert!(!events.iter().any(|event| matches!(event, GameEvent::Scopa { .. })));
    assert_eq!(session.state().round.as_ref().unwrap().scope, vec![0, 0]);

    let (session, _, score) = play_out(HouseRule::ReBello);
    let score = score.unwrap();
    assert_eq!(score.category_points[&ScoreCategory::ReBello], vec![1, 0]);
    assert_eq!(score.category_points[&ScoreCategory::Settebello], vec![1, 0]);
    assert_eq!(session.state().phase, Phase::Finished { winner_side: 0 });

    let deal = HouseRule::Scopone.practice();
    assert_eq!(deal.deck.iter().collect::<CardSet>(), deck::STANDARD.iter().collect());
    let (session, events, _) = play_out(HouseRule::Scopone);
    let sweeps: Vec<&GameEvent> = events.iter().filter(|event| matches!(event, GameEvent::Scopa { .. })).collect();
    assert_eq!(sweeps, vec![&GameEvent::Scopa { seat: 2 }, &GameEvent::Scopa { seat: 0 }]);
    assert_eq!(session.state().round.as_ref().unwrap().scope, vec![2, 0]);
    assert_eq!(session.state().phase, Phase::Playing, "the rest of the hand is played freely");
}

// MARK: Scatouch

#[test]
fn swaps_trade_places_and_are_refused_for_cards_not_there() {
    let mut session = GameSession::new(two(), 0, SeededGenerator::new(11));
    session.start_round();
    let before = session.state().clone();
    let round = before.round.as_ref().unwrap();
    let (held, wanted) = (round.hands[0][1], round.stock[5]);
    session.swap(held, 0, wanted).unwrap();
    let after = session.state().round.clone().unwrap();
    assert_eq!(after.hands[0][1], wanted);
    assert_eq!(after.stock[5], held);
    assert_eq!(after.table, round.table);

    let mut session = GameSession::new(two(), 0, SeededGenerator::new(3));
    assert_eq!(session.swap(deck::STANDARD[0], 0, deck::STANDARD[0]), Err(SwapError::NotPlaying));
    session.start_round();
    let round = session.state().round.clone().unwrap();
    assert_eq!(session.swap(round.hands[1][0], 0, round.stock[0]), Err(SwapError::CardNotInHand));
    assert_eq!(session.swap(round.hands[0][0], 0, round.table[0]), Err(SwapError::CardNotInStock));
}

#[test]
fn upcoming_deals_follow_the_deal_order() {
    let (state, _) = rules::deal(&deck::STANDARD, &GameState::new(two(), 0));
    let deals = state.upcoming_deals();
    assert_eq!(deals.len(), 5);
    let mut round = state.round.clone().unwrap();
    round.hands = vec![vec![], vec![]];
    rules::deal_hands(&mut round, &state.configuration);
    assert_eq!(deals[0], round.hands);
    assert_eq!(deals.iter().flatten().flatten().count(), state.round.unwrap().stock.len());
}

// MARK: Table modes

fn duel(target: i32, head_start: Vec<i32>, open_hands: bool) -> Result<GameConfiguration, ConfigurationError> {
    GameConfiguration::new(
        players(2),
        TableOptions { target_score: target, head_start, open_hands, ..TableOptions::default() },
    )
}

fn ended(state: &GameState, first: &[Card]) -> GameState {
    let taken: CardSet = first.iter().collect();
    let rest: Vec<Card> = deck::STANDARD.iter().filter(|card| !taken.contains(**card)).copied().collect();
    let round = Round {
        stock: vec![],
        table: vec![],
        hands: vec![vec![], vec![]],
        captures: vec![first.to_vec(), rest],
        scope: vec![0, 0],
        turn_seat: 0,
        last_capture_side: Some(1),
    };
    let mut playing = state.clone();
    playing.phase = Phase::Playing;
    playing.round = Some(round.clone());
    rules::finish_round(playing, round, vec![]).0
}

#[test]
fn a_head_start_is_on_the_board_and_fits_the_table() {
    let mut rng = SeededGenerator::new(4);
    let (state, _) = rules::start_round(&GameState::new(duel(11, vec![0, 3], false).unwrap(), 0), &mut rng);
    assert_eq!(state.scores, vec![0, 3]);
    assert_eq!(state.view(0).scores, vec![0, 3]);
    assert_eq!(duel(11, vec![0, 3, 3], false), Err(ConfigurationError::InvalidHeadStart));
    assert_eq!(duel(7, vec![0, 7], false), Err(ConfigurationError::InvalidHeadStart));
    assert_eq!(duel(11, vec![0, -1], false), Err(ConfigurationError::InvalidHeadStart));
    let teams = GameConfiguration::new(
        players(4),
        TableOptions { teams: true, target_score: 7, head_start: vec![0, 2], ..TableOptions::default() },
    )
    .unwrap();
    assert_eq!(GameState::new(teams, 0).scores, vec![0, 2]);
}

#[test]
fn the_race_to_the_target_is_the_usual_one() {
    let still = ended(&GameState::new(duel(7, vec![0, 6], false).unwrap(), 0), &deck::STANDARD);
    assert!(still.scores == vec![4, 6] && !still.is_finished());
    let close = ended(&GameState::new(duel(7, vec![3, 6], false).unwrap(), 0), &deck::STANDARD);
    assert_eq!(close.phase, Phase::Finished { winner_side: 0 });
}

#[test]
fn una_mano() {
    let state = ended(&GameState::new(duel(1, vec![], false).unwrap(), 0), &deck::STANDARD);
    assert_eq!(state.phase, Phase::Finished { winner_side: 0 });
    assert_eq!(state.scores, vec![4, 0]);
    let sevens: CardSet = Suit::ALL.iter().map(|suit| Card::new(Seven, *suit)).collect();
    let low: CardSet = [c(Ace, Coins), c(Two, Coins), c(Three, Coins)].iter().collect();
    let split: Vec<Card> = deck::STANDARD
        .iter()
        .filter(|card| !sevens.contains(**card) && !low.contains(**card))
        .take(21)
        .copied()
        .collect();
    let level = ended(&GameState::new(duel(1, vec![], false).unwrap(), 0), &split);
    assert_eq!(level.scores, vec![2, 2]);
    assert!(matches!(level.phase, Phase::RoundOver(_)));
    let decided = ended(&level, &[]);
    assert_eq!(decided.phase, Phase::Finished { winner_side: 1 });
    assert_eq!(decided.scores, vec![2, 6]);
}

#[test]
fn every_hand_is_in_the_view_at_an_open_table() {
    let mut rng = SeededGenerator::new(8);
    let (state, _) = rules::start_round(&GameState::new(duel(11, vec![], true).unwrap(), 0), &mut rng);
    let hands = &state.round.as_ref().unwrap().hands;
    assert_eq!(state.view(0).opponents[0].hand.as_ref(), Some(&hands[1]));
    assert_eq!(state.view(1).opponents[0].hand.as_ref(), Some(&hands[0]));
    let hidden = rules::start_round(&GameState::new(two(), 0), &mut rng).0;
    assert_eq!(hidden.view(0).opponents[0].hand, None);
    let classic = serde_json::to_string(&two()).unwrap();
    assert!(!classic.contains("openHands") && !classic.contains("headStart"));
    let open = duel(11, vec![0, 2], true).unwrap();
    assert_eq!(serde_json::from_str::<GameConfiguration>(&serde_json::to_string(&open).unwrap()).unwrap(), open);
}

#[test]
fn a_level_player_can_still_come_back() {
    for (target, deficit) in [(6, 2), (7, 2), (8, 2)] {
        let config = duel(target, vec![0, deficit], false).unwrap();
        let bot = Bot::new(BotStrength::new(false, 1.0));
        let games = 150;
        let wins = (0..games)
            .filter(|seed| {
                let seed = (*seed as u64).wrapping_add(11);
                let mut rng = SeededGenerator::new(seed);
                let mut state = GameState::new(config.clone(), (seed % 2) as usize);
                for _ in 0..40 {
                    state = rules::start_round(&state, &mut rng).0;
                    while state.phase == Phase::Playing {
                        let seat = state.round.as_ref().unwrap().turn_seat;
                        let chosen = bot.choose(&state.view(seat), &mut rng).unwrap();
                        state = rules::apply(&chosen, &state).unwrap().0;
                    }
                    if let Phase::Finished { winner_side } = state.phase {
                        return winner_side == 0;
                    }
                }
                false
            })
            .count();
        assert!((games / 5..=games / 2).contains(&wins), "target {target}: {wins} of {games}");
    }
}

// MARK: Score pad and torneo

fn pad_hand(
    cards: Option<i64>,
    coins: Option<i64>,
    settebello: Option<i64>,
    primiera: Option<i64>,
    scope: Vec<i64>,
) -> ScorePadHand {
    ScorePadHand { cards, coins, settebello, primiera, scope }
}

#[test]
fn the_score_pad_adds_up() {
    assert_eq!(pad_hand(Some(0), Some(1), Some(0), None, vec![2, 1]).points(2), vec![4, 2]);
    let mut pad = ScorePad::new(vec!["Anna".into(), "Marco".into(), "Luca".into()], 11);
    pad.add(pad_hand(Some(2), Some(2), Some(1), Some(2), vec![0, 1, 0]));
    pad.add(pad_hand(Some(0), None, Some(0), None, vec![1, 0, 0]));
    assert_eq!(pad.totals(), vec![3, 2, 3]);

    let mut pad = ScorePad::new(vec!["A".into(), "B".into()], 5);
    pad.add(pad_hand(Some(0), Some(0), Some(1), Some(1), vec![1, 3]));
    assert_eq!(pad.totals(), vec![3, 5]);
    assert_eq!(pad.winner(), Some(1));
    let mut level = ScorePad::new(vec!["A".into(), "B".into()], 3);
    level.add(pad_hand(Some(0), Some(0), Some(1), Some(1), vec![1, 1]));
    assert_eq!(level.winner(), None);

    let mut pad = ScorePad::new(vec!["A".into(), "B".into()], 4);
    pad.add(pad_hand(Some(0), Some(0), Some(0), Some(0), vec![0, 0]));
    pad.add(pad_hand(Some(1), None, None, None, vec![0, 0]));
    assert_eq!(pad.hands().len(), 1);

    let mut pad = ScorePad::new(vec!["A".into(), "B".into()], 21);
    pad.add(pad_hand(Some(0), None, None, None, vec![0, 0]));
    pad.add(pad_hand(None, Some(1), None, None, vec![0, 0]));
    pad.undo();
    assert_eq!(pad.totals(), vec![1, 0]);
    pad.restart();
    assert!(pad.hands().is_empty());
    assert_eq!(pad.target, 21);
}

#[test]
fn a_torneo_runs_and_resets() {
    let mut run = Torneo::new(3, 0);
    assert_eq!(run.game(), 0);
    assert_eq!(run.record(true), TorneoStep::Next);
    assert_eq!(run.record(true), TorneoStep::Next);
    assert!(run.is_last_game());
    let mut run = Torneo::new(3, 2);
    assert_eq!(run.record(false), TorneoStep::Lost);
    assert_eq!(run.game(), 0);
    let mut run = Torneo::new(3, 2);
    assert_eq!(run.record(true), TorneoStep::Champion);
    assert_eq!(run.game(), 0);
    assert_eq!(Torneo::new(3, 9).game(), 2);
    assert_eq!(Torneo::new(3, -2).game(), 0);
    assert!(Torneo::new(0, 0).is_last_game());
    let stored: Torneo = serde_json::from_str(r#"{"games":3,"won":9}"#).unwrap();
    assert_eq!(stored, Torneo::new(3, 2));
    assert_eq!(serde_json::to_string(&stored).unwrap(), r#"{"games":3,"won":2}"#);
}

// MARK: Ranking

#[test]
fn ratings_read_as_leagues() {
    assert_eq!(ranking::standing(0).title(), "Bronze III");
    assert_eq!(ranking::standing(250).title(), "Bronze I");
    assert_eq!(ranking::standing(300).title(), "Silver III");
    assert_eq!(ranking::standing(1799).title(), "Maestro I");
    assert_eq!(ranking::standing(5000).title(), "Gran Maestro");
    assert_eq!(ranking::standing(420).progress, 20);
    assert_eq!(ranking::points(true, 2, League::Gold), 30);
    assert_eq!(ranking::points(false, 0, League::Bronze), -6);
    assert_eq!(ranking::apply(20, 290, 0), (310, 300));
    assert_eq!(ranking::apply(-50, 310, 300), (300, 300));
    assert_eq!(ranking::change(100, &[100, 100, 100], true, None, 0), 40);
    assert_eq!(ranking::change(100, &[100, 100, 100], true, None, 3), 46);
    assert_eq!(ranking::change(100, &[400], false, Some(400), 3), -2);
    assert_eq!(ranking::streak_after(true, 4), 5);
    assert_eq!(ranking::streak_after(false, 9), 0);
    let climb = |streaking: bool| {
        let (mut rating, mut floor, mut streak) = (600, 600, 0);
        for _ in 0..5 {
            let change = ranking::change(rating, &[rating], true, None, streak);
            (rating, floor) = ranking::apply(change, rating, floor);
            streak = if streaking { streak + 1 } else { 0 };
        }
        rating
    };
    assert_eq!(climb(false), 700);
    assert_eq!(climb(true), 720);
}

#[test]
fn gran_maestro() {
    let maestro_one = ranking::standing(ranking::GRAND_FLOOR - 1);
    assert_eq!(maestro_one.title(), "Maestro I");
    assert_eq!(maestro_one.progress, 99);
    assert_eq!(maestro_one.points(), None);
    for points in [0, 1, 99, 100, 340, 12_000] {
        let standing = ranking::standing(ranking::GRAND_FLOOR + points);
        assert_eq!(standing.league, League::GranMaestro);
        assert_eq!(standing.points(), Some(points));
        assert_eq!(standing.step(), ranking::GRAND_STEP);
    }
    assert_eq!(ranking::GRAND_STEP, maestro_one.step() + 1);
    assert_eq!(ranking::change(ranking::GRAND_FLOOR - 1, &[ranking::GRAND_FLOOR + 400], true, None, 0), 30);
    let (rating, floor) = ranking::apply(25, ranking::GRAND_FLOOR - 10, ranking::floor(League::Maestro));
    assert_eq!((rating, floor), (ranking::GRAND_FLOOR + 15, ranking::GRAND_FLOOR));
    assert_eq!(ranking::apply(-50, rating, floor).0, ranking::GRAND_FLOOR);
    assert_eq!(ranking::house_stakes(ranking::GRAND_FLOOR), (ranking::GRAND_HOUSE_WIN, ranking::GRAND_HOUSE_LOSS));
    assert_eq!(ranking::house_change(true, 3, ranking::GRAND_FLOOR), ranking::GRAND_HOUSE_WIN + 6);
    let chair = ranking::standing(ranking::house_rating(ranking::GRAND_STEP, 37));
    assert_eq!(chair.league, League::GranMaestro);
    assert_eq!(chair.points(), Some(37));
    assert!(ranking::is_campione(Some(1), 300));
    assert!(!ranking::is_campione(Some(11), 1_200));
    assert!(!ranking::is_campione(None, 900));
}

#[test]
fn the_house_step_and_its_ration() {
    assert_eq!(ranking::house_step(&[2, 13]), 13);
    assert_eq!(ranking::house_step(&[]), 0);
    assert_eq!(ranking::house_step(&[-4]), 0);
    assert_eq!(ranking::house_step(&[40]), BotStrength::TOP_STEP);
    for step in 0..=BotStrength::TOP_STEP {
        for jitter in [0, 37, 99, 100, 250, -3] {
            let worn = ranking::standing(ranking::house_rating(step, jitter));
            assert_eq!(worn.step(), step);
            assert_eq!(BotStrength::house(worn.step(), 0), BotStrength::house(step, 0));
        }
    }
    assert_eq!(ranking::HOUSE_GAMES_PER_DAY, 15);
    let day: i64 = (0..ranking::HOUSE_GAMES_PER_DAY).map(|streak| ranking::house_change(true, streak, 0)).sum();
    assert_eq!(day, 495);
}

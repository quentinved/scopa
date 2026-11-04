//! ranking.test.ts: the league maths, now `scopa_rules::ranking` itself.

use chrono::{TimeZone, Utc};
use scopa_rules::ranking::League;
use scopa_server::ladder::ranking::*;
use scopa_server::time::{season_end, season_of};

fn league(raw: i64) -> League {
    League::from_raw_value(raw).unwrap()
}

#[test]
fn a_rating_reads_as_a_league_and_a_division() {
    assert_eq!(standing(0, false).title, "Bronze III");
    assert_eq!(standing(250, false).title, "Bronze I");
    assert_eq!(standing(300, false).title, "Silver III");
    assert_eq!(standing(5000, false).title, "Maestro I");
    assert_eq!(standing(420, false).progress, 20);
}

#[test]
fn wins_pay_by_who_was_beaten_matching_the_swift_side() {
    assert_eq!(points(true, 2, league(2)), 30);
    assert_eq!(points(true, 0, league(2)), 20);
    assert_eq!(points(true, -3, league(2)), 5);
    assert_eq!(points(false, 0, league(2)), -12);
    assert_eq!(points(false, 0, league(0)), -6);
    assert_eq!(points(false, -1, league(3)), -20);
}

#[test]
fn a_league_reached_is_a_floor() {
    let up = apply(20, 290, 0);
    assert_eq!(up, (310, 300));
    assert_eq!(apply(-50, up.0, up.1), (300, 300));
}

#[test]
fn a_winner_collects_from_every_loser_capped() {
    assert_eq!(change(100, &[100, 100, 100], true, None, 0), 40);
    assert_eq!(change(100, &[400], false, Some(400), 0), -2);
}

#[test]
fn five_even_wins_are_a_division_matching_the_swift_side() {
    let (mut rating, mut floor) = (600, 600);
    for _ in 0..5 {
        (rating, floor) = apply(change(rating, &[rating], true, None, 0), rating, floor);
    }
    assert_eq!(rating, 700);
    assert_eq!(standing(rating, false).title, "Gold II");
}

#[test]
fn a_run_pays_on_top_of_the_table_and_ends_on_a_loss() {
    assert_eq!(streak_bonus(0), 0);
    assert_eq!(streak_bonus(1), 2);
    assert_eq!(streak_bonus(4), 8);
    assert_eq!(streak_bonus(5), 10);
    assert_eq!(streak_bonus(40), 10);
    // Paid over the table's own cap, and only to the winner.
    assert_eq!(change(100, &[100, 100, 100], true, None, 3), 46);
    assert_eq!(change(100, &[400], false, Some(400), 3), -2);
    assert_eq!(streak_after(true, 4), 5);
    assert_eq!(streak_after(false, 9), 0);
}

#[test]
fn a_season_is_a_month_and_it_ends_at_the_top_of_the_next_one() {
    assert_eq!(season_of(Utc.with_ymd_and_hms(2026, 9, 15, 22, 10, 0).unwrap()), "2026-09");
    assert_eq!(season_of(Utc.with_ymd_and_hms(2026, 12, 31, 23, 59, 59).unwrap()), "2026-12");
    assert_eq!(season_end("2026-09"), "2026-10-01T00:00:00.000Z");
    assert_eq!(season_end("2026-12"), "2027-01-01T00:00:00.000Z");
}

#[test]
fn a_season_gives_the_divisions_back_and_keeps_the_league() {
    // Gold I with 40 into the division comes back as Gold III, on Gold's floor.
    assert_eq!(reset_for_season(840), (600, 600));
    assert_eq!(standing(reset_for_season(840).0, false).title, "Gold III");
    // Bronze has nowhere to fall to.
    assert_eq!(reset_for_season(120), (0, 0));
}

#[test]
fn the_house_pays_a_win_in_full_and_a_loss_a_fifth_of_it() {
    assert_eq!(house_change(true, 0, 0), HOUSE_WIN);
    assert_eq!(house_change(false, 0, 0), HOUSE_LOSS);
    // A win off the house is worth an even table, so playing alone climbs.
    assert!(HOUSE_WIN >= points(true, 0, league(2)));
    // Losing to it costs far less than losing to a real player of your own league.
    assert!(HOUSE_LOSS > points(false, 0, league(2)));
    // And it cannot take a player below the floor of the league they have reached.
    assert_eq!(apply(HOUSE_LOSS, 600, 600), (600, 600));
    // A day of the house, won out, is about five divisions and no more, the run included.
    assert_eq!(HOUSE_GAMES_PER_DAY, 15);
    let day: i64 = (0..HOUSE_GAMES_PER_DAY).map(|streak| house_change(true, streak, 0)).sum();
    assert_eq!(day, 495);
}

#[test]
fn a_house_win_pays_the_run_on_top_and_a_house_loss_ends_it() {
    assert_eq!(house_change(true, 0, 0), HOUSE_WIN);
    assert_eq!(house_change(true, 3, 0), HOUSE_WIN + streak_bonus(3));
    assert_eq!(house_change(false, 5, 0), HOUSE_LOSS);
    assert_eq!(streak_after(false, 5), 0);
}

// MARK: Gran Maestro

#[test]
fn past_maestro_i_the_points_have_no_top_for_a_build_that_knows_gran_maestro() {
    assert_eq!(standing(GRAND_FLOOR - 1, true).title, "Maestro I");
    let gran = standing(GRAND_FLOOR + 340, true);
    assert_eq!(gran.title, "Gran Maestro");
    assert_eq!(gran.league, 6);
    assert_eq!(gran.progress, 340);
    assert_eq!(gran.step, GRAND_STEP);
    assert_eq!(standing(GRAND_FLOOR + 12_000, true).progress, 12_000);
}

#[test]
fn a_build_from_before_gran_maestro_still_reads_maestro_i_at_the_top() {
    let old = standing(GRAND_FLOOR + 340, false);
    assert_eq!(old.title, "Maestro I");
    assert_eq!(old.league, 5);
    assert_eq!(old.progress, 99);
}

#[test]
fn the_ladder_climbs_into_gran_maestro_and_keeps_it_as_a_floor() {
    let next = apply(25, GRAND_FLOOR - 10, floor_of(5));
    assert_eq!(next.0, GRAND_FLOOR + 15);
    assert_eq!(next.1, GRAND_FLOOR);
    assert_eq!(apply(-50, next.0, next.1).0, GRAND_FLOOR);
    assert_eq!(reset_for_season(GRAND_FLOOR + 900), (GRAND_FLOOR, GRAND_FLOOR));
}

#[test]
fn gran_maestro_is_one_step_above_maestro_i_at_a_table_of_people() {
    assert_eq!(change(GRAND_FLOOR - 1, &[GRAND_FLOOR + 400], true, None, 0), 30);
    assert_eq!(change(GRAND_FLOOR + 400, &[GRAND_FLOOR + 10], true, None, 0), 20);
}

#[test]
fn the_house_pays_less_and_costs_more_in_gran_maestro() {
    assert_eq!(house_stakes(GRAND_FLOOR - 1), (HOUSE_WIN, HOUSE_LOSS));
    assert_eq!(house_stakes(GRAND_FLOOR), (GRAND_HOUSE_WIN, GRAND_HOUSE_LOSS));
    assert_eq!(house_change(true, 3, GRAND_FLOOR), GRAND_HOUSE_WIN + streak_bonus(3));
    assert_eq!(house_change(false, 0, GRAND_FLOOR + 80), GRAND_HOUSE_LOSS);
}

#[test]
fn campioni_are_the_top_ten_with_three_hundred_points() {
    assert!(is_campione(Some(1), 300));
    assert!(is_campione(Some(10), 1200));
    assert!(!is_campione(Some(11), 1200));
    assert!(!is_campione(Some(1), 299));
    assert!(!is_campione(None, 900));
}

//! profile.test.ts: what an account write may carry.

use scopa_server::ladder::account::{
    MAX_ENTRY_BYTES, MAX_LEDGER_BATCH, MAX_PROFILE_BYTES, cursor, invalid_ledger, invalid_profile,
};
use serde_json::{Value, json};

fn profile(value: Value) -> Option<&'static str> {
    invalid_profile(Some(&value))
}

fn ledger(value: Value) -> Option<&'static str> {
    invalid_ledger(Some(&value))
}

#[test]
fn a_profile_is_an_object_or_nothing_at_all() {
    assert_eq!(profile(json!({ "settings": {} })), None);
    // Nothing to store is a read, not a bad write.
    assert_eq!(invalid_profile(None), None);
    assert_eq!(profile(Value::Null), None);
    assert_eq!(profile(json!([1, 2])), Some("bad profile"));
    assert_eq!(profile(json!("wine")), Some("bad profile"));
    assert_eq!(profile(json!(7)), Some("bad profile"));
}

#[test]
fn a_profile_past_the_cap_is_refused_rather_than_stored() {
    assert_eq!(profile(json!({ "note": "x".repeat(MAX_PROFILE_BYTES) })), Some("profile too large"));
}

#[test]
fn every_ledger_entry_has_to_name_itself() {
    assert_eq!(ledger(json!([{ "key": "buy/felt.wine", "entry": { "amount": -40 } }])), None);
    assert_eq!(ledger(json!([])), None);
    assert_eq!(invalid_ledger(None), None);
    assert_eq!(ledger(json!([{ "key": "", "entry": {} }])), Some("bad entry key"));
    assert_eq!(ledger(json!([{ "entry": {} }])), Some("bad entry key"));
    assert_eq!(ledger(json!([{ "key": "k" }])), Some("bad entry"));
    assert_eq!(ledger(json!("nope")), Some("bad ledger"));
}

#[test]
fn a_batch_and_an_entry_both_have_a_ceiling() {
    let one = json!({ "key": "k", "entry": {} });
    assert_eq!(ledger(Value::Array(vec![one.clone(); MAX_LEDGER_BATCH])), None);
    assert_eq!(ledger(Value::Array(vec![one; MAX_LEDGER_BATCH + 1])), Some("too many entries"));
    assert_eq!(
        ledger(json!([{ "key": "k", "entry": { "note": "x".repeat(MAX_ENTRY_BYTES) } }])),
        Some("entry too large")
    );
}

#[test]
fn a_cursor_that_is_not_a_row_number_starts_from_the_beginning() {
    assert_eq!(cursor(Some(&json!(42))), 42);
    assert_eq!(cursor(Some(&json!(0))), 0);
    assert_eq!(cursor(None), 0);
    assert_eq!(cursor(Some(&json!(-1))), 0);
    assert_eq!(cursor(Some(&json!("12"))), 0);
    assert_eq!(cursor(Some(&json!(1.5))), 0);
}

// The album travels inside the profile as card codes: the first volume's bare ("7d"), every
// later one's behind its name ("maiolica/7d"). Each new volume is forty more codes, which the
// server never reads, so all it has to do is still fit.
const VOLUMES: [&str; 12] = [
    "",
    "napoli/",
    "pergamena/",
    "notturna/",
    "maiolica/",
    "mosaico/",
    "carnevale/",
    "intarsio/",
    "merletto/",
    "tarocchi/",
    "oro/",
    "perla/",
];

#[test]
fn every_volume_full_of_spares_oro_and_perla_too_fits_a_profile_many_times_over() {
    let cards: Vec<String> =
        ["d", "c", "s", "b"].iter().flat_map(|suit| (1..=10).map(move |rank| format!("{rank}{suit}"))).collect();
    let album: serde_json::Map<String, Value> = VOLUMES
        .iter()
        .flat_map(|volume| cards.iter().map(move |card| (format!("{volume}{card}"), json!(99))))
        .collect();
    let paid_suits: Vec<String> = VOLUMES
        .iter()
        .flat_map(|volume| {
            ["coins", "cups", "swords", "clubs", "deck"].iter().map(move |suit| format!("{volume}{suit}"))
        })
        .collect();
    let profile = json!({ "album": album, "paidSuits": paid_suits, "paidDeck": true });
    assert_eq!(invalid_profile(Some(&profile)), None);
    // Seven times over: Perla's forty codes took the full album past an eighth of the limit.
    assert!(profile.to_string().len() * 7 < MAX_PROFILE_BYTES);
}

#[test]
fn the_later_volumes_ledger_keys_name_themselves_like_the_others() {
    let keys = [
        "album/maiolica/song.faenza",
        "album/maiolica/deck.maiolica",
        "album/mosaico/cornice.tessere",
        "album/mosaico/deck.mosaico",
        "album/carnevale/reactions.maschere",
        "album/carnevale/skin.veneziana",
        "album/intarsio/tapis.cubi",
        "album/intarsio/deck.intarsio",
        "album/merletto/livery.trina",
        "album/merletto/deck.merletto",
        "album/merletto/skin.buranella",
        "album/tarocchi/deck.tarocchi",
        "album/tarocchi/skin.milanese",
        "album/out/mosaico/7d/gift/2026-10-17/6f1c2a8e-0000-4000-8000-000000000002",
        "album/out/maiolica/10b/gift/2026-10-16/6f1c2a8e-0000-4000-8000-000000000001",
    ];
    let entries: Vec<Value> = keys.iter().map(|key| json!({ "key": key, "entry": { "amount": 0 } })).collect();
    assert_eq!(ledger(Value::Array(entries)), None);
}

//! Held to what the iPhone writes: `tests/golden/messages.json` was written by Swift's own
//! ScopaCore (`golden-gen messages`), and Rust has to read and write the same JSON.

use std::path::PathBuf;

use scopa_rules::{GameRecord, PlayerId};
use scopa_wire::message::{self, pack, unpack};
use scopa_wire::{Envelope, GameMessage, Lobby, Reaction};
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::{Map, Value};

fn load() -> Value {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/golden/messages.json");
    serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

/// Swift writes a set, and a dictionary keyed by an enum, in hash order, which changes with
/// every launch. Read as a sorted list and a map, the order stops mattering.
fn normalize(value: &Value) -> Value {
    match value {
        Value::Object(object) => {
            let mut out = Map::new();
            for (key, item) in object {
                let normalized = match (key.as_str(), item) {
                    ("categoryWinners" | "tallies" | "categoryPoints", Value::Array(pairs)) => {
                        let map =
                            pairs.chunks(2).map(|pair| (pair[0].as_str().unwrap().to_string(), normalize(&pair[1])));
                        Value::Object(map.collect())
                    }
                    ("house", Value::Array(names)) => {
                        let mut names = names.clone();
                        names.sort_by_key(|name| name.to_string());
                        Value::Array(names)
                    }
                    _ => normalize(item),
                };
                out.insert(key.clone(), normalized);
            }
            Value::Object(out)
        }
        Value::Array(items) => Value::Array(items.iter().map(normalize).collect()),
        other => other.clone(),
    }
}

fn through<T: Serialize + DeserializeOwned + PartialEq + std::fmt::Debug>(value: &Value) -> Value {
    let decoded: T = serde_json::from_value(value.clone()).unwrap_or_else(|error| panic!("decoding {value}: {error}"));
    let encoded = serde_json::to_value(&decoded).unwrap();
    assert_eq!(serde_json::from_value::<T>(encoded.clone()).unwrap(), decoded, "reads back what it wrote");
    encoded
}

fn round_trip(kind: &str, value: &Value) -> Value {
    match kind {
        "Reaction" => through::<Reaction>(value),
        "Lobby" => through::<Lobby>(value),
        "GameMessage" | "Packed" => through::<GameMessage>(value),
        "Envelope" => through::<Envelope>(value),
        other => panic!("no type {other}"),
    }
}

fn refuses(kind: &str, input: &str) -> bool {
    match kind {
        "GameMessage" => serde_json::from_str::<GameMessage>(input).is_err(),
        "Envelope" => serde_json::from_str::<Envelope>(input).is_err(),
        "Lobby" => serde_json::from_str::<Lobby>(input).is_err(),
        other => panic!("no type {other}"),
    }
}

#[test]
fn every_message_reads_and_writes_what_swift_does() {
    let fixture = load();
    let samples = fixture["samples"].as_array().unwrap();
    for sample in samples {
        let kind = sample["type"].as_str().unwrap();
        let written = match sample.get("input") {
            Some(input) => round_trip(kind, &serde_json::from_str(input.as_str().unwrap()).unwrap()),
            None => round_trip(kind, &sample["swift"]),
        };
        assert_eq!(
            normalize(&written),
            normalize(&sample["swift"]),
            "{kind}: {}",
            sample.get("input").unwrap_or(&sample["swift"])
        );
    }
    let cases: std::collections::BTreeSet<String> = samples
        .iter()
        .filter(|sample| matches!(sample["type"].as_str(), Some("GameMessage" | "Packed")))
        .filter_map(|sample| sample["swift"].as_object().and_then(|case| case.keys().next().cloned()))
        .collect();
    assert_eq!(cases.len(), 16, "every case of GameMessage has a sample: {cases:?}");
}

#[test]
fn what_swift_refuses_is_refused() {
    for refused in load()["refused"].as_array().unwrap() {
        let kind = refused["type"].as_str().unwrap();
        let input = refused["input"].as_str().unwrap();
        assert!(refuses(kind, input), "{kind} read {input}, which Swift refuses");
    }
}

#[test]
fn a_packed_record_unpacks_to_swifts_record_and_packs_back() {
    let fixture = load();
    let sample = fixture["samples"].as_array().unwrap().iter().find(|sample| sample["type"] == "Packed").unwrap();
    let GameMessage::PackedRecord(packed) = serde_json::from_value(sample["swift"].clone()).unwrap() else {
        panic!("not packed")
    };
    let record: GameRecord = serde_json::from_value(sample["record"].clone()).unwrap();
    assert_eq!(unpack(&packed), Some(record.clone()));
    assert_eq!(unpack(&pack(&record).unwrap()), Some(record));
}

#[test]
fn a_short_record_goes_plain() {
    let fixture = load();
    let sample = fixture["samples"].as_array().unwrap().iter().find(|sample| sample["type"] == "Packed").unwrap();
    let record: GameRecord = serde_json::from_value(sample["record"].clone()).unwrap();
    let from = PlayerId::new("srv");
    assert!(matches!(message::message_for(&record, &from), GameMessage::Record(_)));
}

#[test]
fn bare_cases_are_written_as_swift_writes_them() {
    assert_eq!(serde_json::to_string(&GameMessage::Forfeit).unwrap(), r#"{"forfeit":{}}"#);
    assert_eq!(serde_json::to_string(&GameMessage::Leave(PlayerId::new("a"))).unwrap(), r#"{"leave":{"_0":"a"}}"#);
    let lobby = Lobby::new(scopa_rules::Player::new("srv", "Ada"));
    assert_eq!(
        serde_json::to_string(&lobby).unwrap(),
        r#"{"host":{"id":"srv","name":"Ada"},"players":[{"id":"srv","name":"Ada"}],"teams":false,"turnClock":"off","targetScore":11,"primiera":"mostSevens","ties":"classic","house":[]}"#
    );
}

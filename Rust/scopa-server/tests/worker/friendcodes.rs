//! friendcodes.test.ts: codes forgiven like names, and gifts the app can hand over.

use scopa_server::ladder::codes::{MAX_CODE_LENGTH, gift_of, normalise_code};
use scopa_wire::ladder::FriendGift;
use serde_json::{Value, json};

fn code(value: Value) -> String {
    normalise_code(Some(&value))
}

#[test]
fn a_code_is_forgiven_the_way_a_name_is() {
    assert_eq!(code(json!("romane")), "ROMANE");
    assert_eq!(code(json!("  Loïc ")), "LOIC");
    assert_eq!(code(json!("lau-rence")), "LAURENCE");
    assert_eq!(code(json!("TIM 2")), "TIM2");
}

#[test]
fn what_could_not_be_a_code_is_empty() {
    assert_eq!(code(json!("")), "");
    assert_eq!(code(json!("!!!")), "");
    assert_eq!(normalise_code(None), "");
    assert_eq!(code(json!(42)), "");
    assert_eq!(code(json!("A".repeat(MAX_CODE_LENGTH + 1))), "");
}

#[test]
fn a_gift_carries_only_what_the_app_knows_how_to_hand_over() {
    let gift = |owner: &str, pack: Option<&str>, denari: i64| FriendGift {
        owner: owner.into(),
        pack: pack.map(String::from),
        denari,
        fresh: true,
    };
    assert_eq!(gift_of("Tim".into(), Some("reliquia".into()), 0.0, true), gift("Tim", Some("reliquia"), 0));
    assert_eq!(gift_of("Hugo".into(), None, 500.0, true), gift("Hugo", None, 500));
    assert_eq!(gift_of("X".into(), Some("legendary".into()), -5.0, true), gift("X", None, 0));
}

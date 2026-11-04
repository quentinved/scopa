//! Table codes: four characters, read out loud as often as typed. Must match `Relay.alphabet`
//! in the app.

/// No 0/O and no 1/I.
pub const ALPHABET: &str = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
pub const CODE_LENGTH: usize = 4;

/// A fresh code from the system's randomness.
pub fn make_code() -> String {
    let mut bytes = [0u8; CODE_LENGTH];
    getrandom::fill(&mut bytes).unwrap_or_default();
    let letters = ALPHABET.as_bytes();
    bytes.iter().map(|byte| letters[*byte as usize % letters.len()] as char).collect()
}

/// Whether a string could be a code at all, so a typo is refused before a room is looked up.
pub fn is_code(value: &str) -> bool {
    value.chars().count() == CODE_LENGTH && value.chars().all(|character| ALPHABET.contains(character))
}

/// Forgives spacing, dashes and lower case. A character outside the alphabet is dropped, which
/// makes the code invalid rather than matching a different table.
pub fn normalise_code(value: &str) -> String {
    value.to_uppercase().chars().filter(|character| ALPHABET.contains(*character)).take(CODE_LENGTH).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn codes_are_forgiven_and_checked() {
        assert_eq!(normalise_code("k7-qm"), "K7QM");
        assert_eq!(normalise_code(" ab cd ef"), "ABCD");
        assert_eq!(normalise_code("0O1I"), "");
        assert!(is_code("K7QM"));
        assert!(!is_code("K7Q"));
        assert!(!is_code("K7Q0"));
        for _ in 0..100 {
            assert!(is_code(&make_code()));
        }
    }
}

//! One shared deck per day, so every player's daily game is decided by play rather than
//! by the deal. The seed is derived from the day's name, so no server is involved.
//!
//! The iPhone names the day from the player's own calendar (`Calendar.current`), so the deal
//! changes at local midnight. Here the caller hands over the local date's parts.

use crate::random::SeededGenerator;

/// The player against one bot.
pub const SEATS: usize = 2;

/// "2026-09-08", as Swift's `String(format: "%04d-%02d-%02d", ...)` writes it.
pub fn day(year: i32, month: u32, day: u32) -> String {
    format!("{year:04}-{month:02}-{day:02}")
}

/// FNV-1a over the day's name. Stable across app versions.
pub fn seed(day: &str) -> u64 {
    let mut hash: u64 = 0xCBF2_9CE4_8422_2325;
    for byte in day.bytes() {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01B3);
    }
    hash
}

/// Seeds both the deck and the bot's tie-breaks, so every phone plays the same table.
pub fn generator(day: &str) -> SeededGenerator {
    SeededGenerator::new(seed(day))
}

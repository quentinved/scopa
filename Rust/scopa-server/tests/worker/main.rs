//! The Worker's 125 tests (`Server/test/*.test.ts`), ported one file to one module and one
//! test to one test, against the real router and a fresh SQLite per test.

#[path = "../common/mod.rs"]
mod common;

mod campaign;
mod coupons;
mod friendcodes;
mod gamecenter;
mod gifts;
mod granmaestro;
mod keeprun;
mod presence;
mod profile;
mod rankedline;
mod ranking;
mod wheel;

//! Time written the way the Worker wrote it, since rows are compared as strings: an instant
//! is `toISOString()`, to the millisecond, and a season is a UTC month.

use std::sync::Arc;

use chrono::{DateTime, Datelike, NaiveDate, NaiveDateTime, SecondsFormat, TimeZone, Utc};

/// The server's clock. Tests hand in a fixed one.
pub type Clock = Arc<dyn Fn() -> DateTime<Utc> + Send + Sync>;

pub fn system_clock() -> Clock {
    Arc::new(Utc::now)
}

/// `toISOString()`: "2026-10-01T12:00:00.000Z".
pub fn iso(at: DateTime<Utc>) -> String {
    at.to_rfc3339_opts(SecondsFormat::Millis, true)
}

/// To the second, as the ledger writes its dates: "2026-10-01T12:00:00Z".
pub fn iso_seconds(at: DateTime<Utc>) -> String {
    at.to_rfc3339_opts(SecondsFormat::Secs, true)
}

/// "2026-10-01".
pub fn day(at: DateTime<Utc>) -> String {
    at.format("%Y-%m-%d").to_string()
}

/// A season is a calendar month in UTC: "2026-09".
pub fn season_of(at: DateTime<Utc>) -> String {
    format!("{:04}-{:02}", at.year(), at.month())
}

/// The first instant of the following season, when the ladder resets.
pub fn season_end(season: &str) -> String {
    let mut parts = season.split('-').map(|part| part.parse::<i32>().unwrap_or(1));
    let (year, month) = (parts.next().unwrap_or(1970), parts.next().unwrap_or(1));
    let (year, month) = if month >= 12 { (year + 1, 1) } else { (year, month + 1) };
    let start = Utc.with_ymd_and_hms(year, month as u32, 1, 0, 0, 0).single().unwrap_or_default();
    iso(start)
}

/// `Date.parse`, for the forms anything here writes: an RFC 3339 instant, a bare day (its
/// midnight in UTC), or a time with no zone (UTC, as on a Worker). `None` is `NaN`.
pub fn parse_instant(text: &str) -> Option<DateTime<Utc>> {
    if let Ok(at) = DateTime::parse_from_rfc3339(text) {
        return Some(at.with_timezone(&Utc));
    }
    if let Ok(date) = NaiveDate::parse_from_str(text, "%Y-%m-%d") {
        return Some(Utc.from_utc_datetime(&date.and_hms_opt(0, 0, 0)?));
    }
    let naive = NaiveDateTime::parse_from_str(text, "%Y-%m-%dT%H:%M:%S%.f").ok()?;
    Some(Utc.from_utc_datetime(&naive))
}

/// Milliseconds since 1970, as `Date.now()`.
pub fn millis(at: DateTime<Utc>) -> i64 {
    at.timestamp_millis()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn instants_are_written_like_to_iso_string() {
        let at = Utc.with_ymd_and_hms(2026, 9, 15, 22, 10, 0).unwrap();
        assert_eq!(iso(at), "2026-09-15T22:10:00.000Z");
        assert_eq!(iso_seconds(at), "2026-09-15T22:10:00Z");
        assert_eq!(day(at), "2026-09-15");
        assert_eq!(season_of(at), "2026-09");
    }

    #[test]
    fn dates_parse_like_date_parse() {
        let noon = Utc.with_ymd_and_hms(2026, 10, 1, 12, 0, 0).unwrap();
        assert_eq!(parse_instant("2026-10-01T12:00:00Z"), Some(noon));
        assert_eq!(parse_instant("2026-10-01T12:00:00.000Z"), Some(noon));
        assert_eq!(parse_instant("2026-10-01T14:00:00+02:00"), Some(noon));
        assert_eq!(parse_instant("2026-10-01T12:00:00"), Some(noon));
        assert_eq!(parse_instant("2026-10-01"), Some(Utc.with_ymd_and_hms(2026, 10, 1, 0, 0, 0).unwrap()));
        assert_eq!(parse_instant("soon"), None);
    }
}

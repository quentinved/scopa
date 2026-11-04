//! The Swift standard library's choices where Rust's would differ: which of several equal
//! elements `max(by:)` and `min(by:)` keep, and which of two equal doubles `max` returns.

/// `max(by:)`: the first of several equal maxima, where Rust's `max_by` keeps the last.
pub(crate) fn max_by<T>(items: impl IntoIterator<Item = T>, mut less: impl FnMut(&T, &T) -> bool) -> Option<T> {
    let mut items = items.into_iter();
    let mut result = items.next()?;
    for item in items {
        if less(&result, &item) {
            result = item;
        }
    }
    Some(result)
}

/// `min(by:)`: the first of several equal minima.
pub(crate) fn min_by<T>(items: impl IntoIterator<Item = T>, mut less: impl FnMut(&T, &T) -> bool) -> Option<T> {
    let mut items = items.into_iter();
    let mut result = items.next()?;
    for item in items {
        if less(&item, &result) {
            result = item;
        }
    }
    Some(result)
}

/// Swift's global `max` on doubles: `y >= x ? y : x`.
pub(crate) fn max_f64(x: f64, y: f64) -> f64 {
    if y >= x { y } else { x }
}

/// Swift's global `min` on doubles: `y < x ? y : x`.
pub(crate) fn min_f64(x: f64, y: f64) -> f64 {
    if y < x { y } else { x }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ties_keep_the_first() {
        let items = [(1, 'a'), (3, 'b'), (3, 'c'), (0, 'd'), (0, 'e')];
        assert_eq!(max_by(items, |a, b| a.0 < b.0), Some((3, 'b')));
        assert_eq!(min_by(items, |a, b| a.0 < b.0), Some((0, 'd')));
        assert_eq!(max_by(Vec::<i32>::new(), |a, b| a < b), None);
    }
}

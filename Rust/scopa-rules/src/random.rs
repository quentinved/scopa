//! Swift's standard library randomness, reproduced to the bit.
//!
//! Every draw the rules make goes through one of these, and each one is the algorithm the
//! Swift standard library uses for the same call, so a seed means the same thing on both
//! phones. The golden fixtures hold Swift's own output for every one of them.

use std::ops::Range;

/// `RandomNumberGenerator`: anything that hands out 64 random bits at a time. The provided
/// methods are the standard library's extensions on it.
pub trait RandomNumberGenerator {
    fn next(&mut self) -> u64;

    /// `next(upperBound:)`: a value in `0..upper_bound`, by Lemire's nearly divisionless
    /// method. Most draws take one word; a few are rejected and drawn again, exactly as
    /// often as in Swift.
    fn next_below(&mut self, upper_bound: u64) -> u64 {
        assert!(upper_bound != 0, "upperBound cannot be zero.");
        let mut random = self.next();
        let mut product = u128::from(random) * u128::from(upper_bound);
        if (product as u64) < upper_bound {
            let threshold = upper_bound.wrapping_neg() % upper_bound;
            while (product as u64) < threshold {
                random = self.next();
                product = u128::from(random) * u128::from(upper_bound);
            }
        }
        (product >> 64) as u64
    }

    /// `Int.random(in: range, using:)`.
    fn int_in(&mut self, range: Range<i64>) -> i64 {
        assert!(range.start < range.end, "Can't get random value with an empty range");
        let delta = range.end.wrapping_sub(range.start) as u64;
        (range.start as u64).wrapping_add(self.next_below(delta)) as i64
    }

    /// `Int.random(in: 0..<count)`, as an index.
    fn index_below(&mut self, count: usize) -> usize {
        self.next_below(count as u64) as usize
    }

    /// `Double.random(in: range, using:)`: 53 random bits scaled into the range, drawn again
    /// in the vanishing case that rounding lands on the upper bound.
    fn double_in(&mut self, range: Range<f64>) -> f64 {
        let delta = range.end - range.start;
        assert!(delta.is_finite(), "There is no uniform distribution on an infinite range");
        loop {
            let bits = self.next() & ((1 << 53) - 1);
            let unit = bits as f64 * (f64::EPSILON / 2.0);
            let value = delta * unit + range.start;
            if value != range.end {
                return value;
            }
        }
    }

    /// `Double.random(in: 0..<1, using:)`.
    fn unit_double(&mut self) -> f64 {
        self.double_in(0.0..1.0)
    }

    /// `shuffle(using:)`: Fisher–Yates from the front, the way Swift walks it.
    fn shuffle<T>(&mut self, items: &mut [T])
    where
        Self: Sized,
    {
        let mut amount = items.len();
        let mut current = 0;
        while amount > 1 {
            let random = self.index_below(amount);
            amount -= 1;
            items.swap(current, current + random);
            current += 1;
        }
    }

    /// `shuffled(using:)`.
    fn shuffled<T: Clone>(&mut self, items: &[T]) -> Vec<T>
    where
        Self: Sized,
    {
        let mut out = items.to_vec();
        self.shuffle(&mut out);
        out
    }

    /// `randomElement(using:)`. One draw even from a single element, as in Swift.
    fn random_element<'a, T>(&mut self, items: &'a [T]) -> Option<&'a T>
    where
        Self: Sized,
    {
        if items.is_empty() {
            return None;
        }
        Some(&items[self.index_below(items.len())])
    }
}

impl<R: RandomNumberGenerator + ?Sized> RandomNumberGenerator for &mut R {
    fn next(&mut self) -> u64 {
        (**self).next()
    }
}

/// Deterministic SplitMix64 generator. Seed it to replay a game or make tests reproducible.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct SeededGenerator {
    state: u64,
}

impl SeededGenerator {
    pub fn new(seed: u64) -> Self {
        Self { state: seed }
    }
}

impl RandomNumberGenerator for SeededGenerator {
    fn next(&mut self) -> u64 {
        self.state = self.state.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.state;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }
}

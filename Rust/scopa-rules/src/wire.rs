//! The shapes Swift's synthesised `Codable` gives that serde does not give by itself.

use std::collections::BTreeMap;
use std::fmt;
use std::marker::PhantomData;

use serde::de::{self, Deserializer, SeqAccess, Visitor};
use serde::ser::SerializeSeq;
use serde::{Deserialize, Serialize, Serializer};

/// A dictionary whose keys are neither `String` nor `Int`, the way Swift writes one: a flat
/// array of key, value, key, value. Swift writes it in hash order, which changes from one
/// launch to the next; this writes it in key order.
pub(crate) struct Flat<'a, K, V>(pub &'a BTreeMap<K, V>);

impl<K: Serialize, V: Serialize> Serialize for Flat<'_, K, V> {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        let mut seq = serializer.serialize_seq(Some(self.0.len() * 2))?;
        for (key, value) in self.0 {
            seq.serialize_element(key)?;
            seq.serialize_element(value)?;
        }
        seq.end()
    }
}

/// The same read back. A later key replaces an earlier one, and an odd count is refused.
pub(crate) struct FlatMap<K, V>(pub BTreeMap<K, V>);

impl<'de, K: Deserialize<'de> + Ord, V: Deserialize<'de>> Deserialize<'de> for FlatMap<K, V> {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        struct PairsVisitor<K, V>(PhantomData<(K, V)>);
        impl<'de, K: Deserialize<'de> + Ord, V: Deserialize<'de>> Visitor<'de> for PairsVisitor<K, V> {
            type Value = FlatMap<K, V>;
            fn expecting(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
                formatter.write_str("a flat array of keys and values")
            }
            fn visit_seq<A: SeqAccess<'de>>(self, mut seq: A) -> Result<Self::Value, A::Error> {
                let mut map = BTreeMap::new();
                while let Some(key) = seq.next_element::<K>()? {
                    let value = seq.next_element::<V>()?.ok_or_else(|| {
                        de::Error::custom("Expected collection of key-value pairs; encountered odd-length array.")
                    })?;
                    map.insert(key, value);
                }
                Ok(FlatMap(map))
            }
        }
        deserializer.deserialize_seq(PairsVisitor(PhantomData))
    }
}

/// The empty object Swift writes for an enum case with nothing attached: `{"dealt":{}}`.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, Default, PartialEq, Eq)]
pub(crate) struct Empty {}

/// Swift's `decodeIfPresent(...) ?? default`: missing and `null` both read as the default.
pub(crate) fn null_default<'de, D, T>(deserializer: D) -> Result<T, D::Error>
where
    D: Deserializer<'de>,
    T: Deserialize<'de> + Default,
{
    Ok(Option::<T>::deserialize(deserializer)?.unwrap_or_default())
}

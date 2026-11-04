//! The shapes Swift's synthesised `Codable` gives an enum case that serde does not give by
//! itself.

use serde::{Deserialize, Deserializer, Serialize, Serializer};

/// An unlabelled payload, `case join(Player)`, which Swift writes as `{"_0": …}`.
pub(crate) mod unlabelled {
    use super::*;

    #[derive(Serialize)]
    struct Out<'a, T> {
        #[serde(rename = "_0")]
        value: &'a T,
    }

    #[derive(Deserialize)]
    struct In<T> {
        #[serde(rename = "_0")]
        value: T,
    }

    pub fn serialize<T: Serialize, S: Serializer>(value: &T, serializer: S) -> Result<S::Ok, S::Error> {
        Out { value }.serialize(serializer)
    }

    pub fn deserialize<'de, T: Deserialize<'de>, D: Deserializer<'de>>(deserializer: D) -> Result<T, D::Error> {
        In::deserialize(deserializer).map(|wrapped| wrapped.value)
    }
}

/// `Data` in an unlabelled payload: Swift's `JSONEncoder` writes bytes as standard base64.
pub(crate) mod unlabelled_bytes {
    use base64::Engine;
    use base64::engine::general_purpose::STANDARD;

    use super::*;

    pub fn serialize<S: Serializer>(bytes: &[u8], serializer: S) -> Result<S::Ok, S::Error> {
        unlabelled::serialize(&STANDARD.encode(bytes), serializer)
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(deserializer: D) -> Result<Vec<u8>, D::Error> {
        let text: String = unlabelled::deserialize(deserializer)?;
        STANDARD.decode(text).map_err(serde::de::Error::custom)
    }
}

/// A case with nothing attached, which Swift writes as `{}` rather than as a bare name.
pub(crate) mod empty {
    use super::*;

    #[derive(Serialize, Deserialize)]
    struct Empty {}

    pub fn serialize<S: Serializer>(serializer: S) -> Result<S::Ok, S::Error> {
        Empty {}.serialize(serializer)
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(deserializer: D) -> Result<(), D::Error> {
        Empty::deserialize(deserializer).map(|_| ())
    }
}

/// A key the Worker writes as `null` or leaves out altogether, kept apart on the way back in:
/// missing is `None`, `null` is `Some(None)`.
pub(crate) fn present<'de, T: Deserialize<'de>, D: Deserializer<'de>>(
    deserializer: D,
) -> Result<Option<Option<T>>, D::Error> {
    Option::<T>::deserialize(deserializer).map(Some)
}

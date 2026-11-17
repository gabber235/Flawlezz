//! What the link remembers between launches: one small JSON file, readable by this user only,
//! because it holds the device's private key.

use iroh::SecretKey;
use serde::{Serialize, de::DeserializeOwned};
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

pub struct Store {
    path: PathBuf,
}

impl Store {
    pub fn new(dir: &Path, name: &str) -> Store {
        Store {
            path: dir.join(name),
        }
    }

    /// The saved value, or the default when there is none or it cannot be read.
    pub fn load<T: DeserializeOwned + Default>(&self) -> T {
        fs::read(&self.path)
            .ok()
            .and_then(|bytes| serde_json::from_slice(&bytes).ok())
            .unwrap_or_default()
    }

    /// Replaces the file in one step, so a crash never leaves half of it.
    pub fn save<T: Serialize>(&self, value: &T) -> Result<(), String> {
        let saving = |error: std::io::Error| format!("could not save the phone link: {error}");
        if let Some(dir) = self.path.parent() {
            fs::create_dir_all(dir).map_err(saving)?;
        }
        let temporary = self.path.with_extension("tmp");
        let mut options = fs::OpenOptions::new();
        options.write(true).create(true).truncate(true);
        #[cfg(unix)]
        std::os::unix::fs::OpenOptionsExt::mode(&mut options, 0o600);
        let mut file = options.open(&temporary).map_err(saving)?;
        file.write_all(&serde_json::to_vec_pretty(value).map_err(|error| error.to_string())?)
            .map_err(saving)?;
        file.sync_all().map_err(saving)?;
        fs::rename(&temporary, &self.path).map_err(saving)
    }
}

/// A device key kept as hex in the store.
pub mod key {
    use super::SecretKey;
    use serde::{Deserialize, Deserializer, Serializer};
    use std::fmt::Write as _;

    pub fn serialize<S: Serializer>(key: &SecretKey, serializer: S) -> Result<S::Ok, S::Error> {
        let hex = key.to_bytes().iter().fold(String::new(), |mut hex, byte| {
            // Writing to a String cannot fail.
            let _infallible = write!(hex, "{byte:02x}");
            hex
        });
        serializer.serialize_str(&hex)
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(deserializer: D) -> Result<SecretKey, D::Error> {
        let hex = String::deserialize(deserializer)?;
        let bytes: Vec<u8> = (0..hex.len())
            .step_by(2)
            .filter_map(|i| {
                hex.get(i..i + 2)
                    .and_then(|h| u8::from_str_radix(h, 16).ok())
            })
            .collect();
        let bytes: [u8; 32] = bytes.try_into().map_err(|_wrong_length: Vec<u8>| {
            serde::de::Error::custom("a device key is 32 bytes")
        })?;
        Ok(SecretKey::from_bytes(&bytes))
    }
}

/// A fresh key for a store that has none yet.
pub fn new_key() -> SecretKey {
    SecretKey::generate()
}

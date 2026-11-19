//! The image store: each image unpacked once into a read only root that every run shares.
//!
//! ```text
//! <store>/images/<manifest digest>/root/        the unpacked layers
//! <store>/images/<manifest digest>/image.json   what a run needs from the image config, and its size
//! <store>/refs/<reference>                      the manifest digest a reference resolved to, then the reference
//! ```
//!
//! An image is unpacked into a temporary folder and renamed into place, so a half pulled image
//! is never used. A reference pulled once keeps working offline.

use crate::image::{ImageRef, Index, Version, host_architecture};
use crate::layers::{LayerError, apply_layer};
use crate::registry::{INDEX_TYPES, Registry, RegistryError};
use flate2::read::GzDecoder;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::fs;
use std::io::{self, BufRead, BufReader, Read};
use std::path::{Path, PathBuf};

/// What a run takes from an image's config: its environment and working directory.
#[derive(Debug, Clone, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ImageConfig {
    /// `KEY=value` pairs, such as the `PATH` that finds `cargo` in the rust image.
    pub env: Vec<String>,
    pub working_dir: Option<String>,
}

/// What `image.json` holds: the config a run needs and the unpacked size, for the settings page.
#[derive(Serialize, Deserialize)]
struct ImageFile {
    #[serde(flatten)]
    config: ImageConfig,
    /// Absent in images unpacked before sizes were kept; those are measured when listed.
    bytes: Option<u64>,
}

/// An image kept in the store, by the reference it was pulled as.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct StoredImage {
    pub image: String,
    pub bytes: u64,
}

/// An image ready to run: its root and config.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Image {
    pub root: PathBuf,
    pub config: ImageConfig,
}

#[derive(Debug)]
pub enum StoreError {
    Registry(RegistryError),
    BadRef(String),
    /// The image has no Linux build for this computer's CPU.
    NoBuild {
        /// The image reference, written out in full.
        image: String,
        /// This computer's CPU architecture, as image platforms name it.
        architecture: &'static str,
    },
    /// A download did not match its digest.
    Corrupt(String),
    Layer(LayerError),
    Io(io::Error),
}

impl std::fmt::Display for StoreError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            StoreError::Registry(error) => write!(f, "{error}"),
            StoreError::BadRef(reference) => write!(f, "{reference:?} is not an image reference"),
            StoreError::NoBuild {
                image,
                architecture,
            } => write!(f, "{image} has no Linux build for {architecture}"),
            StoreError::Corrupt(digest) => {
                write!(f, "the download of {digest} did not match its digest")
            }
            StoreError::Layer(error) => write!(f, "{error}"),
            StoreError::Io(error) => write!(f, "{error}"),
        }
    }
}

impl std::error::Error for StoreError {}

impl From<io::Error> for StoreError {
    fn from(error: io::Error) -> Self {
        StoreError::Io(error)
    }
}

impl From<RegistryError> for StoreError {
    fn from(error: RegistryError) -> Self {
        StoreError::Registry(error)
    }
}

impl From<LayerError> for StoreError {
    fn from(error: LayerError) -> Self {
        StoreError::Layer(error)
    }
}

#[derive(Deserialize)]
struct Manifest {
    config: Descriptor,
    layers: Vec<Descriptor>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Descriptor {
    media_type: Option<String>,
    digest: String,
}

#[derive(Deserialize)]
struct ConfigBlob {
    config: Option<ConfigFields>,
}

#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct ConfigFields {
    env: Option<Vec<String>>,
    working_dir: Option<String>,
}

pub struct Store {
    dir: PathBuf,
}

impl Store {
    pub fn new(dir: impl Into<PathBuf>) -> Store {
        Store { dir: dir.into() }
    }

    /// The image for `reference`: from the store when it was pulled before, otherwise pulled now.
    pub fn image(&self, reference: &str, registry: &dyn Registry) -> Result<Image, StoreError> {
        let image = ImageRef::parse(reference).map_err(|bad| StoreError::BadRef(bad.0))?;
        if let Some(digest) = self.resolved(&image)
            && let Some(found) = self.unpacked(&digest)
        {
            return Ok(found);
        }
        self.pull(&image, registry)
    }

    /// Resolves the reference again and fetches whatever is new.
    pub fn pull(&self, image: &ImageRef, registry: &dyn Registry) -> Result<Image, StoreError> {
        let reference = match &image.version {
            Version::Tag(tag) => tag.clone(),
            Version::Digest(digest) => digest.clone(),
        };
        let (media_type, body) = registry.manifest(image, &reference)?;
        // A pinned digest names what the registry answered first: an index or a manifest.
        if let Version::Digest(pinned) = &image.version {
            verify_bytes(pinned, &body)?;
        }
        let (digest, body) = if INDEX_TYPES.contains(&media_type.as_str()) || is_index(&body) {
            let index: Index = serde_json::from_slice(&body)
                .map_err(|e| StoreError::Registry(RegistryError::Protocol(e.to_string())))?;
            let architecture = host_architecture();
            let chosen = index
                .linux_manifest(architecture)
                .ok_or_else(|| StoreError::NoBuild {
                    image: image.to_string(),
                    architecture,
                })?
                .to_owned();
            let (_, manifest) = registry.manifest(image, &chosen)?;
            verify_bytes(&chosen, &manifest)?;
            (chosen, manifest)
        } else {
            (sha256_of(&body), body)
        };

        let found = match self.unpacked(&digest) {
            Some(found) => found,
            None => self.unpack(image, &digest, &body, registry)?,
        };
        self.remember(image, &digest)?;
        Ok(found)
    }

    fn unpack(
        &self,
        image: &ImageRef,
        digest: &str,
        manifest: &[u8],
        registry: &dyn Registry,
    ) -> Result<Image, StoreError> {
        let manifest: Manifest = serde_json::from_slice(manifest)
            .map_err(|e| StoreError::Registry(RegistryError::Protocol(e.to_string())))?;
        let images = self.dir.join("images");
        fs::create_dir_all(&images)?;
        let partial = tempfile::Builder::new()
            .prefix(".pulling-")
            .tempdir_in(&images)?;
        let root = partial.path().join("root");
        fs::create_dir(&root)?;

        let mut config = Vec::new();
        Verified::new(
            registry.blob(image, &manifest.config.digest)?,
            &manifest.config.digest,
        )
        .read_to_end(&mut config)?;
        let fields = serde_json::from_slice::<ConfigBlob>(&config)
            .ok()
            .and_then(|blob| blob.config);
        let config = ImageConfig {
            env: fields
                .as_ref()
                .and_then(|f| f.env.clone())
                .unwrap_or_default(),
            working_dir: fields.and_then(|f| f.working_dir).filter(|d| !d.is_empty()),
        };

        for layer in &manifest.layers {
            let mut verified = BufReader::new(Verified::new(
                registry.blob(image, &layer.digest)?,
                &layer.digest,
            ));
            let gzip = layer
                .media_type
                .as_deref()
                .is_some_and(|t| t.ends_with("gzip"))
                || verified.fill_buf()?.starts_with(&[0x1f, 0x8b]);
            if gzip {
                let mut decoder = GzDecoder::new(verified);
                apply_layer(&root, &mut decoder)?;
                // Reading to the end lets the digest check see every byte.
                io::copy(&mut decoder.into_inner(), &mut io::sink())?;
            } else {
                apply_layer(&root, &mut verified)?;
                io::copy(&mut verified, &mut io::sink())?;
            }
        }
        let file = ImageFile {
            config,
            bytes: Some(tree_bytes(&root)?),
        };
        fs::write(
            partial.path().join("image.json"),
            serde_json::to_vec_pretty(&file).map_err(io::Error::from)?,
        )?;

        let target = self.image_dir(digest);
        match fs::rename(partial.keep(), &target) {
            Ok(()) => {}
            // Another run unpacked it first; theirs is as good as ours.
            Err(_) if target.join("image.json").exists() => {}
            Err(error) => return Err(error.into()),
        }
        self.unpacked(digest)
            .ok_or_else(|| StoreError::Io(io::Error::other("the unpacked image vanished")))
    }

    fn unpacked(&self, digest: &str) -> Option<Image> {
        let dir = self.image_dir(digest);
        let file: ImageFile =
            serde_json::from_slice(&fs::read(dir.join("image.json")).ok()?).ok()?;
        Some(Image {
            root: dir.join("root"),
            config: file.config,
        })
    }

    /// Every reference pulled so far whose image is still unpacked, with that image's size.
    pub fn images(&self) -> io::Result<Vec<StoredImage>> {
        let refs = match fs::read_dir(self.dir.join("refs")) {
            Ok(refs) => refs,
            Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(Vec::new()),
            Err(error) => return Err(error),
        };
        let mut images = Vec::new();
        for entry in refs {
            let entry = entry?;
            let text = fs::read_to_string(entry.path())?;
            let mut lines = text.lines();
            let Some(digest) = lines.next().map(str::trim) else {
                continue;
            };
            let dir = self.image_dir(digest);
            let Ok(json) = fs::read(dir.join("image.json")) else {
                continue;
            };
            let Ok(file) = serde_json::from_slice::<ImageFile>(&json) else {
                continue;
            };
            let bytes = match file.bytes {
                Some(bytes) => bytes,
                None => tree_bytes(&dir.join("root"))?,
            };
            let name = lines.next().map_or_else(
                || entry.file_name().to_string_lossy().into_owned(),
                str::to_owned,
            );
            images.push(StoredImage {
                image: short_name(&name).to_owned(),
                bytes,
            });
        }
        images.sort_by(|a, b| a.image.cmp(&b.image));
        Ok(images)
    }

    fn image_dir(&self, digest: &str) -> PathBuf {
        self.dir.join("images").join(digest.replace(':', "-"))
    }

    fn ref_file(&self, image: &ImageRef) -> PathBuf {
        let name: String = image
            .to_string()
            .chars()
            .map(|c| {
                if c.is_ascii_alphanumeric() || c == '.' || c == '-' {
                    c
                } else {
                    '_'
                }
            })
            .collect();
        self.dir.join("refs").join(name)
    }

    fn resolved(&self, image: &ImageRef) -> Option<String> {
        fs::read_to_string(self.ref_file(image))
            .ok()
            .and_then(|s| s.lines().next().map(|digest| digest.trim().to_owned()))
    }

    fn remember(&self, image: &ImageRef, digest: &str) -> io::Result<()> {
        let file = self.ref_file(image);
        fs::create_dir_all(file.parent().expect("a ref file is inside refs/"))?;
        fs::write(file, format!("{digest}\n{image}\n"))
    }

    /// Where the store keeps everything, for a caller that needs the path.
    pub fn dir(&self) -> &Path {
        &self.dir
    }
}

/// How a learner would write the reference: Docker Hub's official images without their registry.
fn short_name(reference: &str) -> &str {
    reference
        .strip_prefix("registry-1.docker.io/library/")
        .or_else(|| reference.strip_prefix("registry-1.docker.io/"))
        .unwrap_or(reference)
}

/// The bytes of every file under `dir`, counting a link as itself rather than what it points to.
fn tree_bytes(dir: &Path) -> io::Result<u64> {
    let mut total = 0;
    let mut pending = vec![dir.to_path_buf()];
    while let Some(dir) = pending.pop() {
        for entry in fs::read_dir(&dir)? {
            let entry = entry?;
            let meta = entry.metadata()?;
            if meta.is_dir() {
                pending.push(entry.path());
            } else {
                total += meta.len();
            }
        }
    }
    Ok(total)
}

fn is_index(body: &[u8]) -> bool {
    serde_json::from_slice::<serde_json::Value>(body).is_ok_and(|v| v.get("manifests").is_some())
}

fn sha256_of(bytes: &[u8]) -> String {
    format!("sha256:{:x}", Sha256::digest(bytes))
}

fn verify_bytes(digest: &str, bytes: &[u8]) -> Result<(), StoreError> {
    if sha256_of(bytes) == digest {
        Ok(())
    } else {
        Err(StoreError::Corrupt(digest.to_owned()))
    }
}

/// A download that fails at its end when its bytes do not match the digest it was asked for.
struct Verified {
    inner: Box<dyn Read>,
    hasher: Sha256,
    digest: String,
    done: bool,
}

impl Verified {
    fn new(inner: Box<dyn Read>, digest: &str) -> Verified {
        Verified {
            inner,
            hasher: Sha256::new(),
            digest: digest.to_owned(),
            done: false,
        }
    }
}

impl Read for Verified {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        let read = self.inner.read(buf)?;
        if read > 0 {
            self.hasher.update(&buf[..read]);
        } else if !buf.is_empty() && !self.done {
            self.done = true;
            let actual = format!("sha256:{:x}", self.hasher.clone().finalize());
            if actual != self.digest {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidData,
                    format!("the download of {} did not match its digest", self.digest),
                ));
            }
        }
        Ok(read)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use flate2::write::GzEncoder;
    use std::cell::Cell;
    use std::collections::HashMap;
    use std::io::Write;

    const MANIFEST_TYPE: &str = "application/vnd.oci.image.manifest.v1+json";

    /// An offline registry holding blobs and manifests by digest, and tags.
    #[derive(Default)]
    struct Fake {
        blobs: HashMap<String, Vec<u8>>,
        tags: HashMap<String, (String, Vec<u8>)>,
        fetches: Cell<usize>,
        offline: Cell<bool>,
    }

    impl Fake {
        fn add(&mut self, bytes: Vec<u8>) -> String {
            let digest = sha256_of(&bytes);
            self.blobs.insert(digest.clone(), bytes);
            digest
        }
    }

    impl Registry for Fake {
        fn manifest(
            &self,
            _: &ImageRef,
            reference: &str,
        ) -> Result<(String, Vec<u8>), RegistryError> {
            if self.offline.get() {
                return Err(RegistryError::Unreachable("offline".into()));
            }
            self.fetches.set(self.fetches.get() + 1);
            self.tags
                .get(reference)
                .cloned()
                .or_else(|| {
                    self.blobs.get(reference).map(|b| {
                        (
                            "application/vnd.oci.image.manifest.v1+json".into(),
                            b.clone(),
                        )
                    })
                })
                .ok_or(RegistryError::NotFound(reference.into()))
        }
        fn blob(&self, _: &ImageRef, digest: &str) -> Result<Box<dyn Read>, RegistryError> {
            self.fetches.set(self.fetches.get() + 1);
            self.blobs
                .get(digest)
                .map(|b| -> Box<dyn Read> { Box::new(io::Cursor::new(b.clone())) })
                .ok_or(RegistryError::NotFound(digest.into()))
        }
    }

    fn gzip_layer(path: &str, contents: &str) -> Vec<u8> {
        let mut builder = tar::Builder::new(Vec::new());
        let mut header = tar::Header::new_gnu();
        header.set_size(contents.len() as u64);
        header.set_mode(0o644);
        builder
            .append_data(&mut header, path, contents.as_bytes())
            .unwrap();
        let mut gz = GzEncoder::new(Vec::new(), flate2::Compression::fast());
        gz.write_all(&builder.into_inner().unwrap()).unwrap();
        gz.finish().unwrap()
    }

    /// A registry with `python:3` as an index whose build for this CPU has two layers.
    fn python() -> (Fake, String) {
        let mut fake = Fake::default();
        let config = fake.add(
            br#"{"config":{"Env":["PATH=/usr/local/bin:/usr/bin"],"WorkingDir":"/app"}}"#.to_vec(),
        );
        let one = fake.add(gzip_layer("usr/bin/python3", "py"));
        let two = fake.add(gzip_layer("etc/motd", "hi"));
        let manifest = serde_json::json!({ "config": { "digest": config }, "layers": [ { "mediaType": "application/vnd.oci.image.layer.v1.tar+gzip", "digest": one }, { "digest": two } ] });
        let manifest = fake.add(serde_json::to_vec(&manifest).unwrap());
        let index = serde_json::json!({ "manifests": [
            { "digest": "sha256:other", "platform": { "architecture": "s390x", "os": "linux" } },
            { "digest": manifest, "platform": { "architecture": host_architecture(), "os": "linux" } } ] });
        fake.tags.insert(
            "3".into(),
            (INDEX_TYPES[0].into(), serde_json::to_vec(&index).unwrap()),
        );
        (fake, manifest)
    }

    #[test]
    fn an_image_is_pulled_for_this_cpu_unpacked_once_and_works_offline_after() {
        let dir = tempfile::tempdir().unwrap();
        let store = Store::new(dir.path());
        let (fake, manifest) = python();

        let image = store.image("python:3", &fake).unwrap();
        assert_eq!(
            fs::read_to_string(image.root.join("usr/bin/python3")).unwrap(),
            "py"
        );
        assert_eq!(
            fs::read_to_string(image.root.join("etc/motd")).unwrap(),
            "hi"
        );
        assert_eq!(
            image.config,
            ImageConfig {
                env: vec!["PATH=/usr/local/bin:/usr/bin".into()],
                working_dir: Some("/app".into())
            }
        );
        assert!(
            image
                .root
                .starts_with(dir.path().join("images").join(manifest.replace(':', "-")))
        );

        fake.offline.set(true);
        let fetches = fake.fetches.get();
        assert_eq!(store.image("python:3", &fake).unwrap(), image);
        assert_eq!(fake.fetches.get(), fetches);
        // Nothing half pulled is left lying around.
        assert_eq!(fs::read_dir(dir.path().join("images")).unwrap().count(), 1);
    }

    #[test]
    fn the_store_lists_each_pulled_reference_with_its_unpacked_size() {
        let dir = tempfile::tempdir().unwrap();
        let store = Store::new(dir.path());
        assert_eq!(store.images().unwrap(), vec![]);
        let (fake, _) = python();
        store.image("python:3", &fake).unwrap();
        // The layers hold "py" and "hi".
        assert_eq!(
            store.images().unwrap(),
            vec![StoredImage {
                image: "python:3".into(),
                bytes: 4
            }]
        );
    }

    #[test]
    fn an_image_unpacked_before_sizes_were_kept_is_measured_and_still_runs() {
        let dir = tempfile::tempdir().unwrap();
        let store = Store::new(dir.path());
        let (fake, manifest) = python();
        store.image("python:3", &fake).unwrap();
        let image_dir = dir.path().join("images").join(manifest.replace(':', "-"));
        fs::write(
            image_dir.join("image.json"),
            r#"{"env":[],"workingDir":null}"#,
        )
        .unwrap();
        let ref_file = fs::read_dir(dir.path().join("refs"))
            .unwrap()
            .next()
            .unwrap()
            .unwrap()
            .path();
        fs::write(&ref_file, &manifest).unwrap();

        fake.offline.set(true);
        assert!(store.image("python:3", &fake).is_ok());
        assert_eq!(store.images().unwrap()[0].bytes, 4);
    }

    #[test]
    fn a_download_that_does_not_match_its_digest_is_refused_and_leaves_nothing() {
        let dir = tempfile::tempdir().unwrap();
        let store = Store::new(dir.path());
        let (mut fake, _) = python();
        let layer = fake
            .blobs
            .keys()
            .find(|digest| fake.blobs[*digest].starts_with(&[0x1f, 0x8b]))
            .unwrap()
            .clone();
        fake.blobs
            .insert(layer, gzip_layer("usr/bin/python3", "tampered"));

        assert!(store.image("python:3", &fake).is_err());
        assert_eq!(fs::read_dir(dir.path().join("images")).unwrap().count(), 0);
        assert!(!dir.path().join("refs").exists());
    }

    #[test]
    fn an_image_pinned_by_its_index_digest_is_pulled_and_the_index_is_checked() {
        let (mut fake, manifest) = python();
        let index = fake.tags["3"].1.clone();
        let pinned = fake.add(index.clone());

        let dir = tempfile::tempdir().unwrap();
        let image = Store::new(dir.path())
            .image(&format!("python@{pinned}"), &fake)
            .unwrap();
        assert!(
            image
                .root
                .starts_with(dir.path().join("images").join(manifest.replace(':', "-")))
        );

        // Different bytes under the pinned digest: still a valid index, but not the one pinned.
        let mut tampered = index;
        tampered.push(b' ');
        fake.blobs.insert(pinned.clone(), tampered);
        let dir = tempfile::tempdir().unwrap();
        match Store::new(dir.path()).image(&format!("python@{pinned}"), &fake) {
            Err(StoreError::Corrupt(digest)) => assert_eq!(digest, pinned),
            other => panic!("a tampered index is refused, got {other:?}"),
        }
    }

    #[test]
    fn a_manifest_pinned_by_digest_must_match_it() {
        let (mut fake, manifest) = python();
        let dir = tempfile::tempdir().unwrap();
        Store::new(dir.path())
            .image(&format!("python@{manifest}"), &fake)
            .unwrap();

        let mut tampered = fake.blobs[&manifest].clone();
        tampered.push(b' ');
        fake.blobs.insert(manifest.clone(), tampered);
        let dir = tempfile::tempdir().unwrap();
        assert!(matches!(
            Store::new(dir.path()).image(&format!("python@{manifest}"), &fake),
            Err(StoreError::Corrupt(digest)) if digest == manifest
        ));
        assert!(!dir.path().join("refs").exists());
    }

    #[test]
    fn a_tag_whose_index_moved_is_pulled_again_and_the_old_one_still_listed_once() {
        let dir = tempfile::tempdir().unwrap();
        let store = Store::new(dir.path());
        let (fake, first) = python();
        store.image("python:3", &fake).unwrap();
        let (mut fake, _) = python();
        let config = fake.add(br#"{"config":{"Env":["A=b"]}}"#.to_vec());
        let layer = fake.add(gzip_layer("new", "n"));
        let manifest = fake.add(
            serde_json::to_vec(&serde_json::json!({ "config": { "digest": config }, "layers": [ { "digest": layer } ] }))
                .unwrap(),
        );
        let index = serde_json::json!({ "manifests": [ { "digest": manifest, "platform": { "architecture": host_architecture(), "os": "linux" } } ] });
        fake.tags.insert(
            "3".into(),
            (INDEX_TYPES[0].into(), serde_json::to_vec(&index).unwrap()),
        );
        let image = store
            .pull(&ImageRef::parse("python:3").unwrap(), &fake)
            .unwrap();
        assert_ne!(first, manifest);
        assert_eq!(image.config.env, ["A=b"]);
        assert_eq!(fs::read_to_string(image.root.join("new")).unwrap(), "n");
        // The reference now names the new image; the store lists it once.
        assert_eq!(store.image("python:3", &fake).unwrap(), image);
        assert_eq!(store.images().unwrap().len(), 1);
    }

    #[test]
    fn a_plain_tar_layer_and_a_config_without_fields_still_unpack() {
        let mut fake = Fake::default();
        let config = fake.add(b"{}".to_vec());
        let mut builder = tar::Builder::new(Vec::new());
        let mut header = tar::Header::new_gnu();
        header.set_size(2);
        header.set_mode(0o644);
        builder
            .append_data(&mut header, "plain", &b"ok"[..])
            .unwrap();
        let layer = fake.add(builder.into_inner().unwrap());
        let manifest = serde_json::json!({ "config": { "digest": config }, "layers": [ { "mediaType": "application/vnd.oci.image.layer.v1.tar", "digest": layer } ] });
        fake.tags.insert(
            "latest".into(),
            (MANIFEST_TYPE.into(), serde_json::to_vec(&manifest).unwrap()),
        );
        let dir = tempfile::tempdir().unwrap();
        let image = Store::new(dir.path()).image("plain", &fake).unwrap();
        assert_eq!(fs::read_to_string(image.root.join("plain")).unwrap(), "ok");
        assert_eq!(image.config, ImageConfig::default());
    }

    #[test]
    fn a_plain_tar_layer_that_does_not_match_its_digest_is_refused() {
        let mut fake = Fake::default();
        let config = fake.add(b"{}".to_vec());
        let mut builder = tar::Builder::new(Vec::new());
        let mut header = tar::Header::new_gnu();
        header.set_size(2);
        header.set_mode(0o644);
        builder
            .append_data(&mut header, "plain", &b"ok"[..])
            .unwrap();
        let tar = builder.into_inner().unwrap();
        let layer = sha256_of(b"something else");
        fake.blobs.insert(layer.clone(), tar);
        let manifest = serde_json::json!({ "config": { "digest": config }, "layers": [ { "digest": layer } ] });
        fake.tags.insert(
            "latest".into(),
            (MANIFEST_TYPE.into(), serde_json::to_vec(&manifest).unwrap()),
        );
        let dir = tempfile::tempdir().unwrap();
        Store::new(dir.path())
            .image("plain", &fake)
            .expect_err("the layer does not match its digest");
        assert_eq!(fs::read_dir(dir.path().join("images")).unwrap().count(), 0);
    }

    #[test]
    fn an_index_served_under_another_media_type_is_still_read_as_an_index() {
        let (mut fake, manifest) = python();
        fake.tags.get_mut("3").unwrap().0 = "application/json".into();
        let dir = tempfile::tempdir().unwrap();
        let image = Store::new(dir.path()).image("python:3", &fake).unwrap();
        assert!(
            image
                .root
                .starts_with(dir.path().join("images").join(manifest.replace(':', "-")))
        );
    }

    #[test]
    fn a_platform_manifest_that_does_not_match_the_index_is_refused() {
        let (mut fake, manifest) = python();
        let mut tampered = fake.blobs[&manifest].clone();
        tampered.push(b' ');
        fake.blobs.insert(manifest.clone(), tampered);
        let dir = tempfile::tempdir().unwrap();
        assert!(matches!(
            Store::new(dir.path()).image("python:3", &fake),
            Err(StoreError::Corrupt(digest)) if digest == manifest
        ));
    }

    #[test]
    fn an_image_without_a_build_for_this_cpu_says_so() {
        let dir = tempfile::tempdir().unwrap();
        let mut fake = Fake::default();
        let index = serde_json::json!({ "manifests": [ { "digest": "sha256:x", "platform": { "architecture": "s390x", "os": "linux" } } ] });
        fake.tags.insert(
            "latest".into(),
            (INDEX_TYPES[0].into(), serde_json::to_vec(&index).unwrap()),
        );
        assert!(matches!(
            Store::new(dir.path()).image("ibm-only", &fake),
            Err(StoreError::NoBuild { .. })
        ));
    }
}

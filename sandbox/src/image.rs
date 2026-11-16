//! Naming images and choosing the build that runs here, following the OCI distribution rules
//! Docker uses: `python:3.13-slim` is `docker.io/library/python:3.13-slim`.

use serde::Deserialize;
use std::fmt;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ImageRef {
    /// The registry host, such as `registry-1.docker.io` or `ghcr.io`.
    pub registry: String,
    /// The repository path, such as `library/python`.
    pub repository: String,
    pub version: Version,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Version {
    Tag(String),
    /// A content digest such as `sha256:...`, which pins the image exactly.
    Digest(String),
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BadRef(pub String);

impl fmt::Display for BadRef {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{:?} is not an image reference", self.0)
    }
}

impl std::error::Error for BadRef {}

/// Docker Hub's name in references and the host its API answers on.
const DOCKER_HUB: &str = "docker.io";
const DOCKER_HUB_API: &str = "registry-1.docker.io";

impl ImageRef {
    pub fn parse(reference: &str) -> Result<ImageRef, BadRef> {
        let bad = || BadRef(reference.to_owned());
        let (name, version) = match reference.split_once('@') {
            Some((name, digest)) if is_digest(digest) => (name, Version::Digest(digest.to_owned())),
            Some(_) => return Err(bad()),
            None => match reference.rsplit_once(':') {
                // A colon after the last slash is a tag; before it, a registry port.
                Some((name, tag)) if !tag.contains('/') => (name, Version::Tag(tag.to_owned())),
                _ => (reference, Version::Tag("latest".to_owned())),
            },
        };
        if let Version::Tag(tag) = &version
            && !is_tag(tag)
        {
            return Err(bad());
        }
        let (registry, repository) = match name.split_once('/') {
            Some((first, rest))
                if first.contains('.') || first.contains(':') || first == "localhost" =>
            {
                (first.to_owned(), rest.to_owned())
            }
            Some(_) => (DOCKER_HUB.to_owned(), name.to_owned()),
            None => (DOCKER_HUB.to_owned(), format!("library/{name}")),
        };
        if repository.is_empty() || !repository.split('/').all(is_path_component) {
            return Err(bad());
        }
        let registry = if registry == DOCKER_HUB {
            DOCKER_HUB_API.to_owned()
        } else {
            registry
        };
        Ok(ImageRef {
            registry,
            repository,
            version,
        })
    }
}

impl fmt::Display for ImageRef {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match &self.version {
            Version::Tag(tag) => write!(f, "{}/{}:{tag}", self.registry, self.repository),
            Version::Digest(digest) => write!(f, "{}/{}@{digest}", self.registry, self.repository),
        }
    }
}

fn is_digest(digest: &str) -> bool {
    digest
        .strip_prefix("sha256:")
        .is_some_and(|hex| hex.len() == 64 && hex.bytes().all(|b| b.is_ascii_hexdigit()))
}

fn is_tag(tag: &str) -> bool {
    (1..=128).contains(&tag.len())
        && tag
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"._-".contains(&b))
        && !tag.starts_with(['.', '-'])
}

fn is_path_component(part: &str) -> bool {
    !part.is_empty()
        && part
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b"._-".contains(&b))
        && part
            .bytes()
            .next()
            .is_some_and(|b| b.is_ascii_alphanumeric())
}

/// The CPU this sandbox's VMs run, as OCI names it.
pub fn host_architecture() -> &'static str {
    match std::env::consts::ARCH {
        "aarch64" => "arm64",
        "x86_64" => "amd64",
        other => other,
    }
}

/// An image index (or Docker manifest list): one manifest per platform.
#[derive(Debug, Deserialize)]
pub struct Index {
    pub manifests: Vec<IndexEntry>,
}

#[derive(Debug, Deserialize)]
pub struct IndexEntry {
    pub digest: String,
    pub platform: Option<Platform>,
}

#[derive(Debug, Deserialize)]
pub struct Platform {
    pub architecture: String,
    pub os: String,
    pub variant: Option<String>,
}

impl Index {
    /// The Linux build for `architecture`; attestation entries (`unknown/unknown`) never match.
    /// For arm64 a `v8` variant or none is taken over older ones.
    pub fn linux_manifest(&self, architecture: &str) -> Option<&str> {
        self.manifests
            .iter()
            .filter(|entry| {
                entry
                    .platform
                    .as_ref()
                    .is_some_and(|p| p.os == "linux" && p.architecture == architecture)
            })
            .min_by_key(
                |entry| match entry.platform.as_ref().and_then(|p| p.variant.as_deref()) {
                    None | Some("v8") => 0,
                    Some(_) => 1,
                },
            )
            .map(|entry| entry.digest.as_str())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tag(registry: &str, repository: &str, tag: &str) -> ImageRef {
        ImageRef {
            registry: registry.into(),
            repository: repository.into(),
            version: Version::Tag(tag.into()),
        }
    }

    #[test]
    fn docker_hub_short_names_expand_like_docker() {
        assert_eq!(
            ImageRef::parse("python:3.13-slim"),
            Ok(tag("registry-1.docker.io", "library/python", "3.13-slim"))
        );
        assert_eq!(
            ImageRef::parse("gcc"),
            Ok(tag("registry-1.docker.io", "library/gcc", "latest"))
        );
        assert_eq!(
            ImageRef::parse("rustlang/rust:nightly"),
            Ok(tag("registry-1.docker.io", "rustlang/rust", "nightly"))
        );
        assert_eq!(
            ImageRef::parse("docker.io/library/node:22"),
            Ok(tag("registry-1.docker.io", "library/node", "22"))
        );
    }

    #[test]
    fn other_registries_ports_and_digests() {
        assert_eq!(
            ImageRef::parse("ghcr.io/owner/tool:1.2"),
            Ok(tag("ghcr.io", "owner/tool", "1.2"))
        );
        assert_eq!(
            ImageRef::parse("localhost:5000/thing"),
            Ok(tag("localhost:5000", "thing", "latest"))
        );
        let digest = format!("sha256:{}", "a".repeat(64));
        assert_eq!(
            ImageRef::parse(&format!("ghcr.io/owner/tool@{digest}")),
            Ok(ImageRef {
                registry: "ghcr.io".into(),
                repository: "owner/tool".into(),
                version: Version::Digest(digest)
            })
        );
    }

    #[test]
    fn malformed_references_are_refused() {
        for reference in [
            "",
            "Python",
            "python:",
            "python@sha256:abc",
            "a//b",
            "python:bad tag",
            "-x",
        ] {
            assert!(ImageRef::parse(reference).is_err(), "{reference:?}");
        }
    }

    #[test]
    fn the_index_gives_the_linux_build_for_this_cpu_and_skips_attestations() {
        let index: Index = serde_json::from_str(
            r#"{"manifests":[
                {"digest":"sha256:amd","platform":{"architecture":"amd64","os":"linux"}},
                {"digest":"sha256:v7","platform":{"architecture":"arm64","os":"linux","variant":"v7"}},
                {"digest":"sha256:arm","platform":{"architecture":"arm64","os":"linux","variant":"v8"}},
                {"digest":"sha256:att","platform":{"architecture":"unknown","os":"unknown"}},
                {"digest":"sha256:win","platform":{"architecture":"amd64","os":"windows"}}
            ]}"#,
        )
        .unwrap();
        assert_eq!(index.linux_manifest("arm64"), Some("sha256:arm"));
        assert_eq!(index.linux_manifest("amd64"), Some("sha256:amd"));
        assert_eq!(index.linux_manifest("riscv64"), None);
    }
}

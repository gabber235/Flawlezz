//! Fetching images from an OCI registry: manifests and blobs over the distribution API, with
//! the anonymous bearer token Docker Hub and GitHub's registry hand out for public images.

use crate::image::ImageRef;
use std::io::Read;

/// Media types this sandbox understands for image indexes: one manifest per platform.
pub const INDEX_TYPES: [&str; 2] = [
    "application/vnd.oci.image.index.v1+json",
    "application/vnd.docker.distribution.manifest.list.v2+json",
];
/// Media types this sandbox understands for single image manifests.
pub const MANIFEST_TYPES: [&str; 2] = [
    "application/vnd.oci.image.manifest.v1+json",
    "application/vnd.docker.distribution.manifest.v2+json",
];

#[derive(Debug)]
pub enum RegistryError {
    /// The image or tag does not exist, or is private.
    NotFound(String),
    /// The registry could not be reached; offline, for example.
    Unreachable(String),
    Protocol(String),
}

impl std::fmt::Display for RegistryError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            RegistryError::NotFound(what) => write!(f, "{what} was not found"),
            RegistryError::Unreachable(why) => {
                write!(f, "the image registry could not be reached: {why}")
            }
            RegistryError::Protocol(why) => {
                write!(f, "the image registry answered unexpectedly: {why}")
            }
        }
    }
}

impl std::error::Error for RegistryError {}

/// Where images come from. The store depends on this, not on HTTP, so it is tested offline.
pub trait Registry {
    /// A manifest or index by tag or digest: its media type and bytes.
    fn manifest(
        &self,
        image: &ImageRef,
        reference: &str,
    ) -> Result<(String, Vec<u8>), RegistryError>;
    /// A blob (config or layer) by digest, streamed.
    fn blob(&self, image: &ImageRef, digest: &str) -> Result<Box<dyn Read>, RegistryError>;
}

/// A registry over HTTPS, anonymous: public images only.
pub struct HttpRegistry {
    agent: ureq::Agent,
}

impl Default for HttpRegistry {
    fn default() -> Self {
        let config = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .user_agent("flawlezz-sandbox")
            .build();
        HttpRegistry {
            agent: config.into(),
        }
    }
}

impl HttpRegistry {
    fn get(
        &self,
        image: &ImageRef,
        path: &str,
        accept: &str,
    ) -> Result<ureq::http::Response<ureq::Body>, RegistryError> {
        let url = format!("https://{}/v2/{}/{path}", image.registry, image.repository);
        let send = |token: Option<&str>| {
            let mut request = self.agent.get(&url).header("Accept", accept);
            if let Some(token) = token {
                request = request.header("Authorization", &format!("Bearer {token}"));
            }
            request
                .call()
                .map_err(|error| RegistryError::Unreachable(error.to_string()))
        };
        let mut response = send(None)?;
        if response.status() == 401 {
            let challenge = response
                .headers()
                .get("www-authenticate")
                .and_then(|value| value.to_str().ok())
                .unwrap_or_default()
                .to_owned();
            let token = self.token(&challenge, image)?;
            response = send(Some(&token))?;
        }
        match response.status().as_u16() {
            200 => Ok(response),
            401 | 403 | 404 => Err(RegistryError::NotFound(image.to_string())),
            status => Err(RegistryError::Protocol(format!(
                "status {status} for {url}"
            ))),
        }
    }

    /// An anonymous pull token from the realm named in a `Bearer realm=...,service=...` challenge.
    fn token(&self, challenge: &str, image: &ImageRef) -> Result<String, RegistryError> {
        let field = |name: &str| {
            challenge.split(',').find_map(|part| {
                part.trim()
                    .trim_start_matches("Bearer ")
                    .strip_prefix(&format!("{name}="))
                    .map(|v| v.trim_matches('"').to_owned())
            })
        };
        let realm = field("realm")
            .ok_or_else(|| RegistryError::Protocol(format!("no token realm in {challenge:?}")))?;
        let mut request = self
            .agent
            .get(&realm)
            .query("scope", format!("repository:{}:pull", image.repository));
        if let Some(service) = field("service") {
            request = request.query("service", service);
        }
        let mut response = request
            .call()
            .map_err(|error| RegistryError::Unreachable(error.to_string()))?;
        if response.status() != 200 {
            return Err(RegistryError::NotFound(image.to_string()));
        }
        let body: serde_json::Value = response
            .body_mut()
            .read_json()
            .map_err(|error| RegistryError::Protocol(error.to_string()))?;
        body.get("token")
            .or_else(|| body.get("access_token"))
            .and_then(|t| t.as_str())
            .map(str::to_owned)
            .ok_or_else(|| RegistryError::Protocol("the token answer had no token".into()))
    }
}

impl Registry for HttpRegistry {
    fn manifest(
        &self,
        image: &ImageRef,
        reference: &str,
    ) -> Result<(String, Vec<u8>), RegistryError> {
        let accept = [INDEX_TYPES, MANIFEST_TYPES].concat().join(", ");
        let mut response = self.get(image, &format!("manifests/{reference}"), &accept)?;
        let media_type = response
            .headers()
            .get("content-type")
            .and_then(|v| v.to_str().ok())
            .unwrap_or_default()
            .to_owned();
        let body = response
            .body_mut()
            .with_config()
            .limit(4 * 1024 * 1024)
            .read_to_vec()
            .map_err(|error| RegistryError::Unreachable(error.to_string()))?;
        Ok((media_type, body))
    }

    fn blob(&self, image: &ImageRef, digest: &str) -> Result<Box<dyn Read>, RegistryError> {
        let response = self.get(image, &format!("blobs/{digest}"), "*/*")?;
        Ok(Box::new(response.into_body().into_reader()))
    }
}

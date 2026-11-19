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

/// The most bytes a manifest or index may have; real ones are a few kilobytes.
const MANIFEST_LIMIT: u64 = 4 * 1024 * 1024;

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
#[derive(Debug)]
pub struct HttpRegistry {
    agent: ureq::Agent,
    /// Always `https` for real registries; the tests serve plain HTTP on a local port.
    scheme: &'static str,
}

impl Default for HttpRegistry {
    fn default() -> Self {
        let config = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .user_agent("flawlezz-sandbox")
            .build();
        HttpRegistry {
            agent: config.into(),
            scheme: "https",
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
        let url = format!(
            "{}://{}/v2/{}/{path}",
            self.scheme, image.registry, image.repository
        );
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
            .limit(MANIFEST_LIMIT)
            .read_to_vec()
            .map_err(|error| {
                if matches!(error, ureq::Error::BodyExceedsLimit(_)) {
                    // The registry answered, with more than any manifest holds.
                    RegistryError::Protocol(error.to_string())
                } else {
                    RegistryError::Unreachable(error.to_string())
                }
            })?;
        Ok((media_type, body))
    }

    fn blob(&self, image: &ImageRef, digest: &str) -> Result<Box<dyn Read>, RegistryError> {
        let response = self.get(image, &format!("blobs/{digest}"), "*/*")?;
        Ok(Box::new(response.into_body().into_reader()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::image::Version;
    use std::io::{BufRead as _, BufReader, Write as _};
    use std::net::TcpListener;
    use std::sync::{Arc, Mutex};

    /// A request as the test server saw it.
    #[derive(Debug, Clone)]
    struct Seen {
        /// The path and query, as sent.
        target: String,
        headers: Vec<(String, String)>,
    }

    impl Seen {
        fn path(&self) -> &str {
            self.target.split('?').next().unwrap_or_default()
        }

        fn header(&self, name: &str) -> Option<&str> {
            self.headers
                .iter()
                .find(|(key, _)| key.eq_ignore_ascii_case(name))
                .map(|(_, value)| value.as_str())
        }

        /// A query parameter, percent decoded.
        fn query(&self, name: &str) -> Option<String> {
            let (_, query) = self.target.split_once('?')?;
            query.split('&').find_map(|pair| {
                let (key, value) = pair.split_once('=')?;
                (key == name).then(|| decode(value))
            })
        }
    }

    fn decode(text: &str) -> String {
        let mut bytes = Vec::new();
        let mut rest = text.as_bytes();
        while let Some((&first, tail)) = rest.split_first() {
            match (first, tail) {
                (b'%', [high, low, after @ ..]) => {
                    let hex = std::str::from_utf8(&[*high, *low]).unwrap().to_owned();
                    bytes.push(u8::from_str_radix(&hex, 16).unwrap());
                    rest = after;
                }
                (b'+', _) => {
                    bytes.push(b' ');
                    rest = tail;
                }
                _ => {
                    bytes.push(first);
                    rest = tail;
                }
            }
        }
        String::from_utf8(bytes).unwrap()
    }

    /// A registry on a local port that answers each request with whatever raw bytes the
    /// handler gives, then closes the connection. The handler gets the request and the
    /// server's base URL, for token realms and redirects.
    struct Server {
        address: String,
        seen: Arc<Mutex<Vec<Seen>>>,
    }

    impl Server {
        fn start(handler: impl Fn(&Seen, &str) -> Vec<u8> + Send + 'static) -> Server {
            let listener = TcpListener::bind("127.0.0.1:0").unwrap();
            let address = listener.local_addr().unwrap().to_string();
            let base = format!("http://{address}");
            let seen = Arc::new(Mutex::new(Vec::new()));
            let log = Arc::clone(&seen);
            std::thread::spawn(move || {
                for stream in listener.incoming() {
                    let Ok(mut stream) = stream else { continue };
                    let mut reader = BufReader::new(stream.try_clone().unwrap());
                    let mut line = String::new();
                    if reader.read_line(&mut line).is_err() {
                        continue;
                    }
                    let target = line.split(' ').nth(1).unwrap_or_default().to_owned();
                    let mut headers = Vec::new();
                    loop {
                        line.clear();
                        if reader.read_line(&mut line).is_err() || line.trim().is_empty() {
                            break;
                        }
                        if let Some((key, value)) = line.trim_end().split_once(':') {
                            headers.push((key.to_owned(), value.trim().to_owned()));
                        }
                    }
                    let request = Seen { target, headers };
                    log.lock().unwrap().push(request.clone());
                    // The client may hang up first, as on a body over its limit.
                    if stream.write_all(&handler(&request, &base)).is_err() {
                        continue;
                    }
                }
            });
            Server { address, seen }
        }

        fn seen(&self) -> Vec<Seen> {
            self.seen.lock().unwrap().clone()
        }

        fn image(&self) -> ImageRef {
            ImageRef {
                registry: self.address.clone(),
                repository: "library/python".into(),
                version: Version::Tag("3".into()),
            }
        }
    }

    fn respond(status: u16, headers: &[(&str, &str)], body: &[u8]) -> Vec<u8> {
        let mut head = format!(
            "HTTP/1.1 {status} Status\r\nContent-Length: {}\r\nConnection: close\r\n",
            body.len()
        );
        for (key, value) in headers {
            head.push_str(key);
            head.push_str(": ");
            head.push_str(value);
            head.push_str("\r\n");
        }
        head.push_str("\r\n");
        let mut bytes = head.into_bytes();
        bytes.extend_from_slice(body);
        bytes
    }

    fn registry() -> HttpRegistry {
        HttpRegistry {
            scheme: "http",
            ..HttpRegistry::default()
        }
    }

    const MANIFEST: &str = "application/vnd.oci.image.manifest.v1+json";

    /// A registry that wants an anonymous token, `abc`, for everything under `/v2/`, and
    /// answers authorized requests with `serve`.
    fn behind_token(
        serve: impl Fn(&Seen, &str) -> Vec<u8> + Send + 'static,
    ) -> impl Fn(&Seen, &str) -> Vec<u8> + Send + 'static {
        move |request, base| {
            if request.path() == "/token" {
                return respond(200, &[], br#"{"token":"abc"}"#);
            }
            if request.path().starts_with("/v2/") && request.header("authorization").is_none() {
                let challenge = format!(
                    r#"Bearer realm="{base}/token",service="registry.test",scope="repository:library/python:pull""#
                );
                return respond(401, &[("WWW-Authenticate", &challenge)], b"");
            }
            serve(request, base)
        }
    }

    #[test]
    fn a_manifest_comes_back_with_its_media_type_asking_for_every_known_type() {
        let server = Server::start(|_, _| respond(200, &[("Content-Type", MANIFEST)], b"{}"));
        let (media_type, body) = registry().manifest(&server.image(), "3").unwrap();
        assert_eq!(media_type, MANIFEST);
        assert_eq!(body, b"{}");

        let seen = server.seen();
        assert_eq!(seen.len(), 1);
        assert_eq!(seen[0].path(), "/v2/library/python/manifests/3");
        let accept = seen[0].header("accept").unwrap();
        for media_type in [INDEX_TYPES, MANIFEST_TYPES].concat() {
            assert!(accept.contains(media_type), "{accept}");
        }
        assert_eq!(seen[0].header("user-agent"), Some("flawlezz-sandbox"));
    }

    #[test]
    fn a_media_type_the_sandbox_does_not_know_comes_back_as_sent() {
        let server = Server::start(|_, _| {
            respond(
                200,
                &[("Content-Type", "text/plain; charset=utf-8")],
                b"hello",
            )
        });
        let (media_type, body) = registry().manifest(&server.image(), "3").unwrap();
        assert_eq!(media_type, "text/plain; charset=utf-8");
        assert_eq!(body, b"hello");

        let server = Server::start(|_, _| respond(200, &[], b"{}"));
        let (media_type, _) = registry().manifest(&server.image(), "3").unwrap();
        assert_eq!(media_type, "");
    }

    #[test]
    fn an_anonymous_token_is_fetched_from_the_challenge_realm_and_sent_back() {
        let server = Server::start(behind_token(|request, _| {
            if request.header("authorization") == Some("Bearer abc") {
                respond(200, &[("Content-Type", MANIFEST)], b"{}")
            } else {
                respond(401, &[], b"")
            }
        }));
        let (media_type, _) = registry().manifest(&server.image(), "3").unwrap();
        assert_eq!(media_type, MANIFEST);

        let seen = server.seen();
        let paths: Vec<&str> = seen.iter().map(Seen::path).collect();
        assert_eq!(
            paths,
            [
                "/v2/library/python/manifests/3",
                "/token",
                "/v2/library/python/manifests/3"
            ]
        );
        assert_eq!(seen[0].header("authorization"), None);
        assert_eq!(
            seen[1].query("scope").as_deref(),
            Some("repository:library/python:pull")
        );
        assert_eq!(seen[1].query("service").as_deref(), Some("registry.test"));
        assert_eq!(seen[1].header("authorization"), None);
        assert_eq!(seen[2].header("authorization"), Some("Bearer abc"));
    }

    #[test]
    fn a_token_answer_may_use_access_token_and_a_challenge_may_list_the_realm_last() {
        let server = Server::start(|request, base| match request.path() {
            "/auth" => respond(200, &[], br#"{"access_token":"xyz"}"#),
            _ if request.header("authorization") == Some("Bearer xyz") => respond(200, &[], b"{}"),
            _ => {
                let challenge = format!(r#"Bearer service="ghcr", realm="{base}/auth""#);
                respond(401, &[("WWW-Authenticate", &challenge)], b"")
            }
        });
        registry().manifest(&server.image(), "3").unwrap();
        let seen = server.seen();
        assert_eq!(seen[1].query("service").as_deref(), Some("ghcr"));
        assert_eq!(seen[2].header("authorization"), Some("Bearer xyz"));
    }

    #[test]
    fn a_challenge_without_a_service_asks_for_the_token_without_one() {
        let server = Server::start(|request, base| match request.path() {
            "/auth" => respond(200, &[], br#"{"token":"t"}"#),
            _ if request.header("authorization").is_some() => respond(200, &[], b"{}"),
            _ => {
                let challenge = format!(r#"Bearer realm="{base}/auth""#);
                respond(401, &[("WWW-Authenticate", &challenge)], b"")
            }
        });
        registry().manifest(&server.image(), "3").unwrap();
        assert_eq!(server.seen()[1].query("service"), None);
    }

    #[test]
    fn a_refused_token_means_the_image_is_private_or_missing() {
        let server = Server::start(|request, base| {
            if request.path() == "/token" {
                return respond(401, &[], b"");
            }
            let challenge = format!(r#"Bearer realm="{base}/token""#);
            respond(401, &[("WWW-Authenticate", &challenge)], b"")
        });
        let error = registry().manifest(&server.image(), "3").unwrap_err();
        assert!(matches!(error, RegistryError::NotFound(_)), "{error:?}");
    }

    #[test]
    fn a_registry_that_still_refuses_with_a_token_means_not_found() {
        let server = Server::start(behind_token(|_, _| respond(403, &[], b"")));
        let error = registry().manifest(&server.image(), "3").unwrap_err();
        assert!(matches!(error, RegistryError::NotFound(_)), "{error:?}");

        let server = Server::start(|request, base| {
            if request.path() == "/token" {
                return respond(200, &[], br#"{"token":"abc"}"#);
            }
            let challenge = format!(r#"Bearer realm="{base}/token""#);
            respond(401, &[("WWW-Authenticate", &challenge)], b"")
        });
        let error = registry().manifest(&server.image(), "3").unwrap_err();
        assert!(matches!(error, RegistryError::NotFound(_)), "{error:?}");
        // One token, one retry: a registry that keeps refusing is not asked forever.
        assert_eq!(server.seen().len(), 3);
    }

    #[test]
    fn a_broken_challenge_or_token_answer_is_a_protocol_error() {
        let cases: [(&str, &[u8]); 4] = [
            ("", br#"{"token":"abc"}"#),
            (r#"Bearer service="x""#, br#"{"token":"abc"}"#),
            ("Bearer realm=\"{base}/token\"", b"{}"),
            ("Bearer realm=\"{base}/token\"", b"not json"),
        ];
        for (challenge, answer) in cases {
            let server = Server::start(move |request, base| {
                if request.path() == "/token" {
                    return respond(200, &[], answer);
                }
                let challenge = challenge.replace("{base}", base);
                let headers: &[(&str, &str)] = if challenge.is_empty() {
                    &[]
                } else {
                    &[("WWW-Authenticate", &challenge)]
                };
                respond(401, headers, b"")
            });
            let error = registry().manifest(&server.image(), "3").unwrap_err();
            assert!(
                matches!(error, RegistryError::Protocol(_)),
                "{challenge:?}: {error:?}"
            );
        }
    }

    #[test]
    fn missing_images_and_server_errors_are_told_apart() {
        for (status, not_found) in [(404, true), (403, true), (500, false), (429, false)] {
            let server = Server::start(move |_, _| respond(status, &[], b"nope"));
            let error = registry().manifest(&server.image(), "3").unwrap_err();
            match error {
                RegistryError::NotFound(what) => {
                    assert!(not_found, "{status}");
                    assert_eq!(what, format!("{}/library/python:3", server.address));
                }
                RegistryError::Protocol(why) => {
                    assert!(!not_found, "{status}");
                    assert!(why.contains(&status.to_string()), "{why}");
                }
                RegistryError::Unreachable(why) => panic!("{status}: unreachable: {why}"),
            }
            assert!(registry().blob(&server.image(), "sha256:x").is_err());
        }
    }

    #[test]
    fn a_registry_that_is_not_there_is_unreachable() {
        let address = TcpListener::bind("127.0.0.1:0")
            .unwrap()
            .local_addr()
            .unwrap();
        let image = ImageRef {
            registry: address.to_string(),
            repository: "library/python".into(),
            version: Version::Tag("3".into()),
        };
        let error = registry().manifest(&image, "3").unwrap_err();
        assert!(matches!(error, RegistryError::Unreachable(_)), "{error:?}");
        assert!(matches!(
            registry().blob(&image, "sha256:x"),
            Err(RegistryError::Unreachable(_))
        ));
    }

    #[test]
    fn a_blob_follows_its_redirect_without_taking_the_token_along() {
        let server = Server::start(behind_token(|request, _| match request.path() {
            "/v2/library/python/blobs/sha256:layer" => {
                respond(307, &[("Location", "/cdn/layer?signed=1")], b"")
            }
            "/cdn/layer" => respond(200, &[], b"layer bytes"),
            _ => respond(404, &[], b""),
        }));
        let mut bytes = Vec::new();
        registry()
            .blob(&server.image(), "sha256:layer")
            .unwrap()
            .read_to_end(&mut bytes)
            .unwrap();
        assert_eq!(bytes, b"layer bytes");

        let seen = server.seen();
        let cdn = seen.iter().find(|r| r.path() == "/cdn/layer").unwrap();
        // A signed storage URL refuses a request that carries a registry token as well.
        assert_eq!(cdn.header("authorization"), None);
        assert_eq!(cdn.query("signed").as_deref(), Some("1"));
        assert_eq!(seen.last().unwrap().path(), "/cdn/layer");
    }

    #[test]
    fn a_redirect_loop_ends_in_an_error() {
        let server =
            Server::start(|request, _| respond(302, &[("Location", request.target.as_str())], b""));
        assert!(registry().blob(&server.image(), "sha256:x").is_err());
        assert!(server.seen().len() < 50);
    }

    #[test]
    fn a_body_cut_short_is_an_error_not_a_short_read() {
        let cut = |_: &Seen, _: &str| {
            b"HTTP/1.1 200 OK\r\nContent-Length: 100\r\nConnection: close\r\n\r\nonly ten b"
                .to_vec()
        };
        let server = Server::start(cut);
        let error = registry().manifest(&server.image(), "3").unwrap_err();
        assert!(matches!(error, RegistryError::Unreachable(_)), "{error:?}");

        let server = Server::start(cut);
        let mut bytes = Vec::new();
        registry()
            .blob(&server.image(), "sha256:x")
            .unwrap()
            .read_to_end(&mut bytes)
            .expect_err("a blob cut short is an error");
    }

    fn limit() -> usize {
        usize::try_from(MANIFEST_LIMIT).unwrap()
    }

    #[test]
    fn a_manifest_just_under_the_limit_is_read_whole() {
        // ureq refuses a body of exactly the limit, so the largest one read is a byte less.
        let server = Server::start(|_, _| respond(200, &[], &vec![b' '; limit() - 1]));
        let (_, body) = registry().manifest(&server.image(), "3").unwrap();
        assert_eq!(body.len(), limit() - 1);
    }

    #[test]
    fn a_manifest_over_the_limit_is_refused_as_unexpected_not_as_offline() {
        let server = Server::start(|_, _| respond(200, &[], &vec![b' '; limit() + 1]));
        let error = registry().manifest(&server.image(), "3").unwrap_err();
        assert!(matches!(error, RegistryError::Protocol(_)), "{error:?}");
    }

    /// A gzipped layer holding one file.
    fn layer(path: &str, contents: &str) -> Vec<u8> {
        let mut builder = tar::Builder::new(Vec::new());
        let mut header = tar::Header::new_gnu();
        header.set_size(contents.len() as u64);
        header.set_mode(0o644);
        builder
            .append_data(&mut header, path, contents.as_bytes())
            .unwrap();
        let mut gz = flate2::write::GzEncoder::new(Vec::new(), flate2::Compression::fast());
        gz.write_all(&builder.into_inner().unwrap()).unwrap();
        gz.finish().unwrap()
    }

    fn digest(bytes: &[u8]) -> String {
        use sha2::Digest as _;
        format!("sha256:{:x}", sha2::Sha256::digest(bytes))
    }

    /// A registry behind a token with `python:3` as an index (served as plain JSON) for this
    /// CPU, whose blobs redirect to storage. `layer_bytes` is what storage serves for the layer.
    fn python_registry(layer_bytes: impl Fn(Vec<u8>) -> Vec<u8> + Send + 'static) -> Server {
        let config = br#"{"config":{"Env":["PATH=/usr/bin"]}}"#.to_vec();
        let layer = layer("hello.txt", "hi");
        let manifest = serde_json::to_vec(&serde_json::json!({
            "config": { "digest": digest(&config) },
            "layers": [ { "mediaType": "application/vnd.oci.image.layer.v1.tar+gzip", "digest": digest(&layer) } ]
        }))
        .unwrap();
        let index = serde_json::to_vec(&serde_json::json!({ "manifests": [
            { "digest": digest(&manifest), "platform": { "architecture": crate::image::host_architecture(), "os": "linux" } }
        ] }))
        .unwrap();
        let blobs = [
            (digest(&config), config),
            (digest(&layer), layer_bytes(layer.clone())),
        ];
        let manifest_digest = digest(&manifest);
        Server::start(behind_token(move |request, _| {
            let path = request.path();
            if path == "/v2/library/python/manifests/3" {
                return respond(200, &[("Content-Type", "application/json")], &index);
            }
            if path == format!("/v2/library/python/manifests/{manifest_digest}") {
                return respond(200, &[("Content-Type", MANIFEST)], &manifest);
            }
            if let Some(wanted) = path.strip_prefix("/v2/library/python/blobs/") {
                return respond(307, &[("Location", &format!("/storage/{wanted}"))], b"");
            }
            if let Some(wanted) = path.strip_prefix("/storage/") {
                let found = blobs.iter().find(|(d, _)| d == wanted);
                return found.map_or_else(
                    || respond(404, &[], b""),
                    |(_, bytes)| respond(200, &[], bytes),
                );
            }
            respond(404, &[], b"")
        }))
    }

    #[test]
    fn the_store_pulls_an_image_through_tokens_redirects_and_a_loose_media_type() {
        let server = python_registry(|layer| layer);
        let dir = tempfile::tempdir().unwrap();
        let store = crate::store::Store::new(dir.path());
        let image = store
            .image(&format!("{}/library/python:3", server.address), &registry())
            .unwrap();
        assert_eq!(
            std::fs::read_to_string(image.root.join("hello.txt")).unwrap(),
            "hi"
        );
        assert_eq!(image.config.env, ["PATH=/usr/bin"]);
    }

    #[test]
    fn the_store_refuses_a_layer_storage_altered_and_keeps_nothing() {
        let server = python_registry(|_| layer("hello.txt", "tampered"));
        let dir = tempfile::tempdir().unwrap();
        let store = crate::store::Store::new(dir.path());
        store
            .image(&format!("{}/library/python:3", server.address), &registry())
            .expect_err("the layer does not match its digest");
        assert_eq!(
            std::fs::read_dir(dir.path().join("images"))
                .unwrap()
                .count(),
            0
        );
        assert!(!dir.path().join("refs").exists());
    }

    #[test]
    fn the_store_refuses_a_layer_storage_cut_short() {
        let server = python_registry(|layer| layer[..layer.len() / 2].to_vec());
        let dir = tempfile::tempdir().unwrap();
        crate::store::Store::new(dir.path())
            .image(&format!("{}/library/python:3", server.address), &registry())
            .expect_err("half a layer is refused");
        assert!(!dir.path().join("refs").exists());
    }
}

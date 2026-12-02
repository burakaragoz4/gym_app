//! Verification of Firebase Authentication ID tokens.
//!
//! A token is accepted only if it is signed with one of Google's current
//! `securetoken` keys, is issued for our Firebase project, has not expired and
//! names a user. See
//! <https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library>.

use std::{
    sync::Arc,
    time::{Duration, Instant},
};

use async_trait::async_trait;
use jsonwebtoken::{Algorithm, DecodingKey, Validation, decode, decode_header, jwk::JwkSet};
use serde::Deserialize;
use tokio::sync::RwLock;

const JWKS_URL: &str =
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";
/// Used when Google's response carries no usable `Cache-Control: max-age`.
const DEFAULT_KEY_LIFETIME: Duration = Duration::from_secs(60 * 60);
/// Refetching for an unknown key id happens at most this often, so garbage
/// tokens cannot make us hammer Google.
const MIN_REFRESH_INTERVAL: Duration = Duration::from_secs(60);
/// Tolerated clock difference with Google, in seconds.
const LEEWAY_SECONDS: u64 = 60;

/// Who a valid token belongs to.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Identity {
    /// Firebase user id.
    pub uid: String,
    pub email: Option<String>,
}

#[derive(Debug)]
pub enum VerifyError {
    /// The token is malformed, forged, expired or for another project.
    Invalid,
    /// Google's signing keys could not be fetched.
    KeysUnavailable,
}

#[async_trait]
pub trait TokenVerifier: Send + Sync {
    async fn verify(&self, token: &str) -> Result<Identity, VerifyError>;
}

#[derive(Deserialize)]
struct Claims {
    sub: String,
    #[serde(default)]
    email: Option<String>,
    auth_time: i64,
}

struct CachedKeys {
    keys: JwkSet,
    expires_at: Instant,
    fetched_at: Instant,
}

pub struct FirebaseVerifier {
    project_id: String,
    http: reqwest::Client,
    cache: RwLock<Option<CachedKeys>>,
}

impl FirebaseVerifier {
    pub fn new(project_id: String) -> Arc<Self> {
        let http = reqwest::Client::builder()
            .timeout(Duration::from_secs(10))
            .build()
            .expect("HTTP client configuration is static and valid");
        Arc::new(Self {
            project_id,
            http,
            cache: RwLock::new(None),
        })
    }

    /// A verifier with fixed keys that never fetches; for tests.
    #[cfg(test)]
    pub fn with_keys(project_id: &str, keys: JwkSet) -> Self {
        let now = Instant::now();
        Self {
            project_id: project_id.to_owned(),
            http: reqwest::Client::new(),
            cache: RwLock::new(Some(CachedKeys {
                keys,
                expires_at: now + Duration::from_secs(3600),
                fetched_at: now,
            })),
        }
    }

    async fn fetch_keys(&self) -> Result<CachedKeys, VerifyError> {
        let response = self
            .http
            .get(JWKS_URL)
            .send()
            .await
            .and_then(reqwest::Response::error_for_status)
            .map_err(|error| {
                tracing::error!(%error, "fetching Firebase signing keys failed");
                VerifyError::KeysUnavailable
            })?;
        let lifetime = response
            .headers()
            .get(reqwest::header::CACHE_CONTROL)
            .and_then(|value| value.to_str().ok())
            .and_then(max_age)
            .unwrap_or(DEFAULT_KEY_LIFETIME);
        let keys = response.json::<JwkSet>().await.map_err(|error| {
            tracing::error!(%error, "Firebase signing keys were not valid JSON");
            VerifyError::KeysUnavailable
        })?;
        let now = Instant::now();
        Ok(CachedKeys {
            keys,
            expires_at: now + lifetime,
            fetched_at: now,
        })
    }

    /// The decoding key for `kid`, refreshing the cached set when it has
    /// expired or (rate-limited) when the key id is unknown.
    async fn key_for(&self, kid: &str) -> Result<DecodingKey, VerifyError> {
        {
            let cache = self.cache.read().await;
            if let Some(cached) = cache.as_ref() {
                let fresh = Instant::now() < cached.expires_at;
                if let Some(jwk) = cached.keys.find(kid).filter(|_| fresh) {
                    return DecodingKey::from_jwk(jwk).map_err(|_| VerifyError::Invalid);
                }
                if fresh && cached.fetched_at.elapsed() < MIN_REFRESH_INTERVAL {
                    return Err(VerifyError::Invalid);
                }
            }
        }

        let mut cache = self.cache.write().await;
        // Another request may have refreshed while we waited for the lock.
        let stale = cache.as_ref().is_none_or(|cached| {
            Instant::now() >= cached.expires_at
                || (cached.keys.find(kid).is_none()
                    && cached.fetched_at.elapsed() >= MIN_REFRESH_INTERVAL)
        });
        if stale {
            *cache = Some(self.fetch_keys().await?);
        }
        let jwk = cache
            .as_ref()
            .and_then(|cached| cached.keys.find(kid))
            .ok_or(VerifyError::Invalid)?;
        DecodingKey::from_jwk(jwk).map_err(|_| VerifyError::Invalid)
    }
}

/// Parses the `max-age` directive of a `Cache-Control` header.
fn max_age(header: &str) -> Option<Duration> {
    header.split(',').find_map(|directive| {
        directive
            .trim()
            .strip_prefix("max-age=")
            .and_then(|seconds| seconds.parse().ok())
            .map(Duration::from_secs)
    })
}

#[async_trait]
impl TokenVerifier for FirebaseVerifier {
    async fn verify(&self, token: &str) -> Result<Identity, VerifyError> {
        let header = decode_header(token).map_err(|_| VerifyError::Invalid)?;
        if header.alg != Algorithm::RS256 {
            return Err(VerifyError::Invalid);
        }
        let kid = header.kid.ok_or(VerifyError::Invalid)?;
        let key = self.key_for(&kid).await?;

        let mut validation = Validation::new(Algorithm::RS256);
        validation.set_audience(&[&self.project_id]);
        validation.set_issuer(&[format!(
            "https://securetoken.google.com/{}",
            self.project_id
        )]);
        validation.set_required_spec_claims(&["exp", "iat", "aud", "iss", "sub"]);
        validation.leeway = LEEWAY_SECONDS;

        let claims = decode::<Claims>(token, &key, &validation)
            .map_err(|_| VerifyError::Invalid)?
            .claims;
        let now = chrono::Utc::now().timestamp();
        let leeway = i64::try_from(LEEWAY_SECONDS).unwrap_or(0);
        if claims.sub.is_empty() || claims.sub.len() > 128 || claims.auth_time > now + leeway {
            return Err(VerifyError::Invalid);
        }
        Ok(Identity {
            uid: claims.sub,
            email: claims.email,
        })
    }
}

#[cfg(test)]
mod tests {
    use jsonwebtoken::{EncodingKey, Header, encode};
    use serde_json::json;

    use super::*;

    // Throwaway 2048-bit key generated for these tests only.
    const PRIVATE_KEY: &str = include_str!("../tests/fixtures/test_rsa_key.pem");
    const JWKS: &str = include_str!("../tests/fixtures/test_jwks.json");
    const PROJECT: &str = "test-project";

    fn verifier() -> FirebaseVerifier {
        FirebaseVerifier::with_keys(PROJECT, serde_json::from_str(JWKS).expect("test JWKS"))
    }

    fn sign(claims: serde_json::Value, kid: &str) -> String {
        let mut header = Header::new(Algorithm::RS256);
        header.kid = Some(kid.to_owned());
        let key = EncodingKey::from_rsa_pem(PRIVATE_KEY.as_bytes()).expect("test key");
        encode(&header, &claims, &key).expect("signing works")
    }

    fn claims() -> serde_json::Value {
        let now = chrono::Utc::now().timestamp();
        json!({
            "iss": format!("https://securetoken.google.com/{PROJECT}"),
            "aud": PROJECT,
            "sub": "user-1",
            "email": "trainer@example.com",
            "iat": now - 10,
            "exp": now + 3600,
            "auth_time": now - 20,
        })
    }

    #[tokio::test]
    async fn accepts_a_valid_token() {
        let identity = verifier()
            .verify(&sign(claims(), "test-key"))
            .await
            .expect("valid token");
        assert_eq!(identity.uid, "user-1");
        assert_eq!(identity.email.as_deref(), Some("trainer@example.com"));
    }

    #[tokio::test]
    async fn rejects_wrong_project_issuer_expiry_and_subject() {
        let now = chrono::Utc::now().timestamp();
        let mut cases = Vec::new();
        for (field, value) in [
            ("aud", json!("other-project")),
            ("iss", json!("https://securetoken.google.com/other-project")),
            ("exp", json!(now - 3600)),
            ("sub", json!("")),
            ("auth_time", json!(now + 3600)),
        ] {
            let mut bad = claims();
            bad[field] = value;
            cases.push((field, bad));
        }
        let mut missing_sub = claims();
        missing_sub.as_object_mut().expect("object").remove("sub");
        cases.push(("missing sub", missing_sub));

        let verifier = verifier();
        for (name, bad) in cases {
            assert!(
                verifier.verify(&sign(bad, "test-key")).await.is_err(),
                "{name} should be rejected"
            );
        }
    }

    #[tokio::test]
    async fn rejects_unknown_key_tampering_and_garbage() {
        let verifier = verifier();
        // Unknown key id: the cache was just filled, so no refetch happens.
        assert!(verifier.verify(&sign(claims(), "other-key")).await.is_err());

        let token = sign(claims(), "test-key");
        let mut parts: Vec<&str> = token.split('.').collect();
        let mut forged = claims();
        forged["sub"] = json!("admin");
        let forged_payload = base64_url(&forged.to_string());
        parts[1] = &forged_payload;
        assert!(verifier.verify(&parts.join(".")).await.is_err());

        assert!(verifier.verify("not-a-token").await.is_err());
    }

    #[test]
    fn reads_max_age() {
        assert_eq!(
            max_age("public, max-age=19302, must-revalidate"),
            Some(Duration::from_secs(19302))
        );
        assert_eq!(max_age("no-cache"), None);
    }

    fn base64_url(text: &str) -> String {
        const ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
        let bytes = text.as_bytes();
        let mut out = String::new();
        for chunk in bytes.chunks(3) {
            let n = chunk.iter().enumerate().fold(0u32, |acc, (index, byte)| {
                acc | (u32::from(*byte) << (16 - 8 * index))
            });
            for index in 0..=chunk.len() {
                out.push(char::from(
                    ALPHABET[((n >> (18 - 6 * index)) & 63) as usize],
                ));
            }
        }
        out
    }
}

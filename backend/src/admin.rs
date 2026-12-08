//! The supervisor web panel: its pages and its sign-in.
//!
//! The browser never talks to Google: it sends the email and password here,
//! this server signs in with Firebase on its behalf and hands back the
//! tokens only when the account is a supervisor. The panel page can then run
//! under a strict Content-Security-Policy that allows nothing but this
//! server.

use std::sync::Arc;

use async_trait::async_trait;
use axum::{
    Json,
    extract::State,
    http::{HeaderValue, header},
    response::{IntoResponse, Response},
};
use serde::{Deserialize, Serialize};

use crate::{AppState, error::AppError, firebase::VerifyError};

/// Tokens of a signed-in supervisor.
#[derive(Serialize, Deserialize, Clone)]
pub struct Tokens {
    pub id_token: String,
    pub refresh_token: String,
    /// Seconds the ID token stays valid.
    pub expires_in: u64,
}

pub enum SignInError {
    /// Wrong email or password, disabled or unknown user.
    Rejected,
    Unavailable,
}

/// Firebase email/password sign-in, replaceable in tests.
#[async_trait]
pub trait PasswordSignIn: Send + Sync {
    async fn sign_in(&self, email: &str, password: &str) -> Result<Tokens, SignInError>;
    async fn refresh(&self, refresh_token: &str) -> Result<Tokens, SignInError>;
}

/// Signs in through Google's Identity Toolkit with the app's own (public)
/// API key, which is restricted to the iOS bundle.
pub struct FirebasePasswordSignIn {
    api_key: String,
    bundle_id: String,
    http: reqwest::Client,
}

impl FirebasePasswordSignIn {
    pub fn new(api_key: String, bundle_id: String) -> Arc<Self> {
        Arc::new(Self {
            api_key,
            bundle_id,
            http: reqwest::Client::builder()
                .timeout(std::time::Duration::from_secs(10))
                .build()
                .expect("http client"),
        })
    }

    async fn post(
        &self,
        url: &str,
        body: serde_json::Value,
    ) -> Result<serde_json::Value, SignInError> {
        let response = self
            .http
            // The key is a public app key, safe in a URL.
            .post(format!("{url}?key={}", self.api_key))
            .header("X-Ios-Bundle-Identifier", &self.bundle_id)
            .json(&body)
            .send()
            .await
            .map_err(|_| SignInError::Unavailable)?;
        let status = response.status();
        let json: serde_json::Value = response
            .json()
            .await
            .map_err(|_| SignInError::Unavailable)?;
        if status.is_client_error() {
            return Err(SignInError::Rejected);
        }
        if !status.is_success() {
            return Err(SignInError::Unavailable);
        }
        Ok(json)
    }
}

fn expires(value: &serde_json::Value) -> u64 {
    value
        .as_str()
        .and_then(|seconds| seconds.parse().ok())
        .or_else(|| value.as_u64())
        .unwrap_or(3600)
}

#[async_trait]
impl PasswordSignIn for FirebasePasswordSignIn {
    async fn sign_in(&self, email: &str, password: &str) -> Result<Tokens, SignInError> {
        let json = self
            .post(
                "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword",
                serde_json::json!({ "email": email, "password": password, "returnSecureToken": true }),
            )
            .await?;
        Ok(Tokens {
            id_token: json["idToken"]
                .as_str()
                .ok_or(SignInError::Unavailable)?
                .to_owned(),
            refresh_token: json["refreshToken"]
                .as_str()
                .ok_or(SignInError::Unavailable)?
                .to_owned(),
            expires_in: expires(&json["expiresIn"]),
        })
    }

    async fn refresh(&self, refresh_token: &str) -> Result<Tokens, SignInError> {
        let json = self
            .post(
                "https://securetoken.googleapis.com/v1/token",
                serde_json::json!({ "grant_type": "refresh_token", "refresh_token": refresh_token }),
            )
            .await?;
        Ok(Tokens {
            id_token: json["id_token"]
                .as_str()
                .ok_or(SignInError::Unavailable)?
                .to_owned(),
            refresh_token: json["refresh_token"]
                .as_str()
                .ok_or(SignInError::Unavailable)?
                .to_owned(),
            expires_in: expires(&json["expires_in"]),
        })
    }
}

#[derive(Deserialize)]
pub struct LoginInput {
    email: String,
    password: String,
}

#[derive(Serialize)]
pub struct Session {
    #[serde(flatten)]
    tokens: Tokens,
    email: String,
}

/// Hands out tokens only to supervisors, so the panel never holds a
/// trainer's or member's session.
async fn supervisor_tokens(state: &AppState, tokens: Tokens) -> Result<Session, AppError> {
    let verifier = state.auth.as_ref().ok_or(AppError::AuthNotConfigured)?;
    let identity = verifier
        .verify(&tokens.id_token)
        .await
        .map_err(|error| match error {
            VerifyError::Invalid => AppError::Unauthorized,
            VerifyError::KeysUnavailable => AppError::Internal,
        })?;
    let row: Option<(String, bool, bool)> = sqlx::query_as(
        "SELECT email, is_supervisor, is_active FROM accounts WHERE firebase_uid = $1",
    )
    .bind(&identity.uid)
    .fetch_optional(&state.db)
    .await?;
    match row {
        Some((email, true, true)) => Ok(Session { tokens, email }),
        _ => Err(AppError::Forbidden),
    }
}

pub async fn login(
    State(state): State<AppState>,
    Json(input): Json<LoginInput>,
) -> Result<Json<Session>, AppError> {
    let sign_in = state
        .password_sign_in
        .as_ref()
        .ok_or(AppError::AuthNotConfigured)?;
    let email = input.email.trim();
    if email.is_empty()
        || email.len() > 200
        || input.password.is_empty()
        || input.password.len() > 200
    {
        return Err(AppError::Unauthorized);
    }
    let tokens = sign_in
        .sign_in(email, &input.password)
        .await
        .map_err(|error| match error {
            SignInError::Rejected => AppError::Unauthorized,
            SignInError::Unavailable => AppError::Internal,
        })?;
    Ok(Json(supervisor_tokens(&state, tokens).await?))
}

#[derive(Deserialize)]
pub struct RefreshInput {
    refresh_token: String,
}

pub async fn refresh(
    State(state): State<AppState>,
    Json(input): Json<RefreshInput>,
) -> Result<Json<Session>, AppError> {
    let sign_in = state
        .password_sign_in
        .as_ref()
        .ok_or(AppError::AuthNotConfigured)?;
    if input.refresh_token.is_empty() || input.refresh_token.len() > 2000 {
        return Err(AppError::Unauthorized);
    }
    let tokens = sign_in
        .refresh(&input.refresh_token)
        .await
        .map_err(|error| match error {
            SignInError::Rejected => AppError::Unauthorized,
            SignInError::Unavailable => AppError::Internal,
        })?;
    Ok(Json(supervisor_tokens(&state, tokens).await?))
}

/// Strict policy for the panel: only this server, no inline code, no
/// framing. Images may come from any https host (block previews).
const PANEL_CSP: &str = "default-src 'none'; script-src 'self'; style-src 'self'; \
     connect-src 'self'; img-src 'self' https: data:; font-src 'self'; \
     form-action 'self'; frame-ancestors 'none'; base-uri 'none'";

fn panel_file(body: &'static str, content_type: &'static str) -> Response {
    let mut response = body.into_response();
    let headers = response.headers_mut();
    headers.insert(header::CONTENT_TYPE, HeaderValue::from_static(content_type));
    headers.insert(
        header::CONTENT_SECURITY_POLICY,
        HeaderValue::from_static(PANEL_CSP),
    );
    headers.insert(header::X_FRAME_OPTIONS, HeaderValue::from_static("DENY"));
    headers.insert(
        header::REFERRER_POLICY,
        HeaderValue::from_static("no-referrer"),
    );
    headers.insert(header::CACHE_CONTROL, HeaderValue::from_static("no-cache"));
    headers.insert(
        "x-robots-tag",
        HeaderValue::from_static("noindex, nofollow"),
    );
    response
}

pub async fn page() -> Response {
    let mut response = panel_file(
        include_str!("../static/admin/index.html"),
        "text/html; charset=utf-8",
    );
    response.headers_mut().insert(
        header::X_CONTENT_TYPE_OPTIONS,
        HeaderValue::from_static("nosniff"),
    );
    response
}

pub async fn script() -> Response {
    panel_file(
        include_str!("../static/admin/panel.js"),
        "text/javascript; charset=utf-8",
    )
}

pub async fn styles() -> Response {
    panel_file(
        include_str!("../static/admin/panel.css"),
        "text/css; charset=utf-8",
    )
}

pub async fn texts() -> Response {
    panel_file(
        include_str!("../static/admin/texts.json"),
        "application/json; charset=utf-8",
    )
}

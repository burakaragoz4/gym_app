use axum::{
    extract::FromRequestParts,
    http::{header::AUTHORIZATION, request::Parts},
};

use crate::{AppState, error::AppError};

/// Proof that the request comes from the trainer. Add it as a handler argument
/// to require trainer access.
///
/// Interim implementation: a shared bearer token from `TRAINER_API_TOKEN`.
/// When Firebase Authentication is added, only this extractor changes: it will
/// verify the ID token and load the caller's role from `accounts`.
pub struct Trainer;

impl FromRequestParts<AppState> for Trainer {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let expected = state
            .trainer_token
            .as_deref()
            .ok_or(AppError::AuthNotConfigured)?;
        let provided = parts
            .headers
            .get(AUTHORIZATION)
            .and_then(|value| value.to_str().ok())
            .and_then(|value| value.strip_prefix("Bearer "))
            .ok_or(AppError::Unauthorized)?;

        if constant_time_eq(provided.as_bytes(), expected.as_bytes()) {
            Ok(Self)
        } else {
            Err(AppError::Unauthorized)
        }
    }
}

/// Compares without returning early, so response time does not reveal how many
/// leading bytes of a guessed token were correct.
fn constant_time_eq(left: &[u8], right: &[u8]) -> bool {
    if left.len() != right.len() {
        return false;
    }
    left.iter()
        .zip(right)
        .fold(0u8, |difference, (a, b)| difference | (a ^ b))
        == 0
}

use axum::{
    extract::FromRequestParts,
    http::{header::AUTHORIZATION, request::Parts},
};
use uuid::Uuid;

use crate::{AppState, error::AppError, firebase::VerifyError};

/// Proof that the request comes from an active trainer account. Add it as a
/// handler argument to require trainer access.
///
/// The bearer token must be a valid Firebase ID token whose user is linked to
/// an `accounts` row with role `trainer`. The Firebase user named by
/// `BOOTSTRAP_TRAINER_UID` gets that row on first sign-in; nobody else can
/// become a trainer through the API.
pub struct Trainer {
    #[allow(dead_code)]
    pub account_id: Uuid,
}

impl FromRequestParts<AppState> for Trainer {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let verifier = state.auth.as_ref().ok_or(AppError::AuthNotConfigured)?;
        let token = parts
            .headers
            .get(AUTHORIZATION)
            .and_then(|value| value.to_str().ok())
            .and_then(|value| value.strip_prefix("Bearer "))
            .ok_or(AppError::Unauthorized)?;
        let identity = verifier.verify(token).await.map_err(|error| match error {
            VerifyError::Invalid => AppError::Unauthorized,
            VerifyError::KeysUnavailable => AppError::Internal,
        })?;

        let account = sqlx::query_as::<_, (Uuid, String, bool)>(
            "SELECT id, role, is_active FROM accounts WHERE firebase_uid = $1",
        )
        .bind(&identity.uid)
        .fetch_optional(&state.db)
        .await?;

        let (account_id, role, active) = match account {
            Some(account) => account,
            None if state.bootstrap_trainer_uid.as_deref() == Some(identity.uid.as_str()) => {
                let email = identity.email.as_deref().ok_or(AppError::Forbidden)?;
                tracing::info!("creating the bootstrap trainer account");
                sqlx::query_as::<_, (Uuid, String, bool)>(
                    "INSERT INTO accounts (firebase_uid, email, role, display_name) \
                     VALUES ($1, $2, 'trainer', 'Antrenör') \
                     ON CONFLICT (firebase_uid) DO UPDATE SET firebase_uid = EXCLUDED.firebase_uid \
                     RETURNING id, role, is_active",
                )
                .bind(&identity.uid)
                .bind(email)
                .fetch_one(&state.db)
                .await?
            }
            None => return Err(AppError::Forbidden),
        };

        if role != "trainer" || !active {
            return Err(AppError::Forbidden);
        }
        Ok(Self { account_id })
    }
}

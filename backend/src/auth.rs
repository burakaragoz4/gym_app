use axum::{
    extract::FromRequestParts,
    http::{header::AUTHORIZATION, request::Parts},
};
use uuid::Uuid;

use crate::{
    AppState,
    error::AppError,
    firebase::{Identity, VerifyError},
};

/// A row of `accounts`.
#[derive(Clone, sqlx::FromRow)]
pub struct Account {
    pub id: Uuid,
    pub role: String,
    pub is_active: bool,
}

/// Any user with a valid Firebase ID token, with their account if they have
/// one. Used by sign-up and session endpoints; everything else needs
/// [Trainer] or [MemberUser].
pub struct SignedIn {
    pub identity: Identity,
    pub account: Option<Account>,
}

/// Proof that the request comes from an active trainer account.
///
/// The Firebase user named by `BOOTSTRAP_TRAINER_UID` gets a trainer account
/// on first sign-in; nobody else can become a trainer through the API.
pub struct Trainer {
    pub account_id: Uuid,
}

/// Proof that the request comes from an active member account; carries the
/// member whose data the caller may see. There is no way to address another
/// member through it.
pub struct MemberUser {
    pub account_id: Uuid,
    pub member_id: Uuid,
}

impl FromRequestParts<AppState> for SignedIn {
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

        let mut account = sqlx::query_as::<_, Account>(
            "SELECT id, role, is_active FROM accounts WHERE firebase_uid = $1",
        )
        .bind(&identity.uid)
        .fetch_optional(&state.db)
        .await?;

        if account.is_none()
            && state.bootstrap_trainer_uid.as_deref() == Some(identity.uid.as_str())
        {
            let email = identity.email.as_deref().ok_or(AppError::Forbidden)?;
            tracing::info!("creating the bootstrap trainer account");
            account = Some(
                sqlx::query_as::<_, Account>(
                    "INSERT INTO accounts (firebase_uid, email, role, display_name) \
                     VALUES ($1, $2, 'trainer', 'Antrenör') \
                     ON CONFLICT (firebase_uid) DO UPDATE SET firebase_uid = EXCLUDED.firebase_uid \
                     RETURNING id, role, is_active",
                )
                .bind(&identity.uid)
                .bind(email)
                .fetch_one(&state.db)
                .await?,
            );
        }

        Ok(Self { identity, account })
    }
}

/// Any active account, trainer or member.
pub struct AnyAccount {
    pub id: Uuid,
    pub role: String,
}

impl FromRequestParts<AppState> for AnyAccount {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        match SignedIn::from_request_parts(parts, state).await?.account {
            Some(account) if account.is_active => Ok(Self {
                id: account.id,
                role: account.role,
            }),
            _ => Err(AppError::Forbidden),
        }
    }
}

impl FromRequestParts<AppState> for Trainer {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        match SignedIn::from_request_parts(parts, state).await?.account {
            Some(account) if account.role == "trainer" && account.is_active => Ok(Self {
                account_id: account.id,
            }),
            _ => Err(AppError::Forbidden),
        }
    }
}

impl FromRequestParts<AppState> for MemberUser {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let account = match SignedIn::from_request_parts(parts, state).await?.account {
            Some(account) if account.role == "member" && account.is_active => account,
            _ => return Err(AppError::Forbidden),
        };
        let (member_id,) =
            sqlx::query_as::<_, (Uuid,)>("SELECT id FROM members WHERE account_id = $1")
                .bind(account.id)
                .fetch_optional(&state.db)
                .await?
                .ok_or(AppError::Forbidden)?;
        Ok(Self {
            account_id: account.id,
            member_id,
        })
    }
}

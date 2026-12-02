use axum::{
    Json,
    http::StatusCode,
    response::{IntoResponse, Response},
};
use serde_json::json;

/// Every failure an API handler can return. Rendered as
/// `{"error": {"code": "...", "message": "..."}}`.
#[derive(Debug)]
pub enum AppError {
    Validation(String),
    Unauthorized,
    /// Signed in, but not allowed to use this API.
    Forbidden,
    /// The server has no trainer credential configured, so nobody can be let in.
    AuthNotConfigured,
    NotFound,
    Conflict(&'static str),
    Internal,
}

impl AppError {
    pub fn validation(message: impl Into<String>) -> Self {
        Self::Validation(message.into())
    }
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let (status, code, message) = match self {
            Self::Validation(message) => (StatusCode::BAD_REQUEST, "validation", message),
            Self::Unauthorized => (
                StatusCode::UNAUTHORIZED,
                "unauthorized",
                "missing or invalid credentials".to_owned(),
            ),
            Self::Forbidden => (
                StatusCode::FORBIDDEN,
                "forbidden",
                "this account may not use this API".to_owned(),
            ),
            Self::AuthNotConfigured => (
                StatusCode::SERVICE_UNAVAILABLE,
                "auth_not_configured",
                "API access is not configured on this server".to_owned(),
            ),
            Self::NotFound => (
                StatusCode::NOT_FOUND,
                "not_found",
                "record not found".to_owned(),
            ),
            Self::Conflict(code) => (
                StatusCode::CONFLICT,
                code,
                "the request conflicts with existing data".to_owned(),
            ),
            Self::Internal => (
                StatusCode::INTERNAL_SERVER_ERROR,
                "internal",
                "unexpected server error".to_owned(),
            ),
        };
        (
            status,
            Json(json!({ "error": { "code": code, "message": message } })),
        )
            .into_response()
    }
}

impl From<sqlx::Error> for AppError {
    fn from(error: sqlx::Error) -> Self {
        match &error {
            sqlx::Error::RowNotFound => return Self::NotFound,
            sqlx::Error::Database(database) => {
                // 23P01: exclusion constraint, i.e. overlapping lessons.
                if database.code().as_deref() == Some("23P01") {
                    return Self::Conflict("lesson_time_conflict");
                }
                // Two requests raced to create the same single record.
                if database.is_unique_violation() {
                    return Self::Conflict("conflict");
                }
                // The referenced member/day does not exist (or is not the
                // caller's to reference).
                if database.is_foreign_key_violation() {
                    return Self::NotFound;
                }
            }
            _ => {}
        }
        tracing::error!(%error, "database query failed");
        Self::Internal
    }
}

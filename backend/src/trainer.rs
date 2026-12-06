//! The trainer's display name: set by the trainer, shown to members.

use axum::{Json, extract::State};
use serde::{Deserialize, Serialize};

use crate::{
    AppState,
    auth::{AnyAccount, Trainer},
    error::AppError,
};

#[derive(Serialize, Deserialize)]
pub struct TrainerName {
    display_name: String,
}

/// A trainer gets their own name (for greetings); a member gets the
/// studio's trainer, the first one, who is the one they work with.
pub async fn get(
    account: AnyAccount,
    State(state): State<AppState>,
) -> Result<Json<TrainerName>, AppError> {
    let display_name: Option<String> = if account.role == "trainer" {
        sqlx::query_scalar("SELECT display_name FROM accounts WHERE id = $1")
            .bind(account.id)
            .fetch_optional(&state.db)
            .await?
    } else {
        sqlx::query_scalar(
            "SELECT display_name FROM accounts WHERE role = 'trainer' AND is_active \
             ORDER BY created_at LIMIT 1",
        )
        .fetch_optional(&state.db)
        .await?
    };
    Ok(Json(TrainerName {
        display_name: display_name.unwrap_or_else(|| "Antrenör".to_owned()),
    }))
}

pub async fn put(
    trainer: Trainer,
    State(state): State<AppState>,
    Json(input): Json<TrainerName>,
) -> Result<Json<TrainerName>, AppError> {
    let display_name = input
        .display_name
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ");
    if display_name.is_empty() || display_name.chars().count() > 60 {
        return Err(AppError::validation("display_name must be 1-60 characters"));
    }
    sqlx::query("UPDATE accounts SET display_name = $2, updated_at = NOW() WHERE id = $1")
        .bind(trainer.account_id)
        .bind(&display_name)
        .execute(&state.db)
        .await?;
    Ok(Json(TrainerName { display_name }))
}

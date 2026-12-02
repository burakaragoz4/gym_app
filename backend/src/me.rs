//! Endpoints for a signed-in member. Every query is scoped to the caller's
//! own member id from [MemberUser]; no path or query parameter can name
//! another member.

use axum::{
    Json,
    extract::{Query, State},
    http::StatusCode,
};
use serde::Deserialize;

use crate::{
    AppState,
    auth::MemberUser,
    error::AppError,
    lessons::{self, Lesson, Range},
    members::{self, MemberDetail},
};

#[derive(Deserialize)]
pub struct NotesInput {
    notes: String,
}

pub async fn profile(
    member: MemberUser,
    State(state): State<AppState>,
) -> Result<Json<MemberDetail>, AppError> {
    Ok(Json(
        members::load_detail(&state.db, member.member_id).await?,
    ))
}

pub async fn lessons(
    member: MemberUser,
    State(state): State<AppState>,
    Query(range): Query<Range>,
) -> Result<Json<Vec<Lesson>>, AppError> {
    range.check()?;
    Ok(Json(
        lessons::in_range(&state.db, range.from, range.to, Some(member.member_id)).await?,
    ))
}

/// Members may keep their own allergy / nutrition notes up to date.
pub async fn set_nutrition_notes(
    member: MemberUser,
    State(state): State<AppState>,
    Json(input): Json<NotesInput>,
) -> Result<StatusCode, AppError> {
    let notes = input.notes.trim();
    if notes.chars().count() > 2000 {
        return Err(AppError::validation(
            "notes must be at most 2000 characters",
        ));
    }
    sqlx::query("UPDATE members SET nutrition_notes = $2, updated_at = NOW() WHERE id = $1")
        .bind(member.member_id)
        .bind(notes)
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Deletes the caller's account and everything about them: the member
/// record and, through the database's cascades, their lessons, plans,
/// measurements, notes and invites. The app deletes the Firebase login
/// afterwards. Required by the App Store and KVKK.
pub async fn delete_account(
    member: MemberUser,
    State(state): State<AppState>,
) -> Result<StatusCode, AppError> {
    let mut transaction = state.db.begin().await?;
    sqlx::query("DELETE FROM members WHERE id = $1")
        .bind(member.member_id)
        .execute(&mut *transaction)
        .await?;
    sqlx::query("DELETE FROM accounts WHERE id = $1")
        .bind(member.account_id)
        .execute(&mut *transaction)
        .await?;
    transaction.commit().await?;
    tracing::info!("a member deleted their account");
    Ok(StatusCode::NO_CONTENT)
}

//! Endpoints for a signed-in member. Every query is scoped to the caller's
//! own member id from [MemberUser]; no path or query parameter can name
//! another member.

use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use chrono::{DateTime, Duration, Utc};
use serde::Deserialize;
use uuid::Uuid;

use crate::{
    AppState,
    auth::MemberUser,
    error::AppError,
    lessons::{self, Lesson, Range},
    members::{self, MemberDetail},
    push,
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
    let mut tx = state.db.begin().await?;
    // Only a real change is announced.
    let changed: Option<String> = sqlx::query_scalar(
        "UPDATE members SET nutrition_notes = $2, updated_at = NOW() \
         WHERE id = $1 AND nutrition_notes IS DISTINCT FROM $2 RETURNING full_name",
    )
    .bind(member.member_id)
    .bind(notes)
    .fetch_optional(&mut *tx)
    .await?;
    if let Some(name) = changed {
        push::queue_for_trainers(
            &mut tx,
            push::TrainerTopic::MemberUpdate,
            "Beslenme notu güncellendi",
            &format!("{name} alerji ve beslenme notlarını güncelledi."),
        )
        .await?;
    }
    tx.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Lessons may be cancelled by the member up to this long before the start;
/// later, they talk to the trainer.
pub const CANCEL_NOTICE_HOURS: i64 = 12;

/// The member cancels one of their approved lessons; the trainer is told.
pub async fn cancel_lesson(
    member: MemberUser,
    State(state): State<AppState>,
    Path(lesson_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let mut tx = state.db.begin().await?;
    let lesson: Option<(DateTime<Utc>, String)> = sqlx::query_as(
        "SELECT l.starts_at, m.full_name FROM lessons l JOIN members m ON m.id = l.member_id \
         WHERE l.id = $1 AND l.member_id = $2 AND l.status = 'approved' FOR UPDATE OF l",
    )
    .bind(lesson_id)
    .bind(member.member_id)
    .fetch_optional(&mut *tx)
    .await?;
    let (starts_at, name) = lesson.ok_or(AppError::NotFound)?;
    if starts_at <= Utc::now() + Duration::hours(CANCEL_NOTICE_HOURS) {
        return Err(AppError::Conflict("too_late_to_cancel"));
    }
    sqlx::query("UPDATE lessons SET status = 'cancelled' WHERE id = $1")
        .bind(lesson_id)
        .execute(&mut *tx)
        .await?;
    push::queue_for_trainers(
        &mut tx,
        push::TrainerTopic::Cancellation,
        "Ders iptal edildi",
        &format!("{name}, {} dersini iptal etti.", push::when(starts_at)),
    )
    .await?;
    tx.commit().await?;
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

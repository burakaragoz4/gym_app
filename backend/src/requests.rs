//! Lesson requests: a member asks for a time, the trainer approves or
//! rejects. A request is a `lessons` row with status `requested`, so it never
//! blocks a slot until approved, and approving runs the same overlap check
//! as planning a lesson.

use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{
    AppState,
    auth::{MemberUser, Trainer},
    error::AppError,
    push,
};

/// How far ahead a member may ask.
const MAX_DAYS_AHEAD: i64 = 60;
/// Open requests one member may have at a time.
const MAX_OPEN: i64 = 3;
pub const REQUEST_TYPE: &str = "Ders talebi";

#[derive(Serialize, FromRow)]
pub struct LessonRequest {
    id: Uuid,
    member_id: Uuid,
    member_name: String,
    starts_at: DateTime<Utc>,
    ends_at: DateTime<Utc>,
    note: String,
    /// `requested`, `approved` or `rejected`.
    status: String,
}

const SELECT: &str = "SELECT l.id, l.member_id, m.full_name AS member_name, l.starts_at, \
                             l.ends_at, l.note, l.status \
                      FROM lessons l JOIN members m ON m.id = l.member_id";

#[derive(Deserialize)]
pub struct RequestInput {
    starts_at: DateTime<Utc>,
    duration_minutes: i32,
    #[serde(default)]
    note: String,
}

/// The member's requests from the last two weeks on, newest first.
pub async fn list_mine(
    member: MemberUser,
    State(state): State<AppState>,
) -> Result<Json<Vec<LessonRequest>>, AppError> {
    Ok(Json(
        sqlx::query_as::<_, LessonRequest>(&format!(
            "{SELECT} WHERE l.member_id = $1 \
               AND l.status IN ('requested', 'rejected') \
               AND l.starts_at > NOW() - INTERVAL '14 days' \
             ORDER BY l.starts_at"
        ))
        .bind(member.member_id)
        .fetch_all(&state.db)
        .await?,
    ))
}

pub async fn create(
    member: MemberUser,
    State(state): State<AppState>,
    Json(input): Json<RequestInput>,
) -> Result<(StatusCode, Json<LessonRequest>), AppError> {
    let now = Utc::now();
    if input.starts_at <= now || input.starts_at > now + Duration::days(MAX_DAYS_AHEAD) {
        return Err(AppError::validation(format!(
            "starts_at must be in the next {MAX_DAYS_AHEAD} days"
        )));
    }
    let durations: Vec<i32> = sqlx::query_scalar("SELECT lesson_durations FROM studio_settings")
        .fetch_one(&state.db)
        .await?;
    if !durations.contains(&input.duration_minutes) {
        return Err(AppError::validation(
            "duration_minutes must be one of the studio's lesson lengths",
        ));
    }
    let note = input.note.trim();
    if note.chars().count() > 500 {
        return Err(AppError::validation("note must be at most 500 characters"));
    }

    let mut tx = state.db.begin().await?;
    // Serializes one member's requests so the limit holds under races.
    sqlx::query("SELECT 1 FROM members WHERE id = $1 FOR UPDATE")
        .bind(member.member_id)
        .execute(&mut *tx)
        .await?;
    let open: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM lessons \
         WHERE member_id = $1 AND status = 'requested' AND starts_at > NOW()",
    )
    .bind(member.member_id)
    .fetch_one(&mut *tx)
    .await?;
    if open >= MAX_OPEN {
        return Err(AppError::Conflict("too_many_requests"));
    }
    let id: Uuid = sqlx::query_scalar(
        "INSERT INTO lessons (member_id, starts_at, ends_at, lesson_type, note, status) \
         VALUES ($1, $2, $3, $4, $5, 'requested') RETURNING id",
    )
    .bind(member.member_id)
    .bind(input.starts_at)
    .bind(input.starts_at + Duration::minutes(input.duration_minutes.into()))
    .bind(REQUEST_TYPE)
    .bind(note)
    .fetch_one(&mut *tx)
    .await?;
    let request = sqlx::query_as::<_, LessonRequest>(&format!("{SELECT} WHERE l.id = $1"))
        .bind(id)
        .fetch_one(&mut *tx)
        .await?;
    push::queue_for_trainers(
        &mut tx,
        push::TrainerTopic::Request,
        "Yeni ders talebi",
        &format!(
            "{} · {}",
            request.member_name,
            push::when(request.starts_at)
        ),
    )
    .await?;
    tx.commit().await?;
    Ok((StatusCode::CREATED, Json(request)))
}

/// A member withdraws a request that has not been answered yet.
pub async fn withdraw(
    member: MemberUser,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query(
        "DELETE FROM lessons WHERE id = $1 AND member_id = $2 AND status = 'requested'",
    )
    .bind(id)
    .bind(member.member_id)
    .execute(&state.db)
    .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// Requests waiting for an answer, soonest first.
pub async fn list_open(
    _: Trainer,
    State(state): State<AppState>,
) -> Result<Json<Vec<LessonRequest>>, AppError> {
    Ok(Json(
        sqlx::query_as::<_, LessonRequest>(&format!(
            "{SELECT} WHERE l.status = 'requested' AND l.starts_at > NOW() ORDER BY l.starts_at"
        ))
        .fetch_all(&state.db)
        .await?,
    ))
}

/// Turns the request into a lesson; 409 `lesson_time_conflict` when the slot
/// was taken meanwhile.
pub async fn approve(
    _: Trainer,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<Json<LessonRequest>, AppError> {
    answer(&state, id, "approved").await
}

pub async fn reject(
    _: Trainer,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<Json<LessonRequest>, AppError> {
    answer(&state, id, "rejected").await
}

async fn answer(state: &AppState, id: Uuid, status: &str) -> Result<Json<LessonRequest>, AppError> {
    let mut tx = state.db.begin().await?;
    let lesson_type = if status == "approved" {
        "Özel ders"
    } else {
        REQUEST_TYPE
    };
    let updated: Option<Uuid> = sqlx::query_scalar(
        "UPDATE lessons SET status = $2, lesson_type = $3 \
         WHERE id = $1 AND status = 'requested' AND starts_at > NOW() RETURNING id",
    )
    .bind(id)
    .bind(status)
    .bind(lesson_type)
    .fetch_optional(&mut *tx)
    .await?;
    updated.ok_or(AppError::NotFound)?;
    let request = sqlx::query_as::<_, LessonRequest>(&format!("{SELECT} WHERE l.id = $1"))
        .bind(id)
        .fetch_one(&mut *tx)
        .await?;
    let (title, body) = if status == "approved" {
        (
            "Ders talebin onaylandı",
            format!("{} dersin takvime eklendi.", push::when(request.starts_at)),
        )
    } else {
        (
            "Ders talebin uygun değil",
            format!(
                "{} için antrenörün uygun değil. Başka bir saat isteyebilirsin.",
                push::when(request.starts_at)
            ),
        )
    };
    push::queue_for_member(&mut tx, request.member_id, title, &body).await?;
    tx.commit().await?;
    Ok(Json(request))
}

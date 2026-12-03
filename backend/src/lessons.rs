use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{AppState, auth::Trainer, error::AppError, push};

/// Longest window a single listing may cover.
const MAX_RANGE_DAYS: i64 = 62;

#[derive(Serialize, FromRow)]
pub struct Lesson {
    id: Uuid,
    member_id: Uuid,
    member_name: String,
    starts_at: DateTime<Utc>,
    ends_at: DateTime<Utc>,
    lesson_type: String,
    note: String,
    status: String,
    workout_day_id: Option<Uuid>,
    workout_day_title: Option<String>,
}

#[derive(Deserialize)]
pub struct Range {
    pub from: DateTime<Utc>,
    pub to: DateTime<Utc>,
}

impl Range {
    pub fn check(&self) -> Result<(), AppError> {
        if self.to <= self.from || self.to - self.from > Duration::days(MAX_RANGE_DAYS) {
            return Err(AppError::validation(format!(
                "to must be after from and at most {MAX_RANGE_DAYS} days later"
            )));
        }
        Ok(())
    }
}

/// Lessons starting in `[from, to)`, soonest first; only [member]'s if given.
pub async fn in_range(
    db: &sqlx::PgPool,
    from: DateTime<Utc>,
    to: DateTime<Utc>,
    member: Option<Uuid>,
) -> Result<Vec<Lesson>, AppError> {
    Ok(sqlx::query_as::<_, Lesson>(
        "SELECT l.id, l.member_id, m.full_name AS member_name, l.starts_at, l.ends_at, \
                l.lesson_type, l.note, l.status, l.workout_day_id, d.title AS workout_day_title \
         FROM lessons l \
         JOIN members m ON m.id = l.member_id \
         LEFT JOIN workout_days d ON d.id = l.workout_day_id \
         WHERE l.starts_at >= $1 AND l.starts_at < $2 AND l.status = 'approved' \
           AND ($3::uuid IS NULL OR l.member_id = $3) \
         ORDER BY l.starts_at, l.id",
    )
    .bind(from)
    .bind(to)
    .bind(member)
    .fetch_all(db)
    .await?)
}

#[derive(Deserialize)]
pub struct LessonInput {
    member_id: Uuid,
    starts_at: DateTime<Utc>,
    duration_minutes: i64,
    lesson_type: String,
    #[serde(default)]
    note: String,
    #[serde(default)]
    workout_day_id: Option<Uuid>,
}

/// Lessons starting in `[from, to)`, soonest first.
pub async fn list(
    _: Trainer,
    State(state): State<AppState>,
    Query(range): Query<Range>,
) -> Result<Json<Vec<Lesson>>, AppError> {
    range.check()?;
    Ok(Json(in_range(&state.db, range.from, range.to, None).await?))
}

/// Trainer-created lessons are approved immediately. Overlaps are rejected by
/// the database (409 `lesson_time_conflict`).
pub async fn create(
    _: Trainer,
    State(state): State<AppState>,
    Json(input): Json<LessonInput>,
) -> Result<(StatusCode, Json<Lesson>), AppError> {
    if !(15..=240).contains(&input.duration_minutes) {
        return Err(AppError::validation(
            "duration_minutes must be between 15 and 240",
        ));
    }
    let lesson_type = input.lesson_type.trim();
    if lesson_type.is_empty() || lesson_type.chars().count() > 60 {
        return Err(AppError::validation("lesson_type must be 1-60 characters"));
    }
    let note = input.note.trim();
    if note.chars().count() > 1000 {
        return Err(AppError::validation("note must be at most 1000 characters"));
    }
    let ends_at = input.starts_at + Duration::minutes(input.duration_minutes);

    // A missing member, or a workout day that belongs to someone else, fails
    // the composite foreign key -> 404.
    let mut tx = state.db.begin().await?;
    let lesson = sqlx::query_as::<_, Lesson>(
        "WITH inserted AS ( \
             INSERT INTO lessons (member_id, starts_at, ends_at, lesson_type, note, workout_day_id) \
             VALUES ($1, $2, $3, $4, $5, $6) \
             RETURNING * \
         ) \
         SELECT i.id, i.member_id, m.full_name AS member_name, i.starts_at, i.ends_at, \
                i.lesson_type, i.note, i.status, i.workout_day_id, d.title AS workout_day_title \
         FROM inserted i \
         JOIN members m ON m.id = i.member_id \
         LEFT JOIN workout_days d ON d.id = i.workout_day_id",
    )
    .bind(input.member_id)
    .bind(input.starts_at)
    .bind(ends_at)
    .bind(lesson_type)
    .bind(note)
    .bind(input.workout_day_id)
    .fetch_one(&mut *tx)
    .await?;
    push::queue_for_member(
        &mut tx,
        lesson.member_id,
        "Yeni ders planlandı",
        &format!("{} · {}", push::when(lesson.starts_at), lesson.lesson_type),
    )
    .await?;
    tx.commit().await?;
    Ok((StatusCode::CREATED, Json(lesson)))
}

pub async fn delete(
    _: Trainer,
    State(state): State<AppState>,
    Path(lesson_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let mut tx = state.db.begin().await?;
    let (member_id, starts_at): (Uuid, DateTime<Utc>) =
        sqlx::query_as("DELETE FROM lessons WHERE id = $1 RETURNING member_id, starts_at")
            .bind(lesson_id)
            .fetch_optional(&mut *tx)
            .await?
            .ok_or(AppError::NotFound)?;
    if starts_at > Utc::now() {
        push::queue_for_member(
            &mut tx,
            member_id,
            "Dersin iptal edildi",
            &format!("{} dersin iptal edildi.", push::when(starts_at)),
        )
        .await?;
    }
    tx.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

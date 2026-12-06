//! Progress photos: the trainer takes them, the member may see their own.
//! The image bytes are only served to those two, never in listings.

use axum::{
    Json,
    body::Bytes,
    extract::{Path, Query, State},
    http::{StatusCode, header},
    response::{IntoResponse, Response},
};
use chrono::NaiveDate;
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{
    AppState,
    auth::{MemberUser, Trainer},
    error::AppError,
};

/// Largest accepted upload; the app sends about 0.3-1 MB.
pub const MAX_BYTES: usize = 8 * 1024 * 1024;

#[derive(Serialize, FromRow)]
pub struct Photo {
    id: Uuid,
    taken_on: NaiveDate,
    /// `front`, `side` or `back`.
    pose: String,
}

#[derive(Deserialize)]
pub struct UploadQuery {
    taken_on: NaiveDate,
    pose: String,
}

async fn list(db: &sqlx::PgPool, member_id: Uuid) -> Result<Vec<Photo>, AppError> {
    Ok(sqlx::query_as::<_, Photo>(
        "SELECT id, taken_on, pose FROM progress_photos \
         WHERE member_id = $1 ORDER BY taken_on, created_at",
    )
    .bind(member_id)
    .fetch_all(db)
    .await?)
}

/// Oldest first, so the first of each pose is the "before".
pub async fn list_for_member(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
) -> Result<Json<Vec<Photo>>, AppError> {
    Ok(Json(list(&state.db, member_id).await?))
}

pub async fn list_mine(
    member: MemberUser,
    State(state): State<AppState>,
) -> Result<Json<Vec<Photo>>, AppError> {
    Ok(Json(list(&state.db, member.member_id).await?))
}

/// The body is the JPEG itself.
pub async fn upload(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Query(query): Query<UploadQuery>,
    body: Bytes,
) -> Result<(StatusCode, Json<Photo>), AppError> {
    if !matches!(query.pose.as_str(), "front" | "side" | "back") {
        return Err(AppError::validation("pose must be front, side or back"));
    }
    if body.len() > MAX_BYTES {
        return Err(AppError::validation("photo must be at most 8 MB"));
    }
    // JPEG files start with FF D8 FF; anything else is refused.
    if !body.starts_with(&[0xFF, 0xD8, 0xFF]) {
        return Err(AppError::validation("photo must be a JPEG image"));
    }
    if query.taken_on > chrono::Utc::now().date_naive() + chrono::Duration::days(1) {
        return Err(AppError::validation("taken_on cannot be in the future"));
    }
    // A missing member fails the foreign key -> 404.
    let photo = sqlx::query_as::<_, Photo>(
        "INSERT INTO progress_photos (member_id, taken_on, pose, content) \
         VALUES ($1, $2, $3, $4) RETURNING id, taken_on, pose",
    )
    .bind(member_id)
    .bind(query.taken_on)
    .bind(&query.pose)
    .bind(body.as_ref())
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(photo)))
}

async fn image(db: &sqlx::PgPool, id: Uuid, member: Option<Uuid>) -> Result<Response, AppError> {
    let row: Option<(String, Vec<u8>)> = sqlx::query_as(
        "SELECT content_type, content FROM progress_photos \
         WHERE id = $1 AND ($2::uuid IS NULL OR member_id = $2)",
    )
    .bind(id)
    .bind(member)
    .fetch_optional(db)
    .await?;
    let (content_type, content) = row.ok_or(AppError::NotFound)?;
    Ok((
        [
            (header::CONTENT_TYPE, content_type),
            // A photo never changes under its id; only this user's device
            // may keep it.
            (
                header::CACHE_CONTROL,
                "private, max-age=604800, immutable".to_owned(),
            ),
        ],
        content,
    )
        .into_response())
}

pub async fn image_for_trainer(
    _: Trainer,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<Response, AppError> {
    image(&state.db, id, None).await
}

pub async fn image_for_member(
    member: MemberUser,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<Response, AppError> {
    image(&state.db, id, Some(member.member_id)).await
}

pub async fn delete(
    _: Trainer,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM progress_photos WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

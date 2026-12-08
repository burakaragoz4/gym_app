//! The trainer's exercise video library. The app shows a video next to every
//! exercise whose name matches, so one upload covers every member.
//!
//! Files are streamed to the media volume (never held in memory) and served
//! with HTTP ranges, which video players need for seeking.

use std::path::{Path as FsPath, PathBuf};

use axum::{
    Json,
    body::Body,
    extract::{Path, Query, Request, State},
    http::{StatusCode, header},
    response::{IntoResponse, Response},
};
use chrono::{DateTime, Utc};
use futures_util::StreamExt;
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use tokio::io::AsyncWriteExt;
use tower::ServiceExt;
use tower_http::services::ServeFile;
use uuid::Uuid;

use crate::{
    AppState,
    auth::{AnyAccount, Trainer},
    error::AppError,
};

/// Largest accepted upload. The app compresses to roughly 20 MB a minute
/// and caps videos at three minutes.
pub const MAX_BYTES: u64 = 200 * 1024 * 1024;

/// Folds a name for matching: lowercase, Turkish letters as ASCII, single
/// spaces ("Bench  Press" and "bench press" match; so do "Şınav" and "sinav").
pub fn name_key(name: &str) -> String {
    let folded: String = name
        .chars()
        .map(|c| match c {
            'İ' | 'I' | 'ı' => 'i',
            'Ş' | 'ş' => 's',
            'Ğ' | 'ğ' => 'g',
            'Ü' | 'ü' => 'u',
            'Ö' | 'ö' => 'o',
            'Ç' | 'ç' => 'c',
            other => other,
        })
        .flat_map(char::to_lowercase)
        .collect();
    folded.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn file_path(dir: &FsPath, id: Uuid) -> PathBuf {
    dir.join(format!("{id}.mp4"))
}

#[derive(Serialize, FromRow)]
pub struct Video {
    id: Uuid,
    name: String,
    size_bytes: i64,
    created_at: DateTime<Utc>,
}

/// The library, by name. Members see it too: they watch the videos.
pub async fn list(
    _: AnyAccount,
    State(state): State<AppState>,
) -> Result<Json<Vec<Video>>, AppError> {
    Ok(Json(
        sqlx::query_as::<_, Video>(
            "SELECT id, name, size_bytes, created_at FROM exercise_videos ORDER BY name_key",
        )
        .fetch_all(&state.db)
        .await?,
    ))
}

#[derive(Deserialize)]
pub struct UploadQuery {
    name: String,
}

/// Streams an MP4 body to disk. A video with the same (folded) name is
/// replaced, so re-recording is just uploading again.
pub async fn upload(
    _: Trainer,
    State(state): State<AppState>,
    Query(query): Query<UploadQuery>,
    body: Body,
) -> Result<(StatusCode, Json<Video>), AppError> {
    let name = query.name.split_whitespace().collect::<Vec<_>>().join(" ");
    if name.is_empty() || name.chars().count() > 80 {
        return Err(AppError::validation("name must be 1-80 characters"));
    }
    let key = name_key(&name);
    let dir = state.media_dir.as_ref();
    tokio::fs::create_dir_all(dir)
        .await
        .map_err(|_| AppError::Internal)?;

    let id = Uuid::new_v4();
    let temporary = dir.join(format!("{id}.part"));
    let written = match write_body(body, &temporary).await {
        Ok(written) => written,
        Err(error) => {
            let _ = tokio::fs::remove_file(&temporary).await;
            return Err(error);
        }
    };

    let mut tx = state.db.begin().await?;
    let replaced: Option<Uuid> =
        sqlx::query_scalar("DELETE FROM exercise_videos WHERE name_key = $1 RETURNING id")
            .bind(&key)
            .fetch_optional(&mut *tx)
            .await?;
    let video = sqlx::query_as::<_, Video>(
        "INSERT INTO exercise_videos (id, name, name_key, size_bytes) VALUES ($1, $2, $3, $4) \
         RETURNING id, name, size_bytes, created_at",
    )
    .bind(id)
    .bind(&name)
    .bind(&key)
    .bind(i64::try_from(written).unwrap_or(i64::MAX))
    .fetch_one(&mut *tx)
    .await?;
    tokio::fs::rename(&temporary, file_path(dir, id))
        .await
        .map_err(|_| AppError::Internal)?;
    tx.commit().await?;
    if let Some(old) = replaced {
        let _ = tokio::fs::remove_file(file_path(dir, old)).await;
    }
    Ok((StatusCode::CREATED, Json(video)))
}

/// Writes the body to [path], refusing anything that is not an MP4/MOV or is
/// too large. Returns the number of bytes written.
async fn write_body(body: Body, path: &FsPath) -> Result<u64, AppError> {
    let mut file = tokio::fs::File::create(path)
        .await
        .map_err(|_| AppError::Internal)?;
    let mut stream = body.into_data_stream();
    let mut written: u64 = 0;
    let mut head: Vec<u8> = Vec::with_capacity(12);
    while let Some(chunk) = stream.next().await {
        let chunk = chunk.map_err(|_| AppError::validation("upload was interrupted"))?;
        if head.len() < 12 {
            head.extend(chunk.iter().take(12 - head.len()));
        }
        written += chunk.len() as u64;
        if written > MAX_BYTES {
            return Err(AppError::validation("video must be at most 200 MB"));
        }
        file.write_all(&chunk)
            .await
            .map_err(|_| AppError::Internal)?;
    }
    // ISO base media files (MP4, MOV) carry "ftyp" at bytes 4..8.
    if head.len() < 12 || &head[4..8] != b"ftyp" {
        return Err(AppError::validation("video must be an MP4 file"));
    }
    file.flush().await.map_err(|_| AppError::Internal)?;
    Ok(written)
}

/// The video file, with range support for seeking.
pub async fn file(
    _: AnyAccount,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
    request: Request,
) -> Result<Response, AppError> {
    let exists: Option<Uuid> = sqlx::query_scalar("SELECT id FROM exercise_videos WHERE id = $1")
        .bind(id)
        .fetch_optional(&state.db)
        .await?;
    exists.ok_or(AppError::NotFound)?;
    let path = file_path(state.media_dir.as_ref(), id);
    // The type comes from the .mp4 extension.
    let mut response = ServeFile::new(path)
        .oneshot(request)
        .await
        .map_err(|_| AppError::Internal)?
        .into_response();
    response.headers_mut().insert(
        header::CACHE_CONTROL,
        header::HeaderValue::from_static("private, max-age=86400"),
    );
    Ok(response)
}

pub async fn delete(
    _: Trainer,
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM exercise_videos WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    let _ = tokio::fs::remove_file(file_path(state.media_dir.as_ref(), id)).await;
    Ok(StatusCode::NO_CONTENT)
}

#[cfg(test)]
mod tests {
    use super::name_key;

    #[test]
    fn folds_names_for_matching() {
        assert_eq!(name_key("  Bench   Press "), "bench press");
        assert_eq!(name_key("ŞINAV"), "sinav");
        assert_eq!(name_key("Göğüs İtme"), "gogus itme");
        assert_eq!(name_key("Çekiş"), "cekis");
    }
}

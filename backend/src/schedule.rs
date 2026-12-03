use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use chrono::NaiveDate;
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{AppState, auth::Trainer, diet::is_time_of_day, error::AppError};

/// Longest window a single agenda listing may cover.
const MAX_RANGE_DAYS: i64 = 62;
const AGENDA_COLUMNS: &str = "id, on_date, time_of_day, title, note, done";

#[derive(Serialize, Deserialize, FromRow)]
pub struct WorkingDay {
    /// 1 = Monday ... 7 = Sunday.
    weekday: i16,
    starts_at: String,
    ends_at: String,
}

#[derive(Deserialize)]
pub struct WorkingHoursInput {
    /// Working days only; a weekday left out is a day off.
    days: Vec<WorkingDay>,
}

#[derive(Serialize, FromRow)]
pub struct AgendaItem {
    id: Uuid,
    on_date: NaiveDate,
    time_of_day: Option<String>,
    title: String,
    note: String,
    done: bool,
}

#[derive(Deserialize)]
pub struct AgendaInput {
    on_date: NaiveDate,
    #[serde(default)]
    time_of_day: Option<String>,
    title: String,
    #[serde(default)]
    note: String,
    #[serde(default)]
    done: bool,
}

#[derive(Deserialize)]
pub struct DateRange {
    from: NaiveDate,
    to: NaiveDate,
}

struct CleanAgenda {
    time_of_day: Option<String>,
    title: String,
    note: String,
}

fn clean_agenda(input: &AgendaInput) -> Result<CleanAgenda, AppError> {
    let title = input.title.trim();
    if title.is_empty() || title.chars().count() > 120 {
        return Err(AppError::validation("title must be 1-120 characters"));
    }
    let note = input.note.trim();
    if note.chars().count() > 2000 {
        return Err(AppError::validation("note must be at most 2000 characters"));
    }
    let time_of_day = input
        .time_of_day
        .as_deref()
        .map(str::trim)
        .filter(|time| !time.is_empty());
    if time_of_day.is_some_and(|time| !is_time_of_day(time)) {
        return Err(AppError::validation("time_of_day must be HH:MM"));
    }
    Ok(CleanAgenda {
        time_of_day: time_of_day.map(str::to_owned),
        title: title.to_owned(),
        note: note.to_owned(),
    })
}

pub async fn get_working_hours(
    _: Trainer,
    State(state): State<AppState>,
) -> Result<Json<Vec<WorkingDay>>, AppError> {
    let days = sqlx::query_as::<_, WorkingDay>(
        "SELECT weekday, starts_at, ends_at FROM working_hours ORDER BY weekday",
    )
    .fetch_all(&state.db)
    .await?;
    Ok(Json(days))
}

/// Replaces the whole week in one transaction.
pub async fn put_working_hours(
    _: Trainer,
    State(state): State<AppState>,
    Json(input): Json<WorkingHoursInput>,
) -> Result<Json<Vec<WorkingDay>>, AppError> {
    let mut seen = [false; 8];
    for day in &input.days {
        if !(1..=7).contains(&day.weekday) {
            return Err(AppError::validation("weekday must be between 1 and 7"));
        }
        let index = usize::try_from(day.weekday).unwrap_or_default();
        if std::mem::replace(&mut seen[index], true) {
            return Err(AppError::validation("each weekday may appear only once"));
        }
        if !is_time_of_day(&day.starts_at) || !is_time_of_day(&day.ends_at) {
            return Err(AppError::validation("times must be HH:MM"));
        }
        if day.ends_at <= day.starts_at {
            return Err(AppError::validation("ends_at must be after starts_at"));
        }
    }

    let mut transaction = state.db.begin().await?;
    sqlx::query("DELETE FROM working_hours")
        .execute(&mut *transaction)
        .await?;
    for day in &input.days {
        sqlx::query("INSERT INTO working_hours (weekday, starts_at, ends_at) VALUES ($1, $2, $3)")
            .bind(day.weekday)
            .bind(&day.starts_at)
            .bind(&day.ends_at)
            .execute(&mut *transaction)
            .await?;
    }
    transaction.commit().await?;

    let mut days = input.days;
    days.sort_by_key(|day| day.weekday);
    Ok(Json(days))
}

#[derive(Serialize, Deserialize)]
pub struct LessonDurations {
    /// Minutes, ascending.
    minutes: Vec<i32>,
}

/// Sorts, removes repeats and checks each length and the list size.
fn clean_durations(mut minutes: Vec<i32>) -> Result<Vec<i32>, AppError> {
    minutes.sort_unstable();
    minutes.dedup();
    if minutes.is_empty() || minutes.len() > 8 {
        return Err(AppError::validation("give between 1 and 8 lesson lengths"));
    }
    if minutes
        .iter()
        .any(|m| !(15..=240).contains(m) || m % 5 != 0)
    {
        return Err(AppError::validation(
            "lesson lengths must be 15-240 minutes in steps of 5",
        ));
    }
    Ok(minutes)
}

/// Any account may read them; members choose from them when requesting.
pub async fn get_lesson_durations(
    _: crate::auth::AnyAccount,
    State(state): State<AppState>,
) -> Result<Json<LessonDurations>, AppError> {
    let minutes: Vec<i32> = sqlx::query_scalar("SELECT lesson_durations FROM studio_settings")
        .fetch_one(&state.db)
        .await?;
    Ok(Json(LessonDurations { minutes }))
}

pub async fn put_lesson_durations(
    _: Trainer,
    State(state): State<AppState>,
    Json(input): Json<LessonDurations>,
) -> Result<Json<LessonDurations>, AppError> {
    let minutes = clean_durations(input.minutes)?;
    sqlx::query("UPDATE studio_settings SET lesson_durations = $1, updated_at = NOW()")
        .bind(&minutes)
        .execute(&state.db)
        .await?;
    Ok(Json(LessonDurations { minutes }))
}

/// Items dated in `[from, to)`, by date then time (untimed last).
pub async fn list_agenda(
    _: Trainer,
    State(state): State<AppState>,
    Query(range): Query<DateRange>,
) -> Result<Json<Vec<AgendaItem>>, AppError> {
    let days = (range.to - range.from).num_days();
    if days <= 0 || days > MAX_RANGE_DAYS {
        return Err(AppError::validation(format!(
            "to must be after from and at most {MAX_RANGE_DAYS} days later"
        )));
    }
    let items = sqlx::query_as::<_, AgendaItem>(&format!(
        "SELECT {AGENDA_COLUMNS} FROM agenda_items \
         WHERE on_date >= $1 AND on_date < $2 \
         ORDER BY on_date, time_of_day NULLS LAST, created_at"
    ))
    .bind(range.from)
    .bind(range.to)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(items))
}

pub async fn create_agenda(
    _: Trainer,
    State(state): State<AppState>,
    Json(input): Json<AgendaInput>,
) -> Result<(StatusCode, Json<AgendaItem>), AppError> {
    let clean = clean_agenda(&input)?;
    let item = sqlx::query_as::<_, AgendaItem>(&format!(
        "INSERT INTO agenda_items (on_date, time_of_day, title, note, done) \
         VALUES ($1, $2, $3, $4, $5) RETURNING {AGENDA_COLUMNS}"
    ))
    .bind(input.on_date)
    .bind(clean.time_of_day)
    .bind(clean.title)
    .bind(clean.note)
    .bind(input.done)
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(item)))
}

pub async fn update_agenda(
    _: Trainer,
    State(state): State<AppState>,
    Path(item_id): Path<Uuid>,
    Json(input): Json<AgendaInput>,
) -> Result<Json<AgendaItem>, AppError> {
    let clean = clean_agenda(&input)?;
    let item = sqlx::query_as::<_, AgendaItem>(&format!(
        "UPDATE agenda_items SET on_date = $2, time_of_day = $3, title = $4, note = $5, done = $6 \
         WHERE id = $1 RETURNING {AGENDA_COLUMNS}"
    ))
    .bind(item_id)
    .bind(input.on_date)
    .bind(clean.time_of_day)
    .bind(clean.title)
    .bind(clean.note)
    .bind(input.done)
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok(Json(item))
}

pub async fn delete_agenda(
    _: Trainer,
    State(state): State<AppState>,
    Path(item_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM agenda_items WHERE id = $1")
        .bind(item_id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

use crate::{AppState, auth::Trainer, error::AppError};

const EXERCISE_COLUMNS: &str = "id, day_id, name, sets, reps, rest_seconds, duration_seconds";

#[derive(Serialize)]
pub struct WorkoutDay {
    id: Uuid,
    title: String,
    exercises: Vec<Exercise>,
}

#[derive(Serialize, FromRow)]
pub struct Exercise {
    id: Uuid,
    #[serde(skip)]
    day_id: Uuid,
    name: String,
    sets: i32,
    reps: i32,
    rest_seconds: i32,
    /// Seconds per set for timed exercises; `reps` is 1 then.
    duration_seconds: Option<i32>,
}

#[derive(Deserialize)]
pub struct DayInput {
    title: String,
}

#[derive(Deserialize)]
pub struct ExerciseInput {
    name: String,
    sets: i32,
    reps: i32,
    #[serde(default)]
    rest_seconds: i32,
    #[serde(default)]
    duration_seconds: Option<i32>,
}

fn clean_name(value: &str, field: &str) -> Result<String, AppError> {
    let value = value.trim();
    if value.is_empty() || value.chars().count() > 80 {
        return Err(AppError::validation(format!(
            "{field} must be 1-80 characters"
        )));
    }
    Ok(value.to_owned())
}

fn validate_exercise(input: &ExerciseInput) -> Result<String, AppError> {
    let name = clean_name(&input.name, "name")?;
    if !(1..=20).contains(&input.sets) {
        return Err(AppError::validation("sets must be between 1 and 20"));
    }
    if !(1..=200).contains(&input.reps) {
        return Err(AppError::validation("reps must be between 1 and 200"));
    }
    if !(0..=900).contains(&input.rest_seconds) {
        return Err(AppError::validation(
            "rest_seconds must be between 0 and 900",
        ));
    }
    if input
        .duration_seconds
        .is_some_and(|seconds| !(5..=3600).contains(&seconds))
    {
        return Err(AppError::validation(
            "duration_seconds must be between 5 and 3600",
        ));
    }
    Ok(name)
}

/// Timed exercises store 1 repetition.
fn reps(input: &ExerciseInput) -> i32 {
    if input.duration_seconds.is_some() {
        1
    } else {
        input.reps
    }
}

/// A member's training plan in display order.
pub async fn days_of_member(db: &PgPool, member_id: Uuid) -> Result<Vec<WorkoutDay>, AppError> {
    let days = sqlx::query_as::<_, (Uuid, String)>(
        "SELECT id, title FROM workout_days WHERE member_id = $1 ORDER BY position, created_at",
    )
    .bind(member_id)
    .fetch_all(db)
    .await?;
    let exercises = sqlx::query_as::<_, Exercise>(
        "SELECT e.id, e.day_id, e.name, e.sets, e.reps, e.rest_seconds, e.duration_seconds \
         FROM workout_exercises e JOIN workout_days d ON d.id = e.day_id \
         WHERE d.member_id = $1 ORDER BY e.position, e.created_at",
    )
    .bind(member_id)
    .fetch_all(db)
    .await?;

    let mut plan: Vec<WorkoutDay> = days
        .into_iter()
        .map(|(id, title)| WorkoutDay {
            id,
            title,
            exercises: Vec::new(),
        })
        .collect();
    for exercise in exercises {
        if let Some(day) = plan.iter_mut().find(|day| day.id == exercise.day_id) {
            day.exercises.push(exercise);
        }
    }
    Ok(plan)
}

pub async fn add_day(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<DayInput>,
) -> Result<(StatusCode, Json<WorkoutDay>), AppError> {
    let title = clean_name(&input.title, "title")?;
    // A missing member surfaces as a foreign-key violation -> 404.
    let (id, title) = sqlx::query_as::<_, (Uuid, String)>(
        "INSERT INTO workout_days (member_id, title, position) \
         SELECT $1, $2, COALESCE(MAX(position) + 1, 0) FROM workout_days WHERE member_id = $1 \
         RETURNING id, title",
    )
    .bind(member_id)
    .bind(title)
    .fetch_one(&state.db)
    .await?;
    Ok((
        StatusCode::CREATED,
        Json(WorkoutDay {
            id,
            title,
            exercises: Vec::new(),
        }),
    ))
}

#[derive(Serialize)]
pub struct DayTitle {
    id: Uuid,
    title: String,
}

/// Renames a training day; its exercises stay.
pub async fn rename_day(
    _: Trainer,
    State(state): State<AppState>,
    Path(day_id): Path<Uuid>,
    Json(input): Json<DayInput>,
) -> Result<Json<DayTitle>, AppError> {
    let title = clean_name(&input.title, "title")?;
    let (id, title) = sqlx::query_as::<_, (Uuid, String)>(
        "UPDATE workout_days SET title = $2 WHERE id = $1 RETURNING id, title",
    )
    .bind(day_id)
    .bind(title)
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok(Json(DayTitle { id, title }))
}

pub async fn delete_day(
    _: Trainer,
    State(state): State<AppState>,
    Path(day_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM workout_days WHERE id = $1")
        .bind(day_id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

pub async fn add_exercise(
    _: Trainer,
    State(state): State<AppState>,
    Path(day_id): Path<Uuid>,
    Json(input): Json<ExerciseInput>,
) -> Result<(StatusCode, Json<Exercise>), AppError> {
    let name = validate_exercise(&input)?;
    let exercise = sqlx::query_as::<_, Exercise>(&format!(
        "INSERT INTO workout_exercises \
             (day_id, name, sets, reps, rest_seconds, duration_seconds, position) \
         SELECT $1, $2, $3, $4, $5, $6, COALESCE(MAX(position) + 1, 0) \
         FROM workout_exercises WHERE day_id = $1 \
         RETURNING {EXERCISE_COLUMNS}"
    ))
    .bind(day_id)
    .bind(name)
    .bind(input.sets)
    .bind(reps(&input))
    .bind(input.rest_seconds)
    .bind(input.duration_seconds)
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(exercise)))
}

pub async fn update_exercise(
    _: Trainer,
    State(state): State<AppState>,
    Path(exercise_id): Path<Uuid>,
    Json(input): Json<ExerciseInput>,
) -> Result<Json<Exercise>, AppError> {
    let name = validate_exercise(&input)?;
    let exercise = sqlx::query_as::<_, Exercise>(&format!(
        "UPDATE workout_exercises \
         SET name = $2, sets = $3, reps = $4, rest_seconds = $5, duration_seconds = $6 \
         WHERE id = $1 RETURNING {EXERCISE_COLUMNS}"
    ))
    .bind(exercise_id)
    .bind(name)
    .bind(input.sets)
    .bind(reps(&input))
    .bind(input.rest_seconds)
    .bind(input.duration_seconds)
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok(Json(exercise))
}

pub async fn delete_exercise(
    _: Trainer,
    State(state): State<AppState>,
    Path(exercise_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM workout_exercises WHERE id = $1")
        .bind(exercise_id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

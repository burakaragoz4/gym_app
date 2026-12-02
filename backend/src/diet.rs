use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

use crate::{AppState, auth::Trainer, error::AppError};

const MEAL_COLUMNS: &str = "m.id, m.day_id, m.title, m.description, m.time_of_day";

#[derive(Serialize)]
pub struct DietDay {
    id: Uuid,
    title: String,
    meals: Vec<Meal>,
}

#[derive(Serialize, FromRow)]
pub struct Meal {
    id: Uuid,
    #[serde(skip)]
    day_id: Uuid,
    title: String,
    description: String,
    /// 24-hour "HH:MM", or null.
    time_of_day: Option<String>,
}

#[derive(Serialize)]
pub struct NewPlan {
    id: Uuid,
    created_at: DateTime<Utc>,
}

#[derive(Deserialize)]
pub struct DayInput {
    title: String,
}

#[derive(Deserialize)]
pub struct MealInput {
    title: String,
    #[serde(default)]
    description: String,
    #[serde(default)]
    time_of_day: Option<String>,
}

#[derive(Deserialize)]
pub struct NotesInput {
    notes: String,
}

struct CleanMeal {
    title: String,
    description: String,
    time_of_day: Option<String>,
}

fn clean_title(value: &str) -> Result<String, AppError> {
    let value = value.trim();
    if value.is_empty() || value.chars().count() > 80 {
        return Err(AppError::validation("title must be 1-80 characters"));
    }
    Ok(value.to_owned())
}

pub(crate) fn is_time_of_day(value: &str) -> bool {
    let bytes = value.as_bytes();
    bytes.len() == 5
        && bytes[2] == b':'
        && [0, 1, 3, 4]
            .iter()
            .all(|&index| bytes[index].is_ascii_digit())
        && value[..2].parse::<u8>().is_ok_and(|hour| hour < 24)
        && value[3..].parse::<u8>().is_ok_and(|minute| minute < 60)
}

fn clean_meal(input: &MealInput) -> Result<CleanMeal, AppError> {
    let title = clean_title(&input.title)?;
    let description = input.description.trim();
    if description.chars().count() > 1000 {
        return Err(AppError::validation(
            "description must be at most 1000 characters",
        ));
    }
    let time_of_day = input
        .time_of_day
        .as_deref()
        .map(str::trim)
        .filter(|time| !time.is_empty());
    if time_of_day.is_some_and(|time| !is_time_of_day(time)) {
        return Err(AppError::validation("time_of_day must be HH:MM"));
    }
    Ok(CleanMeal {
        title,
        description: description.to_owned(),
        time_of_day: time_of_day.map(str::to_owned),
    })
}

/// Days and meals of the member's active plan, in display order. Meals with a
/// time come first, earliest first.
pub async fn active_days_of_member(db: &PgPool, member_id: Uuid) -> Result<Vec<DietDay>, AppError> {
    let days = sqlx::query_as::<_, (Uuid, String)>(
        "SELECT d.id, d.title FROM diet_days d JOIN diet_plans p ON p.id = d.plan_id \
         WHERE p.member_id = $1 AND p.archived_at IS NULL \
         ORDER BY d.position, d.created_at",
    )
    .bind(member_id)
    .fetch_all(db)
    .await?;
    let meals = sqlx::query_as::<_, Meal>(&format!(
        "SELECT {MEAL_COLUMNS} FROM diet_meals m \
         JOIN diet_days d ON d.id = m.day_id JOIN diet_plans p ON p.id = d.plan_id \
         WHERE p.member_id = $1 AND p.archived_at IS NULL \
         ORDER BY m.time_of_day NULLS LAST, m.position, m.created_at"
    ))
    .bind(member_id)
    .fetch_all(db)
    .await?;

    let mut plan: Vec<DietDay> = days
        .into_iter()
        .map(|(id, title)| DietDay {
            id,
            title,
            meals: Vec::new(),
        })
        .collect();
    for meal in meals {
        if let Some(day) = plan.iter_mut().find(|day| day.id == meal.day_id) {
            day.meals.push(meal);
        }
    }
    Ok(plan)
}

pub async fn archived_plan_count(db: &PgPool, member_id: Uuid) -> Result<i64, AppError> {
    let (count,) = sqlx::query_as::<_, (i64,)>(
        "SELECT COUNT(*) FROM diet_plans WHERE member_id = $1 AND archived_at IS NOT NULL",
    )
    .bind(member_id)
    .fetch_one(db)
    .await?;
    Ok(count)
}

/// Adds a day to the member's active plan, creating the plan if there is none.
pub async fn add_day(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<DayInput>,
) -> Result<(StatusCode, Json<DietDay>), AppError> {
    let title = clean_title(&input.title)?;
    // A missing member surfaces as a foreign-key violation -> 404.
    let (id, title) = sqlx::query_as::<_, (Uuid, String)>(
        "WITH existing AS ( \
             SELECT id FROM diet_plans WHERE member_id = $1 AND archived_at IS NULL \
         ), created AS ( \
             INSERT INTO diet_plans (member_id) \
             SELECT $1 WHERE NOT EXISTS (SELECT 1 FROM existing) \
             RETURNING id \
         ), plan AS ( \
             SELECT id FROM existing UNION ALL SELECT id FROM created \
         ) \
         INSERT INTO diet_days (plan_id, title, position) \
         SELECT plan.id, $2, \
                (SELECT COALESCE(MAX(position) + 1, 0) FROM diet_days WHERE plan_id = plan.id) \
         FROM plan \
         RETURNING id, title",
    )
    .bind(member_id)
    .bind(title)
    .fetch_one(&state.db)
    .await?;
    Ok((
        StatusCode::CREATED,
        Json(DietDay {
            id,
            title,
            meals: Vec::new(),
        }),
    ))
}

/// Archives the active plan (if any) and starts an empty one.
pub async fn start_new_plan(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
) -> Result<(StatusCode, Json<NewPlan>), AppError> {
    let mut transaction = state.db.begin().await?;
    sqlx::query(
        "UPDATE diet_plans SET archived_at = NOW() WHERE member_id = $1 AND archived_at IS NULL",
    )
    .bind(member_id)
    .execute(&mut *transaction)
    .await?;
    let (id, created_at) = sqlx::query_as::<_, (Uuid, DateTime<Utc>)>(
        "INSERT INTO diet_plans (member_id) VALUES ($1) RETURNING id, created_at",
    )
    .bind(member_id)
    .fetch_one(&mut *transaction)
    .await?;
    transaction.commit().await?;
    Ok((StatusCode::CREATED, Json(NewPlan { id, created_at })))
}

pub async fn set_notes(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<NotesInput>,
) -> Result<StatusCode, AppError> {
    let notes = input.notes.trim();
    if notes.chars().count() > 2000 {
        return Err(AppError::validation(
            "notes must be at most 2000 characters",
        ));
    }
    let updated =
        sqlx::query("UPDATE members SET nutrition_notes = $2, updated_at = NOW() WHERE id = $1")
            .bind(member_id)
            .bind(notes)
            .execute(&state.db)
            .await?;
    if updated.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

// Days and meals of archived plans are history: every write below only matches
// rows of an active plan, so archived ones answer 404.

pub async fn delete_day(
    _: Trainer,
    State(state): State<AppState>,
    Path(day_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query(
        "DELETE FROM diet_days d USING diet_plans p \
         WHERE d.id = $1 AND p.id = d.plan_id AND p.archived_at IS NULL",
    )
    .bind(day_id)
    .execute(&state.db)
    .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

pub async fn add_meal(
    _: Trainer,
    State(state): State<AppState>,
    Path(day_id): Path<Uuid>,
    Json(input): Json<MealInput>,
) -> Result<(StatusCode, Json<Meal>), AppError> {
    let clean = clean_meal(&input)?;
    let meal = sqlx::query_as::<_, Meal>(
        "INSERT INTO diet_meals (day_id, title, description, time_of_day, position) \
         SELECT d.id, $2, $3, $4, \
                (SELECT COALESCE(MAX(position) + 1, 0) FROM diet_meals WHERE day_id = d.id) \
         FROM diet_days d JOIN diet_plans p ON p.id = d.plan_id \
         WHERE d.id = $1 AND p.archived_at IS NULL \
         RETURNING id, day_id, title, description, time_of_day",
    )
    .bind(day_id)
    .bind(clean.title)
    .bind(clean.description)
    .bind(clean.time_of_day)
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok((StatusCode::CREATED, Json(meal)))
}

pub async fn update_meal(
    _: Trainer,
    State(state): State<AppState>,
    Path(meal_id): Path<Uuid>,
    Json(input): Json<MealInput>,
) -> Result<Json<Meal>, AppError> {
    let clean = clean_meal(&input)?;
    let meal = sqlx::query_as::<_, Meal>(&format!(
        "UPDATE diet_meals m SET title = $2, description = $3, time_of_day = $4 \
         FROM diet_days d JOIN diet_plans p ON p.id = d.plan_id \
         WHERE m.id = $1 AND d.id = m.day_id AND p.archived_at IS NULL \
         RETURNING {MEAL_COLUMNS}"
    ))
    .bind(meal_id)
    .bind(clean.title)
    .bind(clean.description)
    .bind(clean.time_of_day)
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok(Json(meal))
}

pub async fn delete_meal(
    _: Trainer,
    State(state): State<AppState>,
    Path(meal_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query(
        "DELETE FROM diet_meals m USING diet_days d, diet_plans p \
         WHERE m.id = $1 AND d.id = m.day_id AND p.id = d.plan_id AND p.archived_at IS NULL",
    )
    .bind(meal_id)
    .execute(&state.db)
    .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

use std::collections::BTreeMap;

use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use chrono::{DateTime, NaiveDate, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{AppState, auth::Trainer, diet, error::AppError, workouts};

const MEMBER_COLUMNS: &str = "id, full_name, phone, goal, status, nutrition_notes, \
     (account_id IS NOT NULL) AS has_account, created_at";
const MEASUREMENT_FIELDS: [&str; 8] = [
    "weight_kg",
    "height_cm",
    "waist_cm",
    "hip_cm",
    "chest_cm",
    "arm_cm",
    "leg_cm",
    "body_fat_percent",
];

#[derive(Serialize, FromRow)]
pub struct Member {
    id: Uuid,
    full_name: String,
    phone: String,
    goal: Option<String>,
    status: String,
    /// Allergies and other notes to keep in mind when planning the diet.
    nutrition_notes: String,
    /// Whether the member has signed up through an invite.
    has_account: bool,
    created_at: DateTime<Utc>,
}

#[derive(Serialize)]
pub struct MemberDetail {
    #[serde(flatten)]
    member: Member,
    workout_days: Vec<workouts::WorkoutDay>,
    /// Days of the active diet plan.
    diet_days: Vec<diet::DietDay>,
    /// How many earlier diet plans are kept as history.
    archived_diet_plans: i64,
    measurements: Vec<Measurement>,
}

#[derive(Serialize)]
pub struct Measurement {
    id: Uuid,
    measured_on: NaiveDate,
    values: BTreeMap<String, f64>,
}

#[derive(Deserialize)]
pub struct MemberInput {
    full_name: String,
    #[serde(default)]
    phone: String,
    #[serde(default)]
    goal: Option<String>,
    /// Ignored on create (new members always start as `new`).
    #[serde(default)]
    status: Option<String>,
}

#[derive(Deserialize)]
pub struct MeasurementInput {
    measured_on: NaiveDate,
    values: BTreeMap<String, f64>,
}

struct CleanMember {
    full_name: String,
    phone: String,
    goal: Option<String>,
}

/// Single spaces and a capital first letter for every word, the Turkish way
/// (i -> İ, ı -> I). The rest of each word is kept as typed.
pub fn name_case(name: &str) -> String {
    name.split_whitespace()
        .map(|word| {
            let mut chars = word.chars();
            let first = match chars.next() {
                Some('i') => "İ".to_owned(),
                Some('ı') => "I".to_owned(),
                Some(c) => c.to_uppercase().collect(),
                None => String::new(),
            };
            first + chars.as_str()
        })
        .collect::<Vec<_>>()
        .join(" ")
}

fn clean_member(input: &MemberInput) -> Result<CleanMember, AppError> {
    let full_name = &name_case(&input.full_name);
    if full_name.is_empty() || full_name.chars().count() > 120 {
        return Err(AppError::validation("full_name must be 1-120 characters"));
    }
    let phone = input.phone.trim();
    if phone.chars().count() > 32 {
        return Err(AppError::validation("phone must be at most 32 characters"));
    }
    let goal = input
        .goal
        .as_deref()
        .map(str::trim)
        .filter(|goal| !goal.is_empty());
    if goal.is_some_and(|goal| goal.chars().count() > 120) {
        return Err(AppError::validation("goal must be at most 120 characters"));
    }
    Ok(CleanMember {
        full_name: full_name.to_owned(),
        phone: phone.to_owned(),
        goal: goal.map(str::to_owned),
    })
}

pub async fn list(
    _: Trainer,
    State(state): State<AppState>,
) -> Result<Json<Vec<Member>>, AppError> {
    let members = sqlx::query_as::<_, Member>(&format!(
        "SELECT {MEMBER_COLUMNS} FROM members ORDER BY created_at DESC, id"
    ))
    .fetch_all(&state.db)
    .await?;
    Ok(Json(members))
}

pub async fn create(
    _: Trainer,
    State(state): State<AppState>,
    Json(input): Json<MemberInput>,
) -> Result<(StatusCode, Json<Member>), AppError> {
    let clean = clean_member(&input)?;
    let member = sqlx::query_as::<_, Member>(&format!(
        "INSERT INTO members (full_name, phone, goal) VALUES ($1, $2, $3) \
         RETURNING {MEMBER_COLUMNS}"
    ))
    .bind(clean.full_name)
    .bind(clean.phone)
    .bind(clean.goal)
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(member)))
}

pub async fn update(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<MemberInput>,
) -> Result<Json<Member>, AppError> {
    let clean = clean_member(&input)?;
    let status = input.status.as_deref().unwrap_or("active");
    if !["new", "active", "passive"].contains(&status) {
        return Err(AppError::validation(
            "status must be new, active or passive",
        ));
    }
    let member = sqlx::query_as::<_, Member>(&format!(
        "UPDATE members SET full_name = $2, phone = $3, goal = $4, status = $5, \
         updated_at = NOW() WHERE id = $1 RETURNING {MEMBER_COLUMNS}"
    ))
    .bind(member_id)
    .bind(clean.full_name)
    .bind(clean.phone)
    .bind(clean.goal)
    .bind(status)
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok(Json(member))
}

/// The member together with everything shown on the profile screen.
pub async fn detail(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
) -> Result<Json<MemberDetail>, AppError> {
    Ok(Json(load_detail(&state.db, member_id).await?))
}

/// Everything about one member that the profile screens show.
pub async fn load_detail(db: &sqlx::PgPool, member_id: Uuid) -> Result<MemberDetail, AppError> {
    let member = sqlx::query_as::<_, Member>(&format!(
        "SELECT {MEMBER_COLUMNS} FROM members WHERE id = $1"
    ))
    .bind(member_id)
    .fetch_optional(db)
    .await?
    .ok_or(AppError::NotFound)?;

    let workout_days = workouts::days_of_member(db, member_id).await?;
    let diet_days = diet::active_days_of_member(db, member_id).await?;
    let archived_diet_plans = diet::archived_plan_count(db, member_id).await?;

    let rows = sqlx::query_as::<_, (Uuid, NaiveDate, String, f64)>(
        "SELECT m.id, m.measured_on, v.field, v.value \
         FROM measurements m JOIN measurement_values v ON v.measurement_id = m.id \
         WHERE m.member_id = $1 \
         ORDER BY m.measured_on DESC, m.created_at DESC, m.id, v.field",
    )
    .bind(member_id)
    .fetch_all(db)
    .await?;
    let mut measurements: Vec<Measurement> = Vec::new();
    for (id, measured_on, field, value) in rows {
        match measurements.last_mut() {
            Some(last) if last.id == id => {
                last.values.insert(field, value);
            }
            _ => measurements.push(Measurement {
                id,
                measured_on,
                values: BTreeMap::from([(field, value)]),
            }),
        }
    }

    Ok(MemberDetail {
        member,
        workout_days,
        diet_days,
        archived_diet_plans,
        measurements,
    })
}

pub async fn add_measurement(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<MeasurementInput>,
) -> Result<(StatusCode, Json<Measurement>), AppError> {
    if input.values.is_empty() {
        return Err(AppError::validation(
            "values must contain at least one field",
        ));
    }
    for (field, value) in &input.values {
        if !MEASUREMENT_FIELDS.contains(&field.as_str()) {
            return Err(AppError::validation(format!(
                "unknown measurement field: {field}"
            )));
        }
        if !value.is_finite() || *value <= 0.0 || *value > 1000.0 {
            return Err(AppError::validation(format!(
                "{field} must be greater than 0 and at most 1000"
            )));
        }
    }

    let mut transaction = state.db.begin().await?;
    let (id,) = sqlx::query_as::<_, (Uuid,)>(
        "INSERT INTO measurements (member_id, measured_on) VALUES ($1, $2) RETURNING id",
    )
    .bind(member_id)
    .bind(input.measured_on)
    .fetch_one(&mut *transaction)
    .await?;
    for (field, value) in &input.values {
        sqlx::query(
            "INSERT INTO measurement_values (measurement_id, field, value) VALUES ($1, $2, $3)",
        )
        .bind(id)
        .bind(field)
        .bind(value)
        .execute(&mut *transaction)
        .await?;
    }
    transaction.commit().await?;

    Ok((
        StatusCode::CREATED,
        Json(Measurement {
            id,
            measured_on: input.measured_on,
            values: input.values,
        }),
    ))
}

pub async fn delete_measurement(
    _: Trainer,
    State(state): State<AppState>,
    Path(measurement_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM measurements WHERE id = $1")
        .bind(measurement_id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// Deletes a member for good: lessons, plans, measurements, photos, invites
/// and payments go with it (database cascades), and so does the member's own
/// app account, whose login then has nothing linked. Passive is the
/// reversible alternative.
pub async fn delete(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let mut tx = state.db.begin().await?;
    let account: Option<Option<Uuid>> =
        sqlx::query_scalar("DELETE FROM members WHERE id = $1 RETURNING account_id")
            .bind(member_id)
            .fetch_optional(&mut *tx)
            .await?;
    let account = account.ok_or(AppError::NotFound)?;
    if let Some(account_id) = account {
        sqlx::query("DELETE FROM accounts WHERE id = $1 AND role = 'member'")
            .bind(account_id)
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
    tracing::info!("the trainer deleted a member");
    Ok(StatusCode::NO_CONTENT)
}

#[cfg(test)]
mod tests {
    use super::name_case;

    #[test]
    fn capitalizes_names_the_turkish_way() {
        assert_eq!(name_case("  musab   yücel "), "Musab Yücel");
        assert_eq!(name_case("ilknur ışık"), "İlknur Işık");
        assert_eq!(name_case("çağla öztürk"), "Çağla Öztürk");
        assert_eq!(name_case("DeLorean mcDonald"), "DeLorean McDonald");
    }
}

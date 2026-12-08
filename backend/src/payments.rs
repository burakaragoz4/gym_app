//! Monthly fees and payments: what each member owes the trainer and what
//! has been paid. Trainer-only; the member endpoints never include these.
//!
//! A month stands alone: what is due is that month's fee minus that month's
//! payments, so an unpaid month does not roll into the next.

use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use chrono::{Datelike, NaiveDate};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{AppState, auth::Trainer, error::AppError};

const MAX_CENTS: i64 = 100_000_000;

#[derive(Deserialize)]
pub struct MonthQuery {
    /// `YYYY-MM`.
    month: String,
}

/// First day of the month and of the next one.
fn month_range(month: &str) -> Result<(NaiveDate, NaiveDate), AppError> {
    let start = NaiveDate::parse_from_str(&format!("{month}-01"), "%Y-%m-%d")
        .map_err(|_| AppError::validation("month must be YYYY-MM"))?;
    let end = if start.month() == 12 {
        NaiveDate::from_ymd_opt(start.year() + 1, 1, 1)
    } else {
        NaiveDate::from_ymd_opt(start.year(), start.month() + 1, 1)
    }
    .ok_or_else(|| AppError::validation("month must be YYYY-MM"))?;
    Ok((start, end))
}

#[derive(Serialize, FromRow)]
pub struct Payment {
    id: Uuid,
    paid_on: NaiveDate,
    amount_cents: i64,
    note: String,
}

#[derive(Serialize)]
pub struct MemberMonth {
    /// Null when no fee is set.
    monthly_cents: Option<i64>,
    paid_cents: i64,
    /// Fee minus payments, never below zero; null without a fee.
    due_cents: Option<i64>,
    payments: Vec<Payment>,
}

async fn member_exists(db: &sqlx::PgPool, member_id: Uuid) -> Result<(), AppError> {
    let found: Option<Uuid> = sqlx::query_scalar("SELECT id FROM members WHERE id = $1")
        .bind(member_id)
        .fetch_optional(db)
        .await?;
    found.map(|_| ()).ok_or(AppError::NotFound)
}

/// One member's fee and the payments of a month, oldest first.
pub async fn member_month(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Query(query): Query<MonthQuery>,
) -> Result<Json<MemberMonth>, AppError> {
    let (start, end) = month_range(&query.month)?;
    member_exists(&state.db, member_id).await?;
    let monthly_cents: Option<i64> =
        sqlx::query_scalar("SELECT monthly_cents FROM member_fees WHERE member_id = $1")
            .bind(member_id)
            .fetch_optional(&state.db)
            .await?;
    let payments = sqlx::query_as::<_, Payment>(
        "SELECT id, paid_on, amount_cents, note FROM payments \
         WHERE member_id = $1 AND paid_on >= $2 AND paid_on < $3 \
         ORDER BY paid_on, created_at",
    )
    .bind(member_id)
    .bind(start)
    .bind(end)
    .fetch_all(&state.db)
    .await?;
    let paid_cents = payments.iter().map(|payment| payment.amount_cents).sum();
    Ok(Json(MemberMonth {
        monthly_cents,
        paid_cents,
        due_cents: monthly_cents.map(|fee| (fee - paid_cents).max(0)),
        payments,
    }))
}

#[derive(Deserialize)]
pub struct FeeInput {
    /// Null removes the fee.
    monthly_cents: Option<i64>,
}

pub async fn set_fee(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<FeeInput>,
) -> Result<StatusCode, AppError> {
    member_exists(&state.db, member_id).await?;
    match input.monthly_cents {
        None => {
            sqlx::query("DELETE FROM member_fees WHERE member_id = $1")
                .bind(member_id)
                .execute(&state.db)
                .await?;
        }
        Some(cents) => {
            if !(0..=MAX_CENTS).contains(&cents) {
                return Err(AppError::validation("monthly_cents must be 0-100000000"));
            }
            sqlx::query(
                "INSERT INTO member_fees (member_id, monthly_cents) VALUES ($1, $2) \
                 ON CONFLICT (member_id) DO UPDATE \
                 SET monthly_cents = EXCLUDED.monthly_cents, updated_at = NOW()",
            )
            .bind(member_id)
            .bind(cents)
            .execute(&state.db)
            .await?;
        }
    }
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct PaymentInput {
    paid_on: NaiveDate,
    amount_cents: i64,
    #[serde(default)]
    note: String,
}

pub async fn add_payment(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
    Json(input): Json<PaymentInput>,
) -> Result<(StatusCode, Json<Payment>), AppError> {
    if !(1..=MAX_CENTS).contains(&input.amount_cents) {
        return Err(AppError::validation("amount_cents must be 1-100000000"));
    }
    let note = input.note.trim();
    if note.chars().count() > 200 {
        return Err(AppError::validation("note must be at most 200 characters"));
    }
    if input.paid_on > chrono::Utc::now().date_naive() + chrono::Duration::days(1) {
        return Err(AppError::validation("paid_on cannot be in the future"));
    }
    // A missing member fails the foreign key -> 404.
    let payment = sqlx::query_as::<_, Payment>(
        "INSERT INTO payments (member_id, paid_on, amount_cents, note) VALUES ($1, $2, $3, $4) \
         RETURNING id, paid_on, amount_cents, note",
    )
    .bind(member_id)
    .bind(input.paid_on)
    .bind(input.amount_cents)
    .bind(note)
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(payment)))
}

pub async fn delete_payment(
    _: Trainer,
    State(state): State<AppState>,
    Path(payment_id): Path<Uuid>,
) -> Result<StatusCode, AppError> {
    let deleted = sqlx::query("DELETE FROM payments WHERE id = $1")
        .bind(payment_id)
        .execute(&state.db)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Serialize, FromRow)]
pub struct MemberBalance {
    member_id: Uuid,
    full_name: String,
    monthly_cents: i64,
    paid_cents: i64,
    due_cents: i64,
}

#[derive(Serialize)]
pub struct Summary {
    /// Sum of the fees of members not passive.
    expected_cents: i64,
    /// Everything paid in the month, by anyone.
    collected_cents: i64,
    /// Sum of what is still due.
    outstanding_cents: i64,
    /// Members with a fee, most owed first.
    members: Vec<MemberBalance>,
}

/// The studio's month: what was expected, collected and is still due.
pub async fn summary(
    _: Trainer,
    State(state): State<AppState>,
    Query(query): Query<MonthQuery>,
) -> Result<Json<Summary>, AppError> {
    let (start, end) = month_range(&query.month)?;
    let members = sqlx::query_as::<_, MemberBalance>(
        "SELECT m.id AS member_id, m.full_name, f.monthly_cents, \
                COALESCE(p.paid, 0)::BIGINT AS paid_cents, \
                GREATEST(f.monthly_cents - COALESCE(p.paid, 0), 0)::BIGINT AS due_cents \
         FROM member_fees f \
         JOIN members m ON m.id = f.member_id AND m.status <> 'passive' \
         LEFT JOIN ( \
             SELECT member_id, SUM(amount_cents) AS paid FROM payments \
             WHERE paid_on >= $1 AND paid_on < $2 GROUP BY member_id \
         ) p ON p.member_id = m.id \
         ORDER BY due_cents DESC, m.full_name",
    )
    .bind(start)
    .bind(end)
    .fetch_all(&state.db)
    .await?;
    let collected_cents: i64 = sqlx::query_scalar(
        "SELECT COALESCE(SUM(amount_cents), 0)::BIGINT FROM payments \
         WHERE paid_on >= $1 AND paid_on < $2",
    )
    .bind(start)
    .bind(end)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(Summary {
        expected_cents: members.iter().map(|m| m.monthly_cents).sum(),
        collected_cents,
        outstanding_cents: members.iter().map(|m| m.due_cents).sum(),
        members,
    }))
}

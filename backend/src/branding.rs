//! Studio-wide design tokens. Anyone may read them (the sign-in screen is
//! branded too); only the trainer may change them. They are plain values,
//! never code, so a change cannot alter how the apps behave.

use axum::{Json, extract::State};
use serde::{Deserialize, Serialize};

use crate::{AppState, auth::Trainer, error::AppError};

#[derive(Serialize, Deserialize, sqlx::FromRow)]
pub struct Branding {
    /// `#RRGGBB`, or null for the default.
    accent_color: Option<String>,
}

/// Uppercases and checks `#RRGGBB`.
fn clean_color(value: &str) -> Option<String> {
    let value = value.trim().to_ascii_uppercase();
    let hex = value.strip_prefix('#')?;
    (hex.len() == 6 && hex.chars().all(|c| c.is_ascii_hexdigit())).then_some(value)
}

pub async fn get(State(state): State<AppState>) -> Result<Json<Branding>, AppError> {
    Ok(Json(
        sqlx::query_as::<_, Branding>("SELECT accent_color FROM branding")
            .fetch_one(&state.db)
            .await?,
    ))
}

pub async fn put(
    _: Trainer,
    State(state): State<AppState>,
    Json(input): Json<Branding>,
) -> Result<Json<Branding>, AppError> {
    let accent_color = match input.accent_color.as_deref() {
        None => None,
        Some(value) => Some(
            clean_color(value)
                .ok_or_else(|| AppError::validation("accent_color must be #RRGGBB"))?,
        ),
    };
    let saved = sqlx::query_as::<_, Branding>(
        "UPDATE branding SET accent_color = $1, updated_at = NOW() RETURNING accent_color",
    )
    .bind(accent_color)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(saved))
}

#[cfg(test)]
mod tests {
    use super::clean_color;

    #[test]
    fn accepts_only_hex_colors() {
        assert_eq!(clean_color(" #c9f36a ").as_deref(), Some("#C9F36A"));
        for bad in ["C9F36A", "#C9F36", "#C9F36AZ", "#GGGGGG", "red", ""] {
            assert_eq!(clean_color(bad), None, "{bad}");
        }
    }
}

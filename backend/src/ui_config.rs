//! Remote UI settings: texts, theme, layout, lists, content blocks and app
//! switches that the supervisor changes in the web panel without an App Store
//! release.
//!
//! Only data is sent, never code: the app draws everything with components it
//! already ships, so a published change cannot add behaviour that App Review
//! has not seen. Every field is checked here so a typo in the panel can never
//! reach phones; the app also falls back to its built-in defaults.

use std::collections::BTreeMap;

use axum::{
    Json,
    extract::{FromRequestParts, Path, State},
    http::{HeaderValue, StatusCode, header, request::Parts},
    response::{IntoResponse, Response},
};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use uuid::Uuid;

use crate::{AppState, auth::SignedIn, error::AppError};

/// Largest accepted configuration, as JSON.
const MAX_BYTES: usize = 256 * 1024;

// ---------------------------------------------------------------- schema

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct UiConfig {
    /// Text overrides by key; a missing key keeps the app's own text.
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub texts: BTreeMap<String, String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub theme: Option<Theme>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub layout: Option<Layout>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub lists: Option<Lists>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub blocks: Vec<Block>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub app: Option<AppSettings>,
    /// Feature switches; a missing one is on.
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub features: BTreeMap<String, bool>,
    /// Fields of the measurement form, in order; missing keeps
    /// [DEFAULT_MEASUREMENTS].
    #[serde(skip_serializing_if = "Option::is_none")]
    pub measurements: Option<Vec<MeasurementField>>,
}

/// One value the trainer can record in a measurement.
#[derive(Serialize, Deserialize, Clone)]
#[serde(deny_unknown_fields)]
pub struct MeasurementField {
    /// Stored name, e.g. `muscle_mass_kg`; never change it once used.
    pub key: String,
    pub label: String,
    #[serde(default)]
    pub unit: String,
    pub min: f64,
    pub max: f64,
    /// `body` (weight, fat, ...) or `girth` (waist, arm, ...).
    #[serde(default = "body_group")]
    pub group: String,
}

fn body_group() -> String {
    "body".to_owned()
}

pub const MEASUREMENT_GROUPS: &[&str] = &["body", "girth"];

/// Built-in measurement fields: (key, label, unit, min, max, group). The app
/// ships the same list.
pub const DEFAULT_MEASUREMENTS: &[(&str, &str, &str, f64, f64, &str)] = &[
    ("weight_kg", "Kilo", "kg", 20.0, 300.0, "body"),
    ("height_cm", "Boy", "cm", 100.0, 250.0, "body"),
    ("body_fat_percent", "Yağ oranı", "%", 2.0, 70.0, "body"),
    ("muscle_mass_kg", "Kas kütlesi", "kg", 5.0, 150.0, "body"),
    ("waist_cm", "Bel", "cm", 30.0, 250.0, "girth"),
    ("hip_cm", "Kalça", "cm", 30.0, 250.0, "girth"),
    ("chest_cm", "Göğüs", "cm", 30.0, 250.0, "girth"),
    ("arm_cm", "Kol", "cm", 10.0, 100.0, "girth"),
    ("leg_cm", "Bacak", "cm", 20.0, 150.0, "girth"),
];

/// A stored field name: a-z first, then a-z, 0-9 or _, 2-40 characters.
pub fn is_field_key(key: &str) -> bool {
    let mut chars = key.chars();
    matches!(chars.next(), Some('a'..='z'))
        && (2..=40).contains(&key.len())
        && chars.all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_')
}

/// Field names the API accepts in a new measurement: the built-in ones (older
/// apps send those) and any the live settings add.
pub async fn measurement_keys(db: &sqlx::PgPool) -> Result<Vec<String>, AppError> {
    let mut keys: Vec<String> = DEFAULT_MEASUREMENTS
        .iter()
        .map(|(key, ..)| (*key).to_owned())
        .collect();
    let live: Option<Value> = sqlx::query_scalar(
        "SELECT config -> 'measurements' FROM ui_configs WHERE published_at IS NOT NULL \
         ORDER BY published_at DESC LIMIT 1",
    )
    .fetch_optional(db)
    .await?
    .flatten();
    if let Some(Value::Array(fields)) = live {
        for field in fields {
            if let Some(key) = field.get("key").and_then(Value::as_str)
                && !keys.iter().any(|known| known == key)
            {
                keys.push(key.to_owned());
            }
        }
    }
    Ok(keys)
}

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Theme {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub light: Option<Palette>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub dark: Option<Palette>,
    /// Multiplies every corner radius; 1 keeps the design as shipped.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub radius_scale: Option<f64>,
}

/// `#RRGGBB` colors; a missing one keeps the default.
#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Palette {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub accent: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub ink: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub canvas: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub surface: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub muted: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub hero: Option<String>,
}

/// Section order; a section left out is hidden.
#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Layout {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub trainer_home: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub member_home: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub trainer_quick_actions: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub member_quick_actions: Option<Vec<String>>,
}

pub const TRAINER_HOME_SECTIONS: &[&str] = &[
    "hero",
    "requests",
    "overview",
    "quick_actions",
    "today_schedule",
    "recent_members",
    "blocks_top",
    "blocks_bottom",
];
pub const MEMBER_HOME_SECTIONS: &[&str] = &[
    "hero",
    "quick_actions",
    "lessons",
    "last_measurement",
    "blocks_top",
    "blocks_bottom",
];
pub const TRAINER_QUICK_ACTIONS: &[&str] = &["add_member", "plan_lesson", "find_members"];
pub const MEMBER_QUICK_ACTIONS: &[&str] = &["request", "workout", "diet", "measurements"];

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Lists {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub lesson_types: Option<Vec<LessonType>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub exercise_suggestions: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub timed_exercises: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub member_goals: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub workout_day_suggestions: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub home_taglines: Option<Vec<String>>,
}

#[derive(Serialize, Deserialize, Clone)]
#[serde(deny_unknown_fields)]
pub struct LessonType {
    pub name: String,
    pub color: String,
}

/// Components placed in a slot of a screen, shown to an audience in a time
/// window.
#[derive(Serialize, Deserialize, Clone)]
#[serde(deny_unknown_fields)]
pub struct Block {
    pub id: String,
    pub slot: String,
    #[serde(default = "everyone")]
    pub audience: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub starts_at: Option<DateTime<Utc>>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ends_at: Option<DateTime<Utc>>,
    /// Lets the user close it; it then stays hidden on that phone.
    #[serde(default)]
    pub dismissible: bool,
    pub items: Vec<BlockItem>,
}

fn everyone() -> String {
    "all".to_owned()
}

pub const SLOTS: &[&str] = &["home_top", "home_bottom"];
pub const AUDIENCES: &[&str] = &["all", "trainer", "member"];

#[derive(Serialize, Deserialize, Clone)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum BlockItem {
    Text {
        text: String,
        #[serde(default = "body_style")]
        style: String,
    },
    Card {
        title: String,
        #[serde(default)]
        body: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        icon: Option<String>,
        #[serde(default = "neutral")]
        tone: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<Action>,
    },
    Image {
        url: String,
        #[serde(default = "wide")]
        aspect: f64,
        #[serde(default)]
        alt: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<Action>,
    },
    Button {
        label: String,
        action: Action,
        #[serde(default = "primary")]
        style: String,
    },
    Divider {},
}

fn body_style() -> String {
    "body".to_owned()
}
fn neutral() -> String {
    "neutral".to_owned()
}
fn wide() -> f64 {
    16.0 / 9.0
}
fn primary() -> String {
    "primary".to_owned()
}

pub const TEXT_STYLES: &[&str] = &["title", "body", "caption"];
pub const TONES: &[&str] = &["neutral", "accent", "success", "warning", "danger"];
pub const BUTTON_STYLES: &[&str] = &["primary", "secondary"];
/// Material icon names the app knows how to draw.
pub const ICONS: &[&str] = &[
    "info", "star", "bolt", "event", "fitness", "food", "scale", "campaign", "gift", "heart",
    "warning", "check", "photo", "chat",
];

/// What a tapped block does; only screens the app already has.
#[derive(Serialize, Deserialize, Clone)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
pub enum Action {
    /// An https page in the in-app browser.
    Url { url: String },
    /// Switches to a tab of the current app.
    Tab { tab: String },
    /// Members: opens the lesson request form.
    RequestLesson {},
}

pub const TABS: &[&str] = &[
    "home",
    "schedule",
    "members",
    "profile",
    "workout",
    "diet",
    "measurements",
];

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct AppSettings {
    /// Builds below this see a blocking "please update" screen.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub min_build: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub update_message: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub store_url: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub maintenance: Option<Maintenance>,
}

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Maintenance {
    pub enabled: bool,
    pub message: String,
}

/// Switches that hide a feature the app already has.
pub const FEATURES: &[&str] = &[
    "lesson_requests",
    "member_cancel",
    "progress_photos",
    "member_nutrition_notes",
    "trainer_demo",
    "payments",
    "exercise_videos",
];

// ------------------------------------------------------------ validation

fn bad(message: impl Into<String>) -> AppError {
    AppError::validation(message)
}

fn color(value: &str, field: &str) -> Result<(), AppError> {
    let ok = value.len() == 7
        && value.starts_with('#')
        && value[1..].chars().all(|c| c.is_ascii_hexdigit());
    if ok {
        Ok(())
    } else {
        Err(bad(format!("{field} must be #RRGGBB")))
    }
}

fn text(value: &str, field: &str, max: usize) -> Result<(), AppError> {
    if value.trim().is_empty() || value.chars().count() > max {
        return Err(bad(format!("{field} must be 1-{max} characters")));
    }
    Ok(())
}

fn one_of(value: &str, allowed: &[&str], field: &str) -> Result<(), AppError> {
    if allowed.contains(&value) {
        Ok(())
    } else {
        Err(bad(format!(
            "{field} must be one of: {}",
            allowed.join(", ")
        )))
    }
}

fn https(url: &str, field: &str) -> Result<(), AppError> {
    if url.starts_with("https://") && url.len() <= 500 && !url.contains(char::is_whitespace) {
        Ok(())
    } else {
        Err(bad(format!("{field} must be an https:// address")))
    }
}

fn sections(list: &Option<Vec<String>>, allowed: &[&str], field: &str) -> Result<(), AppError> {
    let Some(list) = list else { return Ok(()) };
    let mut seen = Vec::new();
    for item in list {
        one_of(item, allowed, field)?;
        if seen.contains(&item) {
            return Err(bad(format!("{field} lists {item} twice")));
        }
        seen.push(item);
    }
    Ok(())
}

fn strings(list: &Option<Vec<String>>, field: &str, max_items: usize) -> Result<(), AppError> {
    let Some(list) = list else { return Ok(()) };
    if list.len() > max_items {
        return Err(bad(format!("{field} may have at most {max_items} entries")));
    }
    for item in list {
        text(item, field, 120)?;
    }
    Ok(())
}

fn action(action: &Action) -> Result<(), AppError> {
    match action {
        Action::Url { url } => https(url, "action.url"),
        Action::Tab { tab } => one_of(tab, TABS, "action.tab"),
        Action::RequestLesson {} => Ok(()),
    }
}

impl UiConfig {
    pub fn validate(&self) -> Result<(), AppError> {
        if self.texts.len() > 2000 {
            return Err(bad("at most 2000 texts"));
        }
        for (key, value) in &self.texts {
            let key_ok = !key.is_empty()
                && key.len() <= 80
                && key
                    .chars()
                    .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_' || c == '.');
            if !key_ok {
                return Err(bad(format!("text key {key:?} must be a-z, 0-9, _ or .")));
            }
            if value.chars().count() > 600 {
                return Err(bad(format!("text {key} must be at most 600 characters")));
            }
        }
        if let Some(theme) = &self.theme {
            for (name, palette) in [("light", &theme.light), ("dark", &theme.dark)] {
                let Some(palette) = palette else { continue };
                for (field, value) in [
                    ("accent", &palette.accent),
                    ("ink", &palette.ink),
                    ("canvas", &palette.canvas),
                    ("surface", &palette.surface),
                    ("muted", &palette.muted),
                    ("hero", &palette.hero),
                ] {
                    if let Some(value) = value {
                        color(value, &format!("theme.{name}.{field}"))?;
                    }
                }
            }
            if let Some(scale) = theme.radius_scale
                && !(0.0..=2.0).contains(&scale)
            {
                return Err(bad("theme.radius_scale must be between 0 and 2"));
            }
        }
        if let Some(layout) = &self.layout {
            sections(
                &layout.trainer_home,
                TRAINER_HOME_SECTIONS,
                "layout.trainer_home",
            )?;
            sections(
                &layout.member_home,
                MEMBER_HOME_SECTIONS,
                "layout.member_home",
            )?;
            sections(
                &layout.trainer_quick_actions,
                TRAINER_QUICK_ACTIONS,
                "layout.trainer_quick_actions",
            )?;
            sections(
                &layout.member_quick_actions,
                MEMBER_QUICK_ACTIONS,
                "layout.member_quick_actions",
            )?;
        }
        if let Some(lists) = &self.lists {
            if let Some(types) = &lists.lesson_types {
                if types.is_empty() || types.len() > 12 {
                    return Err(bad("lists.lesson_types must have 1-12 entries"));
                }
                for item in types {
                    text(&item.name, "lists.lesson_types.name", 60)?;
                    color(&item.color, "lists.lesson_types.color")?;
                }
            }
            strings(
                &lists.exercise_suggestions,
                "lists.exercise_suggestions",
                40,
            )?;
            strings(&lists.timed_exercises, "lists.timed_exercises", 40)?;
            strings(&lists.member_goals, "lists.member_goals", 20)?;
            strings(
                &lists.workout_day_suggestions,
                "lists.workout_day_suggestions",
                20,
            )?;
            strings(&lists.home_taglines, "lists.home_taglines", 200)?;
        }
        if self.blocks.len() > 30 {
            return Err(bad("at most 30 blocks"));
        }
        let mut ids = Vec::new();
        for block in &self.blocks {
            text(&block.id, "blocks.id", 40)?;
            if ids.contains(&&block.id) {
                return Err(bad(format!("block id {} is used twice", block.id)));
            }
            ids.push(&block.id);
            one_of(&block.slot, SLOTS, "blocks.slot")?;
            one_of(&block.audience, AUDIENCES, "blocks.audience")?;
            if let (Some(from), Some(to)) = (block.starts_at, block.ends_at)
                && to <= from
            {
                return Err(bad(format!(
                    "block {}: ends_at must be after starts_at",
                    block.id
                )));
            }
            if block.items.is_empty() || block.items.len() > 12 {
                return Err(bad(format!("block {} must have 1-12 items", block.id)));
            }
            for item in &block.items {
                match item {
                    BlockItem::Text { text: value, style } => {
                        text(value, "text.text", 1000)?;
                        one_of(style, TEXT_STYLES, "text.style")?;
                    }
                    BlockItem::Card {
                        title,
                        body,
                        icon,
                        tone,
                        action: tap,
                    } => {
                        text(title, "card.title", 120)?;
                        if body.chars().count() > 1000 {
                            return Err(bad("card.body must be at most 1000 characters"));
                        }
                        if let Some(icon) = icon {
                            one_of(icon, ICONS, "card.icon")?;
                        }
                        one_of(tone, TONES, "card.tone")?;
                        if let Some(tap) = tap {
                            action(tap)?;
                        }
                    }
                    BlockItem::Image {
                        url,
                        aspect,
                        alt,
                        action: tap,
                    } => {
                        https(url, "image.url")?;
                        if !(0.25..=4.0).contains(aspect) {
                            return Err(bad("image.aspect must be between 0.25 and 4"));
                        }
                        if alt.chars().count() > 200 {
                            return Err(bad("image.alt must be at most 200 characters"));
                        }
                        if let Some(tap) = tap {
                            action(tap)?;
                        }
                    }
                    BlockItem::Button {
                        label,
                        action: tap,
                        style,
                    } => {
                        text(label, "button.label", 40)?;
                        one_of(style, BUTTON_STYLES, "button.style")?;
                        action(tap)?;
                    }
                    BlockItem::Divider {} => {}
                }
            }
        }
        if let Some(app) = &self.app {
            if let Some(message) = &app.update_message {
                text(message, "app.update_message", 300)?;
            }
            if let Some(url) = &app.store_url {
                https(url, "app.store_url")?;
            }
            if let Some(maintenance) = &app.maintenance
                && maintenance.enabled
            {
                text(&maintenance.message, "app.maintenance.message", 300)?;
            }
        }
        for key in self.features.keys() {
            one_of(key, FEATURES, "features")?;
        }
        if let Some(fields) = &self.measurements {
            if fields.is_empty() || fields.len() > 24 {
                return Err(bad("measurements must have 1-24 fields"));
            }
            let mut keys = Vec::new();
            for field in fields {
                if !is_field_key(&field.key) {
                    return Err(bad(format!(
                        "measurement key {:?} must start with a-z and use only a-z, 0-9 or _ (2-40 characters)",
                        field.key
                    )));
                }
                if keys.contains(&&field.key) {
                    return Err(bad(format!("measurement {} is listed twice", field.key)));
                }
                keys.push(&field.key);
                text(&field.label, "measurements.label", 30)?;
                if field.unit.chars().count() > 8 {
                    return Err(bad("measurements.unit must be at most 8 characters"));
                }
                let range_ok = field.min.is_finite()
                    && field.max.is_finite()
                    && field.min > 0.0
                    && field.max <= 1000.0
                    && field.min < field.max;
                if !range_ok {
                    return Err(bad(format!(
                        "measurement {}: min and max must satisfy 0 < min < max <= 1000",
                        field.key
                    )));
                }
                one_of(&field.group, MEASUREMENT_GROUPS, "measurements.group")?;
            }
        }
        Ok(())
    }
}

// ------------------------------------------------------------- endpoints

/// The live configuration, for every app, signed in or not.
#[derive(Serialize)]
pub struct Live {
    /// 0 when nothing has been published.
    version: i64,
    config: Value,
}

pub async fn live(State(state): State<AppState>) -> Result<Response, AppError> {
    let row: Option<(i64, Value)> = sqlx::query_as(
        "SELECT id, config FROM ui_configs WHERE published_at IS NOT NULL \
         ORDER BY published_at DESC LIMIT 1",
    )
    .fetch_optional(&state.db)
    .await?;
    let (version, config) = row.unwrap_or((0, Value::Object(Default::default())));
    let mut response = Json(Live { version, config }).into_response();
    // Phones ask at start-up; a minute of caching spares the server.
    response.headers_mut().insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static("public, max-age=60"),
    );
    Ok(response)
}

/// Proof that the caller may edit the remote UI.
pub struct Supervisor {
    pub account_id: Uuid,
}

impl FromRequestParts<AppState> for Supervisor {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let account = SignedIn::from_request_parts(parts, state)
            .await?
            .account
            .filter(|account| account.is_active)
            .ok_or(AppError::Forbidden)?;
        let supervisor: bool =
            sqlx::query_scalar("SELECT is_supervisor FROM accounts WHERE id = $1")
                .bind(account.id)
                .fetch_one(&state.db)
                .await?;
        if !supervisor {
            return Err(AppError::Forbidden);
        }
        Ok(Self {
            account_id: account.id,
        })
    }
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Revision {
    id: i64,
    note: String,
    created_at: DateTime<Utc>,
    published_at: Option<DateTime<Utc>>,
    created_by: Option<String>,
}

#[derive(Serialize)]
pub struct Workspace {
    /// The newest saved configuration (what the editor opens).
    draft: Value,
    draft_id: Option<i64>,
    live_id: Option<i64>,
    /// Lets the panel offer only valid choices.
    catalog: Value,
}

fn catalog() -> Value {
    serde_json::json!({
        "trainer_home": TRAINER_HOME_SECTIONS,
        "member_home": MEMBER_HOME_SECTIONS,
        "trainer_quick_actions": TRAINER_QUICK_ACTIONS,
        "member_quick_actions": MEMBER_QUICK_ACTIONS,
        "slots": SLOTS,
        "audiences": AUDIENCES,
        "text_styles": TEXT_STYLES,
        "tones": TONES,
        "button_styles": BUTTON_STYLES,
        "icons": ICONS,
        "tabs": TABS,
        "features": FEATURES,
        "measurement_groups": MEASUREMENT_GROUPS,
        "default_measurements": DEFAULT_MEASUREMENTS
            .iter()
            .map(|(key, label, unit, min, max, group)| serde_json::json!({
                "key": key, "label": label, "unit": unit,
                "min": min, "max": max, "group": group,
            }))
            .collect::<Vec<_>>(),
    })
}

pub async fn workspace(
    _: Supervisor,
    State(state): State<AppState>,
) -> Result<Json<Workspace>, AppError> {
    let draft: Option<(i64, Value)> =
        sqlx::query_as("SELECT id, config FROM ui_configs ORDER BY id DESC LIMIT 1")
            .fetch_optional(&state.db)
            .await?;
    let live_id: Option<i64> = sqlx::query_scalar(
        "SELECT id FROM ui_configs WHERE published_at IS NOT NULL \
         ORDER BY published_at DESC LIMIT 1",
    )
    .fetch_optional(&state.db)
    .await?;
    let (draft_id, draft) = match draft {
        Some((id, config)) => (Some(id), config),
        None => (None, Value::Object(Default::default())),
    };
    Ok(Json(Workspace {
        draft,
        draft_id,
        live_id,
        catalog: catalog(),
    }))
}

#[derive(Deserialize)]
pub struct SaveInput {
    config: Value,
    #[serde(default)]
    note: String,
}

#[derive(Serialize)]
pub struct Saved {
    id: i64,
}

/// Saves a new draft after checking it; nothing reaches phones until it is
/// published.
pub async fn save(
    supervisor: Supervisor,
    State(state): State<AppState>,
    Json(input): Json<SaveInput>,
) -> Result<(StatusCode, Json<Saved>), AppError> {
    let size = serde_json::to_vec(&input.config)
        .map(|bytes| bytes.len())
        .unwrap_or(usize::MAX);
    if size > MAX_BYTES {
        return Err(bad("configuration must be at most 256 KB"));
    }
    let config: UiConfig = serde_json::from_value(input.config)
        .map_err(|error| bad(format!("invalid configuration: {error}")))?;
    config.validate()?;
    let note = input.note.trim();
    if note.chars().count() > 200 {
        return Err(bad("note must be at most 200 characters"));
    }
    // Stored in its normalized form, so the app reads exactly what passed.
    let normalized = serde_json::to_value(&config).map_err(|_| AppError::Internal)?;
    let id: i64 = sqlx::query_scalar(
        "INSERT INTO ui_configs (config, note, created_by) VALUES ($1, $2, $3) RETURNING id",
    )
    .bind(normalized)
    .bind(note)
    .bind(supervisor.account_id)
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(Saved { id })))
}

/// Makes a saved revision live; publishing an older one rolls back to it.
pub async fn publish(
    _: Supervisor,
    State(state): State<AppState>,
    Path(id): Path<i64>,
) -> Result<StatusCode, AppError> {
    let updated = sqlx::query("UPDATE ui_configs SET published_at = NOW() WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    if updated.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// Turns the remote UI off: phones go back to their built-in design.
pub async fn unpublish(
    _: Supervisor,
    State(state): State<AppState>,
) -> Result<StatusCode, AppError> {
    sqlx::query("UPDATE ui_configs SET published_at = NULL WHERE published_at IS NOT NULL")
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn history(
    _: Supervisor,
    State(state): State<AppState>,
) -> Result<Json<Vec<Revision>>, AppError> {
    Ok(Json(
        sqlx::query_as::<_, Revision>(
            "SELECT r.id, r.note, r.created_at, r.published_at, a.email AS created_by \
             FROM ui_configs r LEFT JOIN accounts a ON a.id = r.created_by \
             ORDER BY r.id DESC LIMIT 100",
        )
        .fetch_all(&state.db)
        .await?,
    ))
}

/// One revision's configuration, to compare or restore it in the editor.
pub async fn revision(
    _: Supervisor,
    State(state): State<AppState>,
    Path(id): Path<i64>,
) -> Result<Json<Value>, AppError> {
    let config: Value = sqlx::query_scalar("SELECT config FROM ui_configs WHERE id = $1")
        .bind(id)
        .fetch_optional(&state.db)
        .await?
        .ok_or(AppError::NotFound)?;
    Ok(Json(config))
}

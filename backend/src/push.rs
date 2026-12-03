//! Push notifications through Firebase Cloud Messaging (HTTP v1).
//!
//! Handlers only queue rows in `notifications`; [run] sends them, so a slow or
//! unreachable FCM never delays an API call and nothing is lost while the
//! service account is missing.

use std::{path::Path, sync::Arc, time::Duration as StdDuration};

use axum::{Json, extract::State, http::StatusCode};
use chrono::{DateTime, Duration, FixedOffset, Utc};
use jsonwebtoken::{Algorithm, EncodingKey, Header, encode};
use serde::{Deserialize, Serialize};
use serde_json::json;
use sqlx::{PgPool, Postgres, Transaction};
use tokio::sync::Mutex;
use uuid::Uuid;

use crate::{
    AppState,
    auth::{AnyAccount, SignedIn},
    error::AppError,
};

const SCOPE: &str = "https://www.googleapis.com/auth/firebase.messaging";
/// How long before a lesson its reminder goes out.
const REMINDER_LEAD: i64 = 2 * 60;
const MAX_ATTEMPTS: i32 = 5;
const TICK: StdDuration = StdDuration::from_secs(30);

/// Turkey has used UTC+3 all year since 2016.
fn local(time: DateTime<Utc>) -> DateTime<FixedOffset> {
    time.with_timezone(&FixedOffset::east_opt(3 * 3600).expect("valid offset"))
}

const MONTHS: [&str; 12] = [
    "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim",
    "Kasım", "Aralık",
];
const WEEKDAYS: [&str; 7] = [
    "Pazartesi",
    "Salı",
    "Çarşamba",
    "Perşembe",
    "Cuma",
    "Cumartesi",
    "Pazar",
];

/// "5 Aralık Cuma 18:00".
pub fn when(time: DateTime<Utc>) -> String {
    use chrono::{Datelike, Timelike};
    let time = local(time);
    format!(
        "{} {} {} {:02}:{:02}",
        time.day(),
        MONTHS[time.month0() as usize],
        WEEKDAYS[time.weekday().num_days_from_monday() as usize],
        time.hour(),
        time.minute()
    )
}

/// Queues a message for the account linked to [member_id], if any.
pub async fn queue_for_member(
    tx: &mut Transaction<'_, Postgres>,
    member_id: Uuid,
    title: &str,
    body: &str,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "INSERT INTO notifications (account_id, title, body, kind) \
         SELECT m.account_id, $2, $3, 'lessons' FROM members m \
         LEFT JOIN notification_preferences p ON p.account_id = m.account_id \
         WHERE m.id = $1 AND m.account_id IS NOT NULL AND COALESCE(p.lesson_updates, TRUE)",
    )
    .bind(member_id)
    .bind(title)
    .bind(body)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

/// What a trainer notification is about; each follows its own preference.
#[derive(Clone, Copy)]
pub enum TrainerTopic {
    /// A member asked for a lesson.
    Request,
    /// A member cancelled a lesson.
    Cancellation,
    /// A member changed their own notes.
    MemberUpdate,
}

/// Queues a message for every active trainer who wants [topic].
pub async fn queue_for_trainers(
    tx: &mut Transaction<'_, Postgres>,
    topic: TrainerTopic,
    title: &str,
    body: &str,
) -> Result<(), sqlx::Error> {
    let (kind, wanted) = match topic {
        TrainerTopic::Request => ("lesson_request", "COALESCE(p.lesson_requests, TRUE)"),
        TrainerTopic::Cancellation => ("lessons", "COALESCE(p.lesson_requests, TRUE)"),
        TrainerTopic::MemberUpdate => ("member", "COALESCE(p.member_updates, TRUE)"),
    };
    sqlx::query(&format!(
        "INSERT INTO notifications (account_id, title, body, kind) \
         SELECT a.id, $1, $2, $3 FROM accounts a \
         LEFT JOIN notification_preferences p ON p.account_id = a.id \
         WHERE a.role = 'trainer' AND a.is_active AND {wanted}"
    ))
    .bind(title)
    .bind(body)
    .bind(kind)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

#[derive(Deserialize)]
pub struct DeviceInput {
    token: String,
    platform: String,
}

/// Registers this phone for the caller's notifications. A token moves to the
/// latest account that registers it (a shared phone after sign-out).
pub async fn register_device(
    signed_in: SignedIn,
    State(state): State<AppState>,
    Json(input): Json<DeviceInput>,
) -> Result<StatusCode, AppError> {
    let account = signed_in.account.ok_or(AppError::Forbidden)?;
    let token = input.token.trim();
    if !(10..=4096).contains(&token.len()) {
        return Err(AppError::validation("token must be 10-4096 characters"));
    }
    if !matches!(input.platform.as_str(), "ios" | "android") {
        return Err(AppError::validation("platform must be ios or android"));
    }
    sqlx::query(
        "INSERT INTO device_tokens (token, account_id, platform) VALUES ($1, $2, $3) \
         ON CONFLICT (token) DO UPDATE \
         SET account_id = EXCLUDED.account_id, platform = EXCLUDED.platform, updated_at = NOW()",
    )
    .bind(token)
    .bind(account.id)
    .bind(&input.platform)
    .execute(&state.db)
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct DeviceRemoval {
    token: String,
}

/// Called on sign-out so the phone stops getting this account's messages.
pub async fn unregister_device(
    signed_in: SignedIn,
    State(state): State<AppState>,
    Json(input): Json<DeviceRemoval>,
) -> Result<StatusCode, AppError> {
    let account = signed_in.account.ok_or(AppError::Forbidden)?;
    sqlx::query("DELETE FROM device_tokens WHERE token = $1 AND account_id = $2")
        .bind(input.token.trim())
        .bind(account.id)
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// "bugün 18:00", "yarın 09:00" or "6 Aralık Cumartesi 18:00".
fn reminder_time(starts_at: DateTime<Utc>) -> String {
    use chrono::Timelike;
    let at = local(starts_at);
    let today = local(Utc::now()).date_naive();
    let clock = format!("{:02}:{:02}", at.hour(), at.minute());
    match (at.date_naive() - today).num_days() {
        0 => format!("bugün {clock}"),
        1 => format!("yarın {clock}"),
        _ => when(starts_at),
    }
}

/// Queues lesson reminders as each account asked: members by default two
/// hours ahead, trainers only when they turned reminders on.
pub async fn queue_reminders(db: &PgPool) -> Result<u64, sqlx::Error> {
    let mut tx = db.begin().await?;
    let members: Vec<(Uuid, DateTime<Utc>)> = sqlx::query_as(
        "UPDATE lessons l SET reminder_queued_at = NOW() \
         FROM members m \
         LEFT JOIN notification_preferences p ON p.account_id = m.account_id \
         WHERE m.id = l.member_id AND m.account_id IS NOT NULL \
           AND l.reminder_queued_at IS NULL AND l.status = 'approved' \
           AND COALESCE(p.reminders, TRUE) \
           AND l.starts_at > NOW() \
           AND l.starts_at <= NOW() + make_interval(mins => COALESCE(p.reminder_minutes, $1)) \
         RETURNING m.account_id, l.starts_at",
    )
    .bind(REMINDER_LEAD as i32)
    .fetch_all(&mut *tx)
    .await?;
    for (account_id, starts_at) in &members {
        queue(
            &mut tx,
            *account_id,
            "Dersin yaklaşıyor",
            &format!("Ders saati: {}", reminder_time(*starts_at)),
        )
        .await?;
    }
    let trainers: Vec<(Uuid, DateTime<Utc>, String)> = sqlx::query_as(
        "WITH due AS ( \
             SELECT l.id, l.starts_at, m.full_name, a.id AS account_id \
             FROM lessons l \
             JOIN members m ON m.id = l.member_id \
             JOIN accounts a ON a.role = 'trainer' AND a.is_active \
             JOIN notification_preferences p ON p.account_id = a.id AND p.reminders \
             WHERE l.trainer_reminder_queued_at IS NULL AND l.status = 'approved' \
               AND l.starts_at > NOW() \
               AND l.starts_at <= NOW() + make_interval(mins => p.reminder_minutes) \
         ), marked AS ( \
             UPDATE lessons SET trainer_reminder_queued_at = NOW() \
             WHERE id IN (SELECT id FROM due) \
         ) \
         SELECT account_id, starts_at, full_name FROM due",
    )
    .fetch_all(&mut *tx)
    .await?;
    for (account_id, starts_at, member) in &trainers {
        queue(
            &mut tx,
            *account_id,
            "Ders yaklaşıyor",
            &format!("{member} · {}", reminder_time(*starts_at)),
        )
        .await?;
    }
    tx.commit().await?;
    Ok((members.len() + trainers.len()) as u64)
}

async fn queue(
    tx: &mut Transaction<'_, Postgres>,
    account_id: Uuid,
    title: &str,
    body: &str,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "INSERT INTO notifications (account_id, title, body, kind) VALUES ($1, $2, $3, 'lessons')",
    )
    .bind(account_id)
    .bind(title)
    .bind(body)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

#[derive(Serialize, Deserialize, sqlx::FromRow)]
pub struct Preferences {
    lesson_updates: bool,
    reminders: bool,
    reminder_minutes: i32,
    lesson_requests: bool,
    /// Absent from older apps, which never offered it.
    #[serde(default = "yes")]
    member_updates: bool,
}

fn yes() -> bool {
    true
}

pub async fn get_preferences(
    account: AnyAccount,
    State(state): State<AppState>,
) -> Result<Json<Preferences>, AppError> {
    let saved = sqlx::query_as::<_, Preferences>(
        "SELECT lesson_updates, reminders, reminder_minutes, lesson_requests, member_updates \
         FROM notification_preferences WHERE account_id = $1",
    )
    .bind(account.id)
    .fetch_optional(&state.db)
    .await?;
    Ok(Json(saved.unwrap_or(Preferences {
        lesson_updates: true,
        reminders: account.role == "member",
        reminder_minutes: REMINDER_LEAD as i32,
        lesson_requests: true,
        member_updates: true,
    })))
}

pub async fn put_preferences(
    account: AnyAccount,
    State(state): State<AppState>,
    Json(input): Json<Preferences>,
) -> Result<Json<Preferences>, AppError> {
    if ![60, 120, 1440].contains(&input.reminder_minutes) {
        return Err(AppError::validation(
            "reminder_minutes must be 60, 120 or 1440",
        ));
    }
    let saved = sqlx::query_as::<_, Preferences>(
        "INSERT INTO notification_preferences \
             (account_id, lesson_updates, reminders, reminder_minutes, lesson_requests, \
              member_updates) \
         VALUES ($1, $2, $3, $4, $5, $6) \
         ON CONFLICT (account_id) DO UPDATE SET \
             lesson_updates = EXCLUDED.lesson_updates, reminders = EXCLUDED.reminders, \
             reminder_minutes = EXCLUDED.reminder_minutes, \
             lesson_requests = EXCLUDED.lesson_requests, \
             member_updates = EXCLUDED.member_updates, updated_at = NOW() \
         RETURNING lesson_updates, reminders, reminder_minutes, lesson_requests, member_updates",
    )
    .bind(account.id)
    .bind(input.lesson_updates)
    .bind(input.reminders)
    .bind(input.reminder_minutes)
    .bind(input.lesson_requests)
    .bind(input.member_updates)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(saved))
}

#[derive(Deserialize)]
struct ServiceAccount {
    project_id: String,
    client_email: String,
    private_key: String,
    #[serde(default = "default_token_uri")]
    token_uri: String,
}

fn default_token_uri() -> String {
    "https://oauth2.googleapis.com/token".to_owned()
}

#[derive(Serialize)]
struct GrantClaims<'a> {
    iss: &'a str,
    scope: &'a str,
    aud: &'a str,
    iat: i64,
    exp: i64,
}

#[derive(Deserialize)]
struct GrantResponse {
    access_token: String,
    expires_in: i64,
}

/// Sends through FCM with the service account's own short-lived tokens.
pub struct FcmSender {
    account: ServiceAccount,
    key: EncodingKey,
    http: reqwest::Client,
    access: Mutex<Option<(String, DateTime<Utc>)>>,
}

pub enum SendOutcome {
    Sent,
    /// The app was removed or the token replaced; forget it.
    Gone,
    /// Try again later.
    Retry,
}

impl FcmSender {
    pub fn from_file(path: &Path) -> Result<Arc<Self>, Box<dyn std::error::Error>> {
        let account: ServiceAccount = serde_json::from_slice(&std::fs::read(path)?)?;
        let key = EncodingKey::from_rsa_pem(account.private_key.as_bytes())?;
        Ok(Arc::new(Self {
            account,
            key,
            http: reqwest::Client::builder()
                .timeout(StdDuration::from_secs(15))
                .build()?,
            access: Mutex::new(None),
        }))
    }

    async fn access_token(&self) -> Result<String, Box<dyn std::error::Error + Send + Sync>> {
        let mut cached = self.access.lock().await;
        if let Some((token, expires)) = cached.as_ref()
            && *expires > Utc::now() + Duration::minutes(5)
        {
            return Ok(token.clone());
        }
        let now = Utc::now().timestamp();
        let assertion = encode(
            &Header::new(Algorithm::RS256),
            &GrantClaims {
                iss: &self.account.client_email,
                scope: SCOPE,
                aud: &self.account.token_uri,
                iat: now,
                exp: now + 3600,
            },
            &self.key,
        )?;
        // A JWT is URL-safe as it is.
        let body = format!(
            "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion={assertion}"
        );
        let grant: GrantResponse = self
            .http
            .post(&self.account.token_uri)
            .header("content-type", "application/x-www-form-urlencoded")
            .body(body)
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        let expires = Utc::now() + Duration::seconds(grant.expires_in);
        *cached = Some((grant.access_token.clone(), expires));
        Ok(grant.access_token)
    }

    pub async fn send(&self, token: &str, title: &str, body: &str, kind: &str) -> SendOutcome {
        let access = match self.access_token().await {
            Ok(access) => access,
            Err(error) => {
                tracing::warn!(%error, "could not get an FCM access token");
                return SendOutcome::Retry;
            }
        };
        let url = format!(
            "https://fcm.googleapis.com/v1/projects/{}/messages:send",
            self.account.project_id
        );
        let message = json!({
            "message": {
                "token": token,
                "notification": { "title": title, "body": body },
                "data": { "kind": kind },
                "apns": { "payload": { "aps": { "sound": "default" } } },
                "android": { "priority": "high" }
            }
        });
        match self
            .http
            .post(url)
            .bearer_auth(access)
            .json(&message)
            .send()
            .await
        {
            Ok(response) if response.status().is_success() => SendOutcome::Sent,
            Ok(response) => {
                let status = response.status();
                let text = response.text().await.unwrap_or_default();
                if status == reqwest::StatusCode::NOT_FOUND
                    || text.contains("UNREGISTERED")
                    || (status == reqwest::StatusCode::BAD_REQUEST
                        && text.contains("INVALID_ARGUMENT")
                        && text.contains("token"))
                {
                    SendOutcome::Gone
                } else {
                    tracing::warn!(%status, "FCM refused a message");
                    SendOutcome::Retry
                }
            }
            Err(error) => {
                tracing::warn!(%error, "FCM request failed");
                SendOutcome::Retry
            }
        }
    }
}

/// Sends what is queued. A message counts as sent once any of the account's
/// phones took it; with no phones it is simply marked done.
async fn send_pending(db: &PgPool, sender: &FcmSender) -> Result<(), sqlx::Error> {
    let pending: Vec<(Uuid, Uuid, String, String, String)> = sqlx::query_as(
        "SELECT id, account_id, title, body, kind FROM notifications \
         WHERE sent_at IS NULL AND attempts < $1 AND created_at > NOW() - INTERVAL '1 day' \
         ORDER BY created_at LIMIT 100",
    )
    .bind(MAX_ATTEMPTS)
    .fetch_all(db)
    .await?;
    for (id, account_id, title, body, kind) in pending {
        let tokens: Vec<(String,)> =
            sqlx::query_as("SELECT token FROM device_tokens WHERE account_id = $1")
                .bind(account_id)
                .fetch_all(db)
                .await?;
        let mut retry = false;
        for (token,) in &tokens {
            match sender.send(token, &title, &body, &kind).await {
                SendOutcome::Sent => {}
                SendOutcome::Gone => {
                    sqlx::query("DELETE FROM device_tokens WHERE token = $1")
                        .bind(token)
                        .execute(db)
                        .await?;
                }
                SendOutcome::Retry => retry = true,
            }
        }
        if retry {
            sqlx::query("UPDATE notifications SET attempts = attempts + 1 WHERE id = $1")
                .bind(id)
                .execute(db)
                .await?;
        } else {
            sqlx::query("UPDATE notifications SET sent_at = NOW() WHERE id = $1")
                .bind(id)
                .execute(db)
                .await?;
        }
    }
    Ok(())
}

/// Background loop: queue due reminders, then send. Without a sender the
/// queue is kept so nothing is lost until one is configured.
pub async fn run(db: PgPool, sender: Option<Arc<FcmSender>>) {
    let mut interval = tokio::time::interval(TICK);
    interval.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Delay);
    loop {
        interval.tick().await;
        if let Err(error) = queue_reminders(&db).await {
            tracing::warn!(%error, "queueing lesson reminders failed");
        }
        if let Some(sender) = &sender
            && let Err(error) = send_pending(&db, sender).await
        {
            tracing::warn!(%error, "sending notifications failed");
        }
    }
}

#[cfg(test)]
mod tests {
    use chrono::TimeZone;

    #[test]
    fn formats_turkish_local_time() {
        let time = chrono::Utc.with_ymd_and_hms(2026, 12, 4, 15, 0, 0).unwrap();
        assert_eq!(super::when(time), "4 Aralık Cuma 18:00");
    }
}

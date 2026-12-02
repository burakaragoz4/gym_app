//! Member invitations: the trainer creates a one-time code for a member, the
//! member signs up with Firebase and redeems it, which links the new login
//! to that member.

use axum::{
    Json,
    extract::{Path, State},
    http::{StatusCode, header},
    response::{Html, IntoResponse, Response},
};
use chrono::{DateTime, Duration, Utc};
use serde::Serialize;
use sha2::{Digest, Sha256};
use uuid::Uuid;

use crate::{
    AppState,
    auth::{SignedIn, Trainer},
    error::AppError,
};

const VALID_FOR_DAYS: i64 = 7;
/// Crockford base32: no I, L, O or U, so codes survive being read aloud.
const ALPHABET: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";
const CODE_LENGTH: usize = 16;

#[derive(Serialize)]
pub struct CreatedInvite {
    /// Shown once; only its digest is stored.
    code: String,
    expires_at: DateTime<Utc>,
}

#[derive(Serialize)]
pub struct InvitePreview {
    /// Lets the app greet the invitee; nothing else is revealed.
    first_name: String,
}

#[derive(Serialize)]
pub struct Session {
    /// `trainer`, `member`, or null for a signed-in user without an account.
    role: Option<String>,
    member_id: Option<Uuid>,
}

fn new_code() -> Result<String, AppError> {
    let mut bytes = [0u8; CODE_LENGTH];
    getrandom::fill(&mut bytes).map_err(|error| {
        tracing::error!(%error, "random number generator failed");
        AppError::Internal
    })?;
    // 16 symbols x 5 bits = 80 bits of entropy.
    Ok(bytes
        .iter()
        .map(|byte| char::from(ALPHABET[usize::from(byte & 31)]))
        .collect())
}

/// Uppercases, drops separators and maps look-alike letters, so a code typed
/// by hand matches. Returns `None` for anything that cannot be a code.
fn normalize(code: &str) -> Option<String> {
    let mut out = String::with_capacity(CODE_LENGTH);
    for character in code.chars() {
        let character = match character.to_ascii_uppercase() {
            '-' | ' ' => continue,
            'I' | 'L' => '1',
            'O' => '0',
            other => other,
        };
        if !ALPHABET.contains(&u8::try_from(character).ok()?) {
            return None;
        }
        out.push(character);
    }
    (out.len() == CODE_LENGTH).then_some(out)
}

fn digest(code: &str) -> Vec<u8> {
    Sha256::digest(code.as_bytes()).to_vec()
}

/// `ABCD-EFGH-JKMN-PQRS`.
fn display(code: &str) -> String {
    code.as_bytes()
        .chunks(4)
        .map(|chunk| String::from_utf8_lossy(chunk).into_owned())
        .collect::<Vec<_>>()
        .join("-")
}

/// Replaces any unused invite of the member with a new one.
pub async fn create(
    _: Trainer,
    State(state): State<AppState>,
    Path(member_id): Path<Uuid>,
) -> Result<(StatusCode, Json<CreatedInvite>), AppError> {
    let mut transaction = state.db.begin().await?;
    let (linked,) = sqlx::query_as::<_, (bool,)>(
        "SELECT account_id IS NOT NULL FROM members WHERE id = $1 FOR UPDATE",
    )
    .bind(member_id)
    .fetch_optional(&mut *transaction)
    .await?
    .ok_or(AppError::NotFound)?;
    if linked {
        return Err(AppError::Conflict("member_already_linked"));
    }

    sqlx::query("DELETE FROM invites WHERE member_id = $1 AND used_at IS NULL")
        .bind(member_id)
        .execute(&mut *transaction)
        .await?;
    let code = new_code()?;
    let expires_at = Utc::now() + Duration::days(VALID_FOR_DAYS);
    sqlx::query("INSERT INTO invites (member_id, code_hash, expires_at) VALUES ($1, $2, $3)")
        .bind(member_id)
        .bind(digest(&code))
        .bind(expires_at)
        .execute(&mut *transaction)
        .await?;
    transaction.commit().await?;

    Ok((
        StatusCode::CREATED,
        Json(CreatedInvite {
            code: display(&code),
            expires_at,
        }),
    ))
}

/// Public: the first name of the invited member, if the code is valid.
pub async fn preview(
    State(state): State<AppState>,
    Path(code): Path<String>,
) -> Result<Json<InvitePreview>, AppError> {
    let code = normalize(&code).ok_or(AppError::NotFound)?;
    let (full_name,) = sqlx::query_as::<_, (String,)>(
        "SELECT m.full_name FROM invites i JOIN members m ON m.id = i.member_id \
         WHERE i.code_hash = $1 AND i.used_at IS NULL AND i.expires_at > NOW() \
           AND m.account_id IS NULL",
    )
    .bind(digest(&code))
    .fetch_optional(&state.db)
    .await?
    .ok_or(AppError::NotFound)?;
    let first_name = full_name
        .split_whitespace()
        .next()
        .unwrap_or_default()
        .to_owned();
    Ok(Json(InvitePreview { first_name }))
}

/// Links the caller's new login to the invited member. The caller must not
/// have an account yet; the invite must be unused and unexpired.
pub async fn accept(
    signed_in: SignedIn,
    State(state): State<AppState>,
    Path(code): Path<String>,
) -> Result<Json<Session>, AppError> {
    if signed_in.account.is_some() {
        return Err(AppError::Conflict("account_exists"));
    }
    let email = signed_in
        .identity
        .email
        .as_deref()
        .ok_or_else(|| AppError::validation("the login has no email address"))?;
    let code = normalize(&code).ok_or(AppError::NotFound)?;

    let mut transaction = state.db.begin().await?;
    // Locks the invite and the member so two sign-ups cannot both win.
    let (invite_id, member_id, full_name) = sqlx::query_as::<_, (Uuid, Uuid, String)>(
        "SELECT i.id, m.id, m.full_name FROM invites i JOIN members m ON m.id = i.member_id \
         WHERE i.code_hash = $1 AND i.used_at IS NULL AND i.expires_at > NOW() \
           AND m.account_id IS NULL \
         FOR UPDATE OF i, m",
    )
    .bind(digest(&code))
    .fetch_optional(&mut *transaction)
    .await?
    .ok_or(AppError::NotFound)?;

    let (account_id,) = sqlx::query_as::<_, (Uuid,)>(
        "INSERT INTO accounts (firebase_uid, email, role, display_name) \
         VALUES ($1, $2, 'member', $3) RETURNING id",
    )
    .bind(&signed_in.identity.uid)
    .bind(email)
    .bind(&full_name)
    .fetch_one(&mut *transaction)
    .await?;
    sqlx::query(
        "UPDATE members SET account_id = $2, \
             status = CASE WHEN status = 'new' THEN 'active' ELSE status END, \
             updated_at = NOW() \
         WHERE id = $1",
    )
    .bind(member_id)
    .bind(account_id)
    .execute(&mut *transaction)
    .await?;
    sqlx::query("UPDATE invites SET used_at = NOW() WHERE id = $1")
        .bind(invite_id)
        .execute(&mut *transaction)
        .await?;
    transaction.commit().await?;

    Ok(Json(Session {
        role: Some("member".to_owned()),
        member_id: Some(member_id),
    }))
}

/// Who the caller is, so the app can open the right screens.
pub async fn session(
    signed_in: SignedIn,
    State(state): State<AppState>,
) -> Result<Json<Session>, AppError> {
    let Some(account) = signed_in.account.filter(|account| account.is_active) else {
        return Ok(Json(Session {
            role: None,
            member_id: None,
        }));
    };
    let member_id = if account.role == "member" {
        sqlx::query_as::<_, (Uuid,)>("SELECT id FROM members WHERE account_id = $1")
            .bind(account.id)
            .fetch_optional(&state.db)
            .await?
            .map(|(id,)| id)
    } else {
        None
    };
    Ok(Json(Session {
        role: Some(account.role),
        member_id,
    }))
}

/// Public landing page for the link sent over WhatsApp. Universal links need
/// port 443, which this server does not use, so the page offers the app's
/// custom scheme and shows the code for typing in by hand.
pub async fn landing_page(State(state): State<AppState>, Path(code): Path<String>) -> Response {
    let invalid = || {
        (
            StatusCode::NOT_FOUND,
            [(header::CACHE_CONTROL, "no-store")],
            Html(page(
                "Geçersiz davet",
                "<p>Bu davet bağlantısı geçersiz, kullanılmış ya da süresi dolmuş. \
                 Antrenöründen yeni bir bağlantı iste.</p>",
            )),
        )
            .into_response()
    };
    let Some(code) = normalize(&code) else {
        return invalid();
    };
    match preview(State(state), Path(code.clone())).await {
        Ok(_) => {}
        Err(AppError::NotFound) => return invalid(),
        Err(error) => return error.into_response(),
    }
    let shown = display(&code);
    // The code is from the fixed alphabet, so it is safe to embed as is.
    let body = format!(
        "<p>Form Studio'ya katılmak için uygulamayı açıp hesabını oluştur.</p>\
         <a class=\"button\" href=\"formstudio://invite/{shown}\">Uygulamada aç</a>\
         <p class=\"muted\">Düğme çalışmazsa uygulamada <b>Davet kodum var</b> seçeneğine bu kodu gir:</p>\
         <p class=\"code\">{shown}</p>\
         <p class=\"muted\">Davet 7 gün geçerlidir ve tek kullanımlıktır. Bu bağlantıyı başkasıyla paylaşma.</p>"
    );
    (
        [
            (header::CACHE_CONTROL, "no-store"),
            (header::REFERRER_POLICY, "no-referrer"),
            (
                header::CONTENT_SECURITY_POLICY,
                "default-src 'none'; style-src 'unsafe-inline'",
            ),
        ],
        Html(page("Form Studio daveti", &body)),
    )
        .into_response()
}

fn page(title: &str, body: &str) -> String {
    format!(
        "<!doctype html><html lang=\"tr\"><head><meta charset=\"utf-8\">\
         <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\
         <meta name=\"robots\" content=\"noindex\"><title>{title}</title><style>\
         body{{font-family:-apple-system,system-ui,sans-serif;background:#F4F5F0;color:#18231D;margin:0;padding:32px 20px}}\
         main{{max-width:420px;margin:0 auto;background:#fff;border-radius:22px;padding:28px}}\
         h1{{font-size:24px;margin:0 0 12px}}p{{line-height:1.45}}.muted{{color:#5E6862;font-size:14px}}\
         .button{{display:block;text-align:center;background:#18231D;color:#fff;text-decoration:none;\
         padding:15px;border-radius:15px;font-weight:700;margin:20px 0}}\
         .code{{font:700 22px ui-monospace,monospace;letter-spacing:2px;text-align:center;\
         background:#F4F5F0;border-radius:12px;padding:12px}}\
         </style></head><body><main><h1>{title}</h1>{body}</main></body></html>"
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn codes_are_long_random_and_round_trip() {
        let first = new_code().expect("code");
        let second = new_code().expect("code");
        assert_eq!(first.len(), CODE_LENGTH);
        assert_ne!(first, second);
        let shown = display(&first);
        assert_eq!(shown.len(), CODE_LENGTH + 3);
        assert_eq!(normalize(&shown).as_deref(), Some(first.as_str()));
        assert_eq!(
            normalize(&shown.to_lowercase()).as_deref(),
            Some(first.as_str())
        );
    }

    #[test]
    fn normalize_maps_look_alikes_and_rejects_junk() {
        assert_eq!(
            normalize("abcd-efgh-ijkl-mnop").as_deref(),
            Some("ABCDEFGH1JK1MN0P")
        );
        assert_eq!(normalize("ABCD"), None);
        assert_eq!(normalize("ABCD-EFGH-JKMN-PQR<"), None);
        assert_eq!(normalize("ABCD-EFGH-JKMN-PQRU"), None);
    }
}

use std::sync::Arc;

use axum::{
    Router,
    body::{Body, to_bytes},
    http::{Method, Request, StatusCode, header},
};
use serde_json::{Value, json};
use sqlx::{PgPool, postgres::PgPoolOptions};
use tower::ServiceExt;

use super::{
    AppState, app,
    firebase::{Identity, TokenVerifier, VerifyError},
};

/// Accepted by [FakeVerifier] as the bootstrap trainer.
const TOKEN: &str = "trainer-token";
/// A valid Firebase user that has no account in our database.
const STRANGER_TOKEN: &str = "stranger-token";

/// Maps fixed strings to identities instead of checking signatures.
struct FakeVerifier;

#[async_trait::async_trait]
impl TokenVerifier for FakeVerifier {
    async fn verify(&self, token: &str) -> Result<Identity, VerifyError> {
        match token {
            TOKEN => Ok(Identity {
                uid: "trainer-uid".to_owned(),
                email: Some("trainer@example.com".to_owned()),
            }),
            STRANGER_TOKEN => Ok(Identity {
                uid: "stranger-uid".to_owned(),
                email: Some("stranger@example.com".to_owned()),
            }),
            other if other.starts_with("user-") => Ok(Identity {
                uid: format!("{other}-uid"),
                email: Some(format!("{other}@example.com")),
            }),
            _ => Err(VerifyError::Invalid),
        }
    }
}

/// Accepts `boss@example.com` / `right` and signs in as `user-boss`;
/// refreshing returns the same tokens.
struct FakeSignIn;

#[async_trait::async_trait]
impl crate::admin::PasswordSignIn for FakeSignIn {
    async fn sign_in(
        &self,
        email: &str,
        password: &str,
    ) -> Result<crate::admin::Tokens, crate::admin::SignInError> {
        match (email, password) {
            ("boss@example.com", "right") => Ok(crate::admin::Tokens {
                id_token: "user-boss".to_owned(),
                refresh_token: "refresh-boss".to_owned(),
                expires_in: 3600,
            }),
            ("member@example.com", "right") => Ok(crate::admin::Tokens {
                id_token: "user-ayse".to_owned(),
                refresh_token: "refresh-ayse".to_owned(),
                expires_in: 3600,
            }),
            _ => Err(crate::admin::SignInError::Rejected),
        }
    }

    async fn refresh(
        &self,
        refresh_token: &str,
    ) -> Result<crate::admin::Tokens, crate::admin::SignInError> {
        match refresh_token {
            "refresh-boss" => self.sign_in("boss@example.com", "right").await,
            _ => Err(crate::admin::SignInError::Rejected),
        }
    }
}

fn test_app(db: PgPool) -> Router {
    app(AppState {
        db,
        auth: Some(Arc::new(FakeVerifier)),
        bootstrap_trainer_uid: Some(Arc::from("trainer-uid")),
        password_sign_in: Some(Arc::new(FakeSignIn)),
        media_dir: Arc::new(test_media_dir()),
    })
}

/// A fresh directory per test run for uploaded videos.
fn test_media_dir() -> std::path::PathBuf {
    let dir = std::env::temp_dir().join(format!("gym-media-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).expect("media dir");
    dir
}

/// Sends one request as the trainer and returns the status and JSON body
/// (`Value::Null` when the body is empty).
async fn call(app: &Router, method: Method, uri: &str, body: Option<Value>) -> (StatusCode, Value) {
    send(app, method, uri, body, Some(TOKEN)).await
}

async fn send(
    app: &Router,
    method: Method,
    uri: &str,
    body: Option<Value>,
    token: Option<&str>,
) -> (StatusCode, Value) {
    let mut request = Request::builder().method(method).uri(uri);
    if let Some(token) = token {
        request = request.header(header::AUTHORIZATION, format!("Bearer {token}"));
    }
    let request = match body {
        Some(body) => request
            .header(header::CONTENT_TYPE, "application/json")
            .body(Body::from(body.to_string())),
        None => request.body(Body::empty()),
    }
    .expect("request should be valid");

    let response = app
        .clone()
        .oneshot(request)
        .await
        .expect("router should handle the request");
    let status = response.status();
    let bytes = to_bytes(response.into_body(), usize::MAX)
        .await
        .expect("response body should be readable");
    let json = if bytes.is_empty() {
        Value::Null
    } else {
        serde_json::from_slice(&bytes).unwrap_or(Value::Null)
    };
    (status, json)
}

async fn create_member(app: &Router, name: &str) -> String {
    let (status, member) = call(
        app,
        Method::POST,
        "/v1/members",
        Some(json!({ "full_name": name })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    member["id"].as_str().expect("member id").to_owned()
}

fn lesson(member_id: &str, starts_at: &str, minutes: i64) -> Value {
    json!({
        "member_id": member_id,
        "starts_at": starts_at,
        "duration_minutes": minutes,
        "lesson_type": "Özel ders",
    })
}

#[tokio::test]
async fn health_endpoint_returns_ok_without_database_access() {
    let db = PgPoolOptions::new()
        .connect_lazy("postgres://user:password@localhost/gym")
        .expect("test database URL should be valid");
    let (status, body) = send(&test_app(db), Method::GET, "/healthz", None, None).await;

    assert_eq!(status, StatusCode::OK);
    assert_eq!(body, json!({ "status": "ok" }));
}

#[tokio::test]
async fn api_rejects_missing_wrong_and_unconfigured_credentials() {
    let db = PgPoolOptions::new()
        .connect_lazy("postgres://user:password@localhost/gym")
        .expect("test database URL should be valid");
    let app = test_app(db.clone());

    let (status, _) = send(&app, Method::GET, "/v1/members", None, None).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);

    let (status, _) = send(&app, Method::GET, "/v1/members", None, Some("forged")).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);

    let closed = super::app(AppState {
        db,
        auth: None,
        bootstrap_trainer_uid: None,
        password_sign_in: None,
        media_dir: Arc::new(test_media_dir()),
    });
    let (status, body) = send(&closed, Method::GET, "/v1/members", None, Some(TOKEN)).await;
    assert_eq!(status, StatusCode::SERVICE_UNAVAILABLE);
    assert_eq!(body["error"]["code"], "auth_not_configured");
}

#[sqlx::test]
async fn members_can_be_created_listed_and_updated(db: PgPool) {
    let app = test_app(db);

    let (status, created) = call(
        &app,
        Method::POST,
        "/v1/members",
        Some(json!({ "full_name": "  Ayşe Demir ", "phone": "0555", "goal": "Güç kazanımı" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(created["full_name"], "Ayşe Demir");
    assert_eq!(created["status"], "new");
    let id = created["id"].as_str().expect("member id");

    let (status, updated) = call(
        &app,
        Method::PUT,
        &format!("/v1/members/{id}"),
        Some(json!({ "full_name": "Ayşe Demir", "status": "passive" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(updated["status"], "passive");
    assert_eq!(updated["goal"], Value::Null);

    let (status, list) = call(&app, Method::GET, "/v1/members", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(list.as_array().map(Vec::len), Some(1));

    let (status, error) = call(
        &app,
        Method::POST,
        "/v1/members",
        Some(json!({ "full_name": "   " })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    assert_eq!(error["error"]["code"], "validation");
}

#[sqlx::test]
async fn overlapping_lessons_are_rejected_but_adjacent_ones_are_allowed(db: PgPool) {
    let app = test_app(db);
    let ayse = create_member(&app, "Ayşe Demir").await;
    let can = create_member(&app, "Can Yılmaz").await;

    let (status, first) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, "2026-12-07T09:00:00Z", 60)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(first["member_name"], "Ayşe Demir");
    assert_eq!(first["status"], "approved");

    // Another member, overlapping the same hour.
    let (status, error) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&can, "2026-12-07T09:30:00Z", 45)),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(error["error"]["code"], "lesson_time_conflict");

    // Starting exactly when the first one ends is fine.
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&can, "2026-12-07T10:00:00Z", 45)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);

    let (status, listed) = call(
        &app,
        Method::GET,
        "/v1/lessons?from=2026-12-07T00:00:00Z&to=2026-12-08T00:00:00Z",
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let names: Vec<_> = listed
        .as_array()
        .expect("lesson list")
        .iter()
        .map(|item| item["member_name"].as_str().unwrap_or_default().to_owned())
        .collect();
    assert_eq!(names, ["Ayşe Demir", "Can Yılmaz"]);

    // Deleting the first lesson frees its slot.
    let first_id = first["id"].as_str().expect("lesson id");
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/lessons/{first_id}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&can, "2026-12-07T09:00:00Z", 60)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
}

#[sqlx::test]
async fn member_detail_returns_training_plan_and_measurements(db: PgPool) {
    let app = test_app(db);
    let member = create_member(&app, "Elif Şahin").await;

    let (status, day) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/workout-days"),
        Some(json!({ "title": "Üst vücut" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let day_id = day["id"].as_str().expect("day id");

    for (name, sets) in [("Göğüs press", 3), ("Lat pulldown", 4)] {
        let (status, _) = call(
            &app,
            Method::POST,
            &format!("/v1/workout-days/{day_id}/exercises"),
            Some(json!({ "name": name, "sets": sets, "reps": 10, "rest_seconds": 60 })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }

    let (status, error) = call(
        &app,
        Method::POST,
        &format!("/v1/workout-days/{day_id}/exercises"),
        Some(json!({ "name": "Squat", "sets": 0, "reps": 10 })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    assert_eq!(error["error"]["code"], "validation");

    for (date, weight) in [("2026-11-01", 73.0), ("2026-12-01", 72.4)] {
        let (status, _) = call(
            &app,
            Method::POST,
            &format!("/v1/members/{member}/measurements"),
            Some(json!({ "measured_on": date, "values": { "weight_kg": weight, "waist_cm": 80 } })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }

    let (status, error) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/measurements"),
        Some(json!({ "measured_on": "2026-12-01", "values": { "mood": 5 } })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    assert_eq!(error["error"]["code"], "validation");

    let (status, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(detail["full_name"], "Elif Şahin");
    let exercises = detail["workout_days"][0]["exercises"]
        .as_array()
        .expect("exercises");
    assert_eq!(exercises.len(), 2);
    assert_eq!(exercises[0]["name"], "Göğüs press");
    assert_eq!(exercises[1]["sets"], 4);
    // Newest measurement first.
    assert_eq!(detail["measurements"][0]["values"]["weight_kg"], 72.4);
    assert_eq!(detail["measurements"][1]["values"]["waist_cm"], 80.0);

    let exercise_id = exercises[0]["id"].as_str().expect("exercise id");
    let (status, updated) = call(
        &app,
        Method::PUT,
        &format!("/v1/exercises/{exercise_id}"),
        Some(json!({ "name": "Bench press", "sets": 5, "reps": 5, "rest_seconds": 120 })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(updated["name"], "Bench press");

    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/workout-days/{day_id}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(detail["workout_days"], json!([]));
}

#[sqlx::test]
async fn lesson_cannot_use_another_members_training_day(db: PgPool) {
    let app = test_app(db);
    let ayse = create_member(&app, "Ayşe Demir").await;
    let can = create_member(&app, "Can Yılmaz").await;
    let (_, day) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{ayse}/workout-days"),
        Some(json!({ "title": "Alt vücut" })),
    )
    .await;
    let day_id = day["id"].as_str().expect("day id");

    let mut foreign = lesson(&can, "2026-12-08T09:00:00Z", 45);
    foreign["workout_day_id"] = json!(day_id);
    let (status, _) = call(&app, Method::POST, "/v1/lessons", Some(foreign)).await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    let mut own = lesson(&ayse, "2026-12-08T09:00:00Z", 45);
    own["workout_day_id"] = json!(day_id);
    let (status, created) = call(&app, Method::POST, "/v1/lessons", Some(own)).await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(created["workout_day_title"], "Alt vücut");

    // Removing the day keeps the lesson but clears the link.
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/workout-days/{day_id}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, listed) = call(
        &app,
        Method::GET,
        "/v1/lessons?from=2026-12-08T00:00:00Z&to=2026-12-09T00:00:00Z",
        None,
    )
    .await;
    assert_eq!(listed[0]["workout_day_id"], Value::Null);
    assert_eq!(listed[0]["member_id"], json!(ayse));
}

#[sqlx::test]
async fn unknown_ids_return_not_found(db: PgPool) {
    let app = test_app(db);
    let missing = "00000000-0000-4000-8000-000000000000";

    let (status, _) = call(&app, Method::GET, &format!("/v1/members/{missing}"), None).await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(missing, "2026-12-07T09:00:00Z", 60)),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{missing}/workout-days"),
        Some(json!({ "title": "Üst vücut" })),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/lessons/{missing}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
}

#[sqlx::test]
async fn diet_plan_can_be_edited_and_replaced_without_losing_history(db: PgPool) {
    let app = test_app(db);
    let member = create_member(&app, "Musab Yücel").await;

    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/members/{member}/nutrition-notes"),
        Some(json!({ "notes": " Fıstık alerjisi " })),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);

    let (status, day) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/diet-days"),
        Some(json!({ "title": "Her gün" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let day_id = day["id"].as_str().expect("day id").to_owned();

    // Added out of order; a meal without a time goes last.
    for (title, time) in [
        ("Öğle yemeği", json!("12:30")),
        ("Ara öğün", Value::Null),
        ("Kahvaltı", json!("08:00")),
    ] {
        let (status, _) = call(
            &app,
            Method::POST,
            &format!("/v1/diet-days/{day_id}/meals"),
            Some(json!({ "title": title, "description": "Yulaf", "time_of_day": time })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }

    let (status, error) = call(
        &app,
        Method::POST,
        &format!("/v1/diet-days/{day_id}/meals"),
        Some(json!({ "title": "Akşam", "time_of_day": "25:00" })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    assert_eq!(error["error"]["code"], "validation");

    let (_, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(detail["nutrition_notes"], "Fıstık alerjisi");
    assert_eq!(detail["archived_diet_plans"], 0);
    let meals = detail["diet_days"][0]["meals"].as_array().expect("meals");
    let titles: Vec<_> = meals
        .iter()
        .map(|meal| meal["title"].as_str().unwrap_or_default())
        .collect();
    assert_eq!(titles, ["Kahvaltı", "Öğle yemeği", "Ara öğün"]);

    let meal_id = meals[0]["id"].as_str().expect("meal id").to_owned();
    let (status, updated) = call(
        &app,
        Method::PUT,
        &format!("/v1/diet-meals/{meal_id}"),
        Some(json!({ "title": "Kahvaltı", "description": "Yumurta", "time_of_day": "07:30" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(updated["time_of_day"], "07:30");
    assert_eq!(updated["description"], "Yumurta");

    // A new plan hides the old days but keeps them as history.
    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/diet-plans"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let (_, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(detail["diet_days"], json!([]));
    assert_eq!(detail["archived_diet_plans"], 1);

    // Archived days and meals can no longer be changed.
    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/diet-days/{day_id}/meals"),
        Some(json!({ "title": "Gece" })),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/diet-meals/{meal_id}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/diet-days/{day_id}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    // The new plan works like the first one.
    let (status, day) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/diet-days"),
        Some(json!({ "title": "Antrenman günü" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let new_day = day["id"].as_str().expect("day id");
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/diet-days/{new_day}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
}

#[sqlx::test]
async fn lesson_durations_default_and_can_be_replaced(db: PgPool) {
    let app = test_app(db);

    let (status, saved) = call(&app, Method::GET, "/v1/lesson-durations", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved, json!({ "minutes": [30, 45, 60, 90] }));

    let (status, saved) = call(
        &app,
        Method::PUT,
        "/v1/lesson-durations",
        Some(json!({ "minutes": [120, 60, 75, 60] })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved, json!({ "minutes": [60, 75, 120] }));
    let (_, saved) = call(&app, Method::GET, "/v1/lesson-durations", None).await;
    assert_eq!(saved, json!({ "minutes": [60, 75, 120] }));

    for bad in [
        json!([]),
        json!([10]),
        json!([250]),
        json!([62]),
        json!([15, 20, 25, 30, 35, 40, 45, 50, 55]),
    ] {
        let (status, _) = call(
            &app,
            Method::PUT,
            "/v1/lesson-durations",
            Some(json!({ "minutes": bad })),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST, "{bad}");
    }
}

#[sqlx::test]
async fn working_hours_replace_the_whole_week(db: PgPool) {
    let app = test_app(db);

    let (status, week) = call(&app, Method::GET, "/v1/working-hours", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(week, json!([]));

    let weekdays: Vec<Value> = (1..=5)
        .rev()
        .map(|weekday| json!({ "weekday": weekday, "starts_at": "09:00", "ends_at": "18:00" }))
        .chain([json!({ "weekday": 6, "starts_at": "10:00", "ends_at": "14:00" })])
        .collect();
    let (status, saved) = call(
        &app,
        Method::PUT,
        "/v1/working-hours",
        Some(json!({ "days": weekdays })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved[0]["weekday"], 1);

    let (_, week) = call(&app, Method::GET, "/v1/working-hours", None).await;
    let week = week.as_array().expect("week");
    assert_eq!(week.len(), 6);
    assert_eq!(week[5]["ends_at"], "14:00");

    // Sunday off, Saturday removed too.
    let (status, _) = call(
        &app,
        Method::PUT,
        "/v1/working-hours",
        Some(json!({ "days": [{ "weekday": 1, "starts_at": "08:00", "ends_at": "12:00" }] })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let (_, week) = call(&app, Method::GET, "/v1/working-hours", None).await;
    assert_eq!(week.as_array().map(Vec::len), Some(1));

    for bad in [
        json!([{ "weekday": 8, "starts_at": "09:00", "ends_at": "10:00" }]),
        json!([{ "weekday": 1, "starts_at": "10:00", "ends_at": "09:00" }]),
        json!([{ "weekday": 1, "starts_at": "9:00", "ends_at": "10:00" }]),
        json!([
            { "weekday": 2, "starts_at": "09:00", "ends_at": "10:00" },
            { "weekday": 2, "starts_at": "11:00", "ends_at": "12:00" }
        ]),
    ] {
        let (status, error) = call(
            &app,
            Method::PUT,
            "/v1/working-hours",
            Some(json!({ "days": bad })),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST, "{bad}");
        assert_eq!(error["error"]["code"], "validation");
    }
    // A rejected request leaves the saved week untouched.
    let (_, week) = call(&app, Method::GET, "/v1/working-hours", None).await;
    assert_eq!(week[0]["starts_at"], "08:00");
}

#[sqlx::test]
async fn agenda_items_are_listed_by_date_and_time(db: PgPool) {
    let app = test_app(db);

    for (date, time, title) in [
        ("2026-12-07", Value::Null, "Ekipman siparişi"),
        ("2026-12-07", json!("14:00"), "Muhasebe"),
        ("2026-12-07", json!("09:30"), "Salon temizliği"),
        ("2026-12-08", Value::Null, "Yarın"),
        ("2026-12-01", Value::Null, "Geçen hafta"),
    ] {
        let (status, _) = call(
            &app,
            Method::POST,
            "/v1/agenda",
            Some(json!({ "on_date": date, "time_of_day": time, "title": title })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }

    let (status, items) = call(
        &app,
        Method::GET,
        "/v1/agenda?from=2026-12-07&to=2026-12-08",
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let titles: Vec<_> = items
        .as_array()
        .expect("items")
        .iter()
        .map(|item| item["title"].as_str().unwrap_or_default())
        .collect();
    assert_eq!(titles, ["Salon temizliği", "Muhasebe", "Ekipman siparişi"]);

    let id = items[0]["id"].as_str().expect("item id");
    let (status, updated) = call(
        &app,
        Method::PUT,
        &format!("/v1/agenda/{id}"),
        Some(json!({
            "on_date": "2026-12-07",
            "time_of_day": "09:30",
            "title": "Salon temizliği",
            "note": "Paspas",
            "done": true
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(updated["done"], true);
    assert_eq!(updated["note"], "Paspas");

    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/agenda",
        Some(json!({ "on_date": "2026-12-07", "title": " " })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = call(
        &app,
        Method::GET,
        "/v1/agenda?from=2026-12-08&to=2026-12-07",
        None,
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let (status, _) = call(&app, Method::DELETE, &format!("/v1/agenda/{id}"), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _) = call(&app, Method::DELETE, &format!("/v1/agenda/{id}"), None).await;
    assert_eq!(status, StatusCode::NOT_FOUND);
}

#[sqlx::test]
async fn only_the_bootstrap_user_becomes_trainer(db: PgPool) {
    let app = test_app(db.clone());

    // A real Firebase user without an account is refused, and no account is
    // created for them.
    let (status, body) = send(&app, Method::GET, "/v1/members", None, Some(STRANGER_TOKEN)).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    assert_eq!(body["error"]["code"], "forbidden");

    // The bootstrap user gets a trainer account on first use, once.
    for _ in 0..2 {
        let (status, _) = call(&app, Method::GET, "/v1/members", None).await;
        assert_eq!(status, StatusCode::OK);
    }
    let accounts: Vec<(String, String, String)> =
        sqlx::query_as("SELECT firebase_uid, email, role FROM accounts ORDER BY firebase_uid")
            .fetch_all(&db)
            .await
            .expect("accounts");
    assert_eq!(
        accounts,
        [(
            "trainer-uid".to_owned(),
            "trainer@example.com".to_owned(),
            "trainer".to_owned()
        )]
    );

    // A deactivated trainer is locked out.
    sqlx::query("UPDATE accounts SET is_active = FALSE")
        .execute(&db)
        .await
        .expect("deactivate");
    let (status, _) = call(&app, Method::GET, "/v1/members", None).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
}

/// Creates a member, invites them and signs them up as `token`. Returns the
/// member id.
async fn sign_up_member(app: &Router, name: &str, token: &str) -> String {
    let member = create_member(app, name).await;
    let (status, invite) = call(
        app,
        Method::POST,
        &format!("/v1/members/{member}/invites"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let code = invite["code"].as_str().expect("code");
    let (status, session) = send(
        app,
        Method::POST,
        &format!("/v1/invites/{code}/accept"),
        None,
        Some(token),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{session}");
    member
}

#[sqlx::test]
async fn invite_links_a_new_login_to_the_member(db: PgPool) {
    let app = test_app(db.clone());
    let member = create_member(&app, "Musab Yücel").await;

    let (status, invite) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/invites"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let code = invite["code"].as_str().expect("code").to_owned();
    assert_eq!(code.len(), 19);
    // Only a digest is stored.
    let (stored,): (Vec<u8>,) = sqlx::query_as("SELECT code_hash FROM invites")
        .fetch_one(&db)
        .await
        .expect("invite row");
    assert_ne!(stored, code.as_bytes());

    // Public preview reveals only the first name; codes are case-insensitive.
    let (status, preview) = send(
        &app,
        Method::GET,
        &format!("/v1/invites/{}", code.to_lowercase()),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(preview, json!({ "first_name": "Musab" }));

    let (status, page) = send(&app, Method::GET, &format!("/invite/{code}"), None, None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(page, Value::Null, "landing page is HTML, not JSON");

    // Before redeeming, the new login has no role and no access.
    let (status, session) =
        send(&app, Method::GET, "/v1/session", None, Some(STRANGER_TOKEN)).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(session["role"], Value::Null);
    let (status, _) = send(&app, Method::GET, "/v1/me", None, Some(STRANGER_TOKEN)).await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, session) = send(
        &app,
        Method::POST,
        &format!("/v1/invites/{code}/accept"),
        None,
        Some(STRANGER_TOKEN),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(session["role"], "member");
    assert_eq!(session["member_id"], json!(member));

    let (_, me) = send(&app, Method::GET, "/v1/me", None, Some(STRANGER_TOKEN)).await;
    assert_eq!(me["full_name"], "Musab Yücel");
    assert_eq!(me["status"], "active");
    assert_eq!(me["has_account"], true);

    // A member cannot use trainer endpoints.
    for (method, uri) in [
        (Method::GET, "/v1/members".to_owned()),
        (Method::GET, format!("/v1/members/{member}")),
        (
            Method::GET,
            "/v1/lessons?from=2026-12-07T00:00:00Z&to=2026-12-08T00:00:00Z".to_owned(),
        ),
    ] {
        let (status, _) = send(&app, method, &uri, None, Some(STRANGER_TOKEN)).await;
        assert_eq!(status, StatusCode::FORBIDDEN, "{uri}");
    }

    // The code is spent and a linked member cannot be invited again.
    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/v1/invites/{code}/accept"),
        None,
        Some("user-late"),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, error) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/invites"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(error["error"]["code"], "member_already_linked");
}

#[sqlx::test]
async fn invites_expire_are_replaced_and_need_a_fresh_login(db: PgPool) {
    let app = test_app(db.clone());
    let member = create_member(&app, "Elif Şahin").await;
    let invite_uri = format!("/v1/members/{member}/invites");

    let (_, first) = call(&app, Method::POST, &invite_uri, None).await;
    let (_, second) = call(&app, Method::POST, &invite_uri, None).await;
    let first = first["code"].as_str().expect("code");
    let second = second["code"].as_str().expect("code");

    // A newer invite invalidates the older one.
    let (status, _) = send(
        &app,
        Method::GET,
        &format!("/v1/invites/{first}"),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    // The trainer already has an account and cannot redeem it.
    let (status, error) = call(
        &app,
        Method::POST,
        &format!("/v1/invites/{second}/accept"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(error["error"]["code"], "account_exists");

    sqlx::query("UPDATE invites SET expires_at = NOW() - INTERVAL '1 minute'")
        .execute(&db)
        .await
        .expect("expire");
    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/v1/invites/{second}/accept"),
        None,
        Some("user-elif"),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    for junk in ["nonsense", "ABCD-EFGH-JKMN-PQRS"] {
        let (status, _) = send(
            &app,
            Method::GET,
            &format!("/v1/invites/{junk}"),
            None,
            None,
        )
        .await;
        assert_eq!(status, StatusCode::NOT_FOUND);
        let (status, _) = send(&app, Method::GET, &format!("/invite/{junk}"), None, None).await;
        assert_eq!(status, StatusCode::NOT_FOUND);
    }
}

#[sqlx::test]
async fn members_only_see_their_own_data(db: PgPool) {
    let app = test_app(db);
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let can = sign_up_member(&app, "Can Yılmaz", "user-can").await;

    for (member, starts_at) in [
        (&ayse, "2026-12-07T09:00:00Z"),
        (&can, "2026-12-07T11:00:00Z"),
    ] {
        let (status, _) = call(
            &app,
            Method::POST,
            "/v1/lessons",
            Some(lesson(member, starts_at, 45)),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
        let (status, _) = call(
            &app,
            Method::POST,
            &format!("/v1/members/{member}/measurements"),
            Some(json!({ "measured_on": "2026-12-01", "values": { "weight_kg": 70 } })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }

    let (_, me) = send(&app, Method::GET, "/v1/me", None, Some("user-ayse")).await;
    assert_eq!(me["id"], json!(ayse));
    assert_eq!(me["measurements"].as_array().map(Vec::len), Some(1));

    let (status, lessons) = send(
        &app,
        Method::GET,
        "/v1/me/lessons?from=2026-12-07T00:00:00Z&to=2026-12-08T00:00:00Z",
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let lessons = lessons.as_array().expect("lessons");
    assert_eq!(lessons.len(), 1);
    assert_eq!(lessons[0]["member_id"], json!(ayse));

    // Notes change only for the caller.
    let (status, _) = send(
        &app,
        Method::PUT,
        "/v1/me/nutrition-notes",
        Some(json!({ "notes": "Laktoz hassasiyeti" })),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, ayse_detail) = call(&app, Method::GET, &format!("/v1/members/{ayse}"), None).await;
    let (_, can_detail) = call(&app, Method::GET, &format!("/v1/members/{can}"), None).await;
    assert_eq!(ayse_detail["nutrition_notes"], "Laktoz hassasiyeti");
    assert_eq!(can_detail["nutrition_notes"], "");

    // Deactivating the account locks the member out.
    let (_, session) = send(&app, Method::GET, "/v1/session", None, Some("user-can")).await;
    assert_eq!(session["role"], "member");
}

#[sqlx::test]
async fn branding_is_public_to_read_and_trainer_only_to_change(db: PgPool) {
    let app = test_app(db);

    let (status, branding) = send(&app, Method::GET, "/v1/branding", None, None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(branding, json!({ "accent_color": null }));

    let (status, saved) = call(
        &app,
        Method::PUT,
        "/v1/branding",
        Some(json!({ "accent_color": "#7cc4fa" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved["accent_color"], "#7CC4FA");
    let (_, branding) = send(&app, Method::GET, "/v1/branding", None, None).await;
    assert_eq!(branding["accent_color"], "#7CC4FA");

    let (status, _) = call(
        &app,
        Method::PUT,
        "/v1/branding",
        Some(json!({ "accent_color": "javascript:alert(1)" })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    // Members and strangers cannot change it.
    sign_up_member(&app, "Musab Yücel", "user-musab").await;
    for token in ["user-musab", STRANGER_TOKEN] {
        let (status, _) = send(
            &app,
            Method::PUT,
            "/v1/branding",
            Some(json!({ "accent_color": null })),
            Some(token),
        )
        .await;
        assert_eq!(status, StatusCode::FORBIDDEN, "{token}");
    }

    let (status, saved) = call(
        &app,
        Method::PUT,
        "/v1/branding",
        Some(json!({ "accent_color": null })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved["accent_color"], Value::Null);
}

#[tokio::test]
async fn privacy_policy_is_public_and_complete() {
    let db = PgPoolOptions::new()
        .connect_lazy("postgres://user:password@localhost/gym")
        .expect("test database URL should be valid");
    let response = test_app(db)
        .oneshot(
            Request::builder()
                .uri("/privacy")
                .body(Body::empty())
                .expect("request"),
        )
        .await
        .expect("response");
    assert_eq!(response.status(), StatusCode::OK);
    let body = to_bytes(response.into_body(), usize::MAX)
        .await
        .expect("body");
    let html = String::from_utf8_lossy(&body);
    assert!(html.contains("Gizlilik Politikası"));
    assert!(html.contains("tbctechstudio@gmail.com"));
    assert!(!html.contains("{{"), "placeholders left in the page");
}

#[sqlx::test]
async fn a_member_can_delete_their_account_and_data(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let can = sign_up_member(&app, "Can Yılmaz", "user-can").await;
    for member in [&ayse, &can] {
        let (status, _) = call(
            &app,
            Method::POST,
            &format!("/v1/members/{member}/measurements"),
            Some(json!({ "measured_on": "2026-12-01", "values": { "weight_kg": 70 } })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, "2026-12-07T09:00:00Z", 45)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);

    // The trainer cannot use the member endpoint to delete anyone.
    let (status, _) = call(&app, Method::DELETE, "/v1/me", None).await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, _) = send(&app, Method::DELETE, "/v1/me", None, Some("user-ayse")).await;
    assert_eq!(status, StatusCode::NO_CONTENT);

    // Gone everywhere; the login has no account any more.
    let (status, _) = send(&app, Method::GET, "/v1/me", None, Some("user-ayse")).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (_, session) = send(&app, Method::GET, "/v1/session", None, Some("user-ayse")).await;
    assert_eq!(session["role"], Value::Null);
    let (status, _) = call(&app, Method::GET, &format!("/v1/members/{ayse}"), None).await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    for table in ["lessons", "measurements", "invites"] {
        let (left,): (i64,) = sqlx::query_as(&format!(
            "SELECT COUNT(*) FROM {table} WHERE member_id = $1::uuid"
        ))
        .bind(&ayse)
        .fetch_one(&db)
        .await
        .expect("count");
        assert_eq!(left, 0, "{table}");
    }

    // Other members are untouched.
    let (_, other) = send(&app, Method::GET, "/v1/me", None, Some("user-can")).await;
    assert_eq!(other["id"], json!(can));
    assert_eq!(other["measurements"].as_array().map(Vec::len), Some(1));
}

#[sqlx::test]
async fn lesson_changes_queue_notifications_for_registered_members(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let offline = create_member(&app, "Hesabı yok").await;

    let device = json!({ "token": "ayse-phone-token", "platform": "ios" });
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/devices",
        Some(device.clone()),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    // Only accounts may register; a bad platform is refused.
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/devices",
        Some(device),
        Some(STRANGER_TOKEN),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/devices",
        Some(json!({ "token": "ayse-phone-token", "platform": "web" })),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let soon = (chrono::Utc::now() + chrono::Duration::minutes(90)).to_rfc3339();
    let (status, created) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, &soon, 60)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&offline, "2027-01-04T09:00:00Z", 45)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);

    // The lesson is within two hours, so its reminder is queued once.
    assert_eq!(crate::push::queue_reminders(&db).await.expect("queue"), 1);
    assert_eq!(crate::push::queue_reminders(&db).await.expect("queue"), 0);

    let id = created["id"].as_str().expect("id");
    let (status, _) = call(&app, Method::DELETE, &format!("/v1/lessons/{id}"), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);

    let titles: Vec<(String,)> =
        sqlx::query_as("SELECT title FROM notifications ORDER BY created_at, title")
            .fetch_all(&db)
            .await
            .expect("notifications");
    let mut titles: Vec<String> = titles.into_iter().map(|(t,)| t).collect();
    titles.sort();
    assert_eq!(
        titles,
        [
            "Dersin iptal edildi",
            "Dersin yaklaşıyor",
            "Yeni ders planlandı"
        ]
    );

    // Deleting the account forgets the phone.
    let (status, _) = send(&app, Method::DELETE, "/v1/me", None, Some("user-ayse")).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (left,): (i64,) = sqlx::query_as("SELECT COUNT(*) FROM device_tokens")
        .fetch_one(&db)
        .await
        .expect("count");
    assert_eq!(left, 0);
}

#[sqlx::test]
async fn members_request_lessons_and_the_trainer_answers(db: PgPool) {
    let app = test_app(db.clone());
    let _ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let _can = sign_up_member(&app, "Can Yılmaz", "user-can").await;
    let at = |days: i64, hour: u32| {
        (chrono::Utc::now().date_naive() + chrono::Duration::days(days))
            .and_hms_opt(hour, 0, 0)
            .expect("time")
            .and_utc()
            .to_rfc3339()
    };
    let ask = |starts_at: String, minutes: i32| json!({ "starts_at": starts_at, "duration_minutes": minutes, "note": "Sırt" });

    // Members can read the lesson lengths to choose from.
    let (status, _) = send(
        &app,
        Method::GET,
        "/v1/lesson-durations",
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    // Only offered lengths, only the future.
    for bad in [ask(at(3, 9), 50), ask(at(-1, 9), 60), ask(at(90, 9), 60)] {
        let (status, _) = send(
            &app,
            Method::POST,
            "/v1/me/lesson-requests",
            Some(bad),
            Some("user-ayse"),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST);
    }

    let (status, first) = send(
        &app,
        Method::POST,
        "/v1/me/lesson-requests",
        Some(ask(at(3, 9), 60)),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{first}");
    assert_eq!(first["status"], "requested");
    // Requests do not block each other or show in calendars.
    let (status, same_slot) = send(
        &app,
        Method::POST,
        "/v1/me/lesson-requests",
        Some(ask(at(3, 9), 60)),
        Some("user-can"),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let from = at(0, 0);
    let to = at(10, 0);
    let (_, calendar) = call(
        &app,
        Method::GET,
        &format!(
            "/v1/lessons?from={}&to={}",
            urlencode(&from),
            urlencode(&to)
        ),
        None,
    )
    .await;
    assert_eq!(calendar, json!([]));

    let (_, open) = call(&app, Method::GET, "/v1/lesson-requests", None).await;
    assert_eq!(open.as_array().map(Vec::len), Some(2));
    // Members cannot answer.
    let first_id = first["id"].as_str().expect("id");
    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/v1/lesson-requests/{first_id}/approve"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, approved) = call(
        &app,
        Method::POST,
        &format!("/v1/lesson-requests/{first_id}/approve"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(approved["status"], "approved");
    // The same slot can no longer be approved; it can be rejected.
    let same_id = same_slot["id"].as_str().expect("id");
    let (status, error) = call(
        &app,
        Method::POST,
        &format!("/v1/lesson-requests/{same_id}/approve"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(error["error"]["code"], "lesson_time_conflict");
    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/lesson-requests/{same_id}/reject"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    // Answered once only.
    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/lesson-requests/{same_id}/approve"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    let (_, calendar) = call(
        &app,
        Method::GET,
        &format!(
            "/v1/lessons?from={}&to={}",
            urlencode(&from),
            urlencode(&to)
        ),
        None,
    )
    .await;
    assert_eq!(calendar.as_array().map(Vec::len), Some(1));
    let (_, mine) = send(
        &app,
        Method::GET,
        "/v1/me/lesson-requests",
        None,
        Some("user-can"),
    )
    .await;
    assert_eq!(mine[0]["status"], "rejected");

    // At most three open requests; withdrawing frees a place.
    let mut last = String::new();
    for day in 4..7 {
        let (status, made) = send(
            &app,
            Method::POST,
            "/v1/me/lesson-requests",
            Some(ask(at(day, 9), 45)),
            Some("user-ayse"),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
        last = made["id"].as_str().expect("id").to_owned();
    }
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/me/lesson-requests",
        Some(ask(at(8, 9), 45)),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    let (status, _) = send(
        &app,
        Method::DELETE,
        &format!("/v1/me/lesson-requests/{last}"),
        None,
        Some("user-can"),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = send(
        &app,
        Method::DELETE,
        &format!("/v1/me/lesson-requests/{last}"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);

    let (trainer_notes,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) FROM notifications n JOIN accounts a ON a.id = n.account_id \
         WHERE a.role = 'trainer' AND n.title = 'Yeni ders talebi' AND n.kind = 'lesson_request'",
    )
    .fetch_one(&db)
    .await
    .expect("count");
    assert_eq!(trainer_notes, 5);
}

fn urlencode(value: &str) -> String {
    value.replace('+', "%2B").replace(':', "%3A")
}

#[sqlx::test]
async fn trainer_sets_a_name_members_can_read(db: PgPool) {
    let app = test_app(db);
    let _ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;

    let (status, name) = send(&app, Method::GET, "/v1/trainer", None, Some("user-ayse")).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(name["display_name"], "Antrenör");

    let (status, saved) = call(
        &app,
        Method::PUT,
        "/v1/trainer",
        Some(json!({ "display_name": "  Ahmet   Yücel " })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved["display_name"], "Ahmet Yücel");
    let (_, name) = send(&app, Method::GET, "/v1/trainer", None, Some("user-ayse")).await;
    assert_eq!(name["display_name"], "Ahmet Yücel");

    let (status, _) = send(
        &app,
        Method::PUT,
        "/v1/trainer",
        Some(json!({ "display_name": "Ayşe" })),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _) = call(
        &app,
        Method::PUT,
        "/v1/trainer",
        Some(json!({ "display_name": "  " })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = send(&app, Method::GET, "/v1/trainer", None, Some(STRANGER_TOKEN)).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
}

#[sqlx::test]
async fn notification_preferences_decide_what_is_queued(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let count = |title: &'static str| {
        let db = db.clone();
        async move {
            let (n,): (i64,) =
                sqlx::query_as("SELECT COUNT(*) FROM notifications WHERE title = $1")
                    .bind(title)
                    .fetch_one(&db)
                    .await
                    .expect("count");
            n
        }
    };

    // Defaults differ by role.
    let (_, member) = send(
        &app,
        Method::GET,
        "/v1/me/notification-preferences",
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(
        member,
        json!({ "lesson_updates": true, "reminders": true, "reminder_minutes": 120, "lesson_requests": true, "member_updates": true })
    );
    let (_, trainer) = call(&app, Method::GET, "/v1/me/notification-preferences", None).await;
    assert_eq!(trainer["reminders"], false);

    // Ayşe wants no lesson updates but a reminder a day ahead.
    let prefs = json!({ "lesson_updates": false, "reminders": true, "reminder_minutes": 1440, "lesson_requests": true });
    let (status, saved) = send(
        &app,
        Method::PUT,
        "/v1/me/notification-preferences",
        Some(prefs),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved["reminder_minutes"], 1440);
    let (status, _) = send(
        &app,
        Method::PUT,
        "/v1/me/notification-preferences",
        Some(json!({ "lesson_updates": true, "reminders": true, "reminder_minutes": 30, "lesson_requests": true })),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    // The trainer turns reminders on, an hour ahead.
    let (status, _) = call(
        &app,
        Method::PUT,
        "/v1/me/notification-preferences",
        Some(json!({ "lesson_updates": true, "reminders": true, "reminder_minutes": 60, "lesson_requests": false })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let in_20h = (chrono::Utc::now() + chrono::Duration::hours(20)).to_rfc3339();
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, &in_20h, 60)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(count("Yeni ders planlandı").await, 0);

    // A day ahead is within Ayşe's lead, not within the trainer's hour.
    assert_eq!(crate::push::queue_reminders(&db).await.expect("queue"), 1);
    assert_eq!(count("Dersin yaklaşıyor").await, 1);
    assert_eq!(count("Ders yaklaşıyor").await, 0);

    let in_30m = (chrono::Utc::now() + chrono::Duration::minutes(30)).to_rfc3339();
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, &in_30m, 15)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(crate::push::queue_reminders(&db).await.expect("queue"), 2);
    assert_eq!(count("Ders yaklaşıyor").await, 1);

    // The trainer turned requests off.
    let soon = (chrono::Utc::now() + chrono::Duration::days(3)).to_rfc3339();
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/me/lesson-requests",
        Some(json!({ "starts_at": soon, "duration_minutes": 60 })),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(count("Yeni ders talebi").await, 0);
}

#[sqlx::test]
async fn timed_exercises_keep_seconds_instead_of_reps(db: PgPool) {
    let app = test_app(db);
    let member = create_member(&app, "Ayşe Demir").await;
    let (_, day) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/workout-days"),
        Some(json!({ "title": "Core" })),
    )
    .await;
    let day_id = day["id"].as_str().expect("day");

    let (status, plank) = call(
        &app,
        Method::POST,
        &format!("/v1/workout-days/{day_id}/exercises"),
        Some(json!({ "name": "Plank", "sets": 3, "reps": 12, "rest_seconds": 30, "duration_seconds": 45 })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(plank["duration_seconds"], 45);
    assert_eq!(plank["reps"], 1);

    // Back to repetitions.
    let id = plank["id"].as_str().expect("id");
    let (status, crunch) = call(
        &app,
        Method::PUT,
        &format!("/v1/exercises/{id}"),
        Some(json!({ "name": "Crunch", "sets": 3, "reps": 15, "rest_seconds": 30 })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(crunch["duration_seconds"], Value::Null);
    assert_eq!(crunch["reps"], 15);

    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/exercises/{id}"),
        Some(json!({ "name": "Plank", "sets": 3, "reps": 1, "duration_seconds": 2 })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let (_, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(detail["workout_days"][0]["exercises"][0]["name"], "Crunch");
}

#[sqlx::test]
async fn members_cancel_early_enough_and_trainers_hear_about_changes(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let can = sign_up_member(&app, "Can Yılmaz", "user-can").await;
    let titles = || {
        let db = db.clone();
        async move {
            let rows: Vec<(String, String)> = sqlx::query_as(
                "SELECT n.title, n.body FROM notifications n JOIN accounts a ON a.id = n.account_id \
                 WHERE a.role = 'trainer' ORDER BY n.created_at",
            )
            .fetch_all(&db)
            .await
            .expect("notifications");
            rows
        }
    };

    let later = (chrono::Utc::now() + chrono::Duration::days(2)).to_rfc3339();
    let soon = (chrono::Utc::now() + chrono::Duration::hours(3)).to_rfc3339();
    let (_, far) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, &later, 60)),
    )
    .await;
    let (_, near) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, &soon, 60)),
    )
    .await;
    let far = far["id"].as_str().expect("id");
    let near = near["id"].as_str().expect("id");

    // Not someone else's lesson, not too close to the start.
    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/v1/me/lessons/{far}/cancel"),
        None,
        Some("user-can"),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, error) = send(
        &app,
        Method::POST,
        &format!("/v1/me/lessons/{near}/cancel"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(error["error"]["code"], "too_late_to_cancel");

    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/v1/me/lessons/{far}/cancel"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/v1/me/lessons/{far}/cancel"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    // Gone from both calendars, the slot is free again.
    let from = chrono::Utc::now()
        .to_rfc3339()
        .replace('+', "%2B")
        .replace(':', "%3A");
    let to = (chrono::Utc::now() + chrono::Duration::days(5))
        .to_rfc3339()
        .replace('+', "%2B")
        .replace(':', "%3A");
    let (_, mine) = send(
        &app,
        Method::GET,
        &format!("/v1/me/lessons?from={from}&to={to}"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(mine.as_array().map(Vec::len), Some(1));
    let (status, _) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&can, &later, 60)),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);

    // Notes: only a real change is announced.
    for notes in ["Fıstık alerjisi", "Fıstık alerjisi"] {
        let (status, _) = send(
            &app,
            Method::PUT,
            "/v1/me/nutrition-notes",
            Some(json!({ "notes": notes })),
            Some("user-ayse"),
        )
        .await;
        assert_eq!(status, StatusCode::NO_CONTENT);
    }

    let seen = titles().await;
    assert_eq!(seen.len(), 2, "{seen:?}");
    assert_eq!(seen[0].0, "Ders iptal edildi");
    assert!(seen[0].1.starts_with("Ayşe Demir, "));
    assert_eq!(seen[1].0, "Beslenme notu güncellendi");

    // The trainer can turn member updates off.
    let (status, _) = call(
        &app,
        Method::PUT,
        "/v1/me/notification-preferences",
        Some(json!({ "lesson_updates": true, "reminders": false, "reminder_minutes": 60, "lesson_requests": true, "member_updates": false })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let (status, _) = send(
        &app,
        Method::PUT,
        "/v1/me/nutrition-notes",
        Some(json!({ "notes": "Laktoz" })),
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    assert_eq!(titles().await.len(), 2);
}

/// Sends raw bytes and returns the status and the raw response body.
async fn send_bytes(
    app: &Router,
    method: Method,
    uri: &str,
    body: Vec<u8>,
    token: &str,
) -> (StatusCode, Vec<u8>) {
    let request = Request::builder()
        .method(method)
        .uri(uri)
        .header(header::AUTHORIZATION, format!("Bearer {token}"))
        .header(header::CONTENT_TYPE, "image/jpeg")
        .body(Body::from(body))
        .expect("request should be valid");
    let response = app
        .clone()
        .oneshot(request)
        .await
        .expect("router should handle the request");
    let status = response.status();
    let bytes = to_bytes(response.into_body(), usize::MAX)
        .await
        .expect("response body should be readable");
    (status, bytes.to_vec())
}

#[sqlx::test]
async fn progress_photos_are_private_to_the_trainer_and_the_member(db: PgPool) {
    let app = test_app(db);
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let _can = sign_up_member(&app, "Can Yılmaz", "user-can").await;
    let jpeg = [vec![0xFF, 0xD8, 0xFF, 0xE0], vec![7; 2000]].concat();

    let upload =
        |pose: &str, day: &str| format!("/v1/members/{ayse}/photos?taken_on={day}&pose={pose}");
    let (status, _) = send_bytes(
        &app,
        Method::POST,
        &upload("front", "2026-11-01"),
        b"not an image".to_vec(),
        TOKEN,
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = send_bytes(
        &app,
        Method::POST,
        &upload("top", "2026-11-01"),
        jpeg.clone(),
        TOKEN,
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = send_bytes(
        &app,
        Method::POST,
        &upload("front", "2026-11-01"),
        jpeg.clone(),
        "user-ayse",
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let too_big = [vec![0xFF, 0xD8, 0xFF], vec![0; 9 * 1024 * 1024]].concat();
    let (status, _) = send_bytes(
        &app,
        Method::POST,
        &upload("front", "2026-11-01"),
        too_big,
        TOKEN,
    )
    .await;
    assert_eq!(status, StatusCode::PAYLOAD_TOO_LARGE);

    let (status, first) = send_bytes(
        &app,
        Method::POST,
        &upload("front", "2026-11-01"),
        jpeg.clone(),
        TOKEN,
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let first: Value = serde_json::from_slice(&first).expect("json");
    let (status, _) = send_bytes(
        &app,
        Method::POST,
        &upload("front", "2026-12-01"),
        jpeg.clone(),
        TOKEN,
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);

    let (_, listed) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{ayse}/photos"),
        None,
    )
    .await;
    assert_eq!(listed.as_array().map(Vec::len), Some(2));
    assert_eq!(listed[0]["taken_on"], "2026-11-01");
    assert_eq!(listed[0]["pose"], "front");

    // The member sees their own photos; another member cannot.
    let id = first["id"].as_str().expect("id");
    let (_, mine) = send(&app, Method::GET, "/v1/me/photos", None, Some("user-ayse")).await;
    assert_eq!(mine.as_array().map(Vec::len), Some(2));
    let (status, bytes) = send_bytes(
        &app,
        Method::GET,
        &format!("/v1/me/photos/{id}/image"),
        vec![],
        "user-ayse",
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(bytes, jpeg);
    let (status, _) = send_bytes(
        &app,
        Method::GET,
        &format!("/v1/me/photos/{id}/image"),
        vec![],
        "user-can",
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (_, others) = send(&app, Method::GET, "/v1/me/photos", None, Some("user-can")).await;
    assert_eq!(others, json!([]));
    let (status, _) = send_bytes(
        &app,
        Method::GET,
        &format!("/v1/photos/{id}/image"),
        vec![],
        "user-can",
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, bytes) = send_bytes(
        &app,
        Method::GET,
        &format!("/v1/photos/{id}/image"),
        vec![],
        TOKEN,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(bytes.len(), jpeg.len());

    // Only the trainer deletes; deleting the account removes the rest.
    let (status, _) = send(
        &app,
        Method::DELETE,
        &format!("/v1/photos/{id}"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _) = call(&app, Method::DELETE, &format!("/v1/photos/{id}"), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _) = send(&app, Method::DELETE, "/v1/me", None, Some("user-ayse")).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, left) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{ayse}/photos"),
        None,
    )
    .await;
    assert_eq!(left, json!([]));
}

#[sqlx::test]
async fn workout_days_can_be_renamed(db: PgPool) {
    let app = test_app(db);
    let member = create_member(&app, "Ayşe Demir").await;
    let (_, day) = call(
        &app,
        Method::POST,
        &format!("/v1/members/{member}/workout-days"),
        Some(json!({ "title": "Üst vücut" })),
    )
    .await;
    let id = day["id"].as_str().expect("id");
    let (status, renamed) = call(
        &app,
        Method::PUT,
        &format!("/v1/workout-days/{id}"),
        Some(json!({ "title": "  Göğüs ve sırt " })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(renamed["title"], "Göğüs ve sırt");
    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/workout-days/{id}"),
        Some(json!({ "title": " " })),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/workout-days/{}", uuid::Uuid::new_v4()),
        Some(json!({ "title": "X" })),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (_, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(detail["workout_days"][0]["title"], "Göğüs ve sırt");
}

#[sqlx::test]
async fn each_trainer_sees_their_own_name_and_members_the_first_trainer(db: PgPool) {
    let app = test_app(db.clone());
    let _ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let (status, _) = call(
        &app,
        Method::PUT,
        "/v1/trainer",
        Some(json!({ "display_name": "Ahmet Yücel" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    // A second trainer added by hand, as on the server.
    sqlx::query(
        "INSERT INTO accounts (firebase_uid, email, role, display_name) \
         VALUES ('user-burak-uid', 'second@example.com', 'trainer', 'Burak Karagöz')",
    )
    .execute(&db)
    .await
    .expect("insert");
    let (_, own) = call(&app, Method::GET, "/v1/trainer", None).await;
    assert_eq!(own["display_name"], "Ahmet Yücel");
    let (_, second) = send(&app, Method::GET, "/v1/trainer", None, Some("user-burak")).await;
    assert_eq!(second["display_name"], "Burak Karagöz");
    let (_, member) = send(&app, Method::GET, "/v1/trainer", None, Some("user-ayse")).await;
    assert_eq!(member["display_name"], "Ahmet Yücel");
}

#[sqlx::test]
async fn supervisor_drafts_publishes_and_rolls_back_the_remote_ui(db: PgPool) {
    let app = test_app(db.clone());
    let _ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;

    // Nothing published: an empty configuration, readable without signing in.
    let (status, live) = send(&app, Method::GET, "/v1/ui-config", None, None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(live, json!({ "version": 0, "config": {} }));

    // Trainers and members are not supervisors.
    let (status, _) = call(&app, Method::GET, "/v1/admin/ui-config", None).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _) = send(
        &app,
        Method::GET,
        "/v1/admin/ui-config",
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    sqlx::query("UPDATE accounts SET is_supervisor = TRUE WHERE firebase_uid = 'trainer-uid'")
        .execute(&db)
        .await
        .expect("grant");

    let (status, workspace) = call(&app, Method::GET, "/v1/admin/ui-config", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(workspace["draft_id"], Value::Null);
    assert!(workspace["catalog"]["slots"].as_array().is_some());

    // Mistakes never get stored.
    for bad in [
        json!({ "theme": { "light": { "accent": "red" } } }),
        json!({ "layout": { "trainer_home": ["hero", "nope"] } }),
        json!({ "layout": { "member_home": ["hero", "hero"] } }),
        json!({ "colour": {} }),
        json!({ "texts": { "Home Title": "x" } }),
        json!({ "features": { "teleport": false } }),
        json!({ "blocks": [{ "id": "a", "slot": "home_top", "items": [
            { "type": "button", "label": "Git", "action": { "kind": "url", "url": "http://x.com" } }
        ] }] }),
        json!({ "blocks": [{ "id": "a", "slot": "sidebar", "items": [{ "type": "divider" }] }] }),
        json!({ "blocks": [{ "id": "a", "slot": "home_top", "items": [{ "type": "video", "url": "https://x" }] }] }),
    ] {
        let (status, _) = call(
            &app,
            Method::POST,
            "/v1/admin/ui-config",
            Some(json!({ "config": bad })),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST, "{bad}");
    }

    let first = json!({
        "texts": { "home.title": "Merhaba!" },
        "theme": { "light": { "accent": "#1E88E5" }, "radius_scale": 1.2 },
        "layout": { "trainer_home": ["hero", "overview"] },
        "lists": { "lesson_types": [{ "name": "Pilates", "color": "#B88CC4" }] },
        "blocks": [{ "id": "kampanya", "slot": "home_top", "audience": "member", "items": [
            { "type": "card", "title": "Yeni yıl", "body": "%20 indirim", "icon": "gift", "tone": "accent",
              "action": { "kind": "request_lesson" } },
            { "type": "button", "label": "Detay", "action": { "kind": "url", "url": "https://tbctechstudio.com.tr" } }
        ] }],
        "app": { "min_build": 8, "maintenance": { "enabled": false, "message": "" } },
        "features": { "progress_photos": false }
    });
    let (status, saved) = call(
        &app,
        Method::POST,
        "/v1/admin/ui-config",
        Some(json!({ "config": first, "note": "İlk tasarım" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let first_id = saved["id"].as_i64().expect("id");

    // Saved is not live yet.
    let (_, live) = send(&app, Method::GET, "/v1/ui-config", None, None).await;
    assert_eq!(live["version"], 0);

    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/admin/ui-config/{first_id}/publish"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, live) = send(&app, Method::GET, "/v1/ui-config", None, None).await;
    assert_eq!(live["version"], first_id);
    assert_eq!(live["config"]["texts"]["home.title"], "Merhaba!");
    // Defaults are filled in so the app reads one shape.
    assert_eq!(live["config"]["blocks"][0]["dismissible"], false);

    let (_, second) = call(
        &app,
        Method::POST,
        "/v1/admin/ui-config",
        Some(json!({ "config": { "texts": { "home.title": "Selam" } }, "note": "Deneme" })),
    )
    .await;
    let second_id = second["id"].as_i64().expect("id");
    call(
        &app,
        Method::POST,
        &format!("/v1/admin/ui-config/{second_id}/publish"),
        None,
    )
    .await;
    let (_, live) = send(&app, Method::GET, "/v1/ui-config", None, None).await;
    assert_eq!(live["config"]["texts"]["home.title"], "Selam");

    // Roll back by publishing the first again.
    call(
        &app,
        Method::POST,
        &format!("/v1/admin/ui-config/{first_id}/publish"),
        None,
    )
    .await;
    let (_, live) = send(&app, Method::GET, "/v1/ui-config", None, None).await;
    assert_eq!(live["version"], first_id);

    let (_, history) = call(&app, Method::GET, "/v1/admin/ui-config/history", None).await;
    assert_eq!(history.as_array().map(Vec::len), Some(2));
    assert_eq!(history[1]["note"], "İlk tasarım");
    let (_, old) = call(
        &app,
        Method::GET,
        &format!("/v1/admin/ui-config/{second_id}"),
        None,
    )
    .await;
    assert_eq!(old["texts"]["home.title"], "Selam");

    // Emergency switch back to the built-in design.
    let (status, _) = call(&app, Method::DELETE, "/v1/admin/ui-config/live", None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, live) = send(&app, Method::GET, "/v1/ui-config", None, None).await;
    assert_eq!(live["version"], 0);
}

#[sqlx::test]
async fn only_supervisors_can_sign_in_to_the_panel(db: PgPool) {
    let app = test_app(db.clone());
    let _ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    sqlx::query(
        "INSERT INTO accounts (firebase_uid, email, role, display_name, is_supervisor) \
         VALUES ('user-boss-uid', 'boss@example.com', 'trainer', 'Boss', TRUE)",
    )
    .execute(&db)
    .await
    .expect("insert");

    let login = |email: &str, password: &str| json!({ "email": email, "password": password });
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/admin/login",
        Some(login("boss@example.com", "wrong")),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    // A real account that is not a supervisor gets no tokens.
    let (status, body) = send(
        &app,
        Method::POST,
        "/v1/admin/login",
        Some(login("member@example.com", "right")),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    assert_eq!(body.get("id_token"), None);

    let (status, session) = send(
        &app,
        Method::POST,
        "/v1/admin/login",
        Some(login("boss@example.com", "right")),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(session["email"], "boss@example.com");
    let token = session["id_token"].as_str().expect("token").to_owned();
    let (status, _) = send(&app, Method::GET, "/v1/admin/ui-config", None, Some(&token)).await;
    assert_eq!(status, StatusCode::OK);

    let (status, refreshed) = send(
        &app,
        Method::POST,
        "/v1/admin/refresh",
        Some(json!({ "refresh_token": "refresh-boss" })),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(refreshed["id_token"], "user-boss");
    let (status, _) = send(
        &app,
        Method::POST,
        "/v1/admin/refresh",
        Some(json!({ "refresh_token": "stolen" })),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);

    // A supervisor who is switched off loses access at once.
    sqlx::query("UPDATE accounts SET is_supervisor = FALSE WHERE firebase_uid = 'user-boss-uid'")
        .execute(&db)
        .await
        .expect("revoke");
    let (status, _) = send(&app, Method::GET, "/v1/admin/ui-config", None, Some(&token)).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
}

#[tokio::test]
async fn the_panel_page_is_locked_down() {
    let app = super::app(AppState {
        db: sqlx::postgres::PgPoolOptions::new()
            .connect_lazy("postgres://unused@127.0.0.1/unused")
            .expect("lazy pool"),
        auth: None,
        bootstrap_trainer_uid: None,
        password_sign_in: None,
        media_dir: Arc::new(test_media_dir()),
    });
    let response = app
        .oneshot(
            Request::builder()
                .uri("/admin")
                .body(Body::empty())
                .expect("request"),
        )
        .await
        .expect("response");
    assert_eq!(response.status(), StatusCode::OK);
    let csp = response.headers()[header::CONTENT_SECURITY_POLICY]
        .to_str()
        .expect("csp");
    assert!(csp.contains("script-src 'self'"));
    assert!(csp.contains("connect-src 'self'"));
    assert!(csp.contains("frame-ancestors 'none'"));
    assert_eq!(response.headers()[header::X_FRAME_OPTIONS], "DENY");
}

#[sqlx::test]
async fn the_trainer_deletes_a_member_with_everything_attached(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let can = create_member(&app, "Can Yılmaz").await;
    call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, "2027-01-04T09:00:00Z", 60)),
    )
    .await;
    call(
        &app,
        Method::POST,
        &format!("/v1/members/{ayse}/payments"),
        Some(json!({ "paid_on": "2026-12-01", "amount_cents": 100000 })),
    )
    .await;

    // Members cannot delete anyone.
    let (status, _) = send(
        &app,
        Method::DELETE,
        &format!("/v1/members/{can}"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, _) = call(&app, Method::DELETE, &format!("/v1/members/{ayse}"), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _) = call(&app, Method::DELETE, &format!("/v1/members/{ayse}"), None).await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    for table in ["lessons", "payments", "invites"] {
        let (left,): (i64,) = sqlx::query_as(&format!(
            "SELECT COUNT(*) FROM {table} WHERE member_id = $1::uuid"
        ))
        .bind(&ayse)
        .fetch_one(&db)
        .await
        .expect("count");
        assert_eq!(left, 0, "{table}");
    }
    // Her login has no account any more; the other member is untouched.
    let (_, session) = send(&app, Method::GET, "/v1/session", None, Some("user-ayse")).await;
    assert_eq!(session["role"], Value::Null);
    let (status, _) = call(&app, Method::GET, &format!("/v1/members/{can}"), None).await;
    assert_eq!(status, StatusCode::OK);
    // The trainer's own account is never touched.
    let (_, me) = call(&app, Method::GET, "/v1/session", None).await;
    assert_eq!(me["role"], "trainer");
}

#[sqlx::test]
async fn monthly_fees_and_payments_add_up(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let can = create_member(&app, "Can Yılmaz").await;
    let elif = create_member(&app, "Elif Kaya").await;
    let pay = |member: &str, day: &str, cents: i64, note: &str| {
        (
            format!("/v1/members/{member}/payments"),
            json!({ "paid_on": day, "amount_cents": cents, "note": note }),
        )
    };

    // Fees: Ayşe 4000 TL, Can 3000 TL, Elif none.
    for (member, cents) in [(&ayse, 400000), (&can, 300000)] {
        let (status, _) = call(
            &app,
            Method::PUT,
            &format!("/v1/members/{member}/fee"),
            Some(json!({ "monthly_cents": cents })),
        )
        .await;
        assert_eq!(status, StatusCode::NO_CONTENT);
    }
    for bad in [
        json!({ "monthly_cents": -1 }),
        json!({ "monthly_cents": 100000001 }),
    ] {
        let (status, _) = call(
            &app,
            Method::PUT,
            &format!("/v1/members/{ayse}/fee"),
            Some(bad),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST);
    }

    for (path, body) in [
        pay(&ayse, "2026-11-01", 250000, "Nakit"),
        pay(&ayse, "2026-11-15", 150050, "Havale"),
        pay(&can, "2026-11-03", 100000, ""),
        pay(&can, "2026-10-28", 300000, "Önceki ay"),
        pay(&elif, "2026-11-05", 50000, "Tek ders"),
    ] {
        let (status, _) = call(&app, Method::POST, &path, Some(body)).await;
        assert_eq!(status, StatusCode::CREATED);
    }
    for bad in [
        json!({ "paid_on": "2026-11-01", "amount_cents": 0 }),
        json!({ "paid_on": "2099-01-01", "amount_cents": 100 }),
    ] {
        let (status, _) = call(
            &app,
            Method::POST,
            &format!("/v1/members/{ayse}/payments"),
            Some(bad),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST);
    }

    // Overpaid by 0.50 TL: nothing due, never negative.
    let (_, month) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{ayse}/payments?month=2026-11"),
        None,
    )
    .await;
    assert_eq!(month["monthly_cents"], 400000);
    assert_eq!(month["paid_cents"], 400050);
    assert_eq!(month["due_cents"], 0);
    assert_eq!(month["payments"][1]["note"], "Havale");

    // Can paid only part of November; October's payment stays in October.
    let (_, month) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{can}/payments?month=2026-11"),
        None,
    )
    .await;
    assert_eq!(month["due_cents"], 200000);
    let (_, october) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{can}/payments?month=2026-10"),
        None,
    )
    .await;
    assert_eq!(october["paid_cents"], 300000);
    assert_eq!(october["due_cents"], 0);
    let (_, none) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{elif}/payments?month=2026-11"),
        None,
    )
    .await;
    assert_eq!(none["monthly_cents"], Value::Null);
    assert_eq!(none["due_cents"], Value::Null);

    let (status, summary) = call(
        &app,
        Method::GET,
        "/v1/payments/summary?month=2026-11",
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(summary["expected_cents"], 700000);
    assert_eq!(summary["collected_cents"], 550050);
    assert_eq!(summary["outstanding_cents"], 200000);
    assert_eq!(summary["members"][0]["full_name"], "Can Yılmaz");
    assert_eq!(summary["members"][0]["due_cents"], 200000);
    let (status, _) = call(
        &app,
        Method::GET,
        "/v1/payments/summary?month=2026-13",
        None,
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    // Members never see money: not in their profile, not through these.
    let (_, me) = send(&app, Method::GET, "/v1/me", None, Some("user-ayse")).await;
    assert!(!me.to_string().contains("cents"));
    for path in [
        format!("/v1/members/{ayse}/payments?month=2026-11"),
        "/v1/payments/summary?month=2026-11".to_owned(),
    ] {
        let (status, _) = send(&app, Method::GET, &path, None, Some("user-ayse")).await;
        assert_eq!(status, StatusCode::FORBIDDEN);
    }

    // Removing a payment and a fee.
    let id = month["payments"][0]["id"].as_str().map(str::to_owned);
    let (_, ayse_month) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{ayse}/payments?month=2026-11"),
        None,
    )
    .await;
    let first = ayse_month["payments"][0]["id"].as_str().expect("id");
    let _ = id;
    let (status, _) = call(&app, Method::DELETE, &format!("/v1/payments/{first}"), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, ayse_month) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{ayse}/payments?month=2026-11"),
        None,
    )
    .await;
    assert_eq!(ayse_month["due_cents"], 249950);
    call(
        &app,
        Method::PUT,
        &format!("/v1/members/{ayse}/fee"),
        Some(json!({ "monthly_cents": null })),
    )
    .await;
    let (_, ayse_month) = call(
        &app,
        Method::GET,
        &format!("/v1/members/{ayse}/payments?month=2026-11"),
        None,
    )
    .await;
    assert_eq!(ayse_month["monthly_cents"], Value::Null);

    // Passive members drop out of the summary.
    let (_, passive) = call(&app, Method::GET, &format!("/v1/members/{can}"), None).await;
    call(
        &app,
        Method::PUT,
        &format!("/v1/members/{can}"),
        Some(json!({ "full_name": passive["full_name"], "phone": "", "status": "passive" })),
    )
    .await;
    let (_, summary) = call(
        &app,
        Method::GET,
        "/v1/payments/summary?month=2026-11",
        None,
    )
    .await;
    assert_eq!(summary["members"], json!([]));
}

/// Sends raw bytes with extra headers; returns status, headers and body.
async fn send_raw(
    app: &Router,
    method: Method,
    uri: &str,
    body: Vec<u8>,
    token: &str,
    headers: &[(&str, &str)],
) -> (StatusCode, axum::http::HeaderMap, Vec<u8>) {
    let mut request = Request::builder()
        .method(method)
        .uri(uri)
        .header(header::AUTHORIZATION, format!("Bearer {token}"));
    for (name, value) in headers {
        request = request.header(*name, *value);
    }
    let response = app
        .clone()
        .oneshot(request.body(Body::from(body)).expect("request"))
        .await
        .expect("response");
    let status = response.status();
    let headers = response.headers().clone();
    let bytes = to_bytes(response.into_body(), usize::MAX)
        .await
        .expect("body");
    (status, headers, bytes.to_vec())
}

#[sqlx::test]
async fn trainers_upload_exercise_videos_members_watch_them(db: PgPool) {
    let app = test_app(db);
    let _ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    // A minimal ISO media header: size, "ftyp", brand.
    let mp4 = |fill: u8| [b"\x00\x00\x00\x18ftypisom".to_vec(), vec![fill; 5000]].concat();

    let (status, _, _) = send_raw(
        &app,
        Method::POST,
        "/v1/exercise-videos?name=Bench%20press",
        b"not a video at all".to_vec(),
        TOKEN,
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _, _) = send_raw(
        &app,
        Method::POST,
        "/v1/exercise-videos?name=Bench%20press",
        mp4(1),
        "user-ayse",
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _, _) = send_raw(
        &app,
        Method::POST,
        "/v1/exercise-videos?name=%20%20",
        mp4(1),
        TOKEN,
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let (status, _, body) = send_raw(
        &app,
        Method::POST,
        "/v1/exercise-videos?name=Bench%20%20press",
        mp4(1),
        TOKEN,
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let first: Value = serde_json::from_slice(&body).expect("json");
    assert_eq!(first["name"], "Bench press");
    // Same name, different case: replaces the first.
    let (status, _, body) = send_raw(
        &app,
        Method::POST,
        "/v1/exercise-videos?name=BENCH%20PRESS",
        mp4(2),
        TOKEN,
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let second: Value = serde_json::from_slice(&body).expect("json");
    send_raw(
        &app,
        Method::POST,
        "/v1/exercise-videos?name=%C5%9E%C4%B1nav",
        mp4(3),
        TOKEN,
        &[],
    )
    .await;

    // Members see the library and can watch.
    let (status, list) = send(
        &app,
        Method::GET,
        "/v1/exercise-videos",
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let names: Vec<&str> = list
        .as_array()
        .expect("list")
        .iter()
        .map(|v| v["name"].as_str().expect("name"))
        .collect();
    assert_eq!(names, ["BENCH PRESS", "Şınav"]);
    let old = first["id"].as_str().expect("id");
    let (status, _, _) = send_raw(
        &app,
        Method::GET,
        &format!("/v1/exercise-videos/{old}/file"),
        vec![],
        "user-ayse",
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    let id = second["id"].as_str().expect("id");
    let (status, headers, body) = send_raw(
        &app,
        Method::GET,
        &format!("/v1/exercise-videos/{id}/file"),
        vec![],
        "user-ayse",
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(headers[header::CONTENT_TYPE], "video/mp4");
    assert_eq!(body, mp4(2));
    // Players seek with ranges.
    let (status, headers, body) = send_raw(
        &app,
        Method::GET,
        &format!("/v1/exercise-videos/{id}/file"),
        vec![],
        "user-ayse",
        &[("range", "bytes=100-199")],
    )
    .await;
    assert_eq!(status, StatusCode::PARTIAL_CONTENT);
    assert_eq!(body.len(), 100);
    assert!(
        headers[header::CONTENT_RANGE]
            .to_str()
            .expect("range")
            .starts_with("bytes 100-199/")
    );
    // Not for strangers.
    let (status, _, _) = send_raw(
        &app,
        Method::GET,
        &format!("/v1/exercise-videos/{id}/file"),
        vec![],
        STRANGER_TOKEN,
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, _) = send(
        &app,
        Method::DELETE,
        &format!("/v1/exercise-videos/{id}"),
        None,
        Some("user-ayse"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _) = call(
        &app,
        Method::DELETE,
        &format!("/v1/exercise-videos/{id}"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _, _) = send_raw(
        &app,
        Method::GET,
        &format!("/v1/exercise-videos/{id}/file"),
        vec![],
        TOKEN,
        &[],
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
}

#[sqlx::test]
async fn the_trainer_reschedules_and_edits_a_lesson(db: PgPool) {
    let app = test_app(db.clone());
    let ayse = sign_up_member(&app, "Ayşe Demir", "user-ayse").await;
    let can = sign_up_member(&app, "Can Yılmaz", "user-can").await;
    let titles = |account: &'static str| {
        let db = db.clone();
        async move {
            let rows: Vec<(String,)> = sqlx::query_as(
                "SELECT n.title FROM notifications n JOIN accounts a ON a.id = n.account_id \
                 WHERE a.firebase_uid = $1 ORDER BY n.created_at",
            )
            .bind(format!("{account}-uid"))
            .fetch_all(&db)
            .await
            .expect("titles");
            rows.into_iter().map(|(t,)| t).collect::<Vec<_>>()
        }
    };
    let at = |hours: i64| (chrono::Utc::now() + chrono::Duration::hours(hours)).to_rfc3339();

    let (_, first) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&ayse, &at(1), 60)),
    )
    .await;
    let id = first["id"].as_str().expect("id").to_owned();
    let (_, other) = call(
        &app,
        Method::POST,
        "/v1/lessons",
        Some(lesson(&can, &at(48), 60)),
    )
    .await;
    // The first reminder goes out (within two hours).
    crate::push::queue_reminders(&db).await.expect("queue");

    // Move to the day after tomorrow, longer, another type.
    let mut moved = lesson(&ayse, &at(26), 90);
    moved["lesson_type"] = json!("Kondisyon");
    moved["note"] = json!("  Kardiyo ağırlıklı ");
    let (status, saved) = call(&app, Method::PUT, &format!("/v1/lessons/{id}"), Some(moved)).await;
    assert_eq!(status, StatusCode::OK, "{saved}");
    assert_eq!(saved["lesson_type"], "Kondisyon");
    assert_eq!(saved["note"], "Kardiyo ağırlıklı");
    assert_eq!(saved["id"], id.as_str());

    // One change message, and the reminder is armed again for the new time.
    assert_eq!(
        titles("user-ayse").await,
        [
            "Yeni ders planlandı",
            "Dersin yaklaşıyor",
            "Dersinin saati değişti"
        ]
    );
    let (armed,): (Option<chrono::DateTime<chrono::Utc>>,) =
        sqlx::query_as("SELECT reminder_queued_at FROM lessons WHERE id = $1::uuid")
            .bind(&id)
            .fetch_one(&db)
            .await
            .expect("reminder");
    assert_eq!(armed, None);

    // Onto Can's lesson: refused.
    let (status, error) = call(
        &app,
        Method::PUT,
        &format!("/v1/lessons/{id}"),
        Some(lesson(&ayse, &at(48), 60)),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(error["error"]["code"], "lesson_time_conflict");
    // Its own slot is never a conflict.
    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/lessons/{id}"),
        Some(lesson(&ayse, &at(26), 60)),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    // Given to Can instead: Ayşe hears it is cancelled, Can that it is new.
    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/lessons/{id}"),
        Some(lesson(&can, &at(26), 60)),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(
        titles("user-ayse").await.last().map(String::as_str),
        Some("Dersin iptal edildi")
    );
    assert!(
        titles("user-can")
            .await
            .iter()
            .filter(|t| *t == "Yeni ders planlandı")
            .count()
            == 2
    );

    // Only the trainer, only real lessons, only valid input.
    let (status, _) = send(
        &app,
        Method::PUT,
        &format!("/v1/lessons/{id}"),
        Some(lesson(&can, &at(30), 60)),
        Some("user-can"),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/lessons/{}", uuid::Uuid::new_v4()),
        Some(lesson(&can, &at(30), 60)),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = call(
        &app,
        Method::PUT,
        &format!("/v1/lessons/{id}"),
        Some(lesson(&can, &at(30), 5)),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let _ = other;
}

#[sqlx::test]
async fn measurement_fields_follow_the_published_settings(db: PgPool) {
    let app = test_app(db.clone());
    let member = create_member(&app, "Elif Şahin").await;
    let measure = |values: Value| {
        let app = app.clone();
        let member = member.clone();
        async move {
            call(
                &app,
                Method::POST,
                &format!("/v1/members/{member}/measurements"),
                Some(json!({ "measured_on": "2026-12-01", "values": values })),
            )
            .await
            .0
        }
    };

    // Muscle mass is built in; a field nobody added is refused.
    assert_eq!(
        measure(json!({ "muscle_mass_kg": 31.5 })).await,
        StatusCode::CREATED
    );
    assert_eq!(
        measure(json!({ "water_percent": 55 })).await,
        StatusCode::BAD_REQUEST
    );

    sqlx::query("UPDATE accounts SET is_supervisor = TRUE WHERE firebase_uid = 'trainer-uid'")
        .execute(&db)
        .await
        .expect("grant");
    let (_, workspace) = call(&app, Method::GET, "/v1/admin/ui-config", None).await;
    assert_eq!(
        workspace["catalog"]["default_measurements"][3]["key"],
        "muscle_mass_kg"
    );

    let field = |key: &str, min: f64, max: f64, group: &str| {
        json!({ "key": key, "label": "Alan", "unit": "%", "min": min, "max": max, "group": group })
    };
    for bad in [
        json!({ "measurements": [] }),
        json!({ "measurements": [field("Su", 1.0, 2.0, "body")] }),
        json!({ "measurements": [field("water", 5.0, 2.0, "body")] }),
        json!({ "measurements": [field("water", 0.0, 2.0, "body")] }),
        json!({ "measurements": [field("water", 1.0, 2.0, "head")] }),
        json!({ "measurements": [field("water", 1.0, 2.0, "body"), field("water", 1.0, 2.0, "body")] }),
    ] {
        let (status, _) = call(
            &app,
            Method::POST,
            "/v1/admin/ui-config",
            Some(json!({ "config": bad })),
        )
        .await;
        assert_eq!(status, StatusCode::BAD_REQUEST, "{bad}");
    }

    let (status, saved) = call(
        &app,
        Method::POST,
        "/v1/admin/ui-config",
        Some(json!({ "config": { "measurements": [
            field("weight_kg", 20.0, 300.0, "body"),
            field("water_percent", 20.0, 80.0, "body"),
        ] } })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    // A draft changes nothing until it is published.
    assert_eq!(
        measure(json!({ "water_percent": 55 })).await,
        StatusCode::BAD_REQUEST
    );
    let (status, _) = call(
        &app,
        Method::POST,
        &format!("/v1/admin/ui-config/{}/publish", saved["id"]),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    assert_eq!(
        measure(json!({ "water_percent": 55, "waist_cm": 80 })).await,
        StatusCode::CREATED
    );

    let (_, detail) = call(&app, Method::GET, &format!("/v1/members/{member}"), None).await;
    assert_eq!(detail["measurements"][0]["values"]["water_percent"], 55.0);
    assert_eq!(detail["measurements"][1]["values"]["muscle_mass_kg"], 31.5);
}

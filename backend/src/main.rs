mod admin;
mod auth;
mod branding;
mod diet;
mod error;
mod firebase;
mod invites;
mod lessons;
mod me;
mod members;
mod payments;
mod photos;
mod push;
mod requests;
mod schedule;
mod trainer;
mod ui_config;
mod videos;
mod workouts;

use std::{env, net::SocketAddr, sync::Arc};

use axum::{
    Json, Router,
    extract::State,
    http::StatusCode,
    routing::{delete, get, post, put},
};
use serde::Serialize;
use sqlx::{PgPool, postgres::PgPoolOptions};
use tokio::net::TcpListener;
use tracing_subscriber::EnvFilter;

#[derive(Clone)]
struct AppState {
    db: PgPool,
    /// Verifies Firebase ID tokens; `None` keeps the whole `/v1` API closed.
    auth: Option<Arc<dyn firebase::TokenVerifier>>,
    /// Firebase user that becomes the trainer on first sign-in.
    bootstrap_trainer_uid: Option<Arc<str>>,
    /// Signs the supervisor panel in; `None` keeps the panel closed.
    password_sign_in: Option<Arc<dyn admin::PasswordSignIn>>,
    /// Where uploaded exercise videos are kept.
    media_dir: Arc<std::path::PathBuf>,
}

#[derive(Serialize)]
struct HealthResponse {
    status: &'static str,
}

fn app(state: AppState) -> Router {
    Router::new()
        .route("/healthz", get(health))
        .route("/readyz", get(readiness))
        .route("/privacy", get(privacy_policy))
        .route("/invite/{code}", get(invites::landing_page))
        .route("/v1/session", get(invites::session))
        .route("/v1/branding", get(branding::get).put(branding::put))
        .route("/v1/invites/{code}", get(invites::preview))
        .route("/v1/invites/{code}/accept", post(invites::accept))
        .route("/v1/me", get(me::profile).delete(me::delete_account))
        .route("/v1/me/lessons", get(me::lessons))
        .route("/v1/me/nutrition-notes", put(me::set_nutrition_notes))
        .route("/v1/members", get(members::list).post(members::create))
        .route("/v1/members/{member_id}/invites", post(invites::create))
        .route(
            "/v1/members/{member_id}",
            get(members::detail)
                .put(members::update)
                .delete(members::delete),
        )
        .route(
            "/v1/members/{member_id}/workout-days",
            post(workouts::add_day),
        )
        .route(
            "/v1/members/{member_id}/measurements",
            post(members::add_measurement),
        )
        .route("/v1/members/{member_id}/diet-days", post(diet::add_day))
        .route(
            "/v1/members/{member_id}/diet-plans",
            post(diet::start_new_plan),
        )
        .route(
            "/v1/members/{member_id}/nutrition-notes",
            put(diet::set_notes),
        )
        .route("/v1/diet-days/{day_id}", delete(diet::delete_day))
        .route("/v1/diet-days/{day_id}/meals", post(diet::add_meal))
        .route(
            "/v1/diet-meals/{meal_id}",
            put(diet::update_meal).delete(diet::delete_meal),
        )
        .route(
            "/v1/workout-days/{day_id}",
            put(workouts::rename_day).delete(workouts::delete_day),
        )
        .route(
            "/v1/workout-days/{day_id}/exercises",
            post(workouts::add_exercise),
        )
        .route(
            "/v1/exercises/{exercise_id}",
            put(workouts::update_exercise).delete(workouts::delete_exercise),
        )
        .route(
            "/v1/measurements/{measurement_id}",
            delete(members::delete_measurement),
        )
        .route("/v1/me/lessons/{lesson_id}/cancel", post(me::cancel_lesson))
        .route(
            "/v1/me/lesson-requests",
            get(requests::list_mine).post(requests::create),
        )
        .route(
            "/v1/me/lesson-requests/{request_id}",
            delete(requests::withdraw),
        )
        .route("/v1/lesson-requests", get(requests::list_open))
        .route(
            "/v1/lesson-requests/{request_id}/approve",
            post(requests::approve),
        )
        .route(
            "/v1/lesson-requests/{request_id}/reject",
            post(requests::reject),
        )
        .route("/v1/trainer", get(trainer::get).put(trainer::put))
        .route(
            "/v1/exercise-videos",
            get(videos::list)
                .post(videos::upload)
                .layer(axum::extract::DefaultBodyLimit::disable()),
        )
        .route("/v1/exercise-videos/{video_id}", delete(videos::delete))
        .route("/v1/exercise-videos/{video_id}/file", get(videos::file))
        .route(
            "/v1/members/{member_id}/payments",
            get(payments::member_month).post(payments::add_payment),
        )
        .route("/v1/members/{member_id}/fee", put(payments::set_fee))
        .route("/v1/payments/summary", get(payments::summary))
        .route(
            "/v1/payments/{payment_id}",
            delete(payments::delete_payment),
        )
        .route("/v1/ui-config", get(ui_config::live))
        .route("/admin", get(admin::page))
        .route("/admin/", get(admin::page))
        .route("/admin/panel.js", get(admin::script))
        .route("/admin/panel.css", get(admin::styles))
        .route("/admin/texts.json", get(admin::texts))
        .route("/v1/admin/login", post(admin::login))
        .route("/v1/admin/refresh", post(admin::refresh))
        .route(
            "/v1/admin/ui-config",
            get(ui_config::workspace)
                .post(ui_config::save)
                .layer(axum::extract::DefaultBodyLimit::max(512 * 1024)),
        )
        .route("/v1/admin/ui-config/history", get(ui_config::history))
        .route("/v1/admin/ui-config/live", delete(ui_config::unpublish))
        .route(
            "/v1/admin/ui-config/{revision_id}",
            get(ui_config::revision),
        )
        .route(
            "/v1/admin/ui-config/{revision_id}/publish",
            post(ui_config::publish),
        )
        .route(
            "/v1/members/{member_id}/photos",
            get(photos::list_for_member).post(photos::upload).layer(
                axum::extract::DefaultBodyLimit::max(photos::MAX_BYTES + 1024),
            ),
        )
        .route("/v1/photos/{photo_id}", delete(photos::delete))
        .route(
            "/v1/photos/{photo_id}/image",
            get(photos::image_for_trainer),
        )
        .route("/v1/me/photos", get(photos::list_mine))
        .route(
            "/v1/me/photos/{photo_id}/image",
            get(photos::image_for_member),
        )
        .route(
            "/v1/me/notification-preferences",
            get(push::get_preferences).put(push::put_preferences),
        )
        .route(
            "/v1/devices",
            post(push::register_device).delete(push::unregister_device),
        )
        .route(
            "/v1/lesson-durations",
            get(schedule::get_lesson_durations).put(schedule::put_lesson_durations),
        )
        .route(
            "/v1/working-hours",
            get(schedule::get_working_hours).put(schedule::put_working_hours),
        )
        .route(
            "/v1/agenda",
            get(schedule::list_agenda).post(schedule::create_agenda),
        )
        .route(
            "/v1/agenda/{item_id}",
            put(schedule::update_agenda).delete(schedule::delete_agenda),
        )
        .route("/v1/lessons", get(lessons::list).post(lessons::create))
        .route(
            "/v1/lessons/{lesson_id}",
            put(lessons::update).delete(lessons::delete),
        )
        .with_state(state)
}

/// Public privacy policy page, linked from the App Store listing.
async fn privacy_policy() -> impl axum::response::IntoResponse {
    (
        [
            (axum::http::header::CACHE_CONTROL, "public, max-age=3600"),
            (
                axum::http::header::CONTENT_SECURITY_POLICY,
                "default-src 'none'; style-src 'unsafe-inline'",
            ),
        ],
        axum::response::Html(include_str!("../static/privacy.html")),
    )
}

async fn health() -> Json<HealthResponse> {
    Json(HealthResponse { status: "ok" })
}

async fn readiness(
    State(state): State<AppState>,
) -> Result<Json<HealthResponse>, (StatusCode, Json<HealthResponse>)> {
    sqlx::query("SELECT 1")
        .execute(&state.db)
        .await
        .map_err(|error| {
            tracing::error!(%error, "database readiness check failed");
            (
                StatusCode::SERVICE_UNAVAILABLE,
                Json(HealthResponse {
                    status: "unavailable",
                }),
            )
        })?;

    Ok(Json(HealthResponse { status: "ok" }))
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let auth: Option<Arc<dyn firebase::TokenVerifier>> = match env::var("FIREBASE_PROJECT_ID") {
        Ok(project) if !project.trim().is_empty() => {
            Some(firebase::FirebaseVerifier::new(project.trim().to_owned()))
        }
        _ => {
            tracing::warn!("FIREBASE_PROJECT_ID is not set; the /v1 API will reject every request");
            None
        }
    };
    let bootstrap_trainer_uid = env::var("BOOTSTRAP_TRAINER_UID")
        .ok()
        .map(|uid| uid.trim().to_owned())
        .filter(|uid| !uid.is_empty())
        .map(Arc::from);

    // The app's own (public) Firebase API key, which is tied to its bundle.
    let password_sign_in: Option<Arc<dyn admin::PasswordSignIn>> = match (
        env::var("FIREBASE_API_KEY"),
        env::var("FIREBASE_IOS_BUNDLE_ID"),
    ) {
        (Ok(key), Ok(bundle)) if !key.trim().is_empty() && !bundle.trim().is_empty() => Some(
            admin::FirebasePasswordSignIn::new(key.trim().to_owned(), bundle.trim().to_owned()),
        ),
        _ => {
            tracing::warn!(
                "FIREBASE_API_KEY or FIREBASE_IOS_BUNDLE_ID not set; the panel cannot sign in"
            );
            None
        }
    };

    let media_dir = std::path::PathBuf::from(
        env::var("MEDIA_DIR").unwrap_or_else(|_| "/data/media".to_owned()),
    );

    let database_url = env::var("DATABASE_URL")?;
    let db = PgPoolOptions::new()
        .max_connections(10)
        .connect(&database_url)
        .await?;
    sqlx::migrate!().run(&db).await?;

    let sender = match env::var("FCM_SERVICE_ACCOUNT_FILE") {
        Ok(path) if std::path::Path::new(&path).exists() => {
            match push::FcmSender::from_file(std::path::Path::new(&path)) {
                Ok(sender) => Some(sender),
                Err(error) => {
                    tracing::error!(%error, "FCM service account unusable; notifications stay queued");
                    None
                }
            }
        }
        _ => {
            tracing::warn!("FCM_SERVICE_ACCOUNT_FILE not set; notifications stay queued");
            None
        }
    };
    tokio::spawn(push::run(db.clone(), sender));

    let port = env::var("PORT")
        .unwrap_or_else(|_| "8080".to_owned())
        .parse::<u16>()?;
    let address = SocketAddr::from(([0, 0, 0, 0], port));
    let listener = TcpListener::bind(address).await?;

    tracing::info!(%address, "gym backend listening");
    axum::serve(
        listener,
        app(AppState {
            db,
            auth,
            bootstrap_trainer_uid,
            password_sign_in,
            media_dir: Arc::new(media_dir),
        }),
    )
    .with_graceful_shutdown(shutdown_signal())
    .await?;

    Ok(())
}

async fn shutdown_signal() {
    let interrupt = async {
        if let Err(error) = tokio::signal::ctrl_c().await {
            tracing::error!(%error, "failed to listen for interrupt signal");
            std::future::pending::<()>().await;
        }
    };

    #[cfg(unix)]
    let terminate = async {
        match tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate()) {
            Ok(mut signal) => {
                signal.recv().await;
            }
            Err(error) => {
                tracing::error!(%error, "failed to listen for terminate signal");
                std::future::pending::<()>().await;
            }
        }
    };

    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        () = interrupt => {}
        () = terminate => {}
    }

    tracing::info!("shutdown signal received");
}

#[cfg(test)]
mod tests;

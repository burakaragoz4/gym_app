# Gym Backend

Rust/Axum API for the gym application. For a self-hosted PostgreSQL + API deployment, see the repository root README and `deploy/`.

## Endpoints

Open (no credentials):

- `GET /healthz` — process liveness
- `GET /readyz` — database connectivity readiness

Trainer API — every request needs `Authorization: Bearer <Firebase ID token>` of a user whose account has the `trainer` role:

| Method & path | Purpose |
| --- | --- |
| `GET /v1/members` | List members |
| `POST /v1/members` | Create a member (`full_name`, optional `phone`, `goal`) |
| `GET /v1/members/{id}` | Member with training plan, active diet plan and measurements |
| `PUT /v1/members/{id}` | Replace name, phone, goal and `status` (`new`, `active`, `passive`) |
| `POST /v1/members/{id}/workout-days` | Add a training day (`title`) |
| `DELETE /v1/workout-days/{id}` | Remove a training day and its exercises |
| `POST /v1/workout-days/{id}/exercises` | Add an exercise (`name`, `sets`, `reps`, `rest_seconds`) |
| `PUT` / `DELETE /v1/exercises/{id}` | Edit or remove an exercise |
| `POST /v1/members/{id}/diet-days` | Add a day to the active diet plan (`title`); creates the plan if needed |
| `DELETE /v1/diet-days/{id}` | Remove a diet day and its meals |
| `POST /v1/diet-days/{id}/meals` | Add a meal (`title`, optional `description`, `time_of_day` as `HH:MM`) |
| `PUT` / `DELETE /v1/diet-meals/{id}` | Edit or remove a meal |
| `POST /v1/members/{id}/diet-plans` | Archive the active diet plan and start an empty one |
| `PUT /v1/members/{id}/nutrition-notes` | Set allergy / nutrition notes (`notes`) |
| `POST /v1/members/{id}/measurements` | Add a measurement (`measured_on`, `values`) |
| `DELETE /v1/measurements/{id}` | Remove a measurement |
| `GET` / `PUT /v1/working-hours` | Weekly working hours: `[{weekday, starts_at, ends_at}]`, weekday 1 = Monday; PUT replaces the week (`{"days": [...]}`), a missing weekday is a day off |
| `GET /v1/agenda?from=&to=` | To-dos and notes dated in the given range (`YYYY-MM-DD`, max 62 days) |
| `POST /v1/agenda` | Add an item (`on_date`, `title`, optional `time_of_day`, `note`, `done`) |
| `PUT` / `DELETE /v1/agenda/{id}` | Replace or remove an item |
| `GET /v1/lessons?from=&to=` | Lessons starting in the given UTC range (max 62 days) |
| `POST /v1/lessons` | Create a lesson (`member_id`, `starts_at`, `duration_minutes`, `lesson_type`, optional `note`, `workout_day_id`) |
| `DELETE /v1/lessons/{id}` | Remove a lesson |

Member invitations and sign-up:

| Method & path | Who | Purpose |
| --- | --- | --- |
| `POST /v1/members/{id}/invites` | trainer | New one-time code, valid 7 days; replaces any unused one. Only its SHA-256 digest is stored. |
| `GET /invite/{code}` | public | Landing page for the shared link; offers `formstudio://invite/{code}` and shows the code |
| `GET /v1/invites/{code}` | public | First name of the invited member, or 404 |
| `POST /v1/invites/{code}/accept` | signed-in Firebase user without an account | Creates a `member` account and links it to the member |
| `GET /v1/session` | any signed-in Firebase user | `{role, member_id}`; `role` is null for logins without an account |

Member API — every query is scoped to the caller's own member:

| Method & path | Purpose |
| --- | --- |
| `GET /v1/me` | Own profile with training plan, active diet plan and measurements |
| `GET /v1/me/lessons?from=&to=` | Own lessons in the range |
| `PUT /v1/me/nutrition-notes` | Update own allergy / nutrition notes |
| `POST /v1/me/lessons/{id}/cancel` | Cancel an own lesson at least 12 hours ahead (`409 too_late_to_cancel` later); the trainer is notified |
| `DELETE /v1/me` | Delete own account and all own data (the app then deletes the Firebase login) |

Branding:

| Method & path | Who | Purpose |
| --- | --- | --- |
| `GET /v1/branding` | public | `{accent_color}` as `#RRGGBB` or null for the default |
| `PUT /v1/branding` | trainer | Set or reset (`null`) the accent color |
| `GET /v1/lesson-durations` | any account | `{minutes: [...]}` offered when planning or requesting |
| `PUT /v1/lesson-durations` | trainer | Replace the list (1-8 values, 15-240 in steps of 5) |

Lesson requests (a `lessons` row with status `requested`; calendars show approved lessons only):

| Method & path | Who | Purpose |
| --- | --- | --- |
| `GET/POST /v1/me/lesson-requests` | member | Own open and recently rejected requests / ask for a time (max 3 open, next 60 days) |
| `DELETE /v1/me/lesson-requests/{id}` | member | Withdraw an unanswered request |
| `GET /v1/lesson-requests` | trainer | Open requests, soonest first |
| `POST /v1/lesson-requests/{id}/approve` | trainer | Put it in the calendar (`409 lesson_time_conflict` if taken) |
| `POST /v1/lesson-requests/{id}/reject` | trainer | Decline |

Progress photos (JPEG, at most 8 MB; stored in the database): `GET/POST /v1/members/{id}/photos?taken_on=&pose=front|side|back` (trainer; the POST body is the image), `GET /v1/photos/{id}/image` and `DELETE /v1/photos/{id}` (trainer), `GET /v1/me/photos` and `GET /v1/me/photos/{id}/image` (the member, own photos only).

Notification preferences: `GET/PUT /v1/me/notification-preferences` `{lesson_updates, reminders, reminder_minutes (60|120|1440), lesson_requests}` for any account; members default to reminders two hours ahead, trainers to no reminders. `GET /v1/trainer` (any account) and `PUT /v1/trainer` (trainer) read and set the trainer's display name.

Push notifications: `POST /v1/devices` `{token, platform}` registers a phone for the caller, `DELETE /v1/devices` `{token}` removes it. New, cancelled, requested and answered lessons plus a reminder two hours before a lesson are queued in `notifications` and sent through FCM by a background task.

Errors are returned as `{"error": {"code": "...", "message": "..."}}`. Overlapping approved lessons are rejected by a database constraint with `409 lesson_time_conflict`.

## Configuration

| Variable | Meaning |
| --- | --- |
| `DATABASE_URL` | PostgreSQL connection string (required) |
| `FIREBASE_PROJECT_ID` | Firebase project whose ID tokens are accepted. If unset, every `/v1` request is rejected with `503`. |
| `BOOTSTRAP_TRAINER_UID` | Optional Firebase user id that receives a trainer account on its first request. No other user can become trainer through the API. |
| `FCM_SERVICE_ACCOUNT_FILE` | Firebase service account JSON used to send push notifications. Without it notifications stay queued. |
| `PORT` | Listen port, default `8080` |

Tokens are checked against Google's published signing keys (cached per their `Cache-Control`); see `src/firebase.rs`. Signed-in Firebase users without an account get `403 forbidden`. Member-facing endpoints do not exist yet.

SQLx migrations in `migrations/` are applied on startup.

## Tests

The API tests create a temporary database per test, so they need a PostgreSQL server whose user may create databases:

```sh
DATABASE_URL=postgres://USER@127.0.0.1:5432/postgres cargo test --manifest-path backend/Cargo.toml
```

## Supervisor panel (remote UI)

The panel (`/admin`) lets a supervisor change the
apps without an App Store release: texts, light/dark colors and corner
radius, home section order and visibility, shortcuts, lists (lesson types,
exercise and goal suggestions, home headlines), measurement form fields
(from app 1.3.1; the API accepts the built-in fields plus the published ones),
content blocks (cards, text,
images, buttons in the home slots, per audience and date range), feature
switches, maintenance mode and a minimum build that forces an update.

- Changes are saved as drafts, published as revisions and rolled back by
  publishing an older revision; `DELETE /v1/admin/ui-config/live` returns every
  app to its built-in design.
- The config is validated against a strict schema (`src/ui_config.rs`); the
  app (`lib/remote_ui.dart`) also ignores anything it cannot use and keeps
  its own defaults, so a bad publish cannot break it.
- Only data is published, never code; blocks use the app's own components.
- The panel is **not reachable from the internet**: the HTTPS proxy answers 404
  for `/admin` and `/v1/admin/*`. Open it with `./deploy/admin-panel.sh`, which
  tunnels over SSH to `http://127.0.0.1:18443/admin`.
- Supervisors are accounts with `is_supervisor = true` (set in the database).
  The panel signs in through `POST /v1/admin/login`, which only returns tokens
  to supervisors, and runs under a strict CSP.
- After adding `_t('key', 'default')` texts in the app, run
  `python3 tool/text_catalog.py` so the panel lists them.

| Variable | Meaning |
| --- | --- |
| `FIREBASE_API_KEY` | The iOS app's public Firebase API key, for panel sign-in |
| `FIREBASE_IOS_BUNDLE_ID` | The bundle the key is restricted to |

# Gym Backend

Rust/Axum API for the gym application. For a self-hosted PostgreSQL + API deployment, see the repository root README and `deploy/`.

The API currently provides:

- `GET /healthz` — process liveness
- `GET /readyz` — database connectivity readiness
- SQLx migrations applied on startup

Run tests with:

```sh
cargo test --manifest-path backend/Cargo.toml
```

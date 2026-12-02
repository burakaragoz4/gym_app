FROM rust:1.96-slim-bookworm AS builder

WORKDIR /app
ENV CARGO_BUILD_JOBS=1
COPY Cargo.toml Cargo.lock ./
COPY src ./src
COPY migrations ./migrations
COPY static ./static
RUN cargo build --release --locked

FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --uid 10001 --create-home gym

COPY --from=builder /app/target/release/backend /usr/local/bin/gym-backend

USER 10001:10001
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/gym-backend"]

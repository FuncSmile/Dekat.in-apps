# Stage 1: Build binary
FROM rust:1-bookworm AS builder

WORKDIR /app

ARG CARGO_BUILD_JOBS=2
ENV CARGO_BUILD_JOBS=$CARGO_BUILD_JOBS

COPY Cargo.toml Cargo.lock* ./
COPY migrations ./migrations
COPY src ./src

RUN cargo build --release --locked 2>/dev/null || cargo build --release

# Stage 2: Minimal runtime image
FROM debian:bookworm-slim AS runtime

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --create-home --shell /usr/sbin/nologin dekatin

WORKDIR /app

COPY --from=builder /app/target/release/dekatin-backend /usr/local/bin/dekatin-backend
COPY --from=builder /app/migrations ./migrations

RUN mkdir -p /app/uploads /app/releases \
    && chown -R dekatin:dekatin /app

USER dekatin

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8080/health || exit 1

CMD ["dekatin-backend"]

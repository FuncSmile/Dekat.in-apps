use axum::extract::State;
use axum::http::StatusCode;
use axum::response::{IntoResponse, Response};
use axum::Json;
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;

use crate::common::response::ApiResponse;
use crate::infrastructure::{database, redis};
use crate::state::AppState;

/// Health status payload for PostgreSQL/PostGIS and Redis dependencies.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct HealthResponse {
    pub status: String,
    pub version: String,
    pub environment: String,
    pub database: String,
    pub postgis_version: Option<String>,
    pub redis: String,
    pub timestamp: DateTime<Utc>,
}

/// Check backend and dependency health status.
#[utoipa::path(
    get,
    path = "/api/v1/health",
    tag = "Health",
    responses(
        (status = 200, description = "Service is healthy", body = ApiResponse<HealthResponse>),
        (status = 503, description = "One or more dependencies are unavailable", body = ApiResponse<HealthResponse>)
    )
)]
pub async fn health_check(State(state): State<AppState>) -> Response {
    let (db_status, postgis_version, db_ok) = match database::check_health(&state.db).await {
        Ok(version) => ("up".to_string(), Some(version), true),
        Err(err) => {
            tracing::error!(error = %err, "database health check failed");
            ("down".to_string(), None, false)
        }
    };

    let mut redis_conn = state.redis.clone();
    let (redis_status, redis_ok) = match redis::check_health(&mut redis_conn).await {
        Ok(()) => ("up".to_string(), true),
        Err(err) => {
            tracing::error!(error = %err, "redis health check failed");
            ("down".to_string(), false)
        }
    };

    let all_healthy = db_ok && redis_ok;
    let overall_status = if all_healthy { "healthy" } else { "degraded" };

    let payload = HealthResponse {
        status: overall_status.to_string(),
        version: env!("CARGO_PKG_VERSION").to_string(),
        environment: state.config.app_env.as_str().to_string(),
        database: db_status,
        postgis_version,
        redis: redis_status,
        timestamp: Utc::now(),
    };

    let (code, message) = if all_healthy {
        (StatusCode::OK, "Service is healthy")
    } else {
        (StatusCode::SERVICE_UNAVAILABLE, "Service is degraded")
    };

    (code, Json(ApiResponse::success(message, payload))).into_response()
}

use axum::http::HeaderMap;
use redis::aio::ConnectionManager;

use crate::common::error::AppError;

/// Extract client IP address from common reverse-proxy headers.
pub fn extract_client_ip(headers: &HeaderMap) -> String {
    if let Some(forwarded) = headers.get("x-forwarded-for").and_then(|v| v.to_str().ok()) {
        if let Some(first_ip) = forwarded.split(',').next().map(str::trim) {
            if !first_ip.is_empty() {
                return first_ip.to_string();
            }
        }
    }

    if let Some(real_ip) = headers.get("x-real-ip").and_then(|v| v.to_str().ok()) {
        let trimmed = real_ip.trim();
        if !trimmed.is_empty() {
            return trimmed.to_string();
        }
    }

    "unknown".to_string()
}

/// Enforce a fixed-window rate limit stored in Redis.
pub async fn enforce_rate_limit(
    redis: &mut ConnectionManager,
    scope: &str,
    identifier: &str,
    max_requests: u64,
    window_seconds: u64,
) -> Result<(), AppError> {
    let key = format!("ratelimit:{scope}:{identifier}");

    let count: u64 = redis::cmd("INCR")
        .arg(&key)
        .query_async(redis)
        .await
        .map_err(AppError::from)?;

    if count == 1 {
        let _: () = redis::cmd("EXPIRE")
            .arg(&key)
            .arg(window_seconds as i64)
            .query_async(redis)
            .await
            .map_err(AppError::from)?;
    }

    if count > max_requests {
        return Err(AppError::TooManyRequests(
            "Too many requests, please try again later".to_string(),
        ));
    }

    Ok(())
}

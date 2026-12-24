use axum::body::Bytes;
use axum::extract::State;
use axum::http::{HeaderMap, StatusCode};
use axum::Json;

use crate::common::error::AppError;
use crate::common::response::{ApiResponse, EmptyData};
use crate::middleware::auth::AuthUser;
use crate::middleware::rate_limit::{enforce_rate_limit, extract_client_ip};
use crate::modules::auth::dto::{
    AuthResponse, LoginRequest, LogoutRequest, RefreshTokenRequest, RegisterRequest,
};
use crate::modules::auth::service;
use crate::modules::users::dto::UserProfileResponse;
use crate::modules::users::service as users_service;
use crate::state::AppState;

/// Register a new user account.
#[utoipa::path(
    post,
    path = "/api/v1/auth/register",
    tag = "Auth",
    request_body = RegisterRequest,
    responses(
        (status = 201, description = "User registered successfully", body = ApiResponse<AuthResponse>),
        (status = 409, description = "Email already registered", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse),
        (status = 429, description = "Too many requests", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn register(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<RegisterRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AuthResponse>>), AppError> {
    let client_ip = extract_client_ip(&headers);
    let mut redis_conn = state.redis.clone();
    enforce_rate_limit(
        &mut redis_conn,
        "register",
        &client_ip,
        state.config.auth_rate_limit_max_requests,
        state.config.auth_rate_limit_window_seconds,
    )
    .await?;

    let auth = service::register(&state, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Registration successful", auth)),
    ))
}

/// Login with email and password.
#[utoipa::path(
    post,
    path = "/api/v1/auth/login",
    tag = "Auth",
    request_body = LoginRequest,
    responses(
        (status = 200, description = "Login successful", body = ApiResponse<AuthResponse>),
        (status = 401, description = "Invalid credentials", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse),
        (status = 429, description = "Too many requests", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn login(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<LoginRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AuthResponse>>), AppError> {
    let client_ip = extract_client_ip(&headers);
    let mut redis_conn = state.redis.clone();
    enforce_rate_limit(
        &mut redis_conn,
        "login",
        &client_ip,
        state.config.auth_rate_limit_max_requests,
        state.config.auth_rate_limit_window_seconds,
    )
    .await?;

    let auth = service::login(&state, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Login successful", auth)),
    ))
}

/// Rotate refresh token and issue a new access/refresh token pair.
#[utoipa::path(
    post,
    path = "/api/v1/auth/refresh",
    tag = "Auth",
    request_body = RefreshTokenRequest,
    responses(
        (status = 200, description = "Token refreshed", body = ApiResponse<AuthResponse>),
        (status = 401, description = "Invalid or expired refresh token", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn refresh(
    State(state): State<AppState>,
    Json(req): Json<RefreshTokenRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AuthResponse>>), AppError> {
    let auth = service::refresh(&state, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Token refreshed", auth)),
    ))
}

/// Logout the current user and revoke refresh token(s).
#[utoipa::path(
    post,
    path = "/api/v1/auth/logout",
    tag = "Auth",
    security(("bearer_auth" = [])),
    request_body(content = Option<LogoutRequest>, description = "Optional refresh token to revoke; omit to revoke all sessions"),
    responses(
        (status = 200, description = "Logout successful", body = ApiResponse<EmptyData>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn logout(
    State(state): State<AppState>,
    auth_user: AuthUser,
    body: Bytes,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    let req = if body.is_empty() {
        None
    } else {
        Some(
            serde_json::from_slice::<LogoutRequest>(&body)
                .map_err(|_| AppError::BadRequest("Invalid logout request body".to_string()))?,
        )
    };

    service::logout(&state, auth_user.user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Logout successful", EmptyData {})),
    ))
}

/// Get the currently authenticated user's profile and roles.
#[utoipa::path(
    get,
    path = "/api/v1/auth/me",
    tag = "Auth",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Current user retrieved", body = ApiResponse<UserProfileResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn me(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<UserProfileResponse>>), AppError> {
    let profile = users_service::get_profile(&state.db, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Current user retrieved", profile)),
    ))
}

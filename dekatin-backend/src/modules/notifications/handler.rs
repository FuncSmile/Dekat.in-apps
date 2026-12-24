use axum::body::Bytes;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::pagination::PaginatedData;
use crate::common::response::{ApiResponse, EmptyData};
use crate::middleware::auth::AuthUser;
use crate::modules::notifications::dto::{
    DeviceTokenResponse, ListNotificationsQuery, NotificationResponse, RegisterDeviceTokenRequest,
    RemoveDeviceTokenRequest,
};
use crate::modules::notifications::service;
use crate::state::AppState;

/// List in-app notifications for the authenticated user.
#[utoipa::path(
    get,
    path = "/api/v1/notifications",
    tag = "Notifications",
    security(("bearer_auth" = [])),
    params(ListNotificationsQuery),
    responses(
        (status = 200, description = "Notifications retrieved", body = ApiResponse<PaginatedData<NotificationResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_notifications(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<ListNotificationsQuery>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<NotificationResponse>>>,
    ),
    AppError,
> {
    let data = service::list_notifications(&state.db, auth_user.user_id, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Notifications retrieved", data)),
    ))
}

/// Mark a notification as read.
#[utoipa::path(
    patch,
    path = "/api/v1/notifications/{id}/read",
    tag = "Notifications",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Notification ID")
    ),
    responses(
        (status = 200, description = "Notification marked as read", body = ApiResponse<NotificationResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Notification not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn mark_as_read(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<NotificationResponse>>), AppError> {
    let updated = service::mark_as_read(&state.db, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Notification marked as read", updated)),
    ))
}

/// Register or update an FCM device token for push notifications.
#[utoipa::path(
    post,
    path = "/api/v1/notifications/device-token",
    tag = "Notifications",
    security(("bearer_auth" = [])),
    request_body = RegisterDeviceTokenRequest,
    responses(
        (status = 200, description = "Device token registered", body = ApiResponse<DeviceTokenResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn register_device_token(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<RegisterDeviceTokenRequest>,
) -> Result<(StatusCode, Json<ApiResponse<DeviceTokenResponse>>), AppError> {
    let saved = service::register_device_token(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Device token registered", saved)),
    ))
}

/// Remove an FCM device token (supports either JSON body or `?token=...` query param).
#[utoipa::path(
    delete,
    path = "/api/v1/notifications/device-token",
    tag = "Notifications",
    security(("bearer_auth" = [])),
    request_body(content = Option<RemoveDeviceTokenRequest>, description = "Device token to remove (may also be supplied as ?token=...)"),
    responses(
        (status = 200, description = "Device token removed", body = ApiResponse<EmptyData>),
        (status = 400, description = "Missing token", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Device token not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn remove_device_token(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<RemoveDeviceTokenRequest>,
    body: Bytes,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    let token_from_body = if body.is_empty() {
        None
    } else {
        serde_json::from_slice::<RemoveDeviceTokenRequest>(&body)
            .map_err(|_| AppError::BadRequest("Invalid request body".to_string()))?
            .token
    };

    let token = token_from_body
        .or(query.token)
        .ok_or_else(|| AppError::BadRequest("Device token is required".to_string()))?;

    service::remove_device_token(&state.db, auth_user.user_id, &token).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Device token removed", EmptyData {})),
    ))
}

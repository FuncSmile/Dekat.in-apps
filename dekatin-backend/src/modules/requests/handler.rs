use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::pagination::PaginatedData;
use crate::common::response::ApiResponse;
use crate::middleware::auth::AuthUser;
use crate::middleware::rate_limit::enforce_rate_limit;
use crate::modules::requests::dto::{
    CreateWaitRequestDto, ListMyRequestsQuery, WaitRequestResponse,
};
use crate::modules::requests::service;
use crate::modules::roles::model::ROLE_VENDOR;
use crate::state::AppState;

/// Create a new "Tunggu di Sini" wait request for an active vendor.
#[utoipa::path(
    post,
    path = "/api/v1/requests",
    tag = "Requests",
    security(("bearer_auth" = [])),
    request_body = CreateWaitRequestDto,
    responses(
        (status = 201, description = "Wait request created", body = ApiResponse<WaitRequestResponse>),
        (status = 400, description = "Self-request is not allowed", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Vendor inactive or duplicate pending request", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse),
        (status = 429, description = "Too many requests", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn create_request(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<CreateWaitRequestDto>,
) -> Result<(StatusCode, Json<ApiResponse<WaitRequestResponse>>), AppError> {
    let mut redis_conn = state.redis.clone();
    enforce_rate_limit(
        &mut redis_conn,
        "wait_request_create",
        &auth_user.user_id.to_string(),
        state.config.wait_request_rate_limit_max_requests,
        state.config.wait_request_rate_limit_window_seconds,
    )
    .await?;

    let created = service::create_request(&state, auth_user.user_id, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Wait request created", created)),
    ))
}

/// List wait requests for the authenticated user (as buyer, vendor, or both).
#[utoipa::path(
    get,
    path = "/api/v1/requests/me",
    tag = "Requests",
    security(("bearer_auth" = [])),
    params(ListMyRequestsQuery),
    responses(
        (status = 200, description = "Wait requests retrieved", body = ApiResponse<PaginatedData<WaitRequestResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Invalid filter", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_my_requests(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<ListMyRequestsQuery>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<WaitRequestResponse>>>,
    ),
    AppError,
> {
    let data = service::list_my_requests(&state, auth_user.user_id, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Wait requests retrieved", data)),
    ))
}

/// Get detail of a specific wait request (buyer or target vendor only).
#[utoipa::path(
    get,
    path = "/api/v1/requests/{id}",
    tag = "Requests",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Wait request ID")
    ),
    responses(
        (status = 200, description = "Wait request retrieved", body = ApiResponse<WaitRequestResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Wait request not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_request_detail(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<WaitRequestResponse>>), AppError> {
    let detail = service::get_request_detail(&state, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Wait request retrieved", detail)),
    ))
}

/// Accept a PENDING wait request (target vendor only).
#[utoipa::path(
    post,
    path = "/api/v1/requests/{id}/accept",
    tag = "Requests",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Wait request ID")
    ),
    responses(
        (status = 200, description = "Wait request accepted", body = ApiResponse<WaitRequestResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Wait request not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Request cannot be accepted", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn accept_request(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<WaitRequestResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let updated = service::accept_request(&state, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Wait request accepted", updated)),
    ))
}

/// Reject a PENDING wait request (target vendor only).
#[utoipa::path(
    post,
    path = "/api/v1/requests/{id}/reject",
    tag = "Requests",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Wait request ID")
    ),
    responses(
        (status = 200, description = "Wait request rejected", body = ApiResponse<WaitRequestResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Wait request not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Request cannot be rejected", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn reject_request(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<WaitRequestResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let updated = service::reject_request(&state, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Wait request rejected", updated)),
    ))
}

/// Cancel a PENDING wait request (owning buyer only).
#[utoipa::path(
    post,
    path = "/api/v1/requests/{id}/cancel",
    tag = "Requests",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Wait request ID")
    ),
    responses(
        (status = 200, description = "Wait request cancelled", body = ApiResponse<WaitRequestResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Wait request not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Request cannot be cancelled", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn cancel_request(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<WaitRequestResponse>>), AppError> {
    let updated = service::cancel_request(&state, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Wait request cancelled", updated)),
    ))
}

/// Complete an ACCEPTED wait request (buyer or target vendor).
#[utoipa::path(
    post,
    path = "/api/v1/requests/{id}/complete",
    tag = "Requests",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Wait request ID")
    ),
    responses(
        (status = 200, description = "Wait request completed", body = ApiResponse<WaitRequestResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Wait request not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Request cannot be completed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn complete_request(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<WaitRequestResponse>>), AppError> {
    let updated = service::complete_request(&state, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Wait request completed", updated)),
    ))
}

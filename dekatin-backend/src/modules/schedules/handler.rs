use axum::extract::{Path, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::response::{ApiResponse, EmptyData};
use crate::middleware::auth::AuthUser;
use crate::modules::roles::model::ROLE_VENDOR;
use crate::modules::schedules::dto::{
    CreateScheduleRequest, ScheduleResponse, UpdateScheduleRequest,
};
use crate::modules::schedules::service;
use crate::state::AppState;

/// List all selling schedules for the authenticated vendor.
#[utoipa::path(
    get,
    path = "/api/v1/vendors/me/schedules",
    tag = "Schedules",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Schedules retrieved", body = ApiResponse<Vec<ScheduleResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_my_schedules(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<Vec<ScheduleResponse>>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let schedules = service::list_my_schedules(&state.db, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor schedules retrieved",
            schedules,
        )),
    ))
}

/// Create a selling schedule for the authenticated vendor.
#[utoipa::path(
    post,
    path = "/api/v1/vendors/me/schedules",
    tag = "Schedules",
    security(("bearer_auth" = [])),
    request_body = CreateScheduleRequest,
    responses(
        (status = 201, description = "Schedule created", body = ApiResponse<ScheduleResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn create_schedule(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<CreateScheduleRequest>,
) -> Result<(StatusCode, Json<ApiResponse<ScheduleResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let schedule = service::create_schedule(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Vendor schedule created", schedule)),
    ))
}

/// Update an existing schedule owned by the authenticated vendor.
#[utoipa::path(
    patch,
    path = "/api/v1/vendors/me/schedules/{id}",
    tag = "Schedules",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Schedule ID")
    ),
    request_body = UpdateScheduleRequest,
    responses(
        (status = 200, description = "Schedule updated", body = ApiResponse<ScheduleResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Schedule not found", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_schedule(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpdateScheduleRequest>,
) -> Result<(StatusCode, Json<ApiResponse<ScheduleResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let schedule = service::update_schedule(&state.db, auth_user.user_id, id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor schedule updated", schedule)),
    ))
}

/// Delete a schedule owned by the authenticated vendor.
#[utoipa::path(
    delete,
    path = "/api/v1/vendors/me/schedules/{id}",
    tag = "Schedules",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Schedule ID")
    ),
    responses(
        (status = 200, description = "Schedule deleted", body = ApiResponse<EmptyData>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Schedule not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn delete_schedule(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    service::delete_schedule(&state.db, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor schedule deleted",
            EmptyData {},
        )),
    ))
}

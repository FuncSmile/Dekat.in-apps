use axum::extract::{Query, State};
use axum::http::StatusCode;
use axum::Json;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::ApiResponse;
use crate::middleware::auth::AuthUser;
use crate::modules::reports::dto::{CreateReportRequest, ReportResponse};
use crate::modules::reports::service;
use crate::state::AppState;

/// Submit a report against a vendor.
#[utoipa::path(
    post,
    path = "/api/v1/reports",
    tag = "Reports",
    security(("bearer_auth" = [])),
    request_body = CreateReportRequest,
    responses(
        (status = 201, description = "Report submitted", body = ApiResponse<ReportResponse>),
        (status = 400, description = "Cannot report own vendor", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor not found", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn create_report(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<CreateReportRequest>,
) -> Result<(StatusCode, Json<ApiResponse<ReportResponse>>), AppError> {
    let report = service::create_report(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Report submitted", report)),
    ))
}

/// List reports submitted by the authenticated user.
#[utoipa::path(
    get,
    path = "/api/v1/reports/me",
    tag = "Reports",
    security(("bearer_auth" = [])),
    params(PaginationParams),
    responses(
        (status = 200, description = "Reports retrieved", body = ApiResponse<PaginatedData<ReportResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_my_reports(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(pagination): Query<PaginationParams>,
) -> Result<(StatusCode, Json<ApiResponse<PaginatedData<ReportResponse>>>), AppError> {
    let data = service::list_my_reports(&state.db, auth_user.user_id, pagination).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Reports retrieved", data)),
    ))
}

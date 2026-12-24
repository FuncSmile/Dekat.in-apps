use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::pagination::PaginatedData;
use crate::common::response::{ApiResponse, EmptyData};
use crate::middleware::auth::AuthUser;
use crate::modules::admin::dto::{
    AdminCategoryResponse, AdminOverviewResponse, AdminReportResponse, AdminReportsQuery,
    AdminReviewResponse, AdminReviewsQuery, AdminUserResponse, AdminUsersQuery,
    AdminVendorResponse, AdminVendorsQuery, CreateCategoryRequest, UpdateCategoryRequest,
    UpdateReportRequest, UpdateUserStatusRequest, UpdateVendorVerificationRequest,
};
use crate::modules::admin::service;
use crate::modules::roles::model::ROLE_ADMIN;
use crate::state::AppState;

/// Fetch platform-wide overview KPIs and recent activity for the Admin Dashboard.
#[utoipa::path(
    get,
    path = "/api/v1/admin/overview",
    tag = "Admin",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Overview retrieved", body = ApiResponse<AdminOverviewResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_overview(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<AdminOverviewResponse>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::get_overview(&state.db).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Overview retrieved", data)),
    ))
}

/// List vendors with filtering and pagination for verification and monitoring.
#[utoipa::path(
    get,
    path = "/api/v1/admin/vendors",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(AdminVendorsQuery),
    responses(
        (status = 200, description = "Vendors retrieved", body = ApiResponse<PaginatedData<AdminVendorResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_vendors(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<AdminVendorsQuery>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<AdminVendorResponse>>>,
    ),
    AppError,
> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::list_vendors(&state.db, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendors retrieved", data)),
    ))
}

/// Update a vendor's verification status (PENDING, VERIFIED, or REJECTED).
#[utoipa::path(
    patch,
    path = "/api/v1/admin/vendors/{id}/verification",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(("id" = Uuid, Path, description = "Vendor ID")),
    request_body = UpdateVendorVerificationRequest,
    responses(
        (status = 200, description = "Vendor verification updated", body = ApiResponse<AdminVendorResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor not found", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_vendor_verification(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(vendor_id): Path<Uuid>,
    Json(req): Json<UpdateVendorVerificationRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AdminVendorResponse>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::update_vendor_verification(&state, vendor_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor verification updated", data)),
    ))
}

/// List platform users with search, role, and active-status filters.
#[utoipa::path(
    get,
    path = "/api/v1/admin/users",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(AdminUsersQuery),
    responses(
        (status = 200, description = "Users retrieved", body = ApiResponse<PaginatedData<AdminUserResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_users(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<AdminUsersQuery>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<AdminUserResponse>>>,
    ),
    AppError,
> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::list_users(&state.db, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Users retrieved", data)),
    ))
}

/// Activate or suspend a user account.
#[utoipa::path(
    patch,
    path = "/api/v1/admin/users/{id}/status",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(("id" = Uuid, Path, description = "User ID")),
    request_body = UpdateUserStatusRequest,
    responses(
        (status = 200, description = "User status updated", body = ApiResponse<AdminUserResponse>),
        (status = 400, description = "Cannot suspend own account", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "User not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_user_status(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(target_user_id): Path<Uuid>,
    Json(req): Json<UpdateUserStatusRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AdminUserResponse>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data =
        service::update_user_status(&state.db, auth_user.user_id, target_user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("User status updated", data)),
    ))
}

/// List all vendor categories (active and inactive) with vendor counts.
#[utoipa::path(
    get,
    path = "/api/v1/admin/categories",
    tag = "Admin",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Categories retrieved", body = ApiResponse<Vec<AdminCategoryResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_categories(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<Vec<AdminCategoryResponse>>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::list_categories(&state.db).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Categories retrieved", data)),
    ))
}

/// Create a new vendor category.
#[utoipa::path(
    post,
    path = "/api/v1/admin/categories",
    tag = "Admin",
    security(("bearer_auth" = [])),
    request_body = CreateCategoryRequest,
    responses(
        (status = 201, description = "Category created", body = ApiResponse<AdminCategoryResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Category slug already exists", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn create_category(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<CreateCategoryRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AdminCategoryResponse>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::create_category(&state.db, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Category created", data)),
    ))
}

/// Update an existing vendor category.
#[utoipa::path(
    patch,
    path = "/api/v1/admin/categories/{id}",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(("id" = Uuid, Path, description = "Category ID")),
    request_body = UpdateCategoryRequest,
    responses(
        (status = 200, description = "Category updated", body = ApiResponse<AdminCategoryResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Category not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Category slug already exists", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_category(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(category_id): Path<Uuid>,
    Json(req): Json<UpdateCategoryRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AdminCategoryResponse>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::update_category(&state.db, category_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Category updated", data)),
    ))
}

/// Delete an unused vendor category.
#[utoipa::path(
    delete,
    path = "/api/v1/admin/categories/{id}",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(("id" = Uuid, Path, description = "Category ID")),
    responses(
        (status = 200, description = "Category deleted", body = ApiResponse<EmptyData>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Category not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Category still referenced by vendors", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn delete_category(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(category_id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    service::delete_category(&state.db, category_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Category deleted", EmptyData {})),
    ))
}

/// List user reports with optional status and category filtering.
#[utoipa::path(
    get,
    path = "/api/v1/admin/reports",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(AdminReportsQuery),
    responses(
        (status = 200, description = "Reports retrieved", body = ApiResponse<PaginatedData<AdminReportResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_reports(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<AdminReportsQuery>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<AdminReportResponse>>>,
    ),
    AppError,
> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::list_reports(&state.db, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Reports retrieved", data)),
    ))
}

/// Update a report's resolution status and optional admin note.
#[utoipa::path(
    patch,
    path = "/api/v1/admin/reports/{id}",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(("id" = Uuid, Path, description = "Report ID")),
    request_body = UpdateReportRequest,
    responses(
        (status = 200, description = "Report updated", body = ApiResponse<AdminReportResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Report not found", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_report(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(report_id): Path<Uuid>,
    Json(req): Json<UpdateReportRequest>,
) -> Result<(StatusCode, Json<ApiResponse<AdminReportResponse>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::update_report(&state.db, report_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Report updated", data)),
    ))
}

/// List customer reviews for moderation.
#[utoipa::path(
    get,
    path = "/api/v1/admin/reviews",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(AdminReviewsQuery),
    responses(
        (status = 200, description = "Reviews retrieved", body = ApiResponse<PaginatedData<AdminReviewResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_reviews(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(query): Query<AdminReviewsQuery>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<AdminReviewResponse>>>,
    ),
    AppError,
> {
    auth_user.require_role(ROLE_ADMIN)?;
    let data = service::list_reviews(&state.db, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Reviews retrieved", data)),
    ))
}

/// Delete a review during moderation.
#[utoipa::path(
    delete,
    path = "/api/v1/admin/reviews/{id}",
    tag = "Admin",
    security(("bearer_auth" = [])),
    params(("id" = Uuid, Path, description = "Review ID")),
    responses(
        (status = 200, description = "Review deleted", body = ApiResponse<EmptyData>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Admin role required", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Review not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn delete_review(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(review_id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    auth_user.require_role(ROLE_ADMIN)?;
    service::delete_review(&state.db, review_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Review deleted", EmptyData {})),
    ))
}

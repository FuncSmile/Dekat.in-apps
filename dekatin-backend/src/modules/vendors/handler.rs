use axum::extract::{Multipart, Path, Query, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::ApiResponse;
use crate::middleware::auth::AuthUser;
use crate::modules::roles::model::ROLE_VENDOR;
use crate::modules::vendors::dto::{
    CreateVendorRequest, UpdateVendorRequest, VendorAvailabilityResponse, VendorDetailResponse,
    VendorProfileResponse, VendorSessionResponse,
};
use crate::modules::vendors::service;
use crate::state::AppState;

/// Create a vendor profile for the authenticated user (also activates VENDOR role).
#[utoipa::path(
    post,
    path = "/api/v1/vendors",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    request_body = CreateVendorRequest,
    responses(
        (status = 201, description = "Vendor profile created", body = ApiResponse<VendorProfileResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Category not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Vendor profile already exists", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn create_vendor(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<CreateVendorRequest>,
) -> Result<(StatusCode, Json<ApiResponse<VendorProfileResponse>>), AppError> {
    let vendor = service::create_vendor(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Vendor profile created", vendor)),
    ))
}

/// Get the authenticated vendor's own profile.
#[utoipa::path(
    get,
    path = "/api/v1/vendors/me",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Vendor profile retrieved", body = ApiResponse<VendorProfileResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor profile not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_my_vendor(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<VendorProfileResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let vendor = service::get_own_vendor(&state.db, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor profile retrieved", vendor)),
    ))
}

/// Update the authenticated vendor's profile.
#[utoipa::path(
    patch,
    path = "/api/v1/vendors/me",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    request_body = UpdateVendorRequest,
    responses(
        (status = 200, description = "Vendor profile updated", body = ApiResponse<VendorProfileResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor or category not found", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_my_vendor(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<UpdateVendorRequest>,
) -> Result<(StatusCode, Json<ApiResponse<VendorProfileResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let vendor = service::update_own_vendor(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor profile updated", vendor)),
    ))
}

/// Upload a business profile image (PNG, JPEG, or WebP, max 2 MiB) for the authenticated vendor.
#[utoipa::path(
    post,
    path = "/api/v1/vendors/me/avatar",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Vendor image uploaded", body = ApiResponse<VendorProfileResponse>),
        (status = 400, description = "Invalid multipart upload", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Invalid image format or size", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn upload_vendor_avatar(
    State(state): State<AppState>,
    auth_user: AuthUser,
    mut multipart: Multipart,
) -> Result<(StatusCode, Json<ApiResponse<VendorProfileResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;

    let mut file_bytes: Option<Vec<u8>> = None;
    while let Some(field) = multipart
        .next_field()
        .await
        .map_err(|_| AppError::BadRequest("Invalid multipart form data".to_string()))?
    {
        let field_name = field.name().unwrap_or_default();
        if field_name == "avatar" || field_name == "file" {
            let bytes = field
                .bytes()
                .await
                .map_err(|_| AppError::BadRequest("Failed to read uploaded file".to_string()))?;
            file_bytes = Some(bytes.to_vec());
            break;
        }
    }

    let bytes = file_bytes.ok_or_else(|| {
        AppError::BadRequest("Missing 'avatar' or 'file' field in multipart upload".to_string())
    })?;

    let vendor = service::upload_vendor_avatar(
        &state.db,
        &state.config.upload_dir,
        auth_user.user_id,
        &bytes,
    )
    .await?;

    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor image uploaded", vendor)),
    ))
}

/// Get public detail for a specific vendor.
#[utoipa::path(
    get,
    path = "/api/v1/vendors/{id}",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Vendor ID")
    ),
    responses(
        (status = 200, description = "Vendor detail retrieved", body = ApiResponse<VendorDetailResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_vendor_detail(
    State(state): State<AppState>,
    _auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<VendorDetailResponse>>), AppError> {
    let detail = service::get_vendor_detail(&state, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor detail retrieved", detail)),
    ))
}

/// Start (or resume) selling mode for the authenticated vendor.
#[utoipa::path(
    post,
    path = "/api/v1/vendors/me/start",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Vendor is now selling", body = ApiResponse<VendorAvailabilityResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required or vendor rejected)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor profile not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn start_selling(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<VendorAvailabilityResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let availability = service::start_selling(&state, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor selling mode started",
            availability,
        )),
    ))
}

/// Temporarily pause selling mode for the authenticated vendor.
#[utoipa::path(
    post,
    path = "/api/v1/vendors/me/pause",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Vendor selling mode paused", body = ApiResponse<VendorAvailabilityResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor profile not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Vendor is currently offline", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn pause_selling(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<VendorAvailabilityResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let availability = service::pause_selling(&state, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor selling mode paused",
            availability,
        )),
    ))
}

/// Stop selling mode for the authenticated vendor and remove active location.
#[utoipa::path(
    post,
    path = "/api/v1/vendors/me/stop",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Vendor selling mode stopped", body = ApiResponse<VendorAvailabilityResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor profile not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn stop_selling(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<VendorAvailabilityResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;
    let availability = service::stop_selling(&state, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor selling mode stopped",
            availability,
        )),
    ))
}

/// List selling session activity history for the authenticated vendor.
#[utoipa::path(
    get,
    path = "/api/v1/vendors/me/sessions",
    tag = "Vendors",
    security(("bearer_auth" = [])),
    params(PaginationParams),
    responses(
        (status = 200, description = "Vendor sessions retrieved", body = ApiResponse<PaginatedData<VendorSessionResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor profile not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_my_sessions(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Query(pagination): Query<PaginationParams>,
) -> Result<
    (
        StatusCode,
        Json<ApiResponse<PaginatedData<VendorSessionResponse>>>,
    ),
    AppError,
> {
    auth_user.require_role(ROLE_VENDOR)?;
    let data = service::list_my_sessions(&state.db, auth_user.user_id, pagination).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor sessions retrieved", data)),
    ))
}

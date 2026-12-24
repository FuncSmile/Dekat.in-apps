use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::response::ApiResponse;
use crate::middleware::auth::AuthUser;
use crate::middleware::rate_limit::enforce_rate_limit;
use crate::modules::locations::dto::{
    NearbyVendorResponse, NearbyVendorsQuery, UpdateLocationRequest, VendorLocationResponse,
};
use crate::modules::locations::service;
use crate::modules::roles::model::ROLE_VENDOR;
use crate::state::AppState;

/// Update the authenticated active vendor's live GPS location.
#[utoipa::path(
    post,
    path = "/api/v1/locations/me",
    tag = "Locations",
    security(("bearer_auth" = [])),
    request_body = UpdateLocationRequest,
    responses(
        (status = 200, description = "Location updated", body = ApiResponse<VendorLocationResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden (VENDOR role required)", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor profile not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Vendor not active or timestamp older than latest", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Invalid coordinates or metrics", body = crate::common::response::ApiErrorResponse),
        (status = 429, description = "Rate limit exceeded", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_my_location(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<UpdateLocationRequest>,
) -> Result<(StatusCode, Json<ApiResponse<VendorLocationResponse>>), AppError> {
    auth_user.require_role(ROLE_VENDOR)?;

    let mut redis_conn = state.redis.clone();
    enforce_rate_limit(
        &mut redis_conn,
        "location_update",
        &auth_user.user_id.to_string(),
        state.config.location_rate_limit_max_requests,
        state.config.location_rate_limit_window_seconds,
    )
    .await?;

    let location = service::update_my_location(&state, auth_user.user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor location updated", location)),
    ))
}

/// Discover active nearby vendors using PostGIS geospatial search.
#[utoipa::path(
    get,
    path = "/api/v1/locations/nearby",
    tag = "Locations",
    security(("bearer_auth" = [])),
    params(NearbyVendorsQuery),
    responses(
        (status = 200, description = "Nearby vendors retrieved", body = ApiResponse<Vec<NearbyVendorResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Invalid coordinates or radius", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn find_nearby_vendors(
    State(state): State<AppState>,
    _auth_user: AuthUser,
    Query(query): Query<NearbyVendorsQuery>,
) -> Result<(StatusCode, Json<ApiResponse<Vec<NearbyVendorResponse>>>), AppError> {
    let vendors = service::find_nearby_vendors(&state, query).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Nearby vendors retrieved", vendors)),
    ))
}

/// Get the latest non-expired location of an active vendor.
#[utoipa::path(
    get,
    path = "/api/v1/locations/vendors/{id}",
    tag = "Locations",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Vendor ID")
    ),
    responses(
        (status = 200, description = "Vendor location retrieved", body = ApiResponse<VendorLocationResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Active vendor location not available", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_vendor_location(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<VendorLocationResponse>>), AppError> {
    let location = service::get_vendor_latest_location(&state, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor location retrieved", location)),
    ))
}

use axum::extract::{Path, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::response::{ApiResponse, EmptyData};
use crate::middleware::auth::AuthUser;
use crate::modules::favorites::dto::FavoriteVendorResponse;
use crate::modules::favorites::service;
use crate::state::AppState;

/// List all favorite vendors for the authenticated user.
#[utoipa::path(
    get,
    path = "/api/v1/favorites",
    tag = "Favorites",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Favorites retrieved", body = ApiResponse<Vec<FavoriteVendorResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_favorites(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<Vec<FavoriteVendorResponse>>>), AppError> {
    let favorites = service::list_favorites(&state.db, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Favorites retrieved", favorites)),
    ))
}

/// Add a vendor to the authenticated user's favorites.
#[utoipa::path(
    post,
    path = "/api/v1/favorites/{vendor_id}",
    tag = "Favorites",
    security(("bearer_auth" = [])),
    params(
        ("vendor_id" = Uuid, Path, description = "Vendor ID")
    ),
    responses(
        (status = 201, description = "Vendor added to favorites", body = ApiResponse<EmptyData>),
        (status = 400, description = "Cannot favorite own vendor", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Vendor already favorited", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn add_favorite(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(vendor_id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    service::add_favorite(&state.db, auth_user.user_id, vendor_id).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success(
            "Vendor added to favorites",
            EmptyData {},
        )),
    ))
}

/// Remove a vendor from the authenticated user's favorites.
#[utoipa::path(
    delete,
    path = "/api/v1/favorites/{vendor_id}",
    tag = "Favorites",
    security(("bearer_auth" = [])),
    params(
        ("vendor_id" = Uuid, Path, description = "Vendor ID")
    ),
    responses(
        (status = 200, description = "Vendor removed from favorites", body = ApiResponse<EmptyData>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Favorite not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn remove_favorite(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(vendor_id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    service::remove_favorite(&state.db, auth_user.user_id, vendor_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor removed from favorites",
            EmptyData {},
        )),
    ))
}

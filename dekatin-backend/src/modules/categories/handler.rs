use axum::extract::{Path, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::response::ApiResponse;
use crate::modules::categories::dto::CategoryResponse;
use crate::modules::categories::service;
use crate::state::AppState;

/// List all active vendor categories.
#[utoipa::path(
    get,
    path = "/api/v1/categories",
    tag = "Categories",
    responses(
        (status = 200, description = "Vendor categories retrieved", body = ApiResponse<Vec<CategoryResponse>>)
    )
)]
pub async fn list_categories(
    State(state): State<AppState>,
) -> Result<(StatusCode, Json<ApiResponse<Vec<CategoryResponse>>>), AppError> {
    let categories = service::list_categories(&state.db).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success(
            "Vendor categories retrieved",
            categories,
        )),
    ))
}

/// Get vendor category detail by ID.
#[utoipa::path(
    get,
    path = "/api/v1/categories/{id}",
    tag = "Categories",
    params(
        ("id" = Uuid, Path, description = "Vendor category ID")
    ),
    responses(
        (status = 200, description = "Vendor category retrieved", body = ApiResponse<CategoryResponse>),
        (status = 404, description = "Category not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_category(
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<CategoryResponse>>), AppError> {
    let category = service::get_category(&state.db, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor category retrieved", category)),
    ))
}

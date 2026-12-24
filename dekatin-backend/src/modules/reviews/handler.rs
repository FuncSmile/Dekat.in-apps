use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use axum::Json;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::{ApiResponse, EmptyData};
use crate::middleware::auth::AuthUser;
use crate::modules::reviews::dto::{CreateReviewRequest, ReviewResponse};
use crate::modules::reviews::service;
use crate::state::AppState;

/// List reviews for a specific vendor.
#[utoipa::path(
    get,
    path = "/api/v1/vendors/{id}/reviews",
    tag = "Reviews",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Vendor ID"),
        PaginationParams
    ),
    responses(
        (status = 200, description = "Reviews retrieved", body = ApiResponse<PaginatedData<ReviewResponse>>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn list_vendor_reviews(
    State(state): State<AppState>,
    _auth_user: AuthUser,
    Path(id): Path<Uuid>,
    Query(pagination): Query<PaginationParams>,
) -> Result<(StatusCode, Json<ApiResponse<PaginatedData<ReviewResponse>>>), AppError> {
    let data = service::list_vendor_reviews(&state.db, id, pagination).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Vendor reviews retrieved", data)),
    ))
}

/// Submit a review for a vendor tied to a completed wait request.
#[utoipa::path(
    post,
    path = "/api/v1/vendors/{id}/reviews",
    tag = "Reviews",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Vendor ID")
    ),
    request_body = CreateReviewRequest,
    responses(
        (status = 201, description = "Review submitted", body = ApiResponse<ReviewResponse>),
        (status = 400, description = "Cannot review own vendor", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Vendor or wait request not found", body = crate::common::response::ApiErrorResponse),
        (status = 409, description = "Wait request not completed or already reviewed", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn create_review(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<CreateReviewRequest>,
) -> Result<(StatusCode, Json<ApiResponse<ReviewResponse>>), AppError> {
    let review = service::create_review(&state.db, auth_user.user_id, id, req).await?;
    Ok((
        StatusCode::CREATED,
        Json(ApiResponse::success("Review submitted", review)),
    ))
}

/// Delete a review authored by the authenticated user.
#[utoipa::path(
    delete,
    path = "/api/v1/reviews/{id}",
    tag = "Reviews",
    security(("bearer_auth" = [])),
    params(
        ("id" = Uuid, Path, description = "Review ID")
    ),
    responses(
        (status = 200, description = "Review deleted", body = ApiResponse<EmptyData>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 403, description = "Forbidden", body = crate::common::response::ApiErrorResponse),
        (status = 404, description = "Review not found", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn delete_review(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<(StatusCode, Json<ApiResponse<EmptyData>>), AppError> {
    service::delete_review(&state.db, auth_user.user_id, id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Review deleted", EmptyData {})),
    ))
}

use axum::extract::{Multipart, State};
use axum::http::StatusCode;
use axum::Json;

use crate::common::error::AppError;
use crate::common::response::ApiResponse;
use crate::middleware::auth::AuthUser;
use crate::modules::users::dto::{UpdateProfileRequest, UserProfileResponse};
use crate::modules::users::service;
use crate::state::AppState;

/// Retrieve the authenticated user's profile.
#[utoipa::path(
    get,
    path = "/api/v1/users/me",
    tag = "Users",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "User profile retrieved", body = ApiResponse<UserProfileResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_me(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<UserProfileResponse>>), AppError> {
    let profile = service::get_profile(&state.db, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("User profile retrieved", profile)),
    ))
}

/// Update the authenticated user's profile fields.
#[utoipa::path(
    patch,
    path = "/api/v1/users/me",
    tag = "Users",
    security(("bearer_auth" = [])),
    request_body = UpdateProfileRequest,
    responses(
        (status = 200, description = "User profile updated", body = ApiResponse<UserProfileResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn update_me(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<UpdateProfileRequest>,
) -> Result<(StatusCode, Json<ApiResponse<UserProfileResponse>>), AppError> {
    let profile = service::update_profile(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("User profile updated", profile)),
    ))
}

/// Upload an avatar image (PNG, JPEG, or WebP, max 2 MiB) for the authenticated user.
#[utoipa::path(
    post,
    path = "/api/v1/users/me/avatar",
    tag = "Users",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "Avatar uploaded", body = ApiResponse<UserProfileResponse>),
        (status = 400, description = "Invalid multipart upload", body = crate::common::response::ApiErrorResponse),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Invalid image format or size", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn upload_avatar(
    State(state): State<AppState>,
    auth_user: AuthUser,
    mut multipart: Multipart,
) -> Result<(StatusCode, Json<ApiResponse<UserProfileResponse>>), AppError> {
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

    let profile = service::upload_avatar(
        &state.db,
        &state.config.upload_dir,
        auth_user.user_id,
        &bytes,
    )
    .await?;

    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Avatar uploaded", profile)),
    ))
}

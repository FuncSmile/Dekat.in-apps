use axum::extract::State;
use axum::http::StatusCode;
use axum::Json;

use crate::common::error::AppError;
use crate::common::response::ApiResponse;
use crate::middleware::auth::AuthUser;
use crate::modules::roles::dto::{ActivateRoleRequest, UserRolesResponse};
use crate::modules::roles::service;
use crate::state::AppState;

/// Retrieve all roles assigned to the authenticated user.
#[utoipa::path(
    get,
    path = "/api/v1/users/me/roles",
    tag = "Roles",
    security(("bearer_auth" = [])),
    responses(
        (status = 200, description = "User roles retrieved", body = ApiResponse<UserRolesResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn get_my_roles(
    State(state): State<AppState>,
    auth_user: AuthUser,
) -> Result<(StatusCode, Json<ApiResponse<UserRolesResponse>>), AppError> {
    let roles = service::get_user_roles(&state.db, auth_user.user_id).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("User roles retrieved", roles)),
    ))
}

/// Activate a role (`CUSTOMER` or `VENDOR`) for the authenticated user.
#[utoipa::path(
    post,
    path = "/api/v1/users/me/roles",
    tag = "Roles",
    security(("bearer_auth" = [])),
    request_body = ActivateRoleRequest,
    responses(
        (status = 200, description = "Role activated", body = ApiResponse<UserRolesResponse>),
        (status = 401, description = "Unauthorized", body = crate::common::response::ApiErrorResponse),
        (status = 422, description = "Validation failed", body = crate::common::response::ApiErrorResponse)
    )
)]
pub async fn activate_my_role(
    State(state): State<AppState>,
    auth_user: AuthUser,
    Json(req): Json<ActivateRoleRequest>,
) -> Result<(StatusCode, Json<ApiResponse<UserRolesResponse>>), AppError> {
    let roles = service::activate_role(&state.db, auth_user.user_id, req).await?;
    Ok((
        StatusCode::OK,
        Json(ApiResponse::success("Role activated", roles)),
    ))
}

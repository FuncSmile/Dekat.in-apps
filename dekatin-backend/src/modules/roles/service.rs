use sqlx::PgPool;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::response::ErrorDetail;
use crate::modules::roles::dto::{ActivateRoleRequest, RoleResponse, UserRolesResponse};
use crate::modules::roles::model::{ROLE_CUSTOMER, ROLE_VENDOR};
use crate::modules::roles::repository;

/// Fetch all roles assigned to the specified user.
pub async fn get_user_roles(pool: &PgPool, user_id: Uuid) -> Result<UserRolesResponse, AppError> {
    let roles = repository::find_user_roles(pool, user_id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(RoleResponse::from)
        .collect();

    Ok(UserRolesResponse { roles })
}

/// Activate a self-assignable role (`CUSTOMER` or `VENDOR`) without removing existing roles.
pub async fn activate_role(
    pool: &PgPool,
    user_id: Uuid,
    req: ActivateRoleRequest,
) -> Result<UserRolesResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let normalized_role = req.role.trim().to_ascii_uppercase();
    if normalized_role != ROLE_CUSTOMER && normalized_role != ROLE_VENDOR {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "role".to_string(),
                message: "Only CUSTOMER or VENDOR roles can be activated".to_string(),
            }],
        ));
    }

    let role = repository::find_by_name(pool, &normalized_role)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound(format!("Role '{normalized_role}' not found")))?;

    repository::assign_role(pool, user_id, role.id)
        .await
        .map_err(AppError::from)?;

    get_user_roles(pool, user_id).await
}

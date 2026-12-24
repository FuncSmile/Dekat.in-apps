use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;
use validator::Validate;

use crate::modules::roles::model::Role;

/// Request payload to activate a role for the authenticated user.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct ActivateRoleRequest {
    #[validate(length(min = 1, max = 50, message = "Role name is required"))]
    pub role: String,
}

/// Role item returned by API responses.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct RoleResponse {
    pub id: Uuid,
    pub name: String,
}

impl From<Role> for RoleResponse {
    fn from(role: Role) -> Self {
        Self {
            id: role.id,
            name: role.name,
        }
    }
}

/// List of roles assigned to the current user.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct UserRolesResponse {
    pub roles: Vec<RoleResponse>,
}

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;
use validator::Validate;

use crate::modules::users::model::User;

/// Public user profile returned by API endpoints (never includes `password_hash`).
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct UserProfileResponse {
    pub id: Uuid,
    pub name: String,
    pub email: String,
    pub phone_number: Option<String>,
    pub profile_image: Option<String>,
    pub roles: Vec<String>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

impl UserProfileResponse {
    pub fn from_user_and_roles(user: User, roles: Vec<String>) -> Self {
        Self {
            id: user.id,
            name: user.name,
            email: user.email,
            phone_number: user.phone_number,
            profile_image: user.profile_image,
            roles,
            created_at: user.created_at,
            updated_at: user.updated_at,
        }
    }
}

/// Request payload to update the authenticated user's profile.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct UpdateProfileRequest {
    #[validate(length(
        min = 2,
        max = 150,
        message = "Name must be between 2 and 150 characters"
    ))]
    pub name: Option<String>,

    #[validate(length(max = 30, message = "Phone number must not exceed 30 characters"))]
    pub phone_number: Option<String>,

    #[validate(length(
        max = 1000,
        message = "Profile image URL must not exceed 1000 characters"
    ))]
    pub profile_image: Option<String>,
}

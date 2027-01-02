use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use validator::Validate;

use crate::modules::users::dto::UserProfileResponse;

/// Request payload for user registration.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct RegisterRequest {
    #[validate(length(
        min = 2,
        max = 150,
        message = "Name must be between 2 and 150 characters"
    ))]
    pub name: String,

    #[validate(email(message = "Invalid email format"))]
    #[validate(length(max = 255, message = "Email must not exceed 255 characters"))]
    pub email: String,

    #[validate(length(
        min = 8,
        max = 128,
        message = "Password must be between 8 and 128 characters"
    ))]
    pub password: String,

    #[validate(length(max = 30, message = "Phone number must not exceed 30 characters"))]
    pub phone_number: Option<String>,
}

/// Request payload for user login.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct LoginRequest {
    #[validate(email(message = "Invalid email format"))]
    pub email: String,

    #[validate(length(min = 1, message = "Password is required"))]
    pub password: String,
}

/// Request payload for refreshing an access token.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct RefreshTokenRequest {
    #[validate(length(min = 1, message = "Refresh token is required"))]
    pub refresh_token: String,
}

/// Optional request payload for logout.
/// When `refresh_token` is omitted, all active sessions for the user are revoked.
#[derive(Debug, Clone, Default, Deserialize, ToSchema)]
pub struct LogoutRequest {
    pub refresh_token: Option<String>,
}

/// Response returned after successful registration, login, or token refresh.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AuthResponse {
    pub user: UserProfileResponse,
    pub access_token: String,
    pub refresh_token: String,
    pub token_type: String,
    pub expires_in: u64,
}

/// Request payload to dispatch a WhatsApp OTP for password recovery.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct ForgotPasswordRequest {
    #[validate(length(
        min = 3,
        max = 255,
        message = "Email or WhatsApp number must be between 3 and 255 characters"
    ))]
    pub identifier: String,
}

/// Generic anti-enumeration response returned by forgot-password.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct ForgotPasswordResponse {
    pub expires_in_seconds: u64,
    pub cooldown_seconds: u64,
}

/// Request payload to verify OTP and set a new password.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct ResetPasswordRequest {
    #[validate(length(
        min = 3,
        max = 255,
        message = "Email or WhatsApp number must be between 3 and 255 characters"
    ))]
    pub identifier: String,

    #[validate(length(min = 6, max = 6, message = "OTP code must be exactly 6 digits"))]
    pub code: String,

    #[validate(length(
        min = 8,
        max = 128,
        message = "New password must be between 8 and 128 characters"
    ))]
    pub new_password: String,
}

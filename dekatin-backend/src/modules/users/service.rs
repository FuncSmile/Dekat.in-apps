use std::path::Path;

use sqlx::PgPool;
use tokio::fs;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::validation::validate_image_upload;
use crate::modules::roles::repository as roles_repo;
use crate::modules::users::dto::{UpdateProfileRequest, UserProfileResponse};
use crate::modules::users::repository;

/// Fetch the authenticated user's profile along with their assigned roles.
pub async fn get_profile(pool: &PgPool, user_id: Uuid) -> Result<UserProfileResponse, AppError> {
    let user = repository::find_by_id(pool, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

    let roles = roles_repo::find_user_roles(pool, user_id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(|r| r.name)
        .collect();

    Ok(UserProfileResponse::from_user_and_roles(user, roles))
}

/// Update mutable profile fields for the authenticated user.
pub async fn update_profile(
    pool: &PgPool,
    user_id: Uuid,
    req: UpdateProfileRequest,
) -> Result<UserProfileResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let name = req.name.as_deref().map(str::trim);
    let phone_number = req.phone_number.as_deref().map(str::trim);
    let profile_image = req.profile_image.as_deref().map(str::trim);

    let user = repository::update_profile(pool, user_id, name, phone_number, profile_image)
        .await
        .map_err(AppError::from)?;

    let roles = roles_repo::find_user_roles(pool, user_id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(|r| r.name)
        .collect();

    Ok(UserProfileResponse::from_user_and_roles(user, roles))
}

/// Validate image magic bytes, store avatar on disk, and update `users.profile_image`.
pub async fn upload_avatar(
    pool: &PgPool,
    upload_dir: &str,
    user_id: Uuid,
    bytes: &[u8],
) -> Result<UserProfileResponse, AppError> {
    let ext = validate_image_upload(bytes, "avatar")?;

    let avatar_dir = Path::new(upload_dir).join("avatars");
    fs::create_dir_all(&avatar_dir)
        .await
        .map_err(|err| AppError::internal(anyhow::anyhow!("failed to create avatar dir: {err}")))?;

    let filename = format!("{user_id}-{}.{ext}", Uuid::new_v4());
    let file_path = avatar_dir.join(&filename);
    fs::write(&file_path, bytes)
        .await
        .map_err(|err| AppError::internal(anyhow::anyhow!("failed to write avatar file: {err}")))?;

    let public_path = format!("/uploads/avatars/{filename}");
    let user = repository::update_profile_image(pool, user_id, &public_path)
        .await
        .map_err(AppError::from)?;

    let roles = roles_repo::find_user_roles(pool, user_id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(|r| r.name)
        .collect();

    Ok(UserProfileResponse::from_user_and_roles(user, roles))
}

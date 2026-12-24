use sqlx::PgPool;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::modules::favorites::dto::FavoriteVendorResponse;
use crate::modules::favorites::repository;
use crate::modules::vendors::repository as vendors_repo;

/// List all favorite vendors for the authenticated user.
pub async fn list_favorites(
    pool: &PgPool,
    user_id: Uuid,
) -> Result<Vec<FavoriteVendorResponse>, AppError> {
    let rows = repository::list_for_user(pool, user_id)
        .await
        .map_err(AppError::from)?;

    Ok(rows.into_iter().map(FavoriteVendorResponse::from).collect())
}

/// Add a vendor to the authenticated user's favorites.
/// Prevents self-favoriting and duplicate entries.
pub async fn add_favorite(pool: &PgPool, user_id: Uuid, vendor_id: Uuid) -> Result<(), AppError> {
    let vendor = vendors_repo::find_by_id(pool, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    if vendor.user_id == user_id {
        return Err(AppError::BadRequest(
            "You cannot favorite your own vendor account".to_string(),
        ));
    }

    repository::add(pool, user_id, vendor_id)
        .await
        .map_err(|err| match err {
            sqlx::Error::Database(ref db_err) if db_err.code().as_deref() == Some("23505") => {
                AppError::Conflict("Vendor is already in your favorites".to_string())
            }
            other => AppError::from(other),
        })
}

/// Remove a vendor from the authenticated user's favorites.
pub async fn remove_favorite(
    pool: &PgPool,
    user_id: Uuid,
    vendor_id: Uuid,
) -> Result<(), AppError> {
    let deleted = repository::remove(pool, user_id, vendor_id)
        .await
        .map_err(AppError::from)?;

    if deleted == 0 {
        return Err(AppError::NotFound(
            "Vendor is not in your favorites".to_string(),
        ));
    }

    Ok(())
}

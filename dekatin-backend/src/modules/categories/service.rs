use sqlx::PgPool;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::modules::categories::dto::CategoryResponse;
use crate::modules::categories::repository;

/// List all active vendor categories.
pub async fn list_categories(pool: &PgPool) -> Result<Vec<CategoryResponse>, AppError> {
    let categories = repository::find_all_active(pool)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(CategoryResponse::from)
        .collect();

    Ok(categories)
}

/// Fetch an active vendor category detail by ID.
pub async fn get_category(pool: &PgPool, id: Uuid) -> Result<CategoryResponse, AppError> {
    let category = repository::find_active_by_id(pool, id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Category not found".to_string()))?;

    Ok(CategoryResponse::from(category))
}

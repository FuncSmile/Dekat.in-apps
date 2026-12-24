use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::categories::model::VendorCategory;

/// Fetch all active vendor categories sorted by name.
pub async fn find_all_active<'e, E>(executor: E) -> Result<Vec<VendorCategory>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorCategory>(
        r#"
        SELECT id, name, slug, description, icon, is_active, created_at
        FROM vendor_categories
        WHERE is_active = TRUE
        ORDER BY name ASC
        "#,
    )
    .fetch_all(executor)
    .await
}

/// Fetch a category by ID regardless of active status.
pub async fn find_by_id<'e, E>(executor: E, id: Uuid) -> Result<Option<VendorCategory>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorCategory>(
        r#"
        SELECT id, name, slug, description, icon, is_active, created_at
        FROM vendor_categories
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Fetch an active category by ID.
pub async fn find_active_by_id<'e, E>(
    executor: E,
    id: Uuid,
) -> Result<Option<VendorCategory>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorCategory>(
        r#"
        SELECT id, name, slug, description, icon, is_active, created_at
        FROM vendor_categories
        WHERE id = $1 AND is_active = TRUE
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::favorites::model::FavoriteVendorRow;

/// List all favorite vendors saved by a user.
pub async fn list_for_user<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<Vec<FavoriteVendorRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, FavoriteVendorRow>(
        r#"
        SELECT
            v.id AS vendor_id,
            v.business_name,
            c.id AS category_id,
            c.name AS category_name,
            c.slug AS category_slug,
            v.profile_image,
            v.verification_status,
            v.availability_status,
            (SELECT AVG(r.rating)::FLOAT8 FROM reviews r WHERE r.vendor_id = v.id) AS average_rating,
            f.created_at AS favorited_at
        FROM favorites f
        INNER JOIN vendors v ON v.id = f.vendor_id
        INNER JOIN vendor_categories c ON c.id = v.category_id
        WHERE f.user_id = $1
        ORDER BY f.created_at DESC
        "#,
    )
    .bind(user_id)
    .fetch_all(executor)
    .await
}

/// Add a vendor to a user's favorites.
pub async fn add<'e, E>(executor: E, user_id: Uuid, vendor_id: Uuid) -> Result<(), sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query(
        r#"
        INSERT INTO favorites (user_id, vendor_id)
        VALUES ($1, $2)
        "#,
    )
    .bind(user_id)
    .bind(vendor_id)
    .execute(executor)
    .await?;
    Ok(())
}

/// Remove a vendor from a user's favorites.
pub async fn remove<'e, E>(executor: E, user_id: Uuid, vendor_id: Uuid) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        DELETE FROM favorites
        WHERE user_id = $1 AND vendor_id = $2
        "#,
    )
    .bind(user_id)
    .bind(vendor_id)
    .execute(executor)
    .await?;
    Ok(result.rows_affected())
}

/// Find all user IDs who have favorited a given vendor (used for "favorite started selling" notifications).
pub async fn find_follower_user_ids<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Vec<Uuid>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let rows: Vec<(Uuid,)> = sqlx::query_as(
        r#"
        SELECT user_id
        FROM favorites
        WHERE vendor_id = $1
        "#,
    )
    .bind(vendor_id)
    .fetch_all(executor)
    .await?;

    Ok(rows.into_iter().map(|r| r.0).collect())
}

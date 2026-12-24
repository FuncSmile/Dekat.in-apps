use sqlx::{PgExecutor, PgPool};
use uuid::Uuid;

use crate::modules::reviews::model::ReviewRow;

/// List reviews for a vendor with pagination.
pub async fn list_for_vendor(
    pool: &PgPool,
    vendor_id: Uuid,
    limit: i64,
    offset: i64,
) -> Result<(Vec<ReviewRow>, i64), sqlx::Error> {
    let rows = sqlx::query_as::<_, ReviewRow>(
        r#"
        SELECT
            r.id,
            r.vendor_id,
            r.user_id,
            u.name AS user_name,
            r.wait_request_id,
            r.rating,
            r.comment,
            r.created_at
        FROM reviews r
        INNER JOIN users u ON u.id = r.user_id
        WHERE r.vendor_id = $1
        ORDER BY r.created_at DESC
        LIMIT $2 OFFSET $3
        "#,
    )
    .bind(vendor_id)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) =
        sqlx::query_as("SELECT COUNT(*)::BIGINT FROM reviews WHERE vendor_id = $1")
            .bind(vendor_id)
            .fetch_one(pool)
            .await?;

    Ok((rows, total))
}

/// Find a single review by ID.
pub async fn find_by_id<'e, E>(executor: E, id: Uuid) -> Result<Option<ReviewRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, ReviewRow>(
        r#"
        SELECT
            r.id,
            r.vendor_id,
            r.user_id,
            u.name AS user_name,
            r.wait_request_id,
            r.rating,
            r.comment,
            r.created_at
        FROM reviews r
        INNER JOIN users u ON u.id = r.user_id
        WHERE r.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Insert a new review row and return its ID.
pub async fn create<'e, E>(
    executor: E,
    vendor_id: Uuid,
    user_id: Uuid,
    wait_request_id: Uuid,
    rating: i16,
    comment: Option<&str>,
) -> Result<Uuid, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let (id,): (Uuid,) = sqlx::query_as(
        r#"
        INSERT INTO reviews (vendor_id, user_id, wait_request_id, rating, comment)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING id
        "#,
    )
    .bind(vendor_id)
    .bind(user_id)
    .bind(wait_request_id)
    .bind(rating)
    .bind(comment)
    .fetch_one(executor)
    .await?;

    Ok(id)
}

/// Delete a review by ID.
pub async fn delete<'e, E>(executor: E, id: Uuid) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query("DELETE FROM reviews WHERE id = $1")
        .bind(id)
        .execute(executor)
        .await?;
    Ok(result.rows_affected())
}

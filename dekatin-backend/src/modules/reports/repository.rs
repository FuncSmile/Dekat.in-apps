use sqlx::{PgExecutor, PgPool};
use uuid::Uuid;

use crate::modules::reports::model::ReportRow;

/// Insert a new PENDING report and return its ID.
pub async fn create<'e, E>(
    executor: E,
    reporter_id: Uuid,
    vendor_id: Uuid,
    category: &str,
    description: &str,
) -> Result<Uuid, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let (id,): (Uuid,) = sqlx::query_as(
        r#"
        INSERT INTO reports (reporter_id, vendor_id, category, description, status)
        VALUES ($1, $2, $3, $4, 'PENDING')
        RETURNING id
        "#,
    )
    .bind(reporter_id)
    .bind(vendor_id)
    .bind(category)
    .bind(description)
    .fetch_one(executor)
    .await?;

    Ok(id)
}

/// Fetch a single enriched report by ID.
pub async fn find_by_id<'e, E>(executor: E, id: Uuid) -> Result<Option<ReportRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, ReportRow>(
        r#"
        SELECT
            r.id,
            r.reporter_id,
            r.vendor_id,
            v.business_name AS vendor_business_name,
            r.category,
            r.description,
            r.status,
            r.created_at,
            r.updated_at
        FROM reports r
        INNER JOIN vendors v ON v.id = r.vendor_id
        WHERE r.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// List reports submitted by a specific user with pagination.
pub async fn list_for_reporter(
    pool: &PgPool,
    reporter_id: Uuid,
    limit: i64,
    offset: i64,
) -> Result<(Vec<ReportRow>, i64), sqlx::Error> {
    let rows = sqlx::query_as::<_, ReportRow>(
        r#"
        SELECT
            r.id,
            r.reporter_id,
            r.vendor_id,
            v.business_name AS vendor_business_name,
            r.category,
            r.description,
            r.status,
            r.created_at,
            r.updated_at
        FROM reports r
        INNER JOIN vendors v ON v.id = r.vendor_id
        WHERE r.reporter_id = $1
        ORDER BY r.created_at DESC
        LIMIT $2 OFFSET $3
        "#,
    )
    .bind(reporter_id)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) =
        sqlx::query_as("SELECT COUNT(*)::BIGINT FROM reports WHERE reporter_id = $1")
            .bind(reporter_id)
            .fetch_one(pool)
            .await?;

    Ok((rows, total))
}

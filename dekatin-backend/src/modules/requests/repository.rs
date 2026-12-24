use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::requests::model::{ExpiredRequestInfo, LockedWaitRequest, WaitRequestRow};

/// Insert a new PENDING wait request using PostGIS `GEOGRAPHY(POINT, 4326)`.
/// Note: `ST_MakePoint(longitude, latitude)` takes longitude FIRST.
pub async fn create<'e, E>(
    executor: E,
    buyer_id: Uuid,
    vendor_id: Uuid,
    latitude: f64,
    longitude: f64,
    note: Option<&str>,
    expires_at: DateTime<Utc>,
) -> Result<Uuid, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let (id,): (Uuid,) = sqlx::query_as(
        r#"
        INSERT INTO wait_requests (
            buyer_id,
            vendor_id,
            meeting_location,
            note,
            status,
            expires_at
        )
        VALUES (
            $1,
            $2,
            ST_SetSRID(ST_MakePoint($4, $3), 4326)::geography,
            $5,
            'PENDING',
            $6
        )
        RETURNING id
        "#,
    )
    .bind(buyer_id)
    .bind(vendor_id)
    .bind(latitude)
    .bind(longitude)
    .bind(note)
    .bind(expires_at)
    .fetch_one(executor)
    .await?;

    Ok(id)
}

/// Fetch an enriched wait request by ID including current vendor distance if available.
pub async fn find_by_id_enriched<'e, E>(
    executor: E,
    id: Uuid,
) -> Result<Option<WaitRequestRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, WaitRequestRow>(
        r#"
        SELECT
            wr.id,
            wr.buyer_id,
            u.name AS buyer_name,
            wr.vendor_id,
            v.user_id AS vendor_user_id,
            v.business_name AS vendor_business_name,
            ST_Y(wr.meeting_location::geometry) AS latitude,
            ST_X(wr.meeting_location::geometry) AS longitude,
            CASE
                WHEN vl.location IS NOT NULL THEN ST_Distance(wr.meeting_location, vl.location)
                ELSE NULL
            END AS distance_meters,
            wr.note,
            wr.status,
            wr.expires_at,
            wr.responded_at,
            wr.completed_at,
            wr.created_at,
            wr.updated_at
        FROM wait_requests wr
        INNER JOIN users u ON u.id = wr.buyer_id
        INNER JOIN vendors v ON v.id = wr.vendor_id
        LEFT JOIN vendor_locations vl ON vl.vendor_id = v.id
        WHERE wr.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Lock a wait request row with `FOR UPDATE` to serialize concurrent status transitions.
pub async fn find_by_id_for_update<'e, E>(
    executor: E,
    id: Uuid,
) -> Result<Option<LockedWaitRequest>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, LockedWaitRequest>(
        r#"
        SELECT id, buyer_id, vendor_id, status, expires_at
        FROM wait_requests
        WHERE id = $1
        FOR UPDATE
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Check whether the buyer already has an active unexpired PENDING request to this vendor.
pub async fn has_active_pending_request<'e, E>(
    executor: E,
    buyer_id: Uuid,
    vendor_id: Uuid,
) -> Result<bool, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let (exists,): (bool,) = sqlx::query_as(
        r#"
        SELECT EXISTS (
            SELECT 1
            FROM wait_requests
            WHERE buyer_id = $1
              AND vendor_id = $2
              AND status = 'PENDING'
              AND expires_at > NOW()
        )
        "#,
    )
    .bind(buyer_id)
    .bind(vendor_id)
    .fetch_one(executor)
    .await?;

    Ok(exists)
}

/// Update the status and optional lifecycle timestamps on a wait request.
pub async fn update_status<'e, E>(
    executor: E,
    id: Uuid,
    new_status: &str,
    set_responded_at: bool,
    set_completed_at: bool,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE wait_requests
        SET
            status = $2,
            responded_at = CASE WHEN $3 THEN NOW() ELSE responded_at END,
            completed_at = CASE WHEN $4 THEN NOW() ELSE completed_at END,
            updated_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(id)
    .bind(new_status)
    .bind(set_responded_at)
    .bind(set_completed_at)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// List wait requests visible to the user (as buyer, vendor, or both) with pagination.
pub async fn list_for_user(
    pool: &sqlx::PgPool,
    user_id: Uuid,
    role_filter: Option<&str>,
    status_filter: Option<&str>,
    limit: i64,
    offset: i64,
) -> Result<(Vec<WaitRequestRow>, i64), sqlx::Error> {
    let rows = sqlx::query_as::<_, WaitRequestRow>(
        r#"
        SELECT
            wr.id,
            wr.buyer_id,
            u.name AS buyer_name,
            wr.vendor_id,
            v.user_id AS vendor_user_id,
            v.business_name AS vendor_business_name,
            ST_Y(wr.meeting_location::geometry) AS latitude,
            ST_X(wr.meeting_location::geometry) AS longitude,
            CASE
                WHEN vl.location IS NOT NULL THEN ST_Distance(wr.meeting_location, vl.location)
                ELSE NULL
            END AS distance_meters,
            wr.note,
            wr.status,
            wr.expires_at,
            wr.responded_at,
            wr.completed_at,
            wr.created_at,
            wr.updated_at
        FROM wait_requests wr
        INNER JOIN users u ON u.id = wr.buyer_id
        INNER JOIN vendors v ON v.id = wr.vendor_id
        LEFT JOIN vendor_locations vl ON vl.vendor_id = v.id
        WHERE
            (
                ($2::TEXT IS NULL AND (wr.buyer_id = $1 OR v.user_id = $1))
                OR ($2 = 'buyer' AND wr.buyer_id = $1)
                OR ($2 = 'vendor' AND v.user_id = $1)
            )
            AND ($3::TEXT IS NULL OR wr.status = $3)
        ORDER BY wr.created_at DESC
        LIMIT $4 OFFSET $5
        "#,
    )
    .bind(user_id)
    .bind(role_filter)
    .bind(status_filter)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) = sqlx::query_as(
        r#"
        SELECT COUNT(*)::BIGINT
        FROM wait_requests wr
        INNER JOIN vendors v ON v.id = wr.vendor_id
        WHERE
            (
                ($2::TEXT IS NULL AND (wr.buyer_id = $1 OR v.user_id = $1))
                OR ($2 = 'buyer' AND wr.buyer_id = $1)
                OR ($2 = 'vendor' AND v.user_id = $1)
            )
            AND ($3::TEXT IS NULL OR wr.status = $3)
        "#,
    )
    .bind(user_id)
    .bind(role_filter)
    .bind(status_filter)
    .fetch_one(pool)
    .await?;

    Ok((rows, total))
}

/// Atomically expire overdue PENDING requests using `FOR UPDATE OF wr SKIP LOCKED`.
pub async fn expire_overdue_batch<'e, E>(
    executor: E,
) -> Result<Vec<ExpiredRequestInfo>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, ExpiredRequestInfo>(
        r#"
        WITH overdue AS (
            SELECT
                wr.id,
                wr.buyer_id,
                wr.vendor_id,
                v.user_id AS vendor_user_id,
                v.business_name
            FROM wait_requests wr
            INNER JOIN vendors v ON v.id = wr.vendor_id
            WHERE wr.status = 'PENDING' AND wr.expires_at <= NOW()
            FOR UPDATE OF wr SKIP LOCKED
        )
        UPDATE wait_requests wr
        SET
            status = 'EXPIRED',
            updated_at = NOW()
        FROM overdue
        WHERE wr.id = overdue.id
        RETURNING
            overdue.id,
            overdue.buyer_id,
            overdue.vendor_id,
            overdue.vendor_user_id,
            overdue.business_name
        "#,
    )
    .fetch_all(executor)
    .await
}

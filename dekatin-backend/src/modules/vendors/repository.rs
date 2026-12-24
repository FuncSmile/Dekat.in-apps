use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::vendors::model::{
    Vendor, VendorLatestLocation, VendorRatingSummary, VendorScheduleItem, VendorSession,
    SESSION_ACTIVE,
};

/// Find a vendor by its ID.
pub async fn find_by_id<'e, E>(executor: E, id: Uuid) -> Result<Option<Vendor>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        SELECT
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        FROM vendors
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Find a vendor by its owning user ID.
pub async fn find_by_user_id<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<Option<Vendor>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        SELECT
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        FROM vendors
        WHERE user_id = $1
        "#,
    )
    .bind(user_id)
    .fetch_optional(executor)
    .await
}

/// Find a vendor by its owning user ID with a row-level lock (`FOR UPDATE`).
pub async fn find_by_user_id_for_update<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<Option<Vendor>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        SELECT
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        FROM vendors
        WHERE user_id = $1
        FOR UPDATE
        "#,
    )
    .bind(user_id)
    .fetch_optional(executor)
    .await
}

/// Insert a new vendor profile (`PENDING` verification, `OFFLINE` availability).
pub async fn create<'e, E>(
    executor: E,
    user_id: Uuid,
    category_id: Uuid,
    business_name: &str,
    description: Option<&str>,
    phone_number: Option<&str>,
    profile_image: Option<&str>,
) -> Result<Vendor, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        INSERT INTO vendors (user_id, category_id, business_name, description, phone_number, profile_image)
        VALUES ($1, $2, $3, $4, $5, $6)
        RETURNING
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        "#,
    )
    .bind(user_id)
    .bind(category_id)
    .bind(business_name)
    .bind(description)
    .bind(phone_number)
    .bind(profile_image)
    .fetch_one(executor)
    .await
}

/// Update mutable vendor profile fields, preserving unspecified fields.
pub async fn update<'e, E>(
    executor: E,
    vendor_id: Uuid,
    category_id: Option<Uuid>,
    business_name: Option<&str>,
    description: Option<&str>,
    phone_number: Option<&str>,
    profile_image: Option<&str>,
) -> Result<Vendor, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        UPDATE vendors
        SET
            category_id = COALESCE($2, category_id),
            business_name = COALESCE($3, business_name),
            description = COALESCE($4, description),
            phone_number = COALESCE($5, phone_number),
            profile_image = COALESCE($6, profile_image),
            updated_at = NOW()
        WHERE id = $1
        RETURNING
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        "#,
    )
    .bind(vendor_id)
    .bind(category_id)
    .bind(business_name)
    .bind(description)
    .bind(phone_number)
    .bind(profile_image)
    .fetch_one(executor)
    .await
}

/// Update only the vendor's profile image URL/path.
pub async fn update_profile_image<'e, E>(
    executor: E,
    vendor_id: Uuid,
    profile_image: &str,
) -> Result<Vendor, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        UPDATE vendors
        SET
            profile_image = $2,
            updated_at = NOW()
        WHERE id = $1
        RETURNING
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        "#,
    )
    .bind(vendor_id)
    .bind(profile_image)
    .fetch_one(executor)
    .await
}

/// Update the vendor's availability status (`OFFLINE` | `ACTIVE` | `PAUSED`).
pub async fn update_availability_status<'e, E>(
    executor: E,
    vendor_id: Uuid,
    status: &str,
) -> Result<Vendor, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Vendor>(
        r#"
        UPDATE vendors
        SET
            availability_status = $2,
            updated_at = NOW()
        WHERE id = $1
        RETURNING
            id, user_id, category_id, business_name, description,
            profile_image, phone_number, verification_status, availability_status,
            created_at, updated_at
        "#,
    )
    .bind(vendor_id)
    .bind(status)
    .fetch_one(executor)
    .await
}

/// Find the vendor's currently open (unended) selling session, if any.
pub async fn find_open_session<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Option<VendorSession>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorSession>(
        r#"
        SELECT id, vendor_id, started_at, paused_at, ended_at, status, created_at, updated_at
        FROM vendor_sessions
        WHERE vendor_id = $1 AND ended_at IS NULL
        ORDER BY started_at DESC
        LIMIT 1
        "#,
    )
    .bind(vendor_id)
    .fetch_optional(executor)
    .await
}

/// Create a new active selling session.
pub async fn create_session<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<VendorSession, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorSession>(
        r#"
        INSERT INTO vendor_sessions (vendor_id, status)
        VALUES ($1, $2)
        RETURNING id, vendor_id, started_at, paused_at, ended_at, status, created_at, updated_at
        "#,
    )
    .bind(vendor_id)
    .bind(SESSION_ACTIVE)
    .fetch_one(executor)
    .await
}

/// Update status and lifecycle timestamps on a selling session.
pub async fn update_session_status<'e, E>(
    executor: E,
    session_id: Uuid,
    status: &str,
    paused_at: Option<DateTime<Utc>>,
    ended_at: Option<DateTime<Utc>>,
) -> Result<VendorSession, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorSession>(
        r#"
        UPDATE vendor_sessions
        SET
            status = $2,
            paused_at = $3,
            ended_at = $4,
            updated_at = NOW()
        WHERE id = $1
        RETURNING id, vendor_id, started_at, paused_at, ended_at, status, created_at, updated_at
        "#,
    )
    .bind(session_id)
    .bind(status)
    .bind(paused_at)
    .bind(ended_at)
    .fetch_one(executor)
    .await
}

/// Remove the vendor's active location row when selling stops (location privacy rule).
pub async fn delete_vendor_location<'e, E>(executor: E, vendor_id: Uuid) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        DELETE FROM vendor_locations
        WHERE vendor_id = $1
        "#,
    )
    .bind(vendor_id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Aggregate average rating and review count for a vendor.
pub async fn get_rating_summary<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<VendorRatingSummary, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorRatingSummary>(
        r#"
        SELECT
            AVG(rating)::FLOAT8 AS average_rating,
            COUNT(*)::BIGINT AS review_count
        FROM reviews
        WHERE vendor_id = $1
        "#,
    )
    .bind(vendor_id)
    .fetch_one(executor)
    .await
}

/// Fetch active selling schedules for a vendor ordered by day and start time.
pub async fn get_active_schedules<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Vec<VendorScheduleItem>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorScheduleItem>(
        r#"
        SELECT
            id,
            day_of_week,
            TO_CHAR(start_time, 'HH24:MI') AS start_time,
            TO_CHAR(end_time, 'HH24:MI') AS end_time,
            is_active
        FROM vendor_schedules
        WHERE vendor_id = $1 AND is_active = TRUE
        ORDER BY day_of_week ASC, start_time ASC
        "#,
    )
    .bind(vendor_id)
    .fetch_all(executor)
    .await
}

/// Fetch the latest location row for a vendor using PostGIS coordinate extraction.
pub async fn get_latest_location<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Option<VendorLatestLocation>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorLatestLocation>(
        r#"
        SELECT
            ST_Y(location::geometry) AS latitude,
            ST_X(location::geometry) AS longitude,
            accuracy,
            location_updated_at
        FROM vendor_locations
        WHERE vendor_id = $1
        "#,
    )
    .bind(vendor_id)
    .fetch_optional(executor)
    .await
}

/// List selling sessions for a vendor ordered by most recent first.
pub async fn list_sessions_for_vendor(
    pool: &sqlx::PgPool,
    vendor_id: Uuid,
    limit: i64,
    offset: i64,
) -> Result<(Vec<VendorSession>, i64), sqlx::Error> {
    let rows = sqlx::query_as::<_, VendorSession>(
        r#"
        SELECT id, vendor_id, started_at, paused_at, ended_at, status, created_at, updated_at
        FROM vendor_sessions
        WHERE vendor_id = $1
        ORDER BY started_at DESC
        LIMIT $2 OFFSET $3
        "#,
    )
    .bind(vendor_id)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) =
        sqlx::query_as("SELECT COUNT(*)::BIGINT FROM vendor_sessions WHERE vendor_id = $1")
            .bind(vendor_id)
            .fetch_one(pool)
            .await?;

    Ok((rows, total))
}

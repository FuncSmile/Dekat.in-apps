use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::schedules::model::VendorScheduleRow;

/// List all schedules (active and inactive) for a vendor ordered by day and start time.
pub async fn find_all_for_vendor<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Vec<VendorScheduleRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorScheduleRow>(
        r#"
        SELECT
            id,
            vendor_id,
            day_of_week,
            TO_CHAR(start_time, 'HH24:MI') AS start_time,
            TO_CHAR(end_time, 'HH24:MI') AS end_time,
            is_active,
            created_at
        FROM vendor_schedules
        WHERE vendor_id = $1
        ORDER BY day_of_week ASC, start_time ASC
        "#,
    )
    .bind(vendor_id)
    .fetch_all(executor)
    .await
}

/// Find a single schedule entry by ID.
pub async fn find_by_id<'e, E>(
    executor: E,
    id: Uuid,
) -> Result<Option<VendorScheduleRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorScheduleRow>(
        r#"
        SELECT
            id,
            vendor_id,
            day_of_week,
            TO_CHAR(start_time, 'HH24:MI') AS start_time,
            TO_CHAR(end_time, 'HH24:MI') AS end_time,
            is_active,
            created_at
        FROM vendor_schedules
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Insert a new vendor schedule entry. Time strings must be validated `HH:MM:SS` format.
pub async fn create<'e, E>(
    executor: E,
    vendor_id: Uuid,
    day_of_week: i16,
    start_time_sql: &str,
    end_time_sql: &str,
    is_active: bool,
) -> Result<VendorScheduleRow, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorScheduleRow>(
        r#"
        INSERT INTO vendor_schedules (vendor_id, day_of_week, start_time, end_time, is_active)
        VALUES ($1, $2, $3::TIME, $4::TIME, $5)
        RETURNING
            id,
            vendor_id,
            day_of_week,
            TO_CHAR(start_time, 'HH24:MI') AS start_time,
            TO_CHAR(end_time, 'HH24:MI') AS end_time,
            is_active,
            created_at
        "#,
    )
    .bind(vendor_id)
    .bind(day_of_week)
    .bind(start_time_sql)
    .bind(end_time_sql)
    .bind(is_active)
    .fetch_one(executor)
    .await
}

/// Update an existing vendor schedule entry.
pub async fn update<'e, E>(
    executor: E,
    id: Uuid,
    day_of_week: i16,
    start_time_sql: &str,
    end_time_sql: &str,
    is_active: bool,
) -> Result<VendorScheduleRow, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorScheduleRow>(
        r#"
        UPDATE vendor_schedules
        SET
            day_of_week = $2,
            start_time = $3::TIME,
            end_time = $4::TIME,
            is_active = $5
        WHERE id = $1
        RETURNING
            id,
            vendor_id,
            day_of_week,
            TO_CHAR(start_time, 'HH24:MI') AS start_time,
            TO_CHAR(end_time, 'HH24:MI') AS end_time,
            is_active,
            created_at
        "#,
    )
    .bind(id)
    .bind(day_of_week)
    .bind(start_time_sql)
    .bind(end_time_sql)
    .bind(is_active)
    .fetch_one(executor)
    .await
}

/// Delete a vendor schedule entry by ID.
pub async fn delete<'e, E>(executor: E, id: Uuid) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query("DELETE FROM vendor_schedules WHERE id = $1")
        .bind(id)
        .execute(executor)
        .await?;
    Ok(result.rows_affected())
}

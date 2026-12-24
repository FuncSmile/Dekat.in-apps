use sqlx::{PgExecutor, PgPool};
use uuid::Uuid;

use crate::modules::notifications::model::{DeviceToken, Notification};

/// Persist an in-app notification record.
pub async fn create<'e, E>(
    executor: E,
    user_id: Uuid,
    title: &str,
    body: &str,
    notification_type: &str,
    reference_id: Option<Uuid>,
) -> Result<Uuid, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let (id,): (Uuid,) = sqlx::query_as(
        r#"
        INSERT INTO notifications (user_id, title, body, type, reference_id)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING id
        "#,
    )
    .bind(user_id)
    .bind(title)
    .bind(body)
    .bind(notification_type)
    .bind(reference_id)
    .fetch_one(executor)
    .await?;

    Ok(id)
}

/// List notifications for a user with optional unread filter and pagination.
pub async fn list_for_user(
    pool: &PgPool,
    user_id: Uuid,
    unread_only: bool,
    limit: i64,
    offset: i64,
) -> Result<(Vec<Notification>, i64), sqlx::Error> {
    let rows = sqlx::query_as::<_, Notification>(
        r#"
        SELECT id, user_id, title, body, type, reference_id, is_read, created_at
        FROM notifications
        WHERE user_id = $1 AND ($2 = FALSE OR is_read = FALSE)
        ORDER BY created_at DESC
        LIMIT $3 OFFSET $4
        "#,
    )
    .bind(user_id)
    .bind(unread_only)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) = sqlx::query_as(
        r#"
        SELECT COUNT(*)::BIGINT
        FROM notifications
        WHERE user_id = $1 AND ($2 = FALSE OR is_read = FALSE)
        "#,
    )
    .bind(user_id)
    .bind(unread_only)
    .fetch_one(pool)
    .await?;

    Ok((rows, total))
}

/// Find a single notification by ID.
pub async fn find_by_id<'e, E>(executor: E, id: Uuid) -> Result<Option<Notification>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Notification>(
        r#"
        SELECT id, user_id, title, body, type, reference_id, is_read, created_at
        FROM notifications
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Mark a notification as read and return the updated record.
pub async fn mark_read<'e, E>(executor: E, id: Uuid) -> Result<Notification, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Notification>(
        r#"
        UPDATE notifications
        SET is_read = TRUE
        WHERE id = $1
        RETURNING id, user_id, title, body, type, reference_id, is_read, created_at
        "#,
    )
    .bind(id)
    .fetch_one(executor)
    .await
}

/// Upsert an FCM device token for a user.
pub async fn upsert_device_token<'e, E>(
    executor: E,
    user_id: Uuid,
    token: &str,
    platform: &str,
) -> Result<DeviceToken, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, DeviceToken>(
        r#"
        INSERT INTO device_tokens (user_id, token, platform)
        VALUES ($1, $2, $3)
        ON CONFLICT (token) DO UPDATE SET
            user_id = EXCLUDED.user_id,
            platform = EXCLUDED.platform,
            updated_at = NOW()
        RETURNING id, user_id, token, platform, created_at, updated_at
        "#,
    )
    .bind(user_id)
    .bind(token)
    .bind(platform)
    .fetch_one(executor)
    .await
}

/// Delete a device token owned by a specific user.
pub async fn delete_device_token_for_user<'e, E>(
    executor: E,
    user_id: Uuid,
    token: &str,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        DELETE FROM device_tokens
        WHERE user_id = $1 AND token = $2
        "#,
    )
    .bind(user_id)
    .bind(token)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Delete an unregistered device token globally (called by FCM push worker cleanup).
pub async fn delete_device_token_global<'e, E>(executor: E, token: &str) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query("DELETE FROM device_tokens WHERE token = $1")
        .bind(token)
        .execute(executor)
        .await?;
    Ok(result.rows_affected())
}

/// Fetch all FCM device token strings registered for a user.
pub async fn find_device_tokens_by_user<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<Vec<String>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let rows: Vec<(String,)> = sqlx::query_as("SELECT token FROM device_tokens WHERE user_id = $1")
        .bind(user_id)
        .fetch_all(executor)
        .await?;

    Ok(rows.into_iter().map(|r| r.0).collect())
}

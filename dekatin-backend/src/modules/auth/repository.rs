use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::auth::model::{PasswordResetTokenRecord, RefreshTokenRecord};

/// Store a hashed refresh token record.
pub async fn insert_refresh_token<'e, E>(
    executor: E,
    user_id: Uuid,
    token_hash: &str,
    expires_at: DateTime<Utc>,
) -> Result<RefreshTokenRecord, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, RefreshTokenRecord>(
        r#"
        INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
        VALUES ($1, $2, $3)
        RETURNING id, user_id, token_hash, expires_at, revoked_at, created_at
        "#,
    )
    .bind(user_id)
    .bind(token_hash)
    .bind(expires_at)
    .fetch_one(executor)
    .await
}

/// Find a refresh token record by its SHA-256 hash, locking the row for update inside a transaction.
pub async fn find_refresh_token_for_update<'e, E>(
    executor: E,
    token_hash: &str,
) -> Result<Option<RefreshTokenRecord>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, RefreshTokenRecord>(
        r#"
        SELECT id, user_id, token_hash, expires_at, revoked_at, created_at
        FROM refresh_tokens
        WHERE token_hash = $1
        FOR UPDATE
        "#,
    )
    .bind(token_hash)
    .fetch_optional(executor)
    .await
}

/// Revoke a specific refresh token by its ID.
pub async fn revoke_refresh_token_by_id<'e, E>(executor: E, id: Uuid) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE refresh_tokens
        SET revoked_at = NOW()
        WHERE id = $1 AND revoked_at IS NULL
        "#,
    )
    .bind(id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Revoke a specific refresh token belonging to a given user.
pub async fn revoke_refresh_token_by_hash_for_user<'e, E>(
    executor: E,
    user_id: Uuid,
    token_hash: &str,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE refresh_tokens
        SET revoked_at = NOW()
        WHERE user_id = $1 AND token_hash = $2 AND revoked_at IS NULL
        "#,
    )
    .bind(user_id)
    .bind(token_hash)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Revoke all active refresh tokens for a user.
pub async fn revoke_all_user_refresh_tokens<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE refresh_tokens
        SET revoked_at = NOW()
        WHERE user_id = $1 AND revoked_at IS NULL
        "#,
    )
    .bind(user_id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Mark all previously active password reset tokens for a user as used/invalidated.
pub async fn invalidate_active_password_reset_tokens<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE password_reset_tokens
        SET used_at = NOW()
        WHERE user_id = $1 AND used_at IS NULL
        "#,
    )
    .bind(user_id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Store a new hashed password reset OTP token.
pub async fn insert_password_reset_token<'e, E>(
    executor: E,
    user_id: Uuid,
    code_hash: &str,
    max_attempts: i32,
    expires_at: DateTime<Utc>,
) -> Result<PasswordResetTokenRecord, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, PasswordResetTokenRecord>(
        r#"
        INSERT INTO password_reset_tokens (user_id, code_hash, max_attempts, expires_at)
        VALUES ($1, $2, $3, $4)
        RETURNING id, user_id, code_hash, attempt_count, max_attempts, expires_at, used_at, created_at
        "#,
    )
    .bind(user_id)
    .bind(code_hash)
    .bind(max_attempts)
    .bind(expires_at)
    .fetch_one(executor)
    .await
}

/// Lock and return the latest unused password reset token for a user.
pub async fn find_latest_active_password_reset_token_for_update<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<Option<PasswordResetTokenRecord>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, PasswordResetTokenRecord>(
        r#"
        SELECT id, user_id, code_hash, attempt_count, max_attempts, expires_at, used_at, created_at
        FROM password_reset_tokens
        WHERE user_id = $1 AND used_at IS NULL
        ORDER BY created_at DESC
        LIMIT 1
        FOR UPDATE
        "#,
    )
    .bind(user_id)
    .fetch_optional(executor)
    .await
}

/// Increment failed verification attempts on a password reset token.
pub async fn increment_password_reset_attempt<'e, E>(
    executor: E,
    token_id: Uuid,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE password_reset_tokens
        SET attempt_count = attempt_count + 1
        WHERE id = $1
        "#,
    )
    .bind(token_id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Mark a password reset token as consumed.
pub async fn mark_password_reset_token_used<'e, E>(
    executor: E,
    token_id: Uuid,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE password_reset_tokens
        SET used_at = NOW()
        WHERE id = $1 AND used_at IS NULL
        "#,
    )
    .bind(token_id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

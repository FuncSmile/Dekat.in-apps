use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::users::model::User;

/// Find a user by UUID.
pub async fn find_by_id<'e, E>(executor: E, id: Uuid) -> Result<Option<User>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, User>(
        r#"
        SELECT id, name, email, password_hash, phone_number, profile_image, is_active, created_at, updated_at
        FROM users
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(executor)
    .await
}

/// Find a user by normalized lowercase email.
pub async fn find_by_email<'e, E>(
    executor: E,
    email_lower: &str,
) -> Result<Option<User>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, User>(
        r#"
        SELECT id, name, email, password_hash, phone_number, profile_image, is_active, created_at, updated_at
        FROM users
        WHERE LOWER(email) = $1
        "#,
    )
    .bind(email_lower)
    .fetch_optional(executor)
    .await
}

/// Insert a new user row.
pub async fn create<'e, E>(
    executor: E,
    name: &str,
    email_lower: &str,
    password_hash: &str,
    phone_number: Option<&str>,
) -> Result<User, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, User>(
        r#"
        INSERT INTO users (name, email, password_hash, phone_number)
        VALUES ($1, $2, $3, $4)
        RETURNING id, name, email, password_hash, phone_number, profile_image, is_active, created_at, updated_at
        "#,
    )
    .bind(name)
    .bind(email_lower)
    .bind(password_hash)
    .bind(phone_number)
    .fetch_one(executor)
    .await
}

/// Update mutable profile fields on a user row, preserving unspecified fields.
pub async fn update_profile<'e, E>(
    executor: E,
    id: Uuid,
    name: Option<&str>,
    phone_number: Option<&str>,
    profile_image: Option<&str>,
) -> Result<User, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, User>(
        r#"
        UPDATE users
        SET
            name = COALESCE($2, name),
            phone_number = COALESCE($3, phone_number),
            profile_image = COALESCE($4, profile_image),
            updated_at = NOW()
        WHERE id = $1
        RETURNING id, name, email, password_hash, phone_number, profile_image, is_active, created_at, updated_at
        "#,
    )
    .bind(id)
    .bind(name)
    .bind(phone_number)
    .bind(profile_image)
    .fetch_one(executor)
    .await
}

/// Find a user by normalized Indonesian digit-only phone number (`628...`).
pub async fn find_by_normalized_phone<'e, E>(
    executor: E,
    normalized_phone: &str,
) -> Result<Option<User>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, User>(
        r#"
        SELECT id, name, email, password_hash, phone_number, profile_image, is_active, created_at, updated_at
        FROM users
        WHERE phone_number IS NOT NULL
          AND CASE
                WHEN regexp_replace(phone_number, '[^0-9]', '', 'g') LIKE '0%'
                  THEN '62' || substring(regexp_replace(phone_number, '[^0-9]', '', 'g') FROM 2)
                WHEN regexp_replace(phone_number, '[^0-9]', '', 'g') LIKE '8%'
                  THEN '62' || regexp_replace(phone_number, '[^0-9]', '', 'g')
                ELSE regexp_replace(phone_number, '[^0-9]', '', 'g')
              END = $1
        LIMIT 1
        "#,
    )
    .bind(normalized_phone)
    .fetch_optional(executor)
    .await
}

/// Update only the user's password hash.
pub async fn update_password_hash<'e, E>(
    executor: E,
    id: Uuid,
    password_hash: &str,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE users
        SET
            password_hash = $2,
            updated_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(id)
    .bind(password_hash)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

/// Update only the user's profile image URL/path.
pub async fn update_profile_image<'e, E>(
    executor: E,
    id: Uuid,
    profile_image: &str,
) -> Result<User, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, User>(
        r#"
        UPDATE users
        SET
            profile_image = $2,
            updated_at = NOW()
        WHERE id = $1
        RETURNING id, name, email, password_hash, phone_number, profile_image, is_active, created_at, updated_at
        "#,
    )
    .bind(id)
    .bind(profile_image)
    .fetch_one(executor)
    .await
}

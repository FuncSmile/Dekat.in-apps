use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::roles::model::Role;

/// Find a role by its exact uppercase name.
pub async fn find_by_name<'e, E>(executor: E, name: &str) -> Result<Option<Role>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Role>(
        r#"
        SELECT id, name
        FROM roles
        WHERE name = $1
        "#,
    )
    .bind(name)
    .fetch_optional(executor)
    .await
}

/// List all roles currently assigned to a user.
pub async fn find_user_roles<'e, E>(executor: E, user_id: Uuid) -> Result<Vec<Role>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, Role>(
        r#"
        SELECT r.id, r.name
        FROM roles r
        INNER JOIN user_roles ur ON ur.role_id = r.id
        WHERE ur.user_id = $1
        ORDER BY r.name ASC
        "#,
    )
    .bind(user_id)
    .fetch_all(executor)
    .await
}

/// Assign a role to a user idempotently.
pub async fn assign_role<'e, E>(
    executor: E,
    user_id: Uuid,
    role_id: Uuid,
) -> Result<(), sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query(
        r#"
        INSERT INTO user_roles (user_id, role_id)
        VALUES ($1, $2)
        ON CONFLICT (user_id, role_id) DO NOTHING
        "#,
    )
    .bind(user_id)
    .bind(role_id)
    .execute(executor)
    .await?;

    Ok(())
}

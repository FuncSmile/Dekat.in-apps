use std::time::Duration;

use sqlx::postgres::PgPoolOptions;
use sqlx::PgPool;

use crate::config::Config;

/// Create a PostgreSQL connection pool configured for the backend.
pub async fn create_pool(config: &Config) -> Result<PgPool, sqlx::Error> {
    PgPoolOptions::new()
        .max_connections(20)
        .min_connections(2)
        .acquire_timeout(Duration::from_secs(5))
        .idle_timeout(Duration::from_secs(600))
        .connect(&config.database_url)
        .await
}

/// Run pending SQLx migrations embedded from `./migrations`.
pub async fn run_migrations(pool: &PgPool) -> Result<(), sqlx::migrate::MigrateError> {
    sqlx::migrate!("./migrations").run(pool).await
}

/// Check PostgreSQL connectivity and verify PostGIS availability.
pub async fn check_health(pool: &PgPool) -> Result<String, sqlx::Error> {
    let version: (String,) = sqlx::query_as("SELECT PostGIS_Version()")
        .fetch_one(pool)
        .await?;
    Ok(version.0)
}

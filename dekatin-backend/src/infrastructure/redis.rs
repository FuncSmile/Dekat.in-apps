use redis::aio::ConnectionManager;

use crate::config::Config;

/// Create a resilient, auto-reconnecting Redis ConnectionManager.
pub async fn create_connection_manager(
    config: &Config,
) -> Result<ConnectionManager, redis::RedisError> {
    let client = redis::Client::open(config.redis_url.as_str())?;
    ConnectionManager::new(client).await
}

/// Ping Redis to verify connectivity.
pub async fn check_health(manager: &mut ConnectionManager) -> Result<(), redis::RedisError> {
    let pong: String = redis::cmd("PING").query_async(manager).await?;
    if pong.eq_ignore_ascii_case("PONG") {
        Ok(())
    } else {
        Err(redis::RedisError::from((
            redis::ErrorKind::ResponseError,
            "unexpected PING response",
            pong,
        )))
    }
}

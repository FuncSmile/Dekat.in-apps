pub mod connection;
pub mod events;
pub mod handler;

use std::sync::Arc;
use std::time::Duration;

use futures_util::StreamExt;
use tokio::task::JoinHandle;

use crate::websocket::connection::WsHub;
use crate::websocket::events::{PubSubEnvelope, REDIS_EVENTS_CHANNEL};

/// Spawn a resilient background listener that subscribes to Redis Pub/Sub and fans out events via `WsHub`.
/// Automatically reconnects with bounded backoff when Redis restarts or disconnects.
pub fn spawn_redis_pubsub_listener(redis_url: String, hub: Arc<WsHub>) -> JoinHandle<()> {
    tokio::spawn(async move {
        let mut backoff = Duration::from_millis(500);
        let max_backoff = Duration::from_secs(5);

        loop {
            match run_pubsub_loop(&redis_url, &hub).await {
                Ok(()) => {
                    tracing::warn!("Redis Pub/Sub stream ended unexpectedly, reconnecting");
                    backoff = Duration::from_millis(500);
                }
                Err(err) => {
                    tracing::warn!(error = %err, retry_ms = backoff.as_millis() as u64, "Redis Pub/Sub listener error, reconnecting");
                    tokio::time::sleep(backoff).await;
                    backoff = (backoff * 2).min(max_backoff);
                }
            }
        }
    })
}

async fn run_pubsub_loop(redis_url: &str, hub: &Arc<WsHub>) -> Result<(), redis::RedisError> {
    let client = redis::Client::open(redis_url)?;
    let mut pubsub = client.get_async_pubsub().await?;
    pubsub.subscribe(REDIS_EVENTS_CHANNEL).await?;
    tracing::info!(
        channel = REDIS_EVENTS_CHANNEL,
        "subscribed to Redis Pub/Sub channel"
    );

    let mut stream = pubsub.on_message();
    while let Some(msg) = stream.next().await {
        let payload: String = match msg.get_payload() {
            Ok(p) => p,
            Err(err) => {
                tracing::warn!(error = %err, "failed to read Redis Pub/Sub message payload");
                continue;
            }
        };

        match serde_json::from_str::<PubSubEnvelope>(&payload) {
            Ok(envelope) => hub.dispatch_envelope(envelope).await,
            Err(err) => {
                tracing::warn!(error = %err, "failed to deserialize PubSubEnvelope from Redis");
            }
        }
    }

    Ok(())
}

use chrono::{DateTime, Utc};
use redis::aio::ConnectionManager;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// Redis Pub/Sub channel used to distribute real-time events across backend instances.
pub const REDIS_EVENTS_CHANNEL: &str = "dekatin:events";

/// Messages sent from WebSocket clients to the server.
#[derive(Debug, Clone, Deserialize)]
#[serde(tag = "type", content = "payload", rename_all = "SCREAMING_SNAKE_CASE")]
pub enum ClientMessage {
    Auth {
        token: String,
    },
    SubscribeNearby {
        latitude: f64,
        longitude: f64,
        radius: f64,
        category_id: Option<Uuid>,
    },
    UnsubscribeNearby,
    Ping,
}

/// Events sent from the server to WebSocket clients (matches PRD Section 12.3 & 12.4).
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "type", content = "payload", rename_all = "SCREAMING_SNAKE_CASE")]
pub enum ServerEvent {
    Authenticated {
        user_id: Uuid,
        roles: Vec<String>,
    },
    SubscribedNearby {
        latitude: f64,
        longitude: f64,
        radius: f64,
        category_id: Option<Uuid>,
    },
    UnsubscribedNearby,
    Pong,
    Error {
        code: String,
        message: String,
    },
    VendorLocationUpdated {
        vendor_id: Uuid,
        business_name: String,
        category_id: Uuid,
        latitude: f64,
        longitude: f64,
        accuracy: Option<f64>,
        updated_at: DateTime<Utc>,
    },
    VendorStatusChanged {
        vendor_id: Uuid,
        availability_status: String,
        updated_at: DateTime<Utc>,
    },
    WaitRequestCreated {
        request_id: Uuid,
        buyer_id: Uuid,
        vendor_id: Uuid,
        status: String,
    },
    WaitRequestAccepted {
        request_id: Uuid,
        buyer_id: Uuid,
        vendor_id: Uuid,
        status: String,
    },
    WaitRequestRejected {
        request_id: Uuid,
        buyer_id: Uuid,
        vendor_id: Uuid,
        status: String,
    },
    WaitRequestCancelled {
        request_id: Uuid,
        buyer_id: Uuid,
        vendor_id: Uuid,
        status: String,
    },
    WaitRequestExpired {
        request_id: Uuid,
        buyer_id: Uuid,
        vendor_id: Uuid,
        status: String,
    },
    WaitRequestCompleted {
        request_id: Uuid,
        buyer_id: Uuid,
        vendor_id: Uuid,
        status: String,
    },
}

/// Internal envelope published over Redis Pub/Sub so backend instances can filter recipients.
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "SCREAMING_SNAKE_CASE")]
pub enum PubSubEnvelope {
    VendorLocationUpdated {
        vendor_id: Uuid,
        business_name: String,
        category_id: Uuid,
        is_verified: bool,
        latitude: f64,
        longitude: f64,
        accuracy: Option<f64>,
        updated_at: DateTime<Utc>,
    },
    VendorStatusChanged {
        vendor_id: Uuid,
        is_verified: bool,
        availability_status: String,
        updated_at: DateTime<Utc>,
    },
    UserDirectEvent {
        user_id: Uuid,
        event: ServerEvent,
    },
}

/// Publish a real-time event envelope to Redis Pub/Sub.
/// Failures are logged as warnings so transient Redis issues do not break committed HTTP writes.
pub async fn publish_event(redis: &mut ConnectionManager, envelope: &PubSubEnvelope) {
    let payload = match serde_json::to_string(envelope) {
        Ok(json) => json,
        Err(err) => {
            tracing::error!(error = %err, "failed to serialize PubSubEnvelope");
            return;
        }
    };

    if let Err(err) = redis::cmd("PUBLISH")
        .arg(REDIS_EVENTS_CHANNEL)
        .arg(payload)
        .query_async::<()>(redis)
        .await
    {
        tracing::warn!(error = %err, "failed to publish event to Redis Pub/Sub");
    }
}

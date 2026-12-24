use std::time::Duration;

use tokio::task::JoinHandle;

use crate::common::error::AppError;
use crate::infrastructure::firebase::FcmPayload;
use crate::modules::notifications::repository as notifications_repo;
use crate::modules::requests::model::STATUS_EXPIRED;
use crate::modules::requests::repository as requests_repo;
use crate::state::AppState;
use crate::websocket::events::{publish_event, PubSubEnvelope, ServerEvent};
use crate::workers::notification::dispatch_push_async;

/// Expire all overdue PENDING wait requests atomically, record notifications, and emit WS events.
pub async fn expire_overdue_requests(state: &AppState) -> Result<usize, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let expired_items = requests_repo::expire_overdue_batch(&mut *tx)
        .await
        .map_err(AppError::from)?;

    for item in &expired_items {
        notifications_repo::create(
            &mut *tx,
            item.buyer_id,
            "Permintaan Kedaluwarsa",
            &format!(
                "Permintaan tunggu ke {} telah kedaluwarsa karena tidak direspons.",
                item.business_name
            ),
            "WAIT_REQUEST_EXPIRED",
            Some(item.id),
        )
        .await
        .map_err(AppError::from)?;
    }

    tx.commit().await.map_err(AppError::from)?;

    let count = expired_items.len();
    if count > 0 {
        let mut redis_conn = state.redis.clone();
        for item in expired_items {
            dispatch_push_async(
                state.clone(),
                item.buyer_id,
                FcmPayload {
                    title: "Permintaan Kedaluwarsa".to_string(),
                    body: format!(
                        "Permintaan tunggu ke {} telah kedaluwarsa karena tidak direspons.",
                        item.business_name
                    ),
                    notification_type: "WAIT_REQUEST_EXPIRED".to_string(),
                    reference_id: Some(item.id),
                },
            );

            let event = ServerEvent::WaitRequestExpired {
                request_id: item.id,
                buyer_id: item.buyer_id,
                vendor_id: item.vendor_id,
                status: STATUS_EXPIRED.to_string(),
            };
            for user_id in [item.buyer_id, item.vendor_user_id] {
                publish_event(
                    &mut redis_conn,
                    &PubSubEnvelope::UserDirectEvent {
                        user_id,
                        event: event.clone(),
                    },
                )
                .await;
            }
        }
        tracing::info!(expired_count = count, "expired overdue wait requests");
    }

    Ok(count)
}

/// Spawn the recurring background worker that expires overdue wait requests.
pub fn spawn_expiration_worker(state: AppState) -> JoinHandle<()> {
    let interval_secs = state.config.expiration_worker_interval_seconds;

    tokio::spawn(async move {
        let mut ticker = tokio::time::interval(Duration::from_secs(interval_secs));
        tracing::info!(
            interval_seconds = interval_secs,
            "started wait request expiration worker"
        );

        loop {
            ticker.tick().await;
            if let Err(err) = expire_overdue_requests(&state).await {
                tracing::warn!(error = %err, "wait request expiration worker iteration failed");
            }
        }
    })
}

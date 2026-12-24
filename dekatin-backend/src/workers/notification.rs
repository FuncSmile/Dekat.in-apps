use uuid::Uuid;

use crate::infrastructure::firebase::FcmPayload;
use crate::modules::notifications::repository as notifications_repo;
use crate::state::AppState;

/// Dispatch an FCM push notification asynchronously without blocking the HTTP response.
/// Automatically prunes any unregistered device tokens reported by FCM.
pub fn dispatch_push_async(state: AppState, user_id: Uuid, payload: FcmPayload) {
    if !state.firebase.is_configured() {
        return;
    }

    tokio::spawn(async move {
        let tokens = match notifications_repo::find_device_tokens_by_user(&state.db, user_id).await
        {
            Ok(list) => list,
            Err(err) => {
                tracing::warn!(error = %err, user_id = %user_id, "failed to load device tokens for push");
                return;
            }
        };

        if tokens.is_empty() {
            return;
        }

        match state.firebase.send_to_tokens(&tokens, &payload).await {
            Ok(unregistered) => {
                for token in unregistered {
                    if let Err(err) =
                        notifications_repo::delete_device_token_global(&state.db, &token).await
                    {
                        tracing::warn!(error = %err, "failed to prune unregistered FCM token");
                    }
                }
            }
            Err(err) => {
                tracing::warn!(error = %err, user_id = %user_id, "FCM push dispatch failed");
            }
        }
    });
}

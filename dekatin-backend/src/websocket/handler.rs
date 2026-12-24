use std::collections::HashMap;
use std::time::Duration;

use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::extract::{Query, State};
use axum::http::header::AUTHORIZATION;
use axum::http::HeaderMap;
use axum::response::Response;
use futures_util::{SinkExt, StreamExt};
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::validation::validate_coordinates;
use crate::middleware::auth::decode_access_token;
use crate::modules::roles::repository as roles_repo;
use crate::modules::users::repository as users_repo;
use crate::state::AppState;
use crate::websocket::connection::NearbySubscription;
use crate::websocket::events::{ClientMessage, ServerEvent};

const AUTH_TIMEOUT: Duration = Duration::from_secs(5);
const MAX_SUBSCRIPTION_RADIUS_METERS: f64 = 5000.0;

/// WebSocket endpoint (`/ws`).
/// Strictly forbids passing access tokens in URL query strings (PRD Section 12).
/// Supports either `Authorization: Bearer <token>` on upgrade or a first-message `AUTH` frame.
pub async fn ws_handler(
    ws: WebSocketUpgrade,
    State(state): State<AppState>,
    headers: HeaderMap,
    Query(query): Query<HashMap<String, String>>,
) -> Result<Response, AppError> {
    if query.contains_key("token") || query.contains_key("access_token") {
        return Err(AppError::BadRequest(
            "Access token must not be passed in query string; use Authorization header or first-message AUTH frame".to_string(),
        ));
    }

    let pre_auth = if let Some(raw_header) = headers
        .get(AUTHORIZATION)
        .and_then(|value| value.to_str().ok())
    {
        let token = raw_header
            .strip_prefix("Bearer ")
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .ok_or_else(|| AppError::Unauthorized("Invalid Authorization header".to_string()))?;
        Some(authenticate_token(&state, token).await?)
    } else {
        None
    };

    Ok(ws.on_upgrade(move |socket| handle_socket(socket, state, pre_auth)))
}

async fn authenticate_token(
    state: &AppState,
    token: &str,
) -> Result<(Uuid, Vec<String>), AppError> {
    let claims = decode_access_token(token, &state.config)?;

    let user_exists = users_repo::find_by_id(&state.db, claims.sub)
        .await
        .map_err(AppError::from)?
        .is_some();
    if !user_exists {
        return Err(AppError::Unauthorized(
            "User associated with token no longer exists".to_string(),
        ));
    }

    let roles = roles_repo::find_user_roles(&state.db, claims.sub)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(|r| r.name)
        .collect();

    Ok((claims.sub, roles))
}

async fn send_event(
    sender: &mut futures_util::stream::SplitSink<WebSocket, Message>,
    event: &ServerEvent,
) -> bool {
    match serde_json::to_string(event) {
        Ok(json) => sender.send(Message::Text(json.into())).await.is_ok(),
        Err(err) => {
            tracing::error!(error = %err, "failed to serialize WebSocket ServerEvent");
            false
        }
    }
}

async fn handle_socket(socket: WebSocket, state: AppState, pre_auth: Option<(Uuid, Vec<String>)>) {
    let (mut ws_sender, mut ws_receiver) = socket.split();

    let (user_id, roles) = match pre_auth {
        Some(identity) => identity,
        None => {
            let auth_result = tokio::time::timeout(AUTH_TIMEOUT, async {
                while let Some(Ok(msg)) = ws_receiver.next().await {
                    match msg {
                        Message::Text(text) => {
                            let parsed: Result<ClientMessage, _> = serde_json::from_str(&text);
                            match parsed {
                                Ok(ClientMessage::Auth { token }) => {
                                    return authenticate_token(&state, &token).await;
                                }
                                _ => {
                                    return Err(AppError::Unauthorized(
                                        "First message must be AUTH with a valid access token"
                                            .to_string(),
                                    ));
                                }
                            }
                        }
                        Message::Close(_) => {
                            return Err(AppError::Unauthorized("Connection closed".to_string()));
                        }
                        _ => continue,
                    }
                }
                Err(AppError::Unauthorized(
                    "Authentication message required".to_string(),
                ))
            })
            .await;

            match auth_result {
                Ok(Ok(identity)) => identity,
                Ok(Err(err)) => {
                    let _ = send_event(
                        &mut ws_sender,
                        &ServerEvent::Error {
                            code: err.error_code().to_string(),
                            message: err.to_string(),
                        },
                    )
                    .await;
                    let _ = ws_sender.send(Message::Close(None)).await;
                    return;
                }
                Err(_) => {
                    let _ = send_event(
                        &mut ws_sender,
                        &ServerEvent::Error {
                            code: "UNAUTHORIZED".to_string(),
                            message: "Authentication timed out".to_string(),
                        },
                    )
                    .await;
                    let _ = ws_sender.send(Message::Close(None)).await;
                    return;
                }
            }
        }
    };

    let (conn_id, mut event_rx) = state.ws_hub.register(user_id, roles.clone()).await;

    if !send_event(
        &mut ws_sender,
        &ServerEvent::Authenticated { user_id, roles },
    )
    .await
    {
        state.ws_hub.unregister(conn_id).await;
        return;
    }

    let write_task = tokio::spawn(async move {
        while let Some(event) = event_rx.recv().await {
            if !send_event(&mut ws_sender, &event).await {
                break;
            }
        }
        let _ = ws_sender.send(Message::Close(None)).await;
    });

    let hub = state.ws_hub.clone();
    while let Some(msg_result) = ws_receiver.next().await {
        let Ok(msg) = msg_result else {
            break;
        };

        match msg {
            Message::Text(text) => {
                let parsed: Result<ClientMessage, _> = serde_json::from_str(&text);
                match parsed {
                    Ok(ClientMessage::SubscribeNearby {
                        latitude,
                        longitude,
                        radius,
                        category_id,
                    }) => {
                        if let Err(err) = validate_coordinates(latitude, longitude) {
                            send_direct_error(&hub, user_id, err.error_code(), &err.to_string())
                                .await;
                            continue;
                        }
                        if !radius.is_finite()
                            || !(1.0..=MAX_SUBSCRIPTION_RADIUS_METERS).contains(&radius)
                        {
                            send_direct_error(
                                &hub,
                                user_id,
                                "VALIDATION_ERROR",
                                "Radius must be between 1 and 5000 meters",
                            )
                            .await;
                            continue;
                        }

                        hub.set_nearby_subscription(
                            conn_id,
                            Some(NearbySubscription {
                                latitude,
                                longitude,
                                radius_meters: radius,
                                category_id,
                            }),
                        )
                        .await;

                        send_direct_event(
                            &hub,
                            user_id,
                            ServerEvent::SubscribedNearby {
                                latitude,
                                longitude,
                                radius,
                                category_id,
                            },
                        )
                        .await;
                    }
                    Ok(ClientMessage::UnsubscribeNearby) => {
                        hub.set_nearby_subscription(conn_id, None).await;
                        send_direct_event(&hub, user_id, ServerEvent::UnsubscribedNearby).await;
                    }
                    Ok(ClientMessage::Ping) => {
                        send_direct_event(&hub, user_id, ServerEvent::Pong).await;
                    }
                    Ok(ClientMessage::Auth { .. }) => {
                        send_direct_error(
                            &hub,
                            user_id,
                            "BAD_REQUEST",
                            "Connection is already authenticated",
                        )
                        .await;
                    }
                    Err(_) => {
                        send_direct_error(
                            &hub,
                            user_id,
                            "BAD_REQUEST",
                            "Invalid WebSocket message format",
                        )
                        .await;
                    }
                }
            }
            Message::Close(_) => break,
            _ => {}
        }
    }

    state.ws_hub.unregister(conn_id).await;
    write_task.abort();
}

async fn send_direct_event(
    hub: &crate::websocket::connection::WsHub,
    user_id: Uuid,
    event: ServerEvent,
) {
    hub.dispatch_envelope(crate::websocket::events::PubSubEnvelope::UserDirectEvent {
        user_id,
        event,
    })
    .await;
}

async fn send_direct_error(
    hub: &crate::websocket::connection::WsHub,
    user_id: Uuid,
    code: &str,
    message: &str,
) {
    send_direct_event(
        hub,
        user_id,
        ServerEvent::Error {
            code: code.to_string(),
            message: message.to_string(),
        },
    )
    .await;
}

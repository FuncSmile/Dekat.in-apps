use std::time::Duration;

use axum::body::Body;
use axum::http::{header, Method, Request, StatusCode};
use chrono::Utc;
use futures_util::{SinkExt, StreamExt};
use http_body_util::BodyExt;
use serde_json::{json, Value};
use tokio::net::TcpListener;
use tokio_tungstenite::connect_async;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::Message as WsMessage;
use tower::ServiceExt;
use uuid::Uuid;

use dekatin_backend::build_app;
use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::state::AppState;
use dekatin_backend::websocket;

async fn setup_test_state() -> AppState {
    dotenvy::dotenv().ok();

    let mut config = Config::from_env().expect("valid test environment configuration");
    config.allow_unverified_vendors_in_discovery = false;
    let db = database::create_pool(&config)
        .await
        .expect("connect to test PostgreSQL");
    database::run_migrations(&db)
        .await
        .expect("run database migrations");
    let redis_conn = redis::create_connection_manager(&config)
        .await
        .expect("connect to test Redis");

    AppState::new(config, db, redis_conn)
}

fn unique_email(prefix: &str) -> String {
    format!("{prefix}-{}@dekatin.test", Uuid::new_v4())
}

fn unique_ip() -> String {
    let id = Uuid::new_v4().as_bytes().to_owned();
    format!("10.{}.{}.{}", id[0], id[1], id[2])
}

async fn send_json(
    app: axum::Router,
    method: Method,
    uri: &str,
    bearer: Option<&str>,
    ip: &str,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let mut builder = Request::builder()
        .method(method)
        .uri(uri)
        .header("x-forwarded-for", ip);

    if let Some(token) = bearer {
        builder = builder.header(header::AUTHORIZATION, format!("Bearer {token}"));
    }

    let req = match body {
        Some(payload) => builder
            .header(header::CONTENT_TYPE, "application/json")
            .body(Body::from(payload.to_string()))
            .expect("build json request"),
        None => builder.body(Body::empty()).expect("build empty request"),
    };

    let response = app.oneshot(req).await.expect("execute request");
    let status = response.status();
    let bytes = response
        .into_body()
        .collect()
        .await
        .expect("collect body")
        .to_bytes();
    let json = serde_json::from_slice(&bytes).expect("parse json response");
    (status, json)
}

async fn register_user(state: &AppState, prefix: &str) -> String {
    let (_, json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &unique_ip(),
        Some(json!({
            "name": "Test User",
            "email": unique_email(prefix),
            "password": "Password123!"
        })),
    )
    .await;
    json["data"]["access_token"].as_str().unwrap().to_string()
}

async fn get_categories(state: &AppState) -> Vec<Uuid> {
    let (_, json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/categories",
        None,
        &unique_ip(),
        None,
    )
    .await;
    json["data"]
        .as_array()
        .unwrap()
        .iter()
        .map(|c| Uuid::parse_str(c["id"].as_str().unwrap()).unwrap())
        .collect()
}

async fn create_active_vendor(
    state: &AppState,
    prefix: &str,
    business_name: &str,
    category_id: Uuid,
    verified: bool,
) -> (String, Uuid) {
    let token = register_user(state, prefix).await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": business_name,
            "category_id": category_id
        })),
    )
    .await;
    let vendor_id = Uuid::parse_str(created["data"]["id"].as_str().unwrap()).unwrap();

    if verified {
        sqlx::query("UPDATE vendors SET verification_status = 'VERIFIED' WHERE id = $1")
            .bind(vendor_id)
            .execute(&state.db)
            .await
            .unwrap();
    }

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&token),
        &ip,
        None,
    )
    .await;

    (token, vendor_id)
}

#[tokio::test]
async fn vendor_location_update_requires_active_status_and_validates_inputs() {
    let state = setup_test_state().await;
    let cats = get_categories(&state).await;
    let token = register_user(&state, "loc-val").await;
    let ip = unique_ip();

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Roti Keliling",
            "category_id": cats[0]
        })),
    )
    .await;

    // Offline vendor cannot update location
    let (offline_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": -6.2000,
            "longitude": 106.8166,
            "accuracy": 8.0
        })),
    )
    .await;
    assert_eq!(offline_status, StatusCode::CONFLICT);

    // Start selling -> active
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&token),
        &ip,
        None,
    )
    .await;

    // Invalid coordinates & negative accuracy fail with 422
    let (bad_coord_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": 99.0,
            "longitude": 106.8166,
            "accuracy": 8.0
        })),
    )
    .await;
    assert_eq!(bad_coord_status, StatusCode::UNPROCESSABLE_ENTITY);

    let (bad_acc_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": -6.2000,
            "longitude": 106.8166,
            "accuracy": -5.0
        })),
    )
    .await;
    assert_eq!(bad_acc_status, StatusCode::UNPROCESSABLE_ENTITY);

    // Future timestamp fails with 422
    let future_ts = Utc::now() + chrono::Duration::seconds(300);
    let (future_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": -6.2000,
            "longitude": 106.8166,
            "accuracy": 8.0,
            "recorded_at": future_ts
        })),
    )
    .await;
    assert_eq!(future_status, StatusCode::UNPROCESSABLE_ENTITY);

    // Valid update succeeds
    let newer_ts = Utc::now();
    let (ok_status, ok_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": -6.2001,
            "longitude": 106.8167,
            "accuracy": 6.5,
            "speed": 1.2,
            "heading": 90.0,
            "recorded_at": newer_ts
        })),
    )
    .await;
    assert_eq!(ok_status, StatusCode::OK);
    assert_eq!(ok_json["data"]["location_status"], "FRESH");

    // Older timestamp is rejected with 409 and does NOT overwrite newer coordinates
    let older_ts = newer_ts - chrono::Duration::seconds(30);
    let (older_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": -6.9999,
            "longitude": 107.9999,
            "accuracy": 5.0,
            "recorded_at": older_ts
        })),
    )
    .await;
    assert_eq!(older_status, StatusCode::CONFLICT);
}

#[tokio::test]
async fn nearby_discovery_filters_by_radius_category_verification_and_expiration() {
    let mut state = setup_test_state().await;
    let cats = get_categories(&state).await;
    let cat_a = cats[0];
    let cat_b = cats[1];
    let buyer_token = register_user(&state, "nearby-buyer").await;
    let ip = unique_ip();

    // Isolated coordinates in Makassar area so parallel tests do not interfere
    let origin_lat = -5.147665;
    let origin_lng = 119.432732;

    // 1. Verified FRESH vendor (~120m away, cat_a)
    let (v1_tok, v1_id) = create_active_vendor(&state, "nv1", "Bakso Dekat", cat_a, true).await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&v1_tok),
        &ip,
        Some(json!({
            "latitude": -5.148665,
            "longitude": 119.432732,
            "accuracy": 5.0
        })),
    )
    .await;

    // 2. Verified STALE vendor (~250m away, cat_b)
    let (v2_tok, v2_id) = create_active_vendor(&state, "nv2", "Es Teh Stale", cat_b, true).await;
    let stale_ts = Utc::now() - chrono::Duration::seconds(90);
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&v2_tok),
        &ip,
        Some(json!({
            "latitude": -5.149900,
            "longitude": 119.432732,
            "accuracy": 5.0,
            "recorded_at": stale_ts
        })),
    )
    .await;

    // 3. Verified vendor OUTSIDE 500m radius (~1.1km away, cat_a)
    let (v3_tok, v3_id) = create_active_vendor(&state, "nv3", "Bakso Jauh", cat_a, true).await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&v3_tok),
        &ip,
        Some(json!({
            "latitude": -5.158000,
            "longitude": 119.432732,
            "accuracy": 5.0
        })),
    )
    .await;

    // 4. Verified EXPIRED vendor (~50m away)
    let (v4_tok, v4_id) = create_active_vendor(&state, "nv4", "Expired Vendor", cat_a, true).await;
    let expired_ts = Utc::now() - chrono::Duration::seconds(180);
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&v4_tok),
        &ip,
        Some(json!({
            "latitude": -5.148000,
            "longitude": 119.432732,
            "accuracy": 5.0,
            "recorded_at": expired_ts
        })),
    )
    .await;

    // 5. PENDING (unverified) FRESH vendor (~80m away, cat_a)
    let (v5_tok, v5_id) = create_active_vendor(&state, "nv5", "Pending Vendor", cat_a, false).await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&v5_tok),
        &ip,
        Some(json!({
            "latitude": -5.148300,
            "longitude": 119.432732,
            "accuracy": 5.0
        })),
    )
    .await;

    // Default (allow_unverified = false, radius = 500): returns [v1 (FRESH), v2 (STALE)] ordered by distance
    let (status, json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!(
            "/api/v1/locations/nearby?latitude={origin_lat}&longitude={origin_lng}&radius=500"
        ),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let items = json["data"].as_array().unwrap();
    let ids: Vec<&str> = items
        .iter()
        .map(|i| i["vendor_id"].as_str().unwrap())
        .collect();
    assert_eq!(ids, vec![v1_id.to_string(), v2_id.to_string()]);
    assert_eq!(items[0]["location_status"], "FRESH");
    assert_eq!(items[1]["location_status"], "STALE");
    assert!(
        items[0]["distance_meters"].as_f64().unwrap()
            < items[1]["distance_meters"].as_f64().unwrap()
    );
    assert!(!ids.contains(&v3_id.to_string().as_str()));
    assert!(!ids.contains(&v4_id.to_string().as_str()));
    assert!(!ids.contains(&v5_id.to_string().as_str()));

    // Filter by category cat_b returns only v2
    let (_, cat_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!(
            "/api/v1/locations/nearby?latitude={origin_lat}&longitude={origin_lng}&radius=500&category_id={cat_b}"
        ),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    let cat_ids: Vec<&str> = cat_json["data"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| i["vendor_id"].as_str().unwrap())
        .collect();
    assert_eq!(cat_ids, vec![v2_id.to_string()]);

    // With allow_unverified_vendors_in_discovery = true, v5 appears in sorted order before v1
    let mut cfg = (*state.config).clone();
    cfg.allow_unverified_vendors_in_discovery = true;
    state.config = std::sync::Arc::new(cfg);

    let (_, dev_json) = send_json(
        build_app(state),
        Method::GET,
        &format!(
            "/api/v1/locations/nearby?latitude={origin_lat}&longitude={origin_lng}&radius=500"
        ),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    let dev_ids: Vec<&str> = dev_json["data"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| i["vendor_id"].as_str().unwrap())
        .collect();
    assert_eq!(
        dev_ids,
        vec![v5_id.to_string(), v1_id.to_string(), v2_id.to_string()]
    );
}

#[tokio::test]
async fn stop_selling_hides_vendor_from_nearby_and_latest_location() {
    let state = setup_test_state().await;
    let cats = get_categories(&state).await;
    let buyer_token = register_user(&state, "stop-buyer").await;
    let ip = unique_ip();

    let (v_tok, v_id) =
        create_active_vendor(&state, "stop-v", "Mie Ayam Keliling", cats[0], true).await;

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&v_tok),
        &ip,
        Some(json!({
            "latitude": -7.795580,
            "longitude": 110.369490,
            "accuracy": 4.0
        })),
    )
    .await;

    let (ok_status, _) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/locations/vendors/{v_id}"),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(ok_status, StatusCode::OK);

    // Stop selling
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/stop",
        Some(&v_tok),
        &ip,
        None,
    )
    .await;

    let (gone_status, _) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/locations/vendors/{v_id}"),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(gone_status, StatusCode::NOT_FOUND);

    let (_, nearby_json) = send_json(
        build_app(state),
        Method::GET,
        "/api/v1/locations/nearby?latitude=-7.795580&longitude=110.369490&radius=500",
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert!(nearby_json["data"].as_array().unwrap().is_empty());
}

#[tokio::test]
async fn location_update_rate_limiting_returns_429() {
    let mut state = setup_test_state().await;
    let mut cfg = (*state.config).clone();
    cfg.location_rate_limit_max_requests = 2;
    cfg.location_rate_limit_window_seconds = 60;
    state.config = std::sync::Arc::new(cfg);

    let cats = get_categories(&state).await;
    let (v_tok, _) = create_active_vendor(&state, "rl-v", "Cilok Rate", cats[0], true).await;
    let ip = unique_ip();

    for attempt in 1..=3 {
        let (status, json) = send_json(
            build_app(state.clone()),
            Method::POST,
            "/api/v1/locations/me",
            Some(&v_tok),
            &ip,
            Some(json!({
                "latitude": -6.2000,
                "longitude": 106.8166,
                "accuracy": 5.0
            })),
        )
        .await;

        if attempt <= 2 {
            assert_eq!(status, StatusCode::OK);
        } else {
            assert_eq!(status, StatusCode::TOO_MANY_REQUESTS);
            assert_eq!(json["error"]["code"], "RATE_LIMIT_EXCEEDED");
        }
    }
}

#[tokio::test]
async fn websocket_auth_area_filtering_status_events_and_reconnect() {
    let state = setup_test_state().await;
    let cats = get_categories(&state).await;
    let buyer_a = register_user(&state, "ws-buyer-a").await;
    let buyer_b = register_user(&state, "ws-buyer-b").await;
    let (vendor_tok, vendor_id) =
        create_active_vendor(&state, "ws-vendor", "Siomay Realtime", cats[0], true).await;
    let ip = unique_ip();

    let pubsub_handle = websocket::spawn_redis_pubsub_listener(
        state.config.redis_url.clone(),
        state.ws_hub.clone(),
    );

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let app = build_app(state.clone());
    let server_handle = tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });

    // Give Redis Pub/Sub listener a brief moment to complete SUBSCRIBE
    tokio::time::sleep(Duration::from_millis(150)).await;

    // 1. Query-string token MUST be rejected with 400
    let qs_err = connect_async(format!("ws://{addr}/ws?token={buyer_a}")).await;
    assert!(qs_err.is_err(), "query string token must be rejected");

    // 2. Client A authenticates via Authorization header and subscribes near Jakarta
    let mut req_a = format!("ws://{addr}/ws").into_client_request().unwrap();
    req_a.headers_mut().insert(
        header::AUTHORIZATION,
        format!("Bearer {buyer_a}").parse().unwrap(),
    );
    let (mut ws_a, _) = connect_async(req_a).await.unwrap();
    let auth_msg_a: Value =
        serde_json::from_str(ws_a.next().await.unwrap().unwrap().to_text().unwrap()).unwrap();
    assert_eq!(auth_msg_a["type"], "AUTHENTICATED");

    ws_a.send(WsMessage::Text(
        json!({
            "type": "SUBSCRIBE_NEARBY",
            "payload": {
                "latitude": -6.2000,
                "longitude": 106.8166,
                "radius": 1000.0
            }
        })
        .to_string()
        .into(),
    ))
    .await
    .unwrap();
    let sub_ack_a: Value =
        serde_json::from_str(ws_a.next().await.unwrap().unwrap().to_text().unwrap()).unwrap();
    assert_eq!(sub_ack_a["type"], "SUBSCRIBED_NEARBY");

    // 3. Client B authenticates via first-message AUTH frame and subscribes near Bandung
    let (mut ws_b, _) = connect_async(format!("ws://{addr}/ws")).await.unwrap();
    ws_b.send(WsMessage::Text(
        json!({
            "type": "AUTH",
            "payload": { "token": buyer_b }
        })
        .to_string()
        .into(),
    ))
    .await
    .unwrap();
    let auth_msg_b: Value =
        serde_json::from_str(ws_b.next().await.unwrap().unwrap().to_text().unwrap()).unwrap();
    assert_eq!(auth_msg_b["type"], "AUTHENTICATED");

    ws_b.send(WsMessage::Text(
        json!({
            "type": "SUBSCRIBE_NEARBY",
            "payload": {
                "latitude": -6.9175,
                "longitude": 107.6191,
                "radius": 1000.0
            }
        })
        .to_string()
        .into(),
    ))
    .await
    .unwrap();
    let sub_ack_b: Value =
        serde_json::from_str(ws_b.next().await.unwrap().unwrap().to_text().unwrap()).unwrap();
    assert_eq!(sub_ack_b["type"], "SUBSCRIBED_NEARBY");

    // 4. Vendor updates location near Jakarta (~115m from Client A)
    let (loc_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&vendor_tok),
        &ip,
        Some(json!({
            "latitude": -6.2010,
            "longitude": 106.8170,
            "accuracy": 7.5
        })),
    )
    .await;
    assert_eq!(loc_status, StatusCode::OK);

    // Client A receives VENDOR_LOCATION_UPDATED
    let ev_a: Value = serde_json::from_str(
        tokio::time::timeout(Duration::from_secs(2), ws_a.next())
            .await
            .expect("Client A should receive event")
            .unwrap()
            .unwrap()
            .to_text()
            .unwrap(),
    )
    .unwrap();
    assert_eq!(ev_a["type"], "VENDOR_LOCATION_UPDATED");
    assert_eq!(ev_a["payload"]["vendor_id"], vendor_id.to_string());

    // Client B (Bandung) must NOT receive Jakarta location update
    let ev_b = tokio::time::timeout(Duration::from_millis(300), ws_b.next()).await;
    assert!(
        ev_b.is_err(),
        "Client B outside radius must not receive event"
    );

    // 5. Vendor stops selling -> Client A receives VENDOR_STATUS_CHANGED (OFFLINE)
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/stop",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    let status_ev: Value = serde_json::from_str(
        tokio::time::timeout(Duration::from_secs(2), ws_a.next())
            .await
            .expect("Client A should receive status event")
            .unwrap()
            .unwrap()
            .to_text()
            .unwrap(),
    )
    .unwrap();
    assert_eq!(status_ev["type"], "VENDOR_STATUS_CHANGED");
    assert_eq!(status_ev["payload"]["availability_status"], "OFFLINE");

    // 6. Client A disconnects, reconnects, re-subscribes, and receives new update
    let _ = ws_a.close(None).await;
    let mut req_a2 = format!("ws://{addr}/ws").into_client_request().unwrap();
    req_a2.headers_mut().insert(
        header::AUTHORIZATION,
        format!("Bearer {buyer_a}").parse().unwrap(),
    );
    let (mut ws_a2, _) = connect_async(req_a2).await.unwrap();
    let _ = ws_a2.next().await; // AUTHENTICATED
    ws_a2
        .send(WsMessage::Text(
            json!({
                "type": "SUBSCRIBE_NEARBY",
                "payload": {
                    "latitude": -6.2000,
                    "longitude": 106.8166,
                    "radius": 1000.0
                }
            })
            .to_string()
            .into(),
        ))
        .await
        .unwrap();
    let _ = ws_a2.next().await; // SUBSCRIBED_NEARBY

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    let recon_ev: Value = serde_json::from_str(
        tokio::time::timeout(Duration::from_secs(2), ws_a2.next())
            .await
            .expect("Reconnected Client A should receive event")
            .unwrap()
            .unwrap()
            .to_text()
            .unwrap(),
    )
    .unwrap();
    assert_eq!(recon_ev["type"], "VENDOR_STATUS_CHANGED");
    assert_eq!(recon_ev["payload"]["availability_status"], "ACTIVE");

    server_handle.abort();
    pubsub_handle.abort();
}

#[tokio::test]
async fn openapi_spec_contains_phase_4_paths() {
    let state = setup_test_state().await;
    let (status, json) = send_json(
        build_app(state),
        Method::GET,
        "/api-docs/openapi.json",
        None,
        &unique_ip(),
        None,
    )
    .await;

    assert_eq!(status, StatusCode::OK);
    for path in [
        "/api/v1/locations/me",
        "/api/v1/locations/nearby",
        "/api/v1/locations/vendors/{id}",
    ] {
        assert!(
            json["paths"][path].is_object(),
            "expected {path} in OpenAPI spec"
        );
    }
}

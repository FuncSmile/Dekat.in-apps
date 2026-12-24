use std::time::Duration;

use axum::body::Body;
use axum::http::{header, Method, Request, StatusCode};
use futures_util::StreamExt;
use http_body_util::BodyExt;
use serde_json::{json, Value};
use tokio::net::TcpListener;
use tokio_tungstenite::connect_async;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tower::ServiceExt;
use uuid::Uuid;

use dekatin_backend::build_app;
use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::state::AppState;
use dekatin_backend::websocket;
use dekatin_backend::workers::request_expiration::expire_overdue_requests;

async fn setup_test_state() -> AppState {
    dotenvy::dotenv().ok();

    let config = Config::from_env().expect("valid test environment configuration");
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

async fn register_user(state: &AppState, prefix: &str) -> (String, Uuid) {
    let (_, json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &unique_ip(),
        Some(json!({
            "name": format!("User {prefix}"),
            "email": unique_email(prefix),
            "password": "Password123!"
        })),
    )
    .await;
    let token = json["data"]["access_token"].as_str().unwrap().to_string();
    let id = Uuid::parse_str(json["data"]["user"]["id"].as_str().unwrap()).unwrap();
    (token, id)
}

async fn get_category_id(state: &AppState) -> Uuid {
    let (_, json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/categories",
        None,
        &unique_ip(),
        None,
    )
    .await;
    Uuid::parse_str(json["data"][0]["id"].as_str().unwrap()).unwrap()
}

async fn create_verified_active_vendor(
    state: &AppState,
    prefix: &str,
    business_name: &str,
) -> (String, Uuid, Uuid) {
    let (token, user_id) = register_user(state, prefix).await;
    let cat_id = get_category_id(state).await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": business_name,
            "category_id": cat_id
        })),
    )
    .await;
    let vendor_id = Uuid::parse_str(created["data"]["id"].as_str().unwrap()).unwrap();

    sqlx::query("UPDATE vendors SET verification_status = 'VERIFIED' WHERE id = $1")
        .bind(vendor_id)
        .execute(&state.db)
        .await
        .unwrap();

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&token),
        &ip,
        None,
    )
    .await;

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&token),
        &ip,
        Some(json!({
            "latitude": -6.2000,
            "longitude": 106.8166,
            "accuracy": 5.0
        })),
    )
    .await;

    (token, user_id, vendor_id)
}

#[tokio::test]
async fn buyer_creates_request_vendor_accepts_and_completes() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "wr-buy").await;
    let (vendor_tok, vendor_user_id, vendor_id) =
        create_verified_active_vendor(&state, "wr-ven", "Bakso Mas Joko").await;
    let ip = unique_ip();

    // Self-request fails with 400
    let (self_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&vendor_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    assert_eq!(self_status, StatusCode::BAD_REQUEST);

    // Buyer creates request
    let (create_status, create_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168,
            "note": "Tunggu depan minimarket"
        })),
    )
    .await;
    assert_eq!(create_status, StatusCode::CREATED);
    assert_eq!(create_json["data"]["status"], "PENDING");
    assert!(create_json["data"]["distance_meters"].as_f64().is_some());
    let req_id = Uuid::parse_str(create_json["data"]["id"].as_str().unwrap()).unwrap();

    // Duplicate PENDING request to same vendor fails with 409
    let (dup_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    assert_eq!(dup_status, StatusCode::CONFLICT);

    // Verify notification persisted for vendor
    let (notif_count,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) FROM notifications WHERE user_id = $1 AND type = 'WAIT_REQUEST_CREATED'",
    )
    .bind(vendor_user_id)
    .fetch_one(&state.db)
    .await
    .unwrap();
    assert_eq!(notif_count, 1);

    // List endpoints work for both perspectives
    let (_, buyer_list) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/requests/me?role=buyer&status=PENDING",
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(buyer_list["data"]["meta"]["total_items"], 1);

    let (_, vendor_list) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/requests/me?role=vendor&status=PENDING",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(vendor_list["data"]["meta"]["total_items"], 1);

    // Vendor accepts
    let (acc_status, acc_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/accept"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(acc_status, StatusCode::OK);
    assert_eq!(acc_json["data"]["status"], "ACCEPTED");
    assert!(acc_json["data"]["responded_at"].is_string());

    // Buyer completes
    let (comp_status, comp_json) = send_json(
        build_app(state),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/complete"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(comp_status, StatusCode::OK);
    assert_eq!(comp_json["data"]["status"], "COMPLETED");
    assert!(comp_json["data"]["completed_at"].is_string());
}

#[tokio::test]
async fn vendor_rejects_and_buyer_cancels_flow() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "wr-rc-b").await;
    let (vendor_tok, _, vendor_id) =
        create_verified_active_vendor(&state, "wr-rc-v", "Tahu Bulat").await;
    let ip = unique_ip();

    // Create & reject
    let (_, req1) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    let req1_id = req1["data"]["id"].as_str().unwrap();

    let (rej_status, rej_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req1_id}/reject"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(rej_status, StatusCode::OK);
    assert_eq!(rej_json["data"]["status"], "REJECTED");

    // Cannot cancel rejected request
    let (bad_cancel, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req1_id}/cancel"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(bad_cancel, StatusCode::CONFLICT);

    // Create second request & cancel by buyer
    let (_, req2) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    let req2_id = req2["data"]["id"].as_str().unwrap();

    let (can_status, can_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req2_id}/cancel"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(can_status, StatusCode::OK);
    assert_eq!(can_json["data"]["status"], "CANCELLED");

    // Vendor cannot accept cancelled request
    let (acc_after_cancel, _) = send_json(
        build_app(state),
        Method::POST,
        &format!("/api/v1/requests/{req2_id}/accept"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(acc_after_cancel, StatusCode::CONFLICT);
}

#[tokio::test]
async fn authorization_enforces_buyer_and_vendor_ownership() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "wr-own-b1").await;
    let (other_buyer_tok, _) = register_user(&state, "wr-own-b2").await;
    let (_, _, vendor_id) = create_verified_active_vendor(&state, "wr-own-v1", "Vendor Satu").await;
    let (other_vendor_tok, _, _) =
        create_verified_active_vendor(&state, "wr-own-v2", "Vendor Dua").await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    let req_id = created["data"]["id"].as_str().unwrap();

    // Other buyer cannot view or cancel
    let (view_status, _) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/requests/{req_id}"),
        Some(&other_buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(view_status, StatusCode::FORBIDDEN);

    let (cancel_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/cancel"),
        Some(&other_buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(cancel_status, StatusCode::FORBIDDEN);

    // Other vendor cannot accept or reject
    let (acc_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/accept"),
        Some(&other_vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(acc_status, StatusCode::FORBIDDEN);

    let (rej_status, _) = send_json(
        build_app(state),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/reject"),
        Some(&other_vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(rej_status, StatusCode::FORBIDDEN);
}

#[tokio::test]
async fn expiration_worker_and_lazy_expiration_work_with_ws_event() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "wr-exp-b").await;
    let (vendor_tok, _, vendor_id) =
        create_verified_active_vendor(&state, "wr-exp-v", "Vendor Exp").await;
    let ip = unique_ip();

    // Start real Pub/Sub listener + server for WS verification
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
    tokio::time::sleep(Duration::from_millis(150)).await;

    let mut ws_req = format!("ws://{addr}/ws").into_client_request().unwrap();
    ws_req.headers_mut().insert(
        header::AUTHORIZATION,
        format!("Bearer {buyer_tok}").parse().unwrap(),
    );
    let (mut ws, _) = connect_async(ws_req).await.unwrap();
    let _ = ws.next().await; // AUTHENTICATED

    // 1. Worker-driven expiration emits WAIT_REQUEST_EXPIRED
    let (_, r1) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    let r1_id = Uuid::parse_str(r1["data"]["id"].as_str().unwrap()).unwrap();

    sqlx::query("UPDATE wait_requests SET expires_at = NOW() - INTERVAL '1 minute' WHERE id = $1")
        .bind(r1_id)
        .execute(&state.db)
        .await
        .unwrap();

    let expired_count = expire_overdue_requests(&state).await.unwrap();
    assert!(expired_count >= 1);

    let ws_ev: Value = serde_json::from_str(
        tokio::time::timeout(Duration::from_secs(2), ws.next())
            .await
            .expect("buyer should receive WAIT_REQUEST_EXPIRED")
            .unwrap()
            .unwrap()
            .to_text()
            .unwrap(),
    )
    .unwrap();
    assert_eq!(ws_ev["type"], "WAIT_REQUEST_EXPIRED");
    assert_eq!(ws_ev["payload"]["request_id"], r1_id.to_string());

    // 2. Lazy expiration blocks vendor accept even before worker runs
    let (_, r2) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    let r2_id = Uuid::parse_str(r2["data"]["id"].as_str().unwrap()).unwrap();

    sqlx::query(
        "UPDATE wait_requests SET expires_at = NOW() - INTERVAL '10 seconds' WHERE id = $1",
    )
    .bind(r2_id)
    .execute(&state.db)
    .await
    .unwrap();

    let (acc_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{r2_id}/accept"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(acc_status, StatusCode::CONFLICT);

    let (db_status,): (String,) = sqlx::query_as("SELECT status FROM wait_requests WHERE id = $1")
        .bind(r2_id)
        .fetch_one(&state.db)
        .await
        .unwrap();
    assert_eq!(db_status, "EXPIRED");

    server_handle.abort();
    pubsub_handle.abort();
}

#[tokio::test]
async fn concurrent_accept_and_cancel_serialize_with_single_winner() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "wr-conc-b").await;
    let (vendor_tok, _, vendor_id) =
        create_verified_active_vendor(&state, "wr-conc-v", "Vendor Race").await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    let req_id = created["data"]["id"].as_str().unwrap().to_string();

    let accept_path = format!("/api/v1/requests/{req_id}/accept");
    let cancel_path = format!("/api/v1/requests/{req_id}/cancel");

    let (accept_res, cancel_res) = tokio::join!(
        send_json(
            build_app(state.clone()),
            Method::POST,
            &accept_path,
            Some(&vendor_tok),
            &ip,
            None,
        ),
        send_json(
            build_app(state.clone()),
            Method::POST,
            &cancel_path,
            Some(&buyer_tok),
            &ip,
            None,
        )
    );

    let statuses = [accept_res.0, cancel_res.0];
    assert!(
        (statuses[0] == StatusCode::OK && statuses[1] == StatusCode::CONFLICT)
            || (statuses[0] == StatusCode::CONFLICT && statuses[1] == StatusCode::OK),
        "expected exactly one winner (200) and one loser (409), got {statuses:?}"
    );

    let req_uuid = Uuid::parse_str(&req_id).unwrap();
    let (final_status,): (String,) =
        sqlx::query_as("SELECT status FROM wait_requests WHERE id = $1")
            .bind(req_uuid)
            .fetch_one(&state.db)
            .await
            .unwrap();
    if accept_res.0 == StatusCode::OK {
        assert_eq!(final_status, "ACCEPTED");
    } else {
        assert_eq!(final_status, "CANCELLED");
    }
}

#[tokio::test]
async fn wait_request_rate_limiting_returns_429() {
    let mut state = setup_test_state().await;
    let mut cfg = (*state.config).clone();
    cfg.wait_request_rate_limit_max_requests = 1;
    cfg.wait_request_rate_limit_window_seconds = 60;
    state.config = std::sync::Arc::new(cfg);

    let (buyer_tok, _) = register_user(&state, "wr-rl-b").await;
    let (_, _, vendor_id) = create_verified_active_vendor(&state, "wr-rl-v", "Vendor RL").await;
    let ip = unique_ip();

    let (s1, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    assert_eq!(s1, StatusCode::CREATED);

    let (s2, j2) = send_json(
        build_app(state),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": -6.2005,
            "longitude": 106.8168
        })),
    )
    .await;
    assert_eq!(s2, StatusCode::TOO_MANY_REQUESTS);
    assert_eq!(j2["error"]["code"], "RATE_LIMIT_EXCEEDED");
}

#[tokio::test]
async fn openapi_spec_contains_phase_5_paths() {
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
        "/api/v1/requests",
        "/api/v1/requests/me",
        "/api/v1/requests/{id}",
        "/api/v1/requests/{id}/accept",
        "/api/v1/requests/{id}/reject",
        "/api/v1/requests/{id}/cancel",
        "/api/v1/requests/{id}/complete",
    ] {
        assert!(
            json["paths"][path].is_object(),
            "expected {path} in OpenAPI spec"
        );
    }
}

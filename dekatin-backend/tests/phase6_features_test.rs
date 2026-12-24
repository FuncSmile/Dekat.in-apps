use axum::body::Body;
use axum::http::{header, Method, Request, StatusCode};
use http_body_util::BodyExt;
use serde_json::{json, Value};
use tower::ServiceExt;
use uuid::Uuid;

use dekatin_backend::build_app;
use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::state::AppState;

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

async fn create_verified_vendor(state: &AppState, prefix: &str, name: &str) -> (String, Uuid) {
    let (token, _) = register_user(state, prefix).await;
    let cat_id = get_category_id(state).await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": name,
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

    (token, vendor_id)
}

#[tokio::test]
async fn vendor_schedules_crud_validation_and_ownership() {
    let state = setup_test_state().await;
    let (v1_tok, _) = create_verified_vendor(&state, "sch-v1", "Sayur Pagi").await;
    let (v2_tok, _) = create_verified_vendor(&state, "sch-v2", "Sayur Sore").await;
    let ip = unique_ip();

    // Invalid day_of_week rejected
    let (bad_day, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/schedules",
        Some(&v1_tok),
        &ip,
        Some(json!({
            "day_of_week": 9,
            "start_time": "06:00",
            "end_time": "11:00"
        })),
    )
    .await;
    assert_eq!(bad_day, StatusCode::UNPROCESSABLE_ENTITY);

    // Invalid time range rejected
    let (bad_range, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/schedules",
        Some(&v1_tok),
        &ip,
        Some(json!({
            "day_of_week": 1,
            "start_time": "11:00",
            "end_time": "06:00"
        })),
    )
    .await;
    assert_eq!(bad_range, StatusCode::UNPROCESSABLE_ENTITY);

    // Valid create
    let (create_status, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/schedules",
        Some(&v1_tok),
        &ip,
        Some(json!({
            "day_of_week": 1,
            "start_time": "06:00",
            "end_time": "11:00"
        })),
    )
    .await;
    assert_eq!(create_status, StatusCode::CREATED);
    assert_eq!(created["data"]["start_time"], "06:00");
    assert_eq!(created["data"]["end_time"], "11:00");
    let sch_id = created["data"]["id"].as_str().unwrap();

    // List schedules
    let (_, list_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/vendors/me/schedules",
        Some(&v1_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(list_json["data"].as_array().unwrap().len(), 1);

    // Other vendor cannot modify or delete
    let (other_patch, _) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/vendors/me/schedules/{sch_id}"),
        Some(&v2_tok),
        &ip,
        Some(json!({ "is_active": false })),
    )
    .await;
    assert_eq!(other_patch, StatusCode::FORBIDDEN);

    let (other_del, _) = send_json(
        build_app(state.clone()),
        Method::DELETE,
        &format!("/api/v1/vendors/me/schedules/{sch_id}"),
        Some(&v2_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(other_del, StatusCode::FORBIDDEN);

    // Owner updates and deletes
    let (patch_status, patch_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/vendors/me/schedules/{sch_id}"),
        Some(&v1_tok),
        &ip,
        Some(json!({ "end_time": "12:30", "is_active": false })),
    )
    .await;
    assert_eq!(patch_status, StatusCode::OK);
    assert_eq!(patch_json["data"]["end_time"], "12:30");
    assert_eq!(patch_json["data"]["is_active"], false);

    let (del_status, _) = send_json(
        build_app(state),
        Method::DELETE,
        &format!("/api/v1/vendors/me/schedules/{sch_id}"),
        Some(&v1_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(del_status, StatusCode::OK);
}

#[tokio::test]
async fn favorites_crud_guards_and_vendor_started_notification() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "fav-b").await;
    let (vendor_tok, vendor_id) = create_verified_vendor(&state, "fav-v", "Roti Favorit").await;
    let ip = unique_ip();

    // Cannot favorite own vendor
    let (self_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/favorites/{vendor_id}"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(self_status, StatusCode::BAD_REQUEST);

    // Buyer favorites vendor
    let (add_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/favorites/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(add_status, StatusCode::CREATED);

    // Duplicate favorite rejected
    let (dup_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/favorites/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(dup_status, StatusCode::CONFLICT);

    // List favorites
    let (_, fav_list) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/favorites",
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(fav_list["data"].as_array().unwrap().len(), 1);
    assert_eq!(fav_list["data"][0]["vendor_id"], vendor_id.to_string());

    // Vendor starts selling (OFFLINE -> ACTIVE) -> buyer gets FAVORITE_VENDOR_ACTIVE notification
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    let (_, notif_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/notifications?unread_only=true",
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    let items = notif_json["data"]["items"].as_array().unwrap();
    assert_eq!(items.len(), 1);
    assert_eq!(items[0]["type"], "FAVORITE_VENDOR_ACTIVE");

    // Calling start again while already ACTIVE must NOT duplicate notification
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    let (_, notif_after) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/notifications",
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(notif_after["data"]["meta"]["total_items"], 1);

    // Remove favorite
    let (rem_status, _) = send_json(
        build_app(state),
        Method::DELETE,
        &format!("/api/v1/favorites/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(rem_status, StatusCode::OK);
}

#[tokio::test]
async fn notifications_mark_read_and_fcm_device_tokens() {
    let state = setup_test_state().await;
    let (user_a, user_a_id) = register_user(&state, "ntf-a").await;
    let (user_b, _) = register_user(&state, "ntf-b").await;
    let ip = unique_ip();

    let (notif_id,): (Uuid,) = sqlx::query_as(
        "INSERT INTO notifications (user_id, title, body, type) VALUES ($1, 'Halo', 'Pesan uji', 'INFO') RETURNING id",
    )
    .bind(user_a_id)
    .fetch_one(&state.db)
    .await
    .unwrap();

    // Other user cannot mark as read
    let (forb_status, _) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/notifications/{notif_id}/read"),
        Some(&user_b),
        &ip,
        None,
    )
    .await;
    assert_eq!(forb_status, StatusCode::FORBIDDEN);

    // Owner marks as read
    let (read_status, read_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/notifications/{notif_id}/read"),
        Some(&user_a),
        &ip,
        None,
    )
    .await;
    assert_eq!(read_status, StatusCode::OK);
    assert_eq!(read_json["data"]["is_read"], true);

    // Register FCM token (invalid platform rejected)
    let (bad_plat, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/notifications/device-token",
        Some(&user_a),
        &ip,
        Some(json!({
            "token": "fcm_token_sample_1234567890",
            "platform": "SYMBIAN"
        })),
    )
    .await;
    assert_eq!(bad_plat, StatusCode::UNPROCESSABLE_ENTITY);

    let fcm_token = format!("fcm_token_{}", Uuid::new_v4());
    let (reg_status, reg_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/notifications/device-token",
        Some(&user_a),
        &ip,
        Some(json!({
            "token": fcm_token,
            "platform": "android"
        })),
    )
    .await;
    assert_eq!(reg_status, StatusCode::OK);
    assert_eq!(reg_json["data"]["platform"], "ANDROID");

    // Delete FCM token via query param
    let (del_status, _) = send_json(
        build_app(state),
        Method::DELETE,
        &format!("/api/v1/notifications/device-token?token={fcm_token}"),
        Some(&user_a),
        &ip,
        None,
    )
    .await;
    assert_eq!(del_status, StatusCode::OK);
}

#[tokio::test]
async fn vendor_sessions_activity_history_works() {
    let state = setup_test_state().await;
    let (v_tok, _) = create_verified_vendor(&state, "ses-v", "Es Kelapa").await;
    let ip = unique_ip();

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&v_tok),
        &ip,
        None,
    )
    .await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/stop",
        Some(&v_tok),
        &ip,
        None,
    )
    .await;

    let (status, json) = send_json(
        build_app(state),
        Method::GET,
        "/api/v1/vendors/me/sessions",
        Some(&v_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let items = json["data"]["items"].as_array().unwrap();
    assert_eq!(items.len(), 1);
    assert_eq!(items[0]["status"], "ENDED");
    assert!(items[0]["ended_at"].is_string());
}

#[tokio::test]
async fn reviews_require_completed_request_prevent_duplicates_and_update_rating() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "rev-b").await;
    let (vendor_tok, vendor_id) = create_verified_vendor(&state, "rev-v", "Bakso Enak").await;
    let ip = unique_ip();

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    let (_, created_req) = send_json(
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
    let req_id = created_req["data"]["id"].as_str().unwrap();

    // Cannot review PENDING request
    let (early_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/vendors/{vendor_id}/reviews"),
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "wait_request_id": req_id,
            "rating": 5,
            "comment": "Terlalu cepat"
        })),
    )
    .await;
    assert_eq!(early_status, StatusCode::CONFLICT);

    // Accept & complete wait request
    send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/accept"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/complete"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;

    // Self-review rejected
    let (self_rev, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/vendors/{vendor_id}/reviews"),
        Some(&vendor_tok),
        &ip,
        Some(json!({
            "wait_request_id": req_id,
            "rating": 5
        })),
    )
    .await;
    assert_eq!(self_rev, StatusCode::BAD_REQUEST);

    // Buyer submits valid review
    let (rev_status, rev_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/vendors/{vendor_id}/reviews"),
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "wait_request_id": req_id,
            "rating": 5,
            "comment": "Mantap dan ramah!"
        })),
    )
    .await;
    assert_eq!(rev_status, StatusCode::CREATED);
    let review_id = rev_json["data"]["id"].as_str().unwrap();

    // Duplicate review for same wait request rejected
    let (dup_rev, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/vendors/{vendor_id}/reviews"),
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "wait_request_id": req_id,
            "rating": 4
        })),
    )
    .await;
    assert_eq!(dup_rev, StatusCode::CONFLICT);

    // Vendor detail reflects new average_rating
    let (_, detail_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/vendors/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(detail_json["data"]["average_rating"], 5.0);
    assert_eq!(detail_json["data"]["review_count"], 1);

    // List reviews
    let (_, list_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/vendors/{vendor_id}/reviews"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(list_json["data"]["items"].as_array().unwrap().len(), 1);

    // Vendor cannot delete buyer's review; buyer can
    let (forb_del, _) = send_json(
        build_app(state.clone()),
        Method::DELETE,
        &format!("/api/v1/reviews/{review_id}"),
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(forb_del, StatusCode::FORBIDDEN);

    let (del_status, _) = send_json(
        build_app(state),
        Method::DELETE,
        &format!("/api/v1/reviews/{review_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(del_status, StatusCode::OK);
}

#[tokio::test]
async fn reports_create_validation_and_list_own() {
    let state = setup_test_state().await;
    let (buyer_tok, _) = register_user(&state, "rep-b").await;
    let (vendor_tok, vendor_id) = create_verified_vendor(&state, "rep-v", "Vendor Uji").await;
    let ip = unique_ip();

    // Invalid category rejected
    let (bad_cat, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/reports",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "category": "INVALID",
            "description": "Deskripsi laporan cukup panjang"
        })),
    )
    .await;
    assert_eq!(bad_cat, StatusCode::UNPROCESSABLE_ENTITY);

    // Self-report rejected
    let (self_rep, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/reports",
        Some(&vendor_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "category": "OTHER",
            "description": "Mencoba melaporkan diri sendiri"
        })),
    )
    .await;
    assert_eq!(self_rep, StatusCode::BAD_REQUEST);

    // Valid report
    let (create_status, create_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/reports",
        Some(&buyer_tok),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "category": "INCORRECT_LOCATION",
            "description": "Lokasi pedagang pada peta tidak sesuai posisi sebenarnya."
        })),
    )
    .await;
    assert_eq!(create_status, StatusCode::CREATED);
    assert_eq!(create_json["data"]["status"], "PENDING");

    // Reporter sees own report; other user does not
    let (_, my_reports) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/reports/me",
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(my_reports["data"]["meta"]["total_items"], 1);

    let (_, other_reports) = send_json(
        build_app(state),
        Method::GET,
        "/api/v1/reports/me",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(other_reports["data"]["meta"]["total_items"], 0);
}

#[tokio::test]
async fn openapi_spec_contains_phase_6_paths() {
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
        "/api/v1/vendors/me/sessions",
        "/api/v1/vendors/me/schedules",
        "/api/v1/vendors/me/schedules/{id}",
        "/api/v1/favorites",
        "/api/v1/favorites/{vendor_id}",
        "/api/v1/notifications",
        "/api/v1/notifications/{id}/read",
        "/api/v1/notifications/device-token",
        "/api/v1/vendors/{id}/reviews",
        "/api/v1/reviews/{id}",
        "/api/v1/reports",
        "/api/v1/reports/me",
    ] {
        assert!(
            json["paths"][path].is_object(),
            "expected {path} in OpenAPI spec"
        );
    }
}

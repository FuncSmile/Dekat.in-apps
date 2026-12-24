use axum::body::Body;
use axum::http::{header, Method, Request, StatusCode};
use chrono::Utc;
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
    let json = serde_json::from_slice(&bytes).unwrap_or(Value::Null);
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
            "name": format!("Sec {prefix}"),
            "email": unique_email(prefix),
            "password": "StrongPassword123!"
        })),
    )
    .await;
    json["data"]["access_token"].as_str().unwrap().to_string()
}

#[tokio::test]
async fn unauthorized_access_blocked_across_protected_endpoints() {
    let state = setup_test_state().await;
    let ip = unique_ip();

    for path in [
        "/api/v1/auth/me",
        "/api/v1/users/me",
        "/api/v1/users/me/roles",
        "/api/v1/vendors/me",
        "/api/v1/vendors/me/schedules",
        "/api/v1/vendors/me/sessions",
        "/api/v1/locations/nearby?latitude=-6.2&longitude=106.8",
        "/api/v1/requests/me",
        "/api/v1/favorites",
        "/api/v1/notifications",
        "/api/v1/reports/me",
    ] {
        let (status, _) =
            send_json(build_app(state.clone()), Method::GET, path, None, &ip, None).await;
        assert_eq!(status, StatusCode::UNAUTHORIZED, "expected 401 on {path}");
    }
}

#[tokio::test]
async fn tampered_jwt_signature_is_rejected() {
    let state = setup_test_state().await;
    let token = register_user(&state, "sec-jwt").await;
    let mut parts: Vec<String> = token.split('.').map(ToOwned::to_owned).collect();
    assert_eq!(parts.len(), 3);
    parts[2] = "tamperedsignaturexyz123".to_string();
    let tampered = parts.join(".");

    let (status, _) = send_json(
        build_app(state),
        Method::GET,
        "/api/v1/auth/me",
        Some(&tampered),
        &unique_ip(),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn privilege_escalation_blocked() {
    let state = setup_test_state().await;
    let buyer_tok = register_user(&state, "sec-esc").await;
    let ip = unique_ip();

    for role in ["ADMIN", "SUPERADMIN", "ROOT"] {
        let (status, _) = send_json(
            build_app(state.clone()),
            Method::POST,
            "/api/v1/users/me/roles",
            Some(&buyer_tok),
            &ip,
            Some(json!({ "role": role })),
        )
        .await;
        assert_eq!(status, StatusCode::UNPROCESSABLE_ENTITY);
    }

    for (method, path, body) in [
        (Method::POST, "/api/v1/vendors/me/start", None),
        (
            Method::POST,
            "/api/v1/locations/me",
            Some(json!({
                "latitude": -6.2,
                "longitude": 106.8,
                "accuracy": 5.0
            })),
        ),
        (Method::GET, "/api/v1/vendors/me/schedules", None),
        (
            Method::POST,
            &format!("/api/v1/requests/{}/accept", Uuid::new_v4()),
            None,
        ),
    ] {
        let (status, _) = send_json(
            build_app(state.clone()),
            method,
            path,
            Some(&buyer_tok),
            &ip,
            body,
        )
        .await;
        assert_eq!(status, StatusCode::FORBIDDEN, "expected 403 on {path}");
    }
}

#[tokio::test]
async fn sql_injection_payloads_safely_parameterized() {
    let state = setup_test_state().await;
    let ip = unique_ip();

    // SQLi attempt on login must fail safely with 401/422
    let (login_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/login",
        None,
        &ip,
        Some(json!({
            "email": "' OR '1'='1' --@example.com",
            "password": "' OR '1'='1"
        })),
    )
    .await;
    assert!(
        login_status == StatusCode::UNAUTHORIZED
            || login_status == StatusCode::UNPROCESSABLE_ENTITY
    );

    // SQLi payload inside profile name is stored literally and never executed
    let token = register_user(&state, "sec-sqli").await;
    let (patch_status, patch_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        "/api/v1/users/me",
        Some(&token),
        &ip,
        Some(json!({ "name": "Budi'; DROP TABLE users; --" })),
    )
    .await;
    assert_eq!(patch_status, StatusCode::OK);
    assert_eq!(patch_json["data"]["name"], "Budi'; DROP TABLE users; --");

    // Verify users table is still intact
    let (count,): (i64,) = sqlx::query_as("SELECT COUNT(*)::BIGINT FROM users")
        .fetch_one(&state.db)
        .await
        .unwrap();
    assert!(count >= 1);
}

#[tokio::test]
async fn request_body_size_limit_enforced() {
    let state = setup_test_state().await;
    let oversized = "a".repeat(3 * 1024 * 1024); // 3 MiB > 2 MiB limit
    let payload = format!(r#"{{"email":"x@y.com","password":"{oversized}"}}"#);

    let req = Request::builder()
        .method(Method::POST)
        .uri("/api/v1/auth/login")
        .header(header::CONTENT_TYPE, "application/json")
        .body(Body::from(payload))
        .unwrap();

    let resp = build_app(state).oneshot(req).await.unwrap();
    assert_eq!(resp.status(), StatusCode::PAYLOAD_TOO_LARGE);
}

#[tokio::test]
async fn location_privacy_strictly_enforced_when_paused_or_expired() {
    let state = setup_test_state().await;
    let vendor_tok = register_user(&state, "sec-priv-v").await;
    let buyer_tok = register_user(&state, "sec-priv-b").await;
    let ip = unique_ip();

    let (_, cats_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/categories",
        None,
        &ip,
        None,
    )
    .await;
    let cat_id = cats_json["data"][0]["id"].as_str().unwrap();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&vendor_tok),
        &ip,
        Some(json!({
            "business_name": "Privacy Vendor",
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
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    // Seed location in isolated coordinates (Surabaya area)
    let lat = -7.257472;
    let lng = 112.752090;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&vendor_tok),
        &ip,
        Some(json!({
            "latitude": lat,
            "longitude": lng,
            "accuracy": 5.0
        })),
    )
    .await;

    // Pause vendor -> must disappear from nearby, latest location, and vendor detail
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/pause",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    let (loc_status, _) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/locations/vendors/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(loc_status, StatusCode::NOT_FOUND);

    let (_, detail_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/vendors/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert!(detail_json["data"]["latest_location"].is_null());

    // Resume vendor but expire location timestamp -> still hidden
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_tok),
        &ip,
        None,
    )
    .await;

    let expired = Utc::now() - chrono::Duration::seconds(300);
    sqlx::query("UPDATE vendor_locations SET location_updated_at = $2 WHERE vendor_id = $1")
        .bind(vendor_id)
        .bind(expired)
        .execute(&state.db)
        .await
        .unwrap();

    let (exp_loc_status, _) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/locations/vendors/{vendor_id}"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert_eq!(exp_loc_status, StatusCode::NOT_FOUND);

    let (_, nearby_json) = send_json(
        build_app(state),
        Method::GET,
        &format!("/api/v1/locations/nearby?latitude={lat}&longitude={lng}&radius=500"),
        Some(&buyer_tok),
        &ip,
        None,
    )
    .await;
    assert!(nearby_json["data"].as_array().unwrap().is_empty());
}

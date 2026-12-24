use axum::body::Body;
use axum::http::{header, Method, Request, StatusCode};
use chrono::{Duration, Utc};
use http_body_util::BodyExt;
use jsonwebtoken::{encode, Algorithm, EncodingKey, Header};
use serde_json::{json, Value};
use tower::ServiceExt;
use uuid::Uuid;

use dekatin_backend::build_app;
use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::middleware::auth::{JwtClaims, TOKEN_TYPE_REFRESH};
use dekatin_backend::state::AppState;

async fn setup_test_state() -> AppState {
    dotenvy::dotenv().ok();

    let mut config = Config::from_env().expect("valid test environment configuration");
    config.upload_dir = std::env::temp_dir()
        .join(format!("dekatin-test-uploads-{}", Uuid::new_v4()))
        .to_string_lossy()
        .to_string();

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

fn unique_email(prefix: &str) -> String {
    format!("{prefix}-{}@dekatin.test", Uuid::new_v4())
}

fn unique_ip() -> String {
    let id = Uuid::new_v4().as_bytes().to_owned();
    format!("10.{}.{}.{}", id[0], id[1], id[2])
}

#[tokio::test]
async fn register_login_and_duplicate_email_rejection() {
    let state = setup_test_state().await;
    let email = unique_email("buyer");
    let ip = unique_ip();

    // 1. Register succeeds with default CUSTOMER role and hides password_hash
    let (status, reg_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": "Budi Santoso",
            "email": email,
            "password": "Password123!",
            "phone_number": "081234567890"
        })),
    )
    .await;

    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(reg_json["success"], true);
    assert_eq!(reg_json["data"]["token_type"], "Bearer");
    assert_eq!(reg_json["data"]["user"]["roles"], json!(["CUSTOMER"]));
    assert!(reg_json["data"]["access_token"].as_str().is_some());
    assert!(reg_json["data"]["refresh_token"].as_str().is_some());
    assert!(
        !reg_json.to_string().contains("password_hash"),
        "response must never expose password_hash"
    );

    // 2. Duplicate email (mixed case) is rejected with 409 Conflict
    let (dup_status, dup_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": "Budi Duplikat",
            "email": email.to_uppercase(),
            "password": "Password123!"
        })),
    )
    .await;
    assert_eq!(dup_status, StatusCode::CONFLICT);
    assert_eq!(dup_json["success"], false);
    assert_eq!(dup_json["error"]["code"], "CONFLICT");

    // 3. Login with wrong password fails with 401
    let (bad_status, bad_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/login",
        None,
        &ip,
        Some(json!({
            "email": email,
            "password": "WrongPassword!"
        })),
    )
    .await;
    assert_eq!(bad_status, StatusCode::UNAUTHORIZED);
    assert_eq!(bad_json["success"], false);

    // 4. Login with valid credentials succeeds
    let (login_status, login_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/login",
        None,
        &ip,
        Some(json!({
            "email": email,
            "password": "Password123!"
        })),
    )
    .await;
    assert_eq!(login_status, StatusCode::OK);
    assert_eq!(login_json["success"], true);
    assert!(login_json["data"]["access_token"].as_str().is_some());
}

#[tokio::test]
async fn private_endpoints_reject_missing_invalid_and_refresh_tokens() {
    let state = setup_test_state().await;
    let email = unique_email("guard");
    let ip = unique_ip();

    let (_, reg_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": "Siti Guard",
            "email": email,
            "password": "Password123!"
        })),
    )
    .await;
    let refresh_token = reg_json["data"]["refresh_token"].as_str().unwrap();

    for path in [
        "/api/v1/auth/me",
        "/api/v1/users/me",
        "/api/v1/users/me/roles",
    ] {
        let (no_auth_status, _) =
            send_json(build_app(state.clone()), Method::GET, path, None, &ip, None).await;
        assert_eq!(no_auth_status, StatusCode::UNAUTHORIZED);

        let (bad_status, _) = send_json(
            build_app(state.clone()),
            Method::GET,
            path,
            Some("not-a-jwt"),
            &ip,
            None,
        )
        .await;
        assert_eq!(bad_status, StatusCode::UNAUTHORIZED);

        // Refresh token must NOT be accepted on access-token endpoints
        let (wrong_type_status, _) = send_json(
            build_app(state.clone()),
            Method::GET,
            path,
            Some(refresh_token),
            &ip,
            None,
        )
        .await;
        assert_eq!(wrong_type_status, StatusCode::UNAUTHORIZED);
    }
}

#[tokio::test]
async fn refresh_rotation_expired_token_and_logout_revocation() {
    let state = setup_test_state().await;
    let email = unique_email("session");
    let ip = unique_ip();

    let (_, reg_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": "Andi Session",
            "email": email,
            "password": "Password123!"
        })),
    )
    .await;

    let access_token = reg_json["data"]["access_token"].as_str().unwrap();
    let old_refresh = reg_json["data"]["refresh_token"].as_str().unwrap();
    let user_id = Uuid::parse_str(reg_json["data"]["user"]["id"].as_str().unwrap()).unwrap();

    // 1. Valid refresh rotates token
    let (refresh_status, refresh_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/refresh",
        None,
        &ip,
        Some(json!({ "refresh_token": old_refresh })),
    )
    .await;
    assert_eq!(refresh_status, StatusCode::OK);
    let new_refresh = refresh_json["data"]["refresh_token"].as_str().unwrap();
    assert_ne!(old_refresh, new_refresh);

    // 2. Reusing rotated refresh token fails
    let (reuse_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/refresh",
        None,
        &ip,
        Some(json!({ "refresh_token": old_refresh })),
    )
    .await;
    assert_eq!(reuse_status, StatusCode::UNAUTHORIZED);

    // 3. Expired refresh JWT is rejected
    let now = Utc::now();
    let expired_claims = JwtClaims {
        sub: user_id,
        token_type: TOKEN_TYPE_REFRESH.to_string(),
        jti: Uuid::new_v4(),
        iat: (now - Duration::seconds(120)).timestamp() as usize,
        exp: (now - Duration::seconds(60)).timestamp() as usize,
    };
    let expired_jwt = encode(
        &Header::new(Algorithm::HS256),
        &expired_claims,
        &EncodingKey::from_secret(state.config.jwt_refresh_secret.as_bytes()),
    )
    .unwrap();

    let (expired_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/refresh",
        None,
        &ip,
        Some(json!({ "refresh_token": expired_jwt })),
    )
    .await;
    assert_eq!(expired_status, StatusCode::UNAUTHORIZED);

    // 4. Logout revokes active refresh token
    let (logout_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/logout",
        Some(access_token),
        &ip,
        Some(json!({ "refresh_token": new_refresh })),
    )
    .await;
    assert_eq!(logout_status, StatusCode::OK);

    // 5. Refresh after logout is rejected
    let (after_logout_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/refresh",
        None,
        &ip,
        Some(json!({ "refresh_token": new_refresh })),
    )
    .await;
    assert_eq!(after_logout_status, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn user_profile_avatar_upload_and_role_management() {
    let state = setup_test_state().await;
    let upload_root = state.config.upload_dir.clone();
    let email = unique_email("profile");
    let ip = unique_ip();

    let (_, reg_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": "Rina Awal",
            "email": email,
            "password": "Password123!"
        })),
    )
    .await;
    let token = reg_json["data"]["access_token"].as_str().unwrap();

    // 1. Update profile
    let (patch_status, patch_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        "/api/v1/users/me",
        Some(token),
        &ip,
        Some(json!({
            "name": "Rina Diperbarui",
            "phone_number": "089876543210"
        })),
    )
    .await;
    assert_eq!(patch_status, StatusCode::OK);
    assert_eq!(patch_json["data"]["name"], "Rina Diperbarui");
    assert_eq!(patch_json["data"]["phone_number"], "089876543210");

    // 2. Upload valid PNG avatar
    let boundary = "----DekatinTestBoundary";
    let png_bytes: Vec<u8> = vec![
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44,
        0x52,
    ];
    let mut valid_body = Vec::new();
    valid_body.extend_from_slice(
        format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"avatar\"; filename=\"test.png\"\r\nContent-Type: image/png\r\n\r\n"
        )
        .as_bytes(),
    );
    valid_body.extend_from_slice(&png_bytes);
    valid_body.extend_from_slice(format!("\r\n--{boundary}--\r\n").as_bytes());

    let avatar_resp = build_app(state.clone())
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/api/v1/users/me/avatar")
                .header(header::AUTHORIZATION, format!("Bearer {token}"))
                .header(
                    header::CONTENT_TYPE,
                    format!("multipart/form-data; boundary={boundary}"),
                )
                .body(Body::from(valid_body))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(avatar_resp.status(), StatusCode::OK);
    let avatar_bytes = avatar_resp.into_body().collect().await.unwrap().to_bytes();
    let avatar_json: Value = serde_json::from_slice(&avatar_bytes).unwrap();
    assert!(avatar_json["data"]["profile_image"]
        .as_str()
        .is_some_and(|p| p.starts_with("/uploads/avatars/") && p.ends_with(".png")));

    // 3. Reject non-image avatar upload
    let bad_body = format!(
        "--{boundary}\r\nContent-Disposition: form-data; name=\"avatar\"; filename=\"fake.png\"\r\nContent-Type: image/png\r\n\r\nnot-an-image\r\n--{boundary}--\r\n"
    );
    let bad_avatar_resp = build_app(state.clone())
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/api/v1/users/me/avatar")
                .header(header::AUTHORIZATION, format!("Bearer {token}"))
                .header(
                    header::CONTENT_TYPE,
                    format!("multipart/form-data; boundary={boundary}"),
                )
                .body(Body::from(bad_body))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(bad_avatar_resp.status(), StatusCode::UNPROCESSABLE_ENTITY);

    // 4. Activate VENDOR role while keeping CUSTOMER role
    let (role_status, role_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/users/me/roles",
        Some(token),
        &ip,
        Some(json!({ "role": "vendor" })),
    )
    .await;
    assert_eq!(role_status, StatusCode::OK);
    let role_names: Vec<&str> = role_json["data"]["roles"]
        .as_array()
        .unwrap()
        .iter()
        .map(|r| r["name"].as_str().unwrap())
        .collect();
    assert_eq!(role_names, vec!["CUSTOMER", "VENDOR"]);

    // 5. Reject privilege escalation attempt (ADMIN)
    let (esc_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/users/me/roles",
        Some(token),
        &ip,
        Some(json!({ "role": "ADMIN" })),
    )
    .await;
    assert_eq!(esc_status, StatusCode::UNPROCESSABLE_ENTITY);

    // 6. Verify /auth/me reflects updated roles
    let (me_status, me_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/auth/me",
        Some(token),
        &ip,
        None,
    )
    .await;
    assert_eq!(me_status, StatusCode::OK);
    assert_eq!(me_json["data"]["roles"], json!(["CUSTOMER", "VENDOR"]));

    // Cleanup temporary upload directory
    let _ = tokio::fs::remove_dir_all(upload_root).await;
}

#[tokio::test]
async fn login_rate_limiting_returns_429() {
    let mut state = setup_test_state().await;
    let mut cfg = (*state.config).clone();
    cfg.auth_rate_limit_max_requests = 2;
    cfg.auth_rate_limit_window_seconds = 60;
    state.config = std::sync::Arc::new(cfg);

    let ip = unique_ip();
    let email = unique_email("ratelimit");

    for attempt in 1..=3 {
        let (status, json) = send_json(
            build_app(state.clone()),
            Method::POST,
            "/api/v1/auth/login",
            None,
            &ip,
            Some(json!({
                "email": email,
                "password": "WrongPassword!"
            })),
        )
        .await;

        if attempt <= 2 {
            assert_eq!(status, StatusCode::UNAUTHORIZED);
        } else {
            assert_eq!(status, StatusCode::TOO_MANY_REQUESTS);
            assert_eq!(json["error"]["code"], "RATE_LIMIT_EXCEEDED");
        }
    }
}

#[tokio::test]
async fn openapi_spec_contains_phase_2_paths() {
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
        "/api/v1/auth/register",
        "/api/v1/auth/login",
        "/api/v1/auth/refresh",
        "/api/v1/auth/logout",
        "/api/v1/auth/me",
        "/api/v1/users/me",
        "/api/v1/users/me/avatar",
        "/api/v1/users/me/roles",
    ] {
        assert!(
            json["paths"][path].is_object(),
            "expected {path} in OpenAPI spec"
        );
    }
}

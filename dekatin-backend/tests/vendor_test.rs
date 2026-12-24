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

    let mut config = Config::from_env().expect("valid test environment configuration");
    config.upload_dir = std::env::temp_dir()
        .join(format!("dekatin-vendor-uploads-{}", Uuid::new_v4()))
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
    let ip = unique_ip();
    let (status, json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": "Test User",
            "email": unique_email(prefix),
            "password": "Password123!"
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let token = json["data"]["access_token"].as_str().unwrap().to_string();
    let user_id = Uuid::parse_str(json["data"]["user"]["id"].as_str().unwrap()).unwrap();
    (token, user_id)
}

async fn get_first_category_id(state: &AppState) -> Uuid {
    let (status, json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/categories",
        None,
        &unique_ip(),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let arr = json["data"].as_array().unwrap();
    assert_eq!(arr.len(), 8);
    Uuid::parse_str(arr[0]["id"].as_str().unwrap()).unwrap()
}

#[tokio::test]
async fn categories_list_and_detail_work() {
    let state = setup_test_state().await;
    let cat_id = get_first_category_id(&state).await;

    let (status, detail_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/categories/{cat_id}"),
        None,
        &unique_ip(),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(detail_json["data"]["id"], cat_id.to_string());

    let (not_found_status, _) = send_json(
        build_app(state),
        Method::GET,
        &format!("/api/v1/categories/{}", Uuid::new_v4()),
        None,
        &unique_ip(),
        None,
    )
    .await;
    assert_eq!(not_found_status, StatusCode::NOT_FOUND);
}

#[tokio::test]
async fn create_vendor_profile_enforces_uniqueness_and_assigns_vendor_role() {
    let state = setup_test_state().await;
    let (token, _) = register_user(&state, "vendor-create").await;
    let cat_id = get_first_category_id(&state).await;
    let ip = unique_ip();

    // Invalid category fails with 404
    let (bad_cat_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Bakso Invalid",
            "category_id": Uuid::new_v4()
        })),
    )
    .await;
    assert_eq!(bad_cat_status, StatusCode::NOT_FOUND);

    // Valid creation succeeds and assigns VENDOR role while keeping CUSTOMER
    let (status, json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Bakso Keliling Pak Budi",
            "category_id": cat_id,
            "description": "Bakso sapi asli dan mie ayam",
            "phone_number": "081234567890"
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(json["data"]["business_name"], "Bakso Keliling Pak Budi");
    assert_eq!(json["data"]["verification_status"], "PENDING");
    assert_eq!(json["data"]["availability_status"], "OFFLINE");
    assert_eq!(json["data"]["review_count"], 0);
    assert!(json["data"]["average_rating"].is_null());

    // Confirm user now holds both CUSTOMER and VENDOR roles
    let (_, me_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/auth/me",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(me_json["data"]["roles"], json!(["CUSTOMER", "VENDOR"]));

    // Duplicate vendor profile fails with 409 Conflict
    let (dup_status, _) = send_json(
        build_app(state),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Bakso Kedua",
            "category_id": cat_id
        })),
    )
    .await;
    assert_eq!(dup_status, StatusCode::CONFLICT);
}

#[tokio::test]
async fn vendor_profile_get_update_and_avatar_upload() {
    let state = setup_test_state().await;
    let upload_root = state.config.upload_dir.clone();
    let (token, _) = register_user(&state, "vendor-edit").await;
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
    let cats = cats_json["data"].as_array().unwrap();
    let cat_a = Uuid::parse_str(cats[0]["id"].as_str().unwrap()).unwrap();
    let cat_b = Uuid::parse_str(cats[1]["id"].as_str().unwrap()).unwrap();

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Sayur Awal",
            "category_id": cat_a
        })),
    )
    .await;

    let (get_status, get_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/vendors/me",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(get_status, StatusCode::OK);
    assert_eq!(get_json["data"]["business_name"], "Sayur Awal");

    let (patch_status, patch_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        "/api/v1/vendors/me",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Sayur Segar Bu Ani",
            "category_id": cat_b,
            "description": "Sayur segar tiap pagi",
            "phone_number": "089876543210"
        })),
    )
    .await;
    assert_eq!(patch_status, StatusCode::OK);
    assert_eq!(patch_json["data"]["business_name"], "Sayur Segar Bu Ani");
    assert_eq!(patch_json["data"]["category"]["id"], cat_b.to_string());

    // Upload valid PNG avatar
    let boundary = "----DekatinVendorBoundary";
    let png_bytes: Vec<u8> = vec![
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44,
        0x52,
    ];
    let mut valid_body = Vec::new();
    valid_body.extend_from_slice(
        format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"avatar\"; filename=\"stall.png\"\r\nContent-Type: image/png\r\n\r\n"
        )
        .as_bytes(),
    );
    valid_body.extend_from_slice(&png_bytes);
    valid_body.extend_from_slice(format!("\r\n--{boundary}--\r\n").as_bytes());

    let avatar_resp = build_app(state.clone())
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/api/v1/vendors/me/avatar")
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
    let bytes = avatar_resp.into_body().collect().await.unwrap().to_bytes();
    let avatar_json: Value = serde_json::from_slice(&bytes).unwrap();
    assert!(avatar_json["data"]["profile_image"]
        .as_str()
        .is_some_and(|p| p.starts_with("/uploads/vendors/") && p.ends_with(".png")));

    // Reject non-image payload
    let bad_body = format!(
        "--{boundary}\r\nContent-Disposition: form-data; name=\"avatar\"; filename=\"fake.png\"\r\nContent-Type: image/png\r\n\r\nnot-an-image\r\n--{boundary}--\r\n"
    );
    let bad_resp = build_app(state)
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/api/v1/vendors/me/avatar")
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
    assert_eq!(bad_resp.status(), StatusCode::UNPROCESSABLE_ENTITY);

    let _ = tokio::fs::remove_dir_all(upload_root).await;
}

#[tokio::test]
async fn vendor_availability_start_pause_resume_stop_lifecycle() {
    let state = setup_test_state().await;
    let (token, _) = register_user(&state, "vendor-life").await;
    let cat_id = get_first_category_id(&state).await;
    let ip = unique_ip();

    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Tahu Bulat Digoreng Dadakan",
            "category_id": cat_id
        })),
    )
    .await;

    // Cannot pause while offline
    let (pause_off_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/pause",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(pause_off_status, StatusCode::CONFLICT);

    // Start selling
    let (start_status, start_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(start_status, StatusCode::OK);
    assert_eq!(start_json["data"]["availability_status"], "ACTIVE");
    assert!(start_json["data"]["active_since"].is_string());

    // Pause selling
    let (pause_status, pause_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/pause",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(pause_status, StatusCode::OK);
    assert_eq!(pause_json["data"]["availability_status"], "PAUSED");
    assert!(pause_json["data"]["active_since"].is_string());

    // Resume selling
    let (resume_status, resume_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(resume_status, StatusCode::OK);
    assert_eq!(resume_json["data"]["availability_status"], "ACTIVE");

    // Stop selling (closes session)
    let (stop_status, stop_json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/stop",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(stop_status, StatusCode::OK);
    assert_eq!(stop_json["data"]["availability_status"], "OFFLINE");
    assert!(stop_json["data"]["active_since"].is_null());

    // Idempotent second stop
    let (stop2_status, stop2_json) = send_json(
        build_app(state),
        Method::POST,
        "/api/v1/vendors/me/stop",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(stop2_status, StatusCode::OK);
    assert_eq!(stop2_json["data"]["availability_status"], "OFFLINE");
}

#[tokio::test]
async fn vendor_detail_visible_to_buyers_and_hides_location_when_offline() {
    let state = setup_test_state().await;
    let (vendor_token, _) = register_user(&state, "vendor-pub").await;
    let (buyer_token, _) = register_user(&state, "buyer-pub").await;
    let cat_id = get_first_category_id(&state).await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&vendor_token),
        &ip,
        Some(json!({
            "business_name": "Es Cendol Dawet",
            "category_id": cat_id,
            "description": "Segar dan manis"
        })),
    )
    .await;
    let vendor_id = Uuid::parse_str(created["data"]["id"].as_str().unwrap()).unwrap();

    // Start selling & seed a fresh location row directly in DB
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;

    sqlx::query(
        r#"
        INSERT INTO vendor_locations (vendor_id, location, accuracy, location_updated_at)
        VALUES ($1, ST_SetSRID(ST_MakePoint(106.816666, -6.200000), 4326)::geography, 10.0, NOW())
        "#,
    )
    .bind(vendor_id)
    .execute(&state.db)
    .await
    .unwrap();

    // Buyer sees fresh location while vendor is ACTIVE
    let (active_status, active_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/vendors/{vendor_id}"),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(active_status, StatusCode::OK);
    assert_eq!(active_json["data"]["availability_status"], "ACTIVE");
    assert_eq!(
        active_json["data"]["latest_location"]["location_status"],
        "FRESH"
    );
    assert!(active_json["data"]["user_id"].is_null());

    // Vendor stops selling -> active location is removed and hidden from buyers
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/stop",
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;

    let (offline_status, offline_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/vendors/{vendor_id}"),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(offline_status, StatusCode::OK);
    assert_eq!(offline_json["data"]["availability_status"], "OFFLINE");
    assert!(offline_json["data"]["latest_location"].is_null());

    let (remaining_locs,): (i64,) =
        sqlx::query_as("SELECT COUNT(*) FROM vendor_locations WHERE vendor_id = $1")
            .bind(vendor_id)
            .fetch_one(&state.db)
            .await
            .unwrap();
    assert_eq!(remaining_locs, 0);
}

#[tokio::test]
async fn non_vendor_user_gets_403_on_vendor_management_endpoints() {
    let state = setup_test_state().await;
    let (buyer_token, _) = register_user(&state, "buyer-only").await;
    let ip = unique_ip();

    for (method, path, body) in [
        (Method::GET, "/api/v1/vendors/me", None),
        (
            Method::PATCH,
            "/api/v1/vendors/me",
            Some(json!({ "business_name": "Hack" })),
        ),
        (Method::POST, "/api/v1/vendors/me/start", None),
        (Method::POST, "/api/v1/vendors/me/pause", None),
        (Method::POST, "/api/v1/vendors/me/stop", None),
    ] {
        let (status, _) = send_json(
            build_app(state.clone()),
            method,
            path,
            Some(&buyer_token),
            &ip,
            body,
        )
        .await;
        assert_eq!(status, StatusCode::FORBIDDEN);
    }
}

#[tokio::test]
async fn rejected_vendor_cannot_start_selling() {
    let state = setup_test_state().await;
    let (token, _) = register_user(&state, "vendor-rej").await;
    let cat_id = get_first_category_id(&state).await;
    let ip = unique_ip();

    let (_, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&token),
        &ip,
        Some(json!({
            "business_name": "Vendor Ditolak",
            "category_id": cat_id
        })),
    )
    .await;
    let vendor_id = Uuid::parse_str(created["data"]["id"].as_str().unwrap()).unwrap();

    sqlx::query("UPDATE vendors SET verification_status = 'REJECTED' WHERE id = $1")
        .bind(vendor_id)
        .execute(&state.db)
        .await
        .unwrap();

    let (status, _) = send_json(
        build_app(state),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&token),
        &ip,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
}

#[tokio::test]
async fn openapi_spec_contains_phase_3_paths() {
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
        "/api/v1/categories",
        "/api/v1/categories/{id}",
        "/api/v1/vendors",
        "/api/v1/vendors/me",
        "/api/v1/vendors/me/avatar",
        "/api/v1/vendors/me/start",
        "/api/v1/vendors/me/pause",
        "/api/v1/vendors/me/stop",
        "/api/v1/vendors/{id}",
    ] {
        assert!(
            json["paths"][path].is_object(),
            "expected {path} in OpenAPI spec"
        );
    }
}

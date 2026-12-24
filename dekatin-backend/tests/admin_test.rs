use axum::body::Body;
use axum::http::{header, Method, Request, StatusCode};
use http_body_util::BodyExt;
use serde_json::{json, Value};
use tower::ServiceExt;
use uuid::Uuid;

use dekatin_backend::build_app;
use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::modules::admin::service::ensure_seed_admin;
use dekatin_backend::modules::roles::model::ROLE_ADMIN;
use dekatin_backend::modules::roles::repository as roles_repo;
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
            .unwrap(),
        None => builder.body(Body::empty()).unwrap(),
    };

    let resp = app.oneshot(req).await.unwrap();
    let status = resp.status();
    let bytes = resp.into_body().collect().await.unwrap().to_bytes();
    let json: Value = serde_json::from_slice(&bytes).unwrap_or(Value::Null);
    (status, json)
}

async fn register_user(state: &AppState, prefix: &str) -> (Uuid, String, String) {
    let email = unique_email(prefix);
    let ip = unique_ip();
    let (status, json) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/register",
        None,
        &ip,
        Some(json!({
            "name": format!("User {prefix}"),
            "email": email,
            "password": "StrongPassword123!"
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "register failed: {json}");
    let id = Uuid::parse_str(json["data"]["user"]["id"].as_str().unwrap()).unwrap();
    let token = json["data"]["access_token"].as_str().unwrap().to_string();
    (id, email, token)
}

async fn register_admin(state: &AppState, prefix: &str) -> (Uuid, String, String) {
    let (id, email, token) = register_user(state, prefix).await;
    let role = roles_repo::find_by_name(&state.db, ROLE_ADMIN)
        .await
        .unwrap()
        .expect("ADMIN role seeded");
    roles_repo::assign_role(&state.db, id, role.id)
        .await
        .unwrap();
    (id, email, token)
}

async fn get_first_category_id(state: &AppState) -> Uuid {
    let ip = unique_ip();
    let (_, json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/categories",
        None,
        &ip,
        None,
    )
    .await;
    Uuid::parse_str(json["data"][0]["id"].as_str().unwrap()).unwrap()
}

#[tokio::test]
async fn openapi_spec_contains_admin_paths() {
    let state = setup_test_state().await;
    let ip = unique_ip();
    let (status, spec) = send_json(
        build_app(state),
        Method::GET,
        "/api-docs/openapi.json",
        None,
        &ip,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let paths = spec["paths"].as_object().unwrap();
    for expected in [
        "/api/v1/admin/overview",
        "/api/v1/admin/vendors",
        "/api/v1/admin/vendors/{id}/verification",
        "/api/v1/admin/users",
        "/api/v1/admin/users/{id}/status",
        "/api/v1/admin/categories",
        "/api/v1/admin/categories/{id}",
        "/api/v1/admin/reports",
        "/api/v1/admin/reports/{id}",
        "/api/v1/admin/reviews",
        "/api/v1/admin/reviews/{id}",
    ] {
        assert!(
            paths.contains_key(expected),
            "missing OpenAPI path {expected}"
        );
    }
}

#[tokio::test]
async fn admin_rbac_blocks_non_admin_and_self_promotion() {
    let state = setup_test_state().await;
    let (_, _, user_token) = register_user(&state, "adm-rbac").await;
    let ip = unique_ip();

    // Non-admin cannot self-activate ADMIN role
    let (role_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/users/me/roles",
        Some(&user_token),
        &ip,
        Some(json!({ "role": "ADMIN" })),
    )
    .await;
    assert_eq!(role_status, StatusCode::UNPROCESSABLE_ENTITY);

    // Non-admin is forbidden on all admin routes
    for path in [
        "/api/v1/admin/overview",
        "/api/v1/admin/vendors",
        "/api/v1/admin/users",
        "/api/v1/admin/categories",
        "/api/v1/admin/reports",
        "/api/v1/admin/reviews",
    ] {
        let (status, _) = send_json(
            build_app(state.clone()),
            Method::GET,
            path,
            Some(&user_token),
            &ip,
            None,
        )
        .await;
        assert_eq!(status, StatusCode::FORBIDDEN, "expected 403 on {path}");
    }
}

#[tokio::test]
async fn seed_admin_is_idempotent_and_can_login() {
    let state = setup_test_state().await;
    let ip = unique_ip();

    ensure_seed_admin(&state.db, &state.config)
        .await
        .expect("first seed");
    ensure_seed_admin(&state.db, &state.config)
        .await
        .expect("second seed idempotent");

    if let (Some(email), Some(password)) = (
        state.config.admin_seed_email.as_deref(),
        state.config.admin_seed_password.as_deref(),
    ) {
        let (status, json) = send_json(
            build_app(state.clone()),
            Method::POST,
            "/api/v1/auth/login",
            None,
            &ip,
            Some(json!({ "email": email, "password": password })),
        )
        .await;
        assert_eq!(status, StatusCode::OK, "seed admin login failed: {json}");
        let roles = json["data"]["user"]["roles"].as_array().unwrap();
        assert!(roles.iter().any(|r| r == "ADMIN"));
    }
}

#[tokio::test]
async fn vendor_verification_and_rejection_lifecycle() {
    let state = setup_test_state().await;
    let (_, _, admin_token) = register_admin(&state, "adm-ver").await;
    let (_, _, vendor_token) = register_user(&state, "adm-vend").await;
    let (_, _, buyer_token) = register_user(&state, "adm-buy").await;
    let cat_id = get_first_category_id(&state).await;
    let ip = unique_ip();

    let (create_status, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&vendor_token),
        &ip,
        Some(json!({
            "business_name": "Warung Pending Admin",
            "category_id": cat_id,
            "description": "Menunggu verifikasi admin"
        })),
    )
    .await;
    assert_eq!(create_status, StatusCode::CREATED);
    assert_eq!(created["data"]["verification_status"], "PENDING");
    let vendor_id = created["data"]["id"].as_str().unwrap();

    // Start selling & send isolated GPS coordinates (Makassar)
    let lat = -5.147665;
    let lng = 119.432731;
    let (start_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(start_status, StatusCode::OK);

    let (loc_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&vendor_token),
        &ip,
        Some(json!({ "latitude": lat, "longitude": lng, "accuracy": 5.0 })),
    )
    .await;
    assert_eq!(loc_status, StatusCode::OK);

    // Hidden from buyer while PENDING
    let (nearby_before_status, nearby_before) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/locations/nearby?latitude={lat}&longitude={lng}&radius=500"),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(nearby_before_status, StatusCode::OK);
    assert!(nearby_before["data"]
        .as_array()
        .unwrap()
        .iter()
        .all(|v| v["vendor_id"] != vendor_id));

    // Admin verifies vendor
    let (ver_status, ver_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/vendors/{vendor_id}/verification"),
        Some(&admin_token),
        &ip,
        Some(json!({ "verification_status": "VERIFIED", "note": "Profil lengkap" })),
    )
    .await;
    assert_eq!(ver_status, StatusCode::OK, "verify failed: {ver_json}");
    assert_eq!(ver_json["data"]["verification_status"], "VERIFIED");
    assert_eq!(ver_json["data"]["verification_note"], "Profil lengkap");

    // In-app notification created for vendor owner
    let (notif_status, notif_json) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/notifications",
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(notif_status, StatusCode::OK);
    assert!(notif_json["data"]["items"]
        .as_array()
        .unwrap()
        .iter()
        .any(|n| n["type"] == "VENDOR_VERIFICATION"));

    // Now visible to buyer
    let (_, nearby_after) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/locations/nearby?latitude={lat}&longitude={lng}&radius=500"),
        Some(&buyer_token),
        &ip,
        None,
    )
    .await;
    assert!(nearby_after["data"]
        .as_array()
        .unwrap()
        .iter()
        .any(|v| v["vendor_id"] == vendor_id));

    // Admin rejects active vendor -> forced OFFLINE
    let (rej_status, rej_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/vendors/{vendor_id}/verification"),
        Some(&admin_token),
        &ip,
        Some(json!({ "verification_status": "REJECTED", "note": "Foto tidak sesuai" })),
    )
    .await;
    assert_eq!(rej_status, StatusCode::OK);
    assert_eq!(rej_json["data"]["verification_status"], "REJECTED");
    assert_eq!(rej_json["data"]["availability_status"], "OFFLINE");
}

#[tokio::test]
async fn admin_user_suspension_and_reactivation() {
    let state = setup_test_state().await;
    let (admin_id, _, admin_token) = register_admin(&state, "adm-usr").await;
    let (target_id, target_email, target_token) = register_user(&state, "adm-tgt").await;
    let ip = unique_ip();

    // Admin cannot suspend own account
    let (self_status, _) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/users/{admin_id}/status"),
        Some(&admin_token),
        &ip,
        Some(json!({ "is_active": false })),
    )
    .await;
    assert_eq!(self_status, StatusCode::BAD_REQUEST);

    // Suspend target user
    let (sus_status, sus_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/users/{target_id}/status"),
        Some(&admin_token),
        &ip,
        Some(json!({ "is_active": false })),
    )
    .await;
    assert_eq!(sus_status, StatusCode::OK);
    assert_eq!(sus_json["data"]["is_active"], false);

    // Suspended user blocked from authenticated endpoints and login
    let (me_status, _) = send_json(
        build_app(state.clone()),
        Method::GET,
        "/api/v1/users/me",
        Some(&target_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(me_status, StatusCode::FORBIDDEN);

    let (login_blocked_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/auth/login",
        None,
        &ip,
        Some(json!({ "email": target_email, "password": "StrongPassword123!" })),
    )
    .await;
    assert_eq!(login_blocked_status, StatusCode::FORBIDDEN);

    // Reactivate -> login works again
    let (act_status, act_json) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/users/{target_id}/status"),
        Some(&admin_token),
        &ip,
        Some(json!({ "is_active": true })),
    )
    .await;
    assert_eq!(act_status, StatusCode::OK);
    assert_eq!(act_json["data"]["is_active"], true);

    let (login_ok_status, _) = send_json(
        build_app(state),
        Method::POST,
        "/api/v1/auth/login",
        None,
        &ip,
        Some(json!({ "email": target_email, "password": "StrongPassword123!" })),
    )
    .await;
    assert_eq!(login_ok_status, StatusCode::OK);
}

#[tokio::test]
async fn admin_category_crud_and_delete_protection() {
    let state = setup_test_state().await;
    let (_, _, admin_token) = register_admin(&state, "adm-cat").await;
    let (_, _, vendor_token) = register_user(&state, "adm-cat-v").await;
    let ip = unique_ip();
    let slug = format!("TEST_CAT_{}", &Uuid::new_v4().simple().to_string()[..8]).to_uppercase();

    // Create category
    let (create_status, created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/admin/categories",
        Some(&admin_token),
        &ip,
        Some(json!({
            "name": "Jamur Crispy",
            "slug": slug,
            "description": "Kategori uji",
            "icon": "fastfood"
        })),
    )
    .await;
    assert_eq!(
        create_status,
        StatusCode::CREATED,
        "create cat failed: {created}"
    );
    let cat_id = created["data"]["id"].as_str().unwrap();

    // Update category
    let (upd_status, updated) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/categories/{cat_id}"),
        Some(&admin_token),
        &ip,
        Some(json!({ "name": "Jamur Crispy Updated" })),
    )
    .await;
    assert_eq!(upd_status, StatusCode::OK);
    assert_eq!(updated["data"]["name"], "Jamur Crispy Updated");

    // Assign vendor to this category -> delete must fail with 409
    let (v_status, _) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&vendor_token),
        &ip,
        Some(json!({ "business_name": "Vendor Cat Guard", "category_id": cat_id })),
    )
    .await;
    assert_eq!(v_status, StatusCode::CREATED);

    let (del_blocked_status, _) = send_json(
        build_app(state.clone()),
        Method::DELETE,
        &format!("/api/v1/admin/categories/{cat_id}"),
        Some(&admin_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(del_blocked_status, StatusCode::CONFLICT);

    // Create another unused category -> delete succeeds
    let unused_slug =
        format!("UNUSED_{}", &Uuid::new_v4().simple().to_string()[..8]).to_uppercase();
    let (_, unused_cat) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/admin/categories",
        Some(&admin_token),
        &ip,
        Some(json!({ "name": "Unused Cat", "slug": unused_slug })),
    )
    .await;
    let unused_id = unused_cat["data"]["id"].as_str().unwrap();

    let (del_ok_status, _) = send_json(
        build_app(state.clone()),
        Method::DELETE,
        &format!("/api/v1/admin/categories/{unused_id}"),
        Some(&admin_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(del_ok_status, StatusCode::OK);

    // Clean up test vendor and category so seeded category count stays 8 for other tests
    let cat_uuid = Uuid::parse_str(cat_id).unwrap();
    sqlx::query("DELETE FROM vendors WHERE category_id = $1")
        .bind(cat_uuid)
        .execute(&state.db)
        .await
        .unwrap();
    sqlx::query("DELETE FROM vendor_categories WHERE id = $1")
        .bind(cat_uuid)
        .execute(&state.db)
        .await
        .unwrap();
}

#[tokio::test]
async fn admin_reports_reviews_and_overview() {
    let state = setup_test_state().await;
    let (_, _, admin_token) = register_admin(&state, "adm-mod").await;
    let (_, _, vendor_token) = register_user(&state, "adm-mod-v").await;
    let (_, _, buyer_token) = register_user(&state, "adm-mod-b").await;
    let cat_id = get_first_category_id(&state).await;
    let ip = unique_ip();

    let (_, vendor) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors",
        Some(&vendor_token),
        &ip,
        Some(json!({ "business_name": "Vendor Mod Test", "category_id": cat_id })),
    )
    .await;
    let vendor_id = vendor["data"]["id"].as_str().unwrap();

    // Buyer submits a report
    let (rep_create_status, rep_created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/reports",
        Some(&buyer_token),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "category": "INCORRECT_LOCATION",
            "description": "Titik peta kurang tepat"
        })),
    )
    .await;
    assert_eq!(rep_create_status, StatusCode::CREATED);
    let report_id = rep_created["data"]["id"].as_str().unwrap();

    // Admin resolves report with note
    let (rep_upd_status, rep_upd) = send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/reports/{report_id}"),
        Some(&admin_token),
        &ip,
        Some(json!({ "status": "RESOLVED", "admin_note": "Sudah ditindaklanjuti" })),
    )
    .await;
    assert_eq!(rep_upd_status, StatusCode::OK);
    assert_eq!(rep_upd["data"]["status"], "RESOLVED");
    assert_eq!(rep_upd["data"]["admin_note"], "Sudah ditindaklanjuti");

    // Verify vendor, complete a wait request, post a review, then admin deletes it
    send_json(
        build_app(state.clone()),
        Method::PATCH,
        &format!("/api/v1/admin/vendors/{vendor_id}/verification"),
        Some(&admin_token),
        &ip,
        Some(json!({ "verification_status": "VERIFIED" })),
    )
    .await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/vendors/me/start",
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/locations/me",
        Some(&vendor_token),
        &ip,
        Some(json!({ "latitude": 3.595196, "longitude": 98.672226, "accuracy": 5.0 })),
    )
    .await;
    let (_, req_created) = send_json(
        build_app(state.clone()),
        Method::POST,
        "/api/v1/requests",
        Some(&buyer_token),
        &ip,
        Some(json!({
            "vendor_id": vendor_id,
            "latitude": 3.595196,
            "longitude": 98.672226,
            "note": "Tunggu sebentar"
        })),
    )
    .await;
    let req_id = req_created["data"]["id"].as_str().unwrap();
    send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/accept"),
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;
    send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/requests/{req_id}/complete"),
        Some(&vendor_token),
        &ip,
        None,
    )
    .await;

    let (rev_status, rev_created) = send_json(
        build_app(state.clone()),
        Method::POST,
        &format!("/api/v1/vendors/{vendor_id}/reviews"),
        Some(&buyer_token),
        &ip,
        Some(json!({
            "wait_request_id": req_id,
            "rating": 2,
            "comment": "Komentar uji moderasi"
        })),
    )
    .await;
    assert_eq!(
        rev_status,
        StatusCode::CREATED,
        "review create failed: {rev_created}"
    );
    let review_id = rev_created["data"]["id"].as_str().unwrap();

    // Admin lists and deletes review
    let (list_rev_status, list_rev) = send_json(
        build_app(state.clone()),
        Method::GET,
        &format!("/api/v1/admin/reviews?vendor_id={vendor_id}"),
        Some(&admin_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(list_rev_status, StatusCode::OK);
    assert!(list_rev["data"]["items"]
        .as_array()
        .unwrap()
        .iter()
        .any(|r| r["id"] == review_id));

    let (del_rev_status, _) = send_json(
        build_app(state.clone()),
        Method::DELETE,
        &format!("/api/v1/admin/reviews/{review_id}"),
        Some(&admin_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(del_rev_status, StatusCode::OK);

    // Overview endpoint returns expected counters and recent arrays
    let (ov_status, ov) = send_json(
        build_app(state),
        Method::GET,
        "/api/v1/admin/overview",
        Some(&admin_token),
        &ip,
        None,
    )
    .await;
    assert_eq!(ov_status, StatusCode::OK);
    assert!(ov["data"]["total_users"].as_i64().unwrap() >= 3);
    assert!(ov["data"]["total_vendors"].as_i64().unwrap() >= 1);
    assert!(ov["data"]["recent_wait_requests"].is_array());
    assert!(ov["data"]["recent_pending_vendors"].is_array());
    assert!(ov["data"]["recent_pending_reports"].is_array());
}

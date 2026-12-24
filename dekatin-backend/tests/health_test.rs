use axum::body::Body;
use axum::http::{Request, StatusCode};
use http_body_util::BodyExt;
use serde_json::Value;
use tower::ServiceExt;

use dekatin_backend::build_app;
use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::middleware::request_id::REQUEST_ID_HEADER;
use dekatin_backend::state::AppState;

async fn setup_test_state() -> AppState {
    dotenvy::dotenv().ok();

    let config = Config::from_env().expect("valid test environment configuration");
    let db = database::create_pool(&config)
        .await
        .expect("connect to test PostgreSQL with PostGIS");
    database::run_migrations(&db)
        .await
        .expect("run database migrations");
    let redis_conn = redis::create_connection_manager(&config)
        .await
        .expect("connect to test Redis");

    AppState::new(config, db, redis_conn)
}

async fn response_json(body: Body) -> Value {
    let bytes = body.collect().await.expect("collect body").to_bytes();
    serde_json::from_slice(&bytes).expect("parse JSON response")
}

#[tokio::test]
async fn health_endpoint_reports_healthy_with_request_id() {
    let state = setup_test_state().await;
    let app = build_app(state);

    let response = app
        .oneshot(
            Request::builder()
                .uri("/health")
                .body(Body::empty())
                .expect("build request"),
        )
        .await
        .expect("execute request");

    assert_eq!(response.status(), StatusCode::OK);
    assert!(
        response.headers().get(REQUEST_ID_HEADER).is_some(),
        "expected {REQUEST_ID_HEADER} header on response"
    );

    let json = response_json(response.into_body()).await;
    assert_eq!(json["success"], true);
    assert_eq!(json["data"]["status"], "healthy");
    assert_eq!(json["data"]["database"], "up");
    assert_eq!(json["data"]["redis"], "up");
    assert!(
        json["data"]["postgis_version"]
            .as_str()
            .is_some_and(|v| !v.is_empty()),
        "expected non-empty PostGIS version"
    );
}

#[tokio::test]
async fn api_v1_health_endpoint_reports_healthy() {
    let state = setup_test_state().await;
    let app = build_app(state);

    let response = app
        .oneshot(
            Request::builder()
                .uri("/api/v1/health")
                .body(Body::empty())
                .expect("build request"),
        )
        .await
        .expect("execute request");

    assert_eq!(response.status(), StatusCode::OK);

    let json = response_json(response.into_body()).await;
    assert_eq!(json["success"], true);
    assert_eq!(json["message"], "Service is healthy");
    assert_eq!(json["data"]["status"], "healthy");
    assert_eq!(json["data"]["database"], "up");
    assert_eq!(json["data"]["redis"], "up");
}

#[tokio::test]
async fn openapi_spec_is_served_and_contains_health_path() {
    let state = setup_test_state().await;
    let app = build_app(state);

    let response = app
        .oneshot(
            Request::builder()
                .uri("/api-docs/openapi.json")
                .body(Body::empty())
                .expect("build request"),
        )
        .await
        .expect("execute request");

    assert_eq!(response.status(), StatusCode::OK);

    let json = response_json(response.into_body()).await;
    assert_eq!(json["info"]["title"], "Dekat.in API");
    assert!(
        json["paths"]["/api/v1/health"].is_object(),
        "expected /api/v1/health in OpenAPI paths"
    );
}

#[tokio::test]
async fn migrations_seed_default_roles_and_vendor_categories() {
    let state = setup_test_state().await;

    let roles: Vec<(String,)> = sqlx::query_as("SELECT name FROM roles ORDER BY name")
        .fetch_all(&state.db)
        .await
        .expect("query seeded roles");
    let role_names: Vec<&str> = roles.iter().map(|r| r.0.as_str()).collect();
    assert_eq!(role_names, vec!["ADMIN", "CUSTOMER", "VENDOR"]);

    let (category_count,): (i64,) = sqlx::query_as("SELECT COUNT(*) FROM vendor_categories")
        .fetch_one(&state.db)
        .await
        .expect("count seeded categories");
    assert!(category_count >= 8);
}

#[tokio::test]
async fn dev_cors_allows_arbitrary_localhost_ports_for_flutter_web() {
    let state = setup_test_state().await;
    let app = build_app(state);

    let response = app
        .oneshot(
            Request::builder()
                .method("OPTIONS")
                .uri("/api/v1/auth/register")
                .header("origin", "http://localhost:54321")
                .header("access-control-request-method", "POST")
                .header("access-control-request-headers", "content-type")
                .body(Body::empty())
                .expect("build preflight request"),
        )
        .await
        .expect("execute preflight request");

    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(
        response
            .headers()
            .get("access-control-allow-origin")
            .and_then(|v| v.to_str().ok()),
        Some("http://localhost:54321")
    );
}

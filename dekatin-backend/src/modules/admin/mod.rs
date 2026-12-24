pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{delete, get, patch};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/admin`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/overview", get(handler::get_overview))
        .route("/vendors", get(handler::list_vendors))
        .route(
            "/vendors/{id}/verification",
            patch(handler::update_vendor_verification),
        )
        .route("/users", get(handler::list_users))
        .route("/users/{id}/status", patch(handler::update_user_status))
        .route(
            "/categories",
            get(handler::list_categories).post(handler::create_category),
        )
        .route(
            "/categories/{id}",
            patch(handler::update_category).delete(handler::delete_category),
        )
        .route("/reports", get(handler::list_reports))
        .route("/reports/{id}", patch(handler::update_report))
        .route("/reviews", get(handler::list_reviews))
        .route("/reviews/{id}", delete(handler::delete_review))
}

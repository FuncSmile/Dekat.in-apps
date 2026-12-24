pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, post};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/reports`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/", post(handler::create_report))
        .route("/me", get(handler::list_my_reports))
}

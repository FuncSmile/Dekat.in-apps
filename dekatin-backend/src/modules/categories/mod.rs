pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::get;
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/categories`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/", get(handler::list_categories))
        .route("/{id}", get(handler::get_category))
}

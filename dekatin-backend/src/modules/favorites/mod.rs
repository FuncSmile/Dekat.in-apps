pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, post};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/favorites`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/", get(handler::list_favorites))
        .route(
            "/{vendor_id}",
            post(handler::add_favorite).delete(handler::remove_favorite),
        )
}

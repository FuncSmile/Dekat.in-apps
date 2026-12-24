pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, patch, post};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/notifications`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/", get(handler::list_notifications))
        .route("/{id}/read", patch(handler::mark_as_read))
        .route(
            "/device-token",
            post(handler::register_device_token).delete(handler::remove_device_token),
        )
}

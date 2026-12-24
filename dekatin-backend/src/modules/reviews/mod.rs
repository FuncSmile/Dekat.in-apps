pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::delete;
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/reviews`.
pub fn router() -> Router<AppState> {
    Router::new().route("/{id}", delete(handler::delete_review))
}

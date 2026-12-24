pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, post};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/requests`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/", post(handler::create_request))
        .route("/me", get(handler::list_my_requests))
        .route("/{id}", get(handler::get_request_detail))
        .route("/{id}/accept", post(handler::accept_request))
        .route("/{id}/reject", post(handler::reject_request))
        .route("/{id}/cancel", post(handler::cancel_request))
        .route("/{id}/complete", post(handler::complete_request))
}

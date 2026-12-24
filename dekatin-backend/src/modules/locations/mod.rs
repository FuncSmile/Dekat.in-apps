pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, post};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/locations`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/me", post(handler::update_my_location))
        .route("/nearby", get(handler::find_nearby_vendors))
        .route("/vendors/{id}", get(handler::get_vendor_location))
}

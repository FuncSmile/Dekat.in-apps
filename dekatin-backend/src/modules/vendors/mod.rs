pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, patch, post};
use axum::Router;

use crate::modules::reviews::handler as reviews_handler;
use crate::modules::schedules::handler as schedules_handler;
use crate::state::AppState;

/// Build router for `/api/v1/vendors`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/", post(handler::create_vendor))
        .route(
            "/me",
            get(handler::get_my_vendor).patch(handler::update_my_vendor),
        )
        .route("/me/avatar", post(handler::upload_vendor_avatar))
        .route("/me/start", post(handler::start_selling))
        .route("/me/pause", post(handler::pause_selling))
        .route("/me/stop", post(handler::stop_selling))
        .route("/me/sessions", get(handler::list_my_sessions))
        .route(
            "/me/schedules",
            get(schedules_handler::list_my_schedules).post(schedules_handler::create_schedule),
        )
        .route(
            "/me/schedules/{id}",
            patch(schedules_handler::update_schedule).delete(schedules_handler::delete_schedule),
        )
        .route("/{id}", get(handler::get_vendor_detail))
        .route(
            "/{id}/reviews",
            get(reviews_handler::list_vendor_reviews).post(reviews_handler::create_review),
        )
}

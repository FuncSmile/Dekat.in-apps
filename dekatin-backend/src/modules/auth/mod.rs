pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, post};
use axum::Router;

use crate::state::AppState;

/// Build router for `/api/v1/auth`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/register", post(handler::register))
        .route("/login", post(handler::login))
        .route("/refresh", post(handler::refresh))
        .route("/logout", post(handler::logout))
        .route("/me", get(handler::me))
        .route("/forgot-password", post(handler::forgot_password))
        .route("/reset-password", post(handler::reset_password))
}

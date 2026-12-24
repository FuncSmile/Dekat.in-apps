pub mod dto;
pub mod handler;
pub mod model;
pub mod repository;
pub mod service;

use axum::routing::{get, post};
use axum::Router;

use crate::modules::roles::handler::{activate_my_role, get_my_roles};
use crate::state::AppState;

/// Build router for `/api/v1/users`.
pub fn router() -> Router<AppState> {
    Router::new()
        .route("/me", get(handler::get_me).patch(handler::update_me))
        .route("/me/avatar", post(handler::upload_avatar))
        .route("/me/roles", get(get_my_roles).post(activate_my_role))
}

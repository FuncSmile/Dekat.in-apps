use std::sync::Arc;

use redis::aio::ConnectionManager;
use sqlx::PgPool;

use crate::config::Config;
use crate::infrastructure::firebase::FirebaseClientConfig;
use crate::infrastructure::otp::{build_otp_sender, OtpChannel};
use crate::websocket::connection::WsHub;

/// Shared application state injected into Axum handlers.
#[derive(Clone)]
pub struct AppState {
    pub config: Arc<Config>,
    pub db: PgPool,
    pub redis: ConnectionManager,
    pub firebase: FirebaseClientConfig,
    pub otp_sender: Arc<dyn OtpChannel>,
    pub ws_hub: Arc<WsHub>,
}

impl AppState {
    pub fn new(config: Config, db: PgPool, redis: ConnectionManager) -> Self {
        let firebase = FirebaseClientConfig::from_config(&config);
        let otp_sender = build_otp_sender(&config);
        let ws_hub = Arc::new(WsHub::new(config.allow_unverified_vendors_in_discovery));
        Self {
            config: Arc::new(config),
            db,
            redis,
            firebase,
            otp_sender,
            ws_hub,
        }
    }
}

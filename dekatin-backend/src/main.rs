use anyhow::Context;
use tokio::net::TcpListener;
use tokio::signal;

use dekatin_backend::config::Config;
use dekatin_backend::infrastructure::{database, redis};
use dekatin_backend::state::AppState;
use dekatin_backend::{build_app, init_tracing, websocket, workers};

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    match dotenvy::dotenv() {
        Ok(_) => {}
        Err(dotenvy::Error::Io(err)) if err.kind() == std::io::ErrorKind::NotFound => {}
        Err(err) => {
            anyhow::bail!(
                "failed to load .env file: {err} (hint: wrap values containing spaces in double quotes)"
            );
        }
    }

    let config = Config::from_env().context("failed to load and validate configuration")?;
    init_tracing(&config);

    tracing::info!(
        env = config.app_env.as_str(),
        version = env!("CARGO_PKG_VERSION"),
        otp_provider = %config.otp_provider,
        "starting Dekat.in backend"
    );

    let db_pool = database::create_pool(&config)
        .await
        .context("failed to connect to PostgreSQL")?;
    tracing::info!("connected to PostgreSQL");

    database::run_migrations(&db_pool)
        .await
        .context("failed to run database migrations")?;
    tracing::info!("database migrations applied successfully");

    dekatin_backend::modules::admin::service::ensure_seed_admin(&db_pool, &config)
        .await
        .context("failed to ensure seed admin account")?;

    let redis_manager = redis::create_connection_manager(&config)
        .await
        .context("failed to connect to Redis")?;
    tracing::info!("connected to Redis");

    let addr = config.socket_addr().context("invalid bind address")?;
    let redis_url = config.redis_url.clone();
    let state = AppState::new(config, db_pool, redis_manager);

    let pubsub_handle = websocket::spawn_redis_pubsub_listener(redis_url, state.ws_hub.clone());
    let expiration_handle = workers::request_expiration::spawn_expiration_worker(state.clone());
    let app = build_app(state);

    let listener = TcpListener::bind(addr)
        .await
        .with_context(|| format!("failed to bind TCP listener on {addr}"))?;

    tracing::info!(address = %addr, docs = format!("http://{addr}/docs"), "HTTP server listening");

    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await
        .context("HTTP server exited with error")?;

    pubsub_handle.abort();
    expiration_handle.abort();
    tracing::info!("server shut down gracefully");
    Ok(())
}

async fn shutdown_signal() {
    let ctrl_c = async {
        if let Err(err) = signal::ctrl_c().await {
            tracing::error!(error = %err, "failed to install Ctrl+C handler");
        }
    };

    #[cfg(unix)]
    let terminate = async {
        match signal::unix::signal(signal::unix::SignalKind::terminate()) {
            Ok(mut sig) => {
                sig.recv().await;
            }
            Err(err) => {
                tracing::error!(error = %err, "failed to install SIGTERM handler");
                std::future::pending::<()>().await;
            }
        }
    };

    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        _ = ctrl_c => tracing::info!("received Ctrl+C signal"),
        _ = terminate => tracing::info!("received SIGTERM signal"),
    }
}

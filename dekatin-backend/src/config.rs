use std::env;
use std::net::SocketAddr;
use std::str::FromStr;

use thiserror::Error;

const DEFAULT_INSECURE_SECRET: &str = "change_me";
const MIN_PRODUCTION_SECRET_LEN: usize = 32;

/// Application runtime environment.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AppEnv {
    Development,
    Staging,
    Production,
}

impl AppEnv {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Development => "development",
            Self::Staging => "staging",
            Self::Production => "production",
        }
    }

    pub fn is_production(&self) -> bool {
        matches!(self, Self::Production)
    }
}

impl FromStr for AppEnv {
    type Err = ConfigError;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s.trim().to_ascii_lowercase().as_str() {
            "development" | "dev" => Ok(Self::Development),
            "staging" => Ok(Self::Staging),
            "production" | "prod" => Ok(Self::Production),
            other => Err(ConfigError::InvalidValue {
                key: "APP_ENV",
                reason: format!(
                    "unsupported value '{other}' (expected development|staging|production)"
                ),
            }),
        }
    }
}

#[derive(Debug, Error)]
pub enum ConfigError {
    #[error("missing required environment variable: {0}")]
    MissingVar(&'static str),

    #[error("invalid configuration value for {key}: {reason}")]
    InvalidValue { key: &'static str, reason: String },
}

/// Centralized application configuration loaded from environment variables.
#[derive(Debug, Clone)]
pub struct Config {
    pub app_env: AppEnv,
    pub app_host: String,
    pub app_port: u16,

    pub database_url: String,
    pub redis_url: String,

    pub jwt_access_secret: String,
    pub jwt_refresh_secret: String,
    pub access_token_expires_in: u64,
    pub refresh_token_expires_in: u64,

    pub fcm_project_id: Option<String>,
    pub fcm_service_account_path: Option<String>,

    pub location_stale_seconds: u64,
    pub location_expired_seconds: u64,
    pub wait_request_expires_minutes: u64,

    pub cors_allowed_origins: Vec<String>,

    pub upload_dir: String,
    pub auth_rate_limit_max_requests: u64,
    pub auth_rate_limit_window_seconds: u64,

    pub allow_unverified_vendors_in_discovery: bool,
    pub location_rate_limit_max_requests: u64,
    pub location_rate_limit_window_seconds: u64,

    pub wait_request_rate_limit_max_requests: u64,
    pub wait_request_rate_limit_window_seconds: u64,
    pub expiration_worker_interval_seconds: u64,

    pub admin_seed_email: Option<String>,
    pub admin_seed_password: Option<String>,
    pub admin_seed_name: String,

    pub mobile_latest_version: String,
    pub mobile_min_supported_version: String,
    pub mobile_force_update: bool,
    pub mobile_update_url_android: String,
    pub mobile_update_url_ios: String,
    pub mobile_release_notes: String,

    pub releases_dir: String,
    pub app_public_base_url: Option<String>,

    pub otp_provider: String,
    pub fonnte_api_url: String,
    pub fonnte_api_token: Option<String>,
    pub password_reset_otp_ttl_seconds: u64,
    pub password_reset_max_attempts: i32,
    pub password_reset_cooldown_seconds: u64,
    pub password_reset_rate_limit_max_requests: u64,
    pub password_reset_rate_limit_window_seconds: u64,
    pub password_reset_verify_rate_limit_max_requests: u64,
    pub password_reset_verify_rate_limit_window_seconds: u64,
}

impl Config {
    /// Load configuration from process environment variables and validate all invariants.
    pub fn from_env() -> Result<Self, ConfigError> {
        let app_env = env::var("APP_ENV")
            .unwrap_or_else(|_| "development".to_string())
            .parse::<AppEnv>()?;

        let app_host = env::var("APP_HOST").unwrap_or_else(|_| "0.0.0.0".to_string());
        let app_port = parse_u64_var("APP_PORT", Some(8080))?
            .try_into()
            .map_err(|_| ConfigError::InvalidValue {
                key: "APP_PORT",
                reason: "port must be between 1 and 65535".to_string(),
            })?;

        let database_url = required_var("DATABASE_URL")?;
        let redis_url = required_var("REDIS_URL")?;

        let jwt_access_secret = required_var("JWT_ACCESS_SECRET")?;
        let jwt_refresh_secret = required_var("JWT_REFRESH_SECRET")?;

        let access_token_expires_in = parse_u64_var("ACCESS_TOKEN_EXPIRES_IN", Some(900))?;
        let refresh_token_expires_in = parse_u64_var("REFRESH_TOKEN_EXPIRES_IN", Some(604_800))?;

        let fcm_project_id = optional_non_empty_var("FCM_PROJECT_ID");
        let fcm_service_account_path = optional_non_empty_var("FCM_SERVICE_ACCOUNT_PATH");

        let location_stale_seconds = parse_u64_var("LOCATION_STALE_SECONDS", Some(60))?;
        let location_expired_seconds = parse_u64_var("LOCATION_EXPIRED_SECONDS", Some(120))?;
        let wait_request_expires_minutes = parse_u64_var("WAIT_REQUEST_EXPIRES_MINUTES", Some(10))?;

        let cors_allowed_origins = env::var("CORS_ALLOWED_ORIGINS")
            .unwrap_or_else(|_| "http://localhost:3000".to_string())
            .split(',')
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(ToOwned::to_owned)
            .collect();

        let upload_dir = env::var("UPLOAD_DIR")
            .ok()
            .map(|s| s.trim().to_string())
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| "./uploads".to_string());
        let auth_rate_limit_max_requests = parse_u64_var("AUTH_RATE_LIMIT_MAX_REQUESTS", Some(20))?;
        let auth_rate_limit_window_seconds =
            parse_u64_var("AUTH_RATE_LIMIT_WINDOW_SECONDS", Some(60))?;

        let allow_unverified_vendors_in_discovery =
            parse_bool_var("ALLOW_UNVERIFIED_VENDORS_IN_DISCOVERY", false)?;
        let location_rate_limit_max_requests =
            parse_u64_var("LOCATION_RATE_LIMIT_MAX_REQUESTS", Some(30))?;
        let location_rate_limit_window_seconds =
            parse_u64_var("LOCATION_RATE_LIMIT_WINDOW_SECONDS", Some(60))?;

        let wait_request_rate_limit_max_requests =
            parse_u64_var("WAIT_REQUEST_RATE_LIMIT_MAX_REQUESTS", Some(10))?;
        let wait_request_rate_limit_window_seconds =
            parse_u64_var("WAIT_REQUEST_RATE_LIMIT_WINDOW_SECONDS", Some(600))?;
        let expiration_worker_interval_seconds =
            parse_u64_var("EXPIRATION_WORKER_INTERVAL_SECONDS", Some(15))?;

        let admin_seed_email = optional_non_empty_var("ADMIN_SEED_EMAIL");
        let admin_seed_password = optional_non_empty_var("ADMIN_SEED_PASSWORD");
        let admin_seed_name = optional_non_empty_var("ADMIN_SEED_NAME")
            .unwrap_or_else(|| "Super Admin Dekat.in".to_string());

        let mobile_latest_version =
            optional_non_empty_var("MOBILE_LATEST_VERSION").unwrap_or_else(|| "1.0.0".to_string());
        let mobile_min_supported_version = optional_non_empty_var("MOBILE_MIN_SUPPORTED_VERSION")
            .unwrap_or_else(|| "1.0.0".to_string());
        let mobile_force_update = parse_bool_var("MOBILE_FORCE_UPDATE", false)?;
        let mobile_update_url_android =
            optional_non_empty_var("MOBILE_UPDATE_URL_ANDROID").unwrap_or_default();
        let mobile_update_url_ios =
            optional_non_empty_var("MOBILE_UPDATE_URL_IOS").unwrap_or_default();
        let mobile_release_notes =
            optional_non_empty_var("MOBILE_RELEASE_NOTES").unwrap_or_else(|| {
                "Perbaikan performa dan pembaruan tampilan terbaru Dekat.in.".to_string()
            });

        let releases_dir =
            optional_non_empty_var("RELEASES_DIR").unwrap_or_else(|| "./releases".to_string());
        let app_public_base_url = optional_non_empty_var("APP_PUBLIC_BASE_URL")
            .map(|u| u.trim_end_matches('/').to_string());

        let otp_provider = optional_non_empty_var("OTP_PROVIDER")
            .unwrap_or_else(|| "log".to_string())
            .to_ascii_lowercase();
        let fonnte_api_url = optional_non_empty_var("FONNTE_API_URL")
            .unwrap_or_else(|| "https://api.fonnte.com/send".to_string());
        let fonnte_api_token = optional_non_empty_var("FONNTE_API_TOKEN");
        let password_reset_otp_ttl_seconds =
            parse_u64_var("PASSWORD_RESET_OTP_TTL_SECONDS", Some(60))?;
        let password_reset_max_attempts = parse_u64_var("PASSWORD_RESET_MAX_ATTEMPTS", Some(5))?
            .try_into()
            .map_err(|_| ConfigError::InvalidValue {
                key: "PASSWORD_RESET_MAX_ATTEMPTS",
                reason: "must be between 1 and i32::MAX".to_string(),
            })?;
        let password_reset_cooldown_seconds =
            parse_u64_var("PASSWORD_RESET_COOLDOWN_SECONDS", Some(60))?;
        let password_reset_rate_limit_max_requests =
            parse_u64_var("PASSWORD_RESET_RATE_LIMIT_MAX_REQUESTS", Some(5))?;
        let password_reset_rate_limit_window_seconds =
            parse_u64_var("PASSWORD_RESET_RATE_LIMIT_WINDOW_SECONDS", Some(900))?;
        let password_reset_verify_rate_limit_max_requests =
            parse_u64_var("PASSWORD_RESET_VERIFY_RATE_LIMIT_MAX_REQUESTS", Some(10))?;
        let password_reset_verify_rate_limit_window_seconds =
            parse_u64_var("PASSWORD_RESET_VERIFY_RATE_LIMIT_WINDOW_SECONDS", Some(900))?;

        let config = Self {
            app_env,
            app_host,
            app_port,
            database_url,
            redis_url,
            jwt_access_secret,
            jwt_refresh_secret,
            access_token_expires_in,
            refresh_token_expires_in,
            fcm_project_id,
            fcm_service_account_path,
            location_stale_seconds,
            location_expired_seconds,
            wait_request_expires_minutes,
            cors_allowed_origins,
            upload_dir,
            auth_rate_limit_max_requests,
            auth_rate_limit_window_seconds,
            allow_unverified_vendors_in_discovery,
            location_rate_limit_max_requests,
            location_rate_limit_window_seconds,
            wait_request_rate_limit_max_requests,
            wait_request_rate_limit_window_seconds,
            expiration_worker_interval_seconds,
            admin_seed_email,
            admin_seed_password,
            admin_seed_name,
            mobile_latest_version,
            mobile_min_supported_version,
            mobile_force_update,
            mobile_update_url_android,
            mobile_update_url_ios,
            mobile_release_notes,
            releases_dir,
            app_public_base_url,
            otp_provider,
            fonnte_api_url,
            fonnte_api_token,
            password_reset_otp_ttl_seconds,
            password_reset_max_attempts,
            password_reset_cooldown_seconds,
            password_reset_rate_limit_max_requests,
            password_reset_rate_limit_window_seconds,
            password_reset_verify_rate_limit_max_requests,
            password_reset_verify_rate_limit_window_seconds,
        };

        config.validate()?;
        Ok(config)
    }

    /// Validate business and security invariants on configuration values.
    pub fn validate(&self) -> Result<(), ConfigError> {
        if self.app_port == 0 {
            return Err(ConfigError::InvalidValue {
                key: "APP_PORT",
                reason: "port must be greater than 0".to_string(),
            });
        }

        if !self.database_url.starts_with("postgres://")
            && !self.database_url.starts_with("postgresql://")
        {
            return Err(ConfigError::InvalidValue {
                key: "DATABASE_URL",
                reason: "must start with postgres:// or postgresql://".to_string(),
            });
        }

        if !self.redis_url.starts_with("redis://") && !self.redis_url.starts_with("rediss://") {
            return Err(ConfigError::InvalidValue {
                key: "REDIS_URL",
                reason: "must start with redis:// or rediss://".to_string(),
            });
        }

        if self.access_token_expires_in == 0 {
            return Err(ConfigError::InvalidValue {
                key: "ACCESS_TOKEN_EXPIRES_IN",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.refresh_token_expires_in <= self.access_token_expires_in {
            return Err(ConfigError::InvalidValue {
                key: "REFRESH_TOKEN_EXPIRES_IN",
                reason: "must be greater than ACCESS_TOKEN_EXPIRES_IN".to_string(),
            });
        }

        if self.location_stale_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "LOCATION_STALE_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.location_expired_seconds <= self.location_stale_seconds {
            return Err(ConfigError::InvalidValue {
                key: "LOCATION_EXPIRED_SECONDS",
                reason: "must be greater than LOCATION_STALE_SECONDS".to_string(),
            });
        }

        if self.wait_request_expires_minutes == 0 {
            return Err(ConfigError::InvalidValue {
                key: "WAIT_REQUEST_EXPIRES_MINUTES",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.auth_rate_limit_max_requests == 0 {
            return Err(ConfigError::InvalidValue {
                key: "AUTH_RATE_LIMIT_MAX_REQUESTS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.auth_rate_limit_window_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "AUTH_RATE_LIMIT_WINDOW_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.location_rate_limit_max_requests == 0 {
            return Err(ConfigError::InvalidValue {
                key: "LOCATION_RATE_LIMIT_MAX_REQUESTS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.location_rate_limit_window_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "LOCATION_RATE_LIMIT_WINDOW_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.wait_request_rate_limit_max_requests == 0 {
            return Err(ConfigError::InvalidValue {
                key: "WAIT_REQUEST_RATE_LIMIT_MAX_REQUESTS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.wait_request_rate_limit_window_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "WAIT_REQUEST_RATE_LIMIT_WINDOW_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.expiration_worker_interval_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "EXPIRATION_WORKER_INTERVAL_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.otp_provider != "log" && self.otp_provider != "fonnte" {
            return Err(ConfigError::InvalidValue {
                key: "OTP_PROVIDER",
                reason: "unsupported value (expected log|fonnte)".to_string(),
            });
        }

        if self.otp_provider == "fonnte"
            && self
                .fonnte_api_token
                .as_deref()
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .is_none()
        {
            return Err(ConfigError::InvalidValue {
                key: "FONNTE_API_TOKEN",
                reason: "must be set when OTP_PROVIDER=fonnte".to_string(),
            });
        }

        if self.password_reset_otp_ttl_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "PASSWORD_RESET_OTP_TTL_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.password_reset_max_attempts <= 0 {
            return Err(ConfigError::InvalidValue {
                key: "PASSWORD_RESET_MAX_ATTEMPTS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.password_reset_cooldown_seconds == 0 {
            return Err(ConfigError::InvalidValue {
                key: "PASSWORD_RESET_COOLDOWN_SECONDS",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.password_reset_rate_limit_max_requests == 0
            || self.password_reset_rate_limit_window_seconds == 0
            || self.password_reset_verify_rate_limit_max_requests == 0
            || self.password_reset_verify_rate_limit_window_seconds == 0
        {
            return Err(ConfigError::InvalidValue {
                key: "PASSWORD_RESET_RATE_LIMIT_*",
                reason: "must be greater than 0".to_string(),
            });
        }

        if self.app_env.is_production() {
            validate_production_secret("JWT_ACCESS_SECRET", &self.jwt_access_secret)?;
            validate_production_secret("JWT_REFRESH_SECRET", &self.jwt_refresh_secret)?;
            if self.jwt_access_secret == self.jwt_refresh_secret {
                return Err(ConfigError::InvalidValue {
                    key: "JWT_REFRESH_SECRET",
                    reason: "must differ from JWT_ACCESS_SECRET in production".to_string(),
                });
            }
        }

        Ok(())
    }

    /// Resolve configured host and port into a socket address.
    pub fn socket_addr(&self) -> Result<SocketAddr, ConfigError> {
        let addr_str = format!("{}:{}", self.app_host, self.app_port);
        addr_str
            .parse::<SocketAddr>()
            .map_err(|err| ConfigError::InvalidValue {
                key: "APP_HOST/APP_PORT",
                reason: format!("invalid socket address '{addr_str}': {err}"),
            })
    }
}

fn required_var(key: &'static str) -> Result<String, ConfigError> {
    let val = env::var(key).map_err(|_| ConfigError::MissingVar(key))?;
    let trimmed = val.trim().to_string();
    if trimmed.is_empty() {
        return Err(ConfigError::MissingVar(key));
    }
    Ok(trimmed)
}

fn optional_non_empty_var(key: &str) -> Option<String> {
    env::var(key)
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
}

fn parse_u64_var(key: &'static str, default: Option<u64>) -> Result<u64, ConfigError> {
    match env::var(key) {
        Ok(raw) => raw
            .trim()
            .parse::<u64>()
            .map_err(|_| ConfigError::InvalidValue {
                key,
                reason: format!("expected positive integer, got '{raw}'"),
            }),
        Err(_) => default.ok_or(ConfigError::MissingVar(key)),
    }
}

fn parse_bool_var(key: &'static str, default: bool) -> Result<bool, ConfigError> {
    match env::var(key) {
        Ok(raw) => match raw.trim().to_ascii_lowercase().as_str() {
            "true" | "1" | "yes" => Ok(true),
            "false" | "0" | "no" => Ok(false),
            other => Err(ConfigError::InvalidValue {
                key,
                reason: format!("expected boolean, got '{other}'"),
            }),
        },
        Err(_) => Ok(default),
    }
}

fn validate_production_secret(key: &'static str, secret: &str) -> Result<(), ConfigError> {
    if secret == DEFAULT_INSECURE_SECRET || secret.len() < MIN_PRODUCTION_SECRET_LEN {
        return Err(ConfigError::InvalidValue {
            key,
            reason: format!(
                "must not be '{DEFAULT_INSECURE_SECRET}' and must be at least {MIN_PRODUCTION_SECRET_LEN} characters in production"
            ),
        });
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn valid_config() -> Config {
        Config {
            app_env: AppEnv::Development,
            app_host: "0.0.0.0".to_string(),
            app_port: 8080,
            database_url: "postgres://postgres:password@localhost:5433/dekatin".to_string(),
            redis_url: "redis://localhost:6380".to_string(),
            jwt_access_secret: "dev_access_secret".to_string(),
            jwt_refresh_secret: "dev_refresh_secret".to_string(),
            access_token_expires_in: 900,
            refresh_token_expires_in: 604_800,
            fcm_project_id: None,
            fcm_service_account_path: None,
            location_stale_seconds: 60,
            location_expired_seconds: 120,
            wait_request_expires_minutes: 10,
            cors_allowed_origins: vec!["http://localhost:3000".to_string()],
            upload_dir: "./uploads".to_string(),
            auth_rate_limit_max_requests: 20,
            auth_rate_limit_window_seconds: 60,
            allow_unverified_vendors_in_discovery: false,
            location_rate_limit_max_requests: 30,
            location_rate_limit_window_seconds: 60,
            wait_request_rate_limit_max_requests: 10,
            wait_request_rate_limit_window_seconds: 600,
            expiration_worker_interval_seconds: 15,
            admin_seed_email: None,
            admin_seed_password: None,
            admin_seed_name: "Super Admin Dekat.in".to_string(),
            mobile_latest_version: "1.0.0".to_string(),
            mobile_min_supported_version: "1.0.0".to_string(),
            mobile_force_update: false,
            mobile_update_url_android: String::new(),
            mobile_update_url_ios: String::new(),
            mobile_release_notes: "Perbaikan performa dan pembaruan tampilan terbaru Dekat.in."
                .to_string(),
            releases_dir: "./releases".to_string(),
            app_public_base_url: None,
            otp_provider: "log".to_string(),
            fonnte_api_url: "https://api.fonnte.com/send".to_string(),
            fonnte_api_token: None,
            password_reset_otp_ttl_seconds: 60,
            password_reset_max_attempts: 5,
            password_reset_cooldown_seconds: 60,
            password_reset_rate_limit_max_requests: 5,
            password_reset_rate_limit_window_seconds: 900,
            password_reset_verify_rate_limit_max_requests: 10,
            password_reset_verify_rate_limit_window_seconds: 900,
        }
    }

    #[test]
    fn otp_fonnte_requires_token_and_rejects_invalid_provider() {
        let mut cfg = valid_config();
        assert_eq!(cfg.password_reset_otp_ttl_seconds, 60);
        cfg.otp_provider = "fonnte".to_string();
        assert!(cfg.validate().is_err());

        cfg.fonnte_api_token = Some("dummy_token".to_string());
        assert!(cfg.validate().is_ok());

        cfg.otp_provider = "unknown".to_string();
        assert!(cfg.validate().is_err());
    }

    #[test]
    fn mobile_version_defaults_are_valid() {
        let cfg = valid_config();
        assert_eq!(cfg.mobile_latest_version, "1.0.0");
        assert_eq!(cfg.mobile_min_supported_version, "1.0.0");
        assert!(!cfg.mobile_force_update);
        assert!(cfg.mobile_update_url_android.is_empty());
        assert!(cfg.mobile_update_url_ios.is_empty());
        assert!(!cfg.mobile_release_notes.is_empty());
    }

    #[test]
    fn valid_development_config_passes() {
        assert!(valid_config().validate().is_ok());
    }

    #[test]
    fn rejects_invalid_database_url_scheme() {
        let mut cfg = valid_config();
        cfg.database_url = "mysql://localhost/db".to_string();
        let err = cfg.validate().unwrap_err();
        assert!(matches!(
            err,
            ConfigError::InvalidValue {
                key: "DATABASE_URL",
                ..
            }
        ));
    }

    #[test]
    fn rejects_invalid_redis_url_scheme() {
        let mut cfg = valid_config();
        cfg.redis_url = "http://localhost:6379".to_string();
        let err = cfg.validate().unwrap_err();
        assert!(matches!(
            err,
            ConfigError::InvalidValue {
                key: "REDIS_URL",
                ..
            }
        ));
    }

    #[test]
    fn rejects_expired_less_than_or_equal_stale() {
        let mut cfg = valid_config();
        cfg.location_stale_seconds = 120;
        cfg.location_expired_seconds = 120;
        let err = cfg.validate().unwrap_err();
        assert!(matches!(
            err,
            ConfigError::InvalidValue {
                key: "LOCATION_EXPIRED_SECONDS",
                ..
            }
        ));
    }

    #[test]
    fn rejects_refresh_ttl_less_than_or_equal_access_ttl() {
        let mut cfg = valid_config();
        cfg.access_token_expires_in = 900;
        cfg.refresh_token_expires_in = 900;
        let err = cfg.validate().unwrap_err();
        assert!(matches!(
            err,
            ConfigError::InvalidValue {
                key: "REFRESH_TOKEN_EXPIRES_IN",
                ..
            }
        ));
    }

    #[test]
    fn rejects_zero_wait_request_expiration() {
        let mut cfg = valid_config();
        cfg.wait_request_expires_minutes = 0;
        assert!(cfg.validate().is_err());
    }

    #[test]
    fn production_rejects_short_or_default_secrets() {
        let mut cfg = valid_config();
        cfg.app_env = AppEnv::Production;
        cfg.jwt_access_secret = "change_me".to_string();
        cfg.jwt_refresh_secret = "another_secret_that_is_at_least_32_bytes_long".to_string();
        assert!(cfg.validate().is_err());

        cfg.jwt_access_secret = "short".to_string();
        assert!(cfg.validate().is_err());
    }

    #[test]
    fn production_rejects_identical_secrets() {
        let mut cfg = valid_config();
        cfg.app_env = AppEnv::Production;
        let secret = "a_very_secure_production_secret_with_enough_length".to_string();
        cfg.jwt_access_secret = secret.clone();
        cfg.jwt_refresh_secret = secret;
        assert!(cfg.validate().is_err());
    }

    #[test]
    fn production_accepts_strong_distinct_secrets() {
        let mut cfg = valid_config();
        cfg.app_env = AppEnv::Production;
        cfg.jwt_access_secret = "a_very_secure_access_secret_with_enough_length_123".to_string();
        cfg.jwt_refresh_secret = "a_very_secure_refresh_secret_with_enough_length_456".to_string();
        assert!(cfg.validate().is_ok());
    }

    #[test]
    fn app_env_parsing() {
        assert_eq!(
            "development".parse::<AppEnv>().unwrap(),
            AppEnv::Development
        );
        assert_eq!("staging".parse::<AppEnv>().unwrap(), AppEnv::Staging);
        assert_eq!("production".parse::<AppEnv>().unwrap(), AppEnv::Production);
        assert!("unknown".parse::<AppEnv>().is_err());
    }

    #[test]
    fn rejects_zero_rate_limit_settings() {
        let mut cfg = valid_config();
        cfg.auth_rate_limit_max_requests = 0;
        assert!(cfg.validate().is_err());

        let mut cfg2 = valid_config();
        cfg2.auth_rate_limit_window_seconds = 0;
        assert!(cfg2.validate().is_err());
    }
}

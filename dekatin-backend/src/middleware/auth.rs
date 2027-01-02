use axum::extract::FromRequestParts;
use axum::http::header::AUTHORIZATION;
use axum::http::request::Parts;
use chrono::{DateTime, Duration, Utc};
use jsonwebtoken::{decode, encode, Algorithm, DecodingKey, EncodingKey, Header, Validation};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use uuid::Uuid;

use crate::common::error::AppError;
use crate::config::Config;
use crate::modules::roles::repository as roles_repo;
use crate::modules::users::repository as users_repo;
use crate::state::AppState;

pub const TOKEN_TYPE_ACCESS: &str = "access";
pub const TOKEN_TYPE_REFRESH: &str = "refresh";

/// JWT claims payload used for both access and refresh tokens.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JwtClaims {
    pub sub: Uuid,
    pub token_type: String,
    pub jti: Uuid,
    pub iat: usize,
    pub exp: usize,
}

/// Authenticated user extracted from a valid Bearer access token.
/// Roles are always loaded fresh from the database so role changes take effect immediately.
#[derive(Debug, Clone)]
pub struct AuthUser {
    pub user_id: Uuid,
    pub roles: Vec<String>,
}

impl AuthUser {
    pub fn has_role(&self, role: &str) -> bool {
        self.roles.iter().any(|r| r.eq_ignore_ascii_case(role))
    }

    pub fn require_role(&self, role: &str) -> Result<(), AppError> {
        if self.has_role(role) {
            Ok(())
        } else {
            Err(AppError::Forbidden(format!(
                "Role '{role}' is required to access this resource"
            )))
        }
    }
}

impl FromRequestParts<AppState> for AuthUser {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let auth_header = parts
            .headers
            .get(AUTHORIZATION)
            .and_then(|value| value.to_str().ok())
            .ok_or_else(|| AppError::Unauthorized("Missing Authorization header".to_string()))?;

        let token = auth_header
            .strip_prefix("Bearer ")
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .ok_or_else(|| AppError::Unauthorized("Invalid Authorization header".to_string()))?;

        let claims = decode_access_token(token, &state.config)?;

        let user = users_repo::find_by_id(&state.db, claims.sub)
            .await
            .map_err(AppError::from)?
            .ok_or_else(|| {
                AppError::Unauthorized("User associated with token no longer exists".to_string())
            })?;

        if !user.is_active {
            return Err(AppError::Forbidden("Account is suspended".to_string()));
        }

        let roles = roles_repo::find_user_roles(&state.db, claims.sub)
            .await
            .map_err(AppError::from)?
            .into_iter()
            .map(|r| r.name)
            .collect();

        Ok(Self {
            user_id: claims.sub,
            roles,
        })
    }
}

/// Encode a signed HS256 JWT access token for a user.
pub fn encode_access_token(user_id: Uuid, config: &Config) -> Result<String, AppError> {
    let now = Utc::now();
    let expires_at = now + Duration::seconds(config.access_token_expires_in as i64);
    let claims = JwtClaims {
        sub: user_id,
        token_type: TOKEN_TYPE_ACCESS.to_string(),
        jti: Uuid::new_v4(),
        iat: now.timestamp() as usize,
        exp: expires_at.timestamp() as usize,
    };

    encode(
        &Header::new(Algorithm::HS256),
        &claims,
        &EncodingKey::from_secret(config.jwt_access_secret.as_bytes()),
    )
    .map_err(|err| AppError::internal(anyhow::anyhow!("failed to encode access token: {err}")))
}

/// Encode a signed HS256 JWT refresh token and return `(token, expires_at)`.
pub fn encode_refresh_token(
    user_id: Uuid,
    config: &Config,
) -> Result<(String, DateTime<Utc>), AppError> {
    let now = Utc::now();
    let expires_at = now + Duration::seconds(config.refresh_token_expires_in as i64);
    let claims = JwtClaims {
        sub: user_id,
        token_type: TOKEN_TYPE_REFRESH.to_string(),
        jti: Uuid::new_v4(),
        iat: now.timestamp() as usize,
        exp: expires_at.timestamp() as usize,
    };

    let token = encode(
        &Header::new(Algorithm::HS256),
        &claims,
        &EncodingKey::from_secret(config.jwt_refresh_secret.as_bytes()),
    )
    .map_err(|err| AppError::internal(anyhow::anyhow!("failed to encode refresh token: {err}")))?;

    Ok((token, expires_at))
}

/// Decode and strictly validate an access token.
pub fn decode_access_token(token: &str, config: &Config) -> Result<JwtClaims, AppError> {
    decode_token(token, &config.jwt_access_secret, TOKEN_TYPE_ACCESS)
}

/// Decode and strictly validate a refresh token.
pub fn decode_refresh_token(token: &str, config: &Config) -> Result<JwtClaims, AppError> {
    decode_token(token, &config.jwt_refresh_secret, TOKEN_TYPE_REFRESH)
}

fn decode_token(token: &str, secret: &str, expected_type: &str) -> Result<JwtClaims, AppError> {
    let mut validation = Validation::new(Algorithm::HS256);
    validation.leeway = 5;
    validation.validate_exp = true;

    let token_data = decode::<JwtClaims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()),
        &validation,
    )
    .map_err(|_| AppError::Unauthorized("Invalid or expired token".to_string()))?;

    if token_data.claims.token_type != expected_type {
        return Err(AppError::Unauthorized("Invalid token type".to_string()));
    }

    Ok(token_data.claims)
}

/// Hash a token using SHA-256 (hex encoded) before storing it in PostgreSQL.
pub fn hash_token(token: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(token.as_bytes());
    hex::encode(hasher.finalize())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::AppEnv;

    fn test_config() -> Config {
        Config {
            app_env: AppEnv::Development,
            app_host: "127.0.0.1".to_string(),
            app_port: 8080,
            database_url: "postgres://postgres:password@localhost:5433/dekatin".to_string(),
            redis_url: "redis://localhost:6380".to_string(),
            jwt_access_secret: "access_secret_for_unit_tests_32_bytes_long".to_string(),
            jwt_refresh_secret: "refresh_secret_for_unit_tests_32_bytes_long".to_string(),
            access_token_expires_in: 900,
            refresh_token_expires_in: 3600,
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
    fn access_token_roundtrip_and_type_check() {
        let cfg = test_config();
        let user_id = Uuid::new_v4();
        let token = encode_access_token(user_id, &cfg).unwrap();

        let claims = decode_access_token(&token, &cfg).unwrap();
        assert_eq!(claims.sub, user_id);
        assert_eq!(claims.token_type, TOKEN_TYPE_ACCESS);

        // Must not be accepted as a refresh token
        assert!(decode_refresh_token(&token, &cfg).is_err());
    }

    #[test]
    fn refresh_token_roundtrip_and_wrong_secret_rejection() {
        let cfg = test_config();
        let user_id = Uuid::new_v4();
        let (token, exp) = encode_refresh_token(user_id, &cfg).unwrap();
        assert!(exp > Utc::now());

        let claims = decode_refresh_token(&token, &cfg).unwrap();
        assert_eq!(claims.sub, user_id);
        assert_eq!(claims.token_type, TOKEN_TYPE_REFRESH);

        // Must not be accepted as an access token
        assert!(decode_access_token(&token, &cfg).is_err());

        let mut other_cfg = cfg;
        other_cfg.jwt_refresh_secret = "different_secret_value_for_rejection_test".to_string();
        assert!(decode_refresh_token(&token, &other_cfg).is_err());
    }

    #[test]
    fn expired_token_is_rejected() {
        let cfg = test_config();
        let now = Utc::now();
        let claims = JwtClaims {
            sub: Uuid::new_v4(),
            token_type: TOKEN_TYPE_ACCESS.to_string(),
            jti: Uuid::new_v4(),
            iat: (now - Duration::seconds(120)).timestamp() as usize,
            exp: (now - Duration::seconds(60)).timestamp() as usize,
        };
        let token = encode(
            &Header::new(Algorithm::HS256),
            &claims,
            &EncodingKey::from_secret(cfg.jwt_access_secret.as_bytes()),
        )
        .unwrap();

        assert!(decode_access_token(&token, &cfg).is_err());
    }

    #[test]
    fn hash_token_is_deterministic_sha256_hex() {
        let h1 = hash_token("sample-token");
        let h2 = hash_token("sample-token");
        let h3 = hash_token("other-token");
        assert_eq!(h1, h2);
        assert_ne!(h1, h3);
        assert_eq!(h1.len(), 64);
    }
}

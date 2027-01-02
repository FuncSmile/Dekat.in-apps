use argon2::password_hash::rand_core::OsRng;
use argon2::password_hash::{PasswordHash, PasswordHasher, PasswordVerifier, SaltString};
use argon2::{Algorithm, Argon2, Params, Version};
use chrono::{Duration, Utc};
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::infrastructure::otp::{
    constant_time_eq, generate_6_digit_otp, hash_otp, normalize_indonesian_phone, OtpMessage,
};
use crate::middleware::auth::{
    decode_refresh_token, encode_access_token, encode_refresh_token, hash_token,
};
use crate::modules::auth::dto::{
    AuthResponse, ForgotPasswordRequest, ForgotPasswordResponse, LoginRequest, LogoutRequest,
    RefreshTokenRequest, RegisterRequest, ResetPasswordRequest,
};
use crate::modules::auth::repository as auth_repo;
use crate::modules::roles::model::ROLE_CUSTOMER;
use crate::modules::roles::repository as roles_repo;
use crate::modules::users::dto::UserProfileResponse;
use crate::modules::users::model::User;
use crate::modules::users::repository as users_repo;
use crate::state::AppState;

/// Hash a plaintext password using Argon2id on a blocking thread.
pub async fn hash_password(password: String) -> Result<String, AppError> {
    tokio::task::spawn_blocking(move || {
        let salt = SaltString::generate(&mut OsRng);
        let argon2 = Argon2::new(Algorithm::Argon2id, Version::V0x13, Params::default());
        argon2
            .hash_password(password.as_bytes(), &salt)
            .map(|h| h.to_string())
            .map_err(|err| AppError::internal(anyhow::anyhow!("argon2id hashing failed: {err}")))
    })
    .await
    .map_err(|err| AppError::internal(anyhow::anyhow!("password hash task failed: {err}")))?
}

/// Verify a plaintext password against a stored Argon2id hash on a blocking thread.
pub async fn verify_password(password: String, password_hash: String) -> Result<bool, AppError> {
    tokio::task::spawn_blocking(move || {
        let parsed_hash = PasswordHash::new(&password_hash)
            .map_err(|err| AppError::internal(anyhow::anyhow!("invalid stored hash: {err}")))?;
        let argon2 = Argon2::new(Algorithm::Argon2id, Version::V0x13, Params::default());
        Ok(argon2
            .verify_password(password.as_bytes(), &parsed_hash)
            .is_ok())
    })
    .await
    .map_err(|err| AppError::internal(anyhow::anyhow!("password verify task failed: {err}")))?
}

/// Register a new user with the default `CUSTOMER` role and issue JWT tokens.
pub async fn register(state: &AppState, req: RegisterRequest) -> Result<AuthResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let name = req.name.trim().to_string();
    let email_lower = req.email.trim().to_lowercase();
    let phone_number = req
        .phone_number
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);

    if users_repo::find_by_email(&state.db, &email_lower)
        .await
        .map_err(AppError::from)?
        .is_some()
    {
        return Err(AppError::Conflict(
            "Email is already registered".to_string(),
        ));
    }

    let password_hash = hash_password(req.password).await?;

    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let user = users_repo::create(
        &mut *tx,
        &name,
        &email_lower,
        &password_hash,
        phone_number.as_deref(),
    )
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(ref db_err) if db_err.code().as_deref() == Some("23505") => {
            AppError::Conflict("Email is already registered".to_string())
        }
        other => AppError::from(other),
    })?;

    let customer_role = roles_repo::find_by_name(&mut *tx, ROLE_CUSTOMER)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| {
            AppError::internal(anyhow::anyhow!("default CUSTOMER role missing in database"))
        })?;

    roles_repo::assign_role(&mut *tx, user.id, customer_role.id)
        .await
        .map_err(AppError::from)?;

    let access_token = encode_access_token(user.id, &state.config)?;
    let (refresh_token, refresh_expires_at) = encode_refresh_token(user.id, &state.config)?;
    let refresh_hash = hash_token(&refresh_token);

    auth_repo::insert_refresh_token(&mut *tx, user.id, &refresh_hash, refresh_expires_at)
        .await
        .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    let roles = vec![ROLE_CUSTOMER.to_string()];
    Ok(AuthResponse {
        user: UserProfileResponse::from_user_and_roles(user, roles),
        access_token,
        refresh_token,
        token_type: "Bearer".to_string(),
        expires_in: state.config.access_token_expires_in,
    })
}

/// Authenticate a user using email and password, issuing a new token pair.
pub async fn login(state: &AppState, req: LoginRequest) -> Result<AuthResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let email_lower = req.email.trim().to_lowercase();
    let user = users_repo::find_by_email(&state.db, &email_lower)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::Unauthorized("Invalid email or password".to_string()))?;

    let is_valid = verify_password(req.password, user.password_hash.clone()).await?;
    if !is_valid {
        return Err(AppError::Unauthorized(
            "Invalid email or password".to_string(),
        ));
    }

    if !user.is_active {
        return Err(AppError::Forbidden("Account is suspended".to_string()));
    }

    let roles = roles_repo::find_user_roles(&state.db, user.id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(|r| r.name)
        .collect();

    let access_token = encode_access_token(user.id, &state.config)?;
    let (refresh_token, refresh_expires_at) = encode_refresh_token(user.id, &state.config)?;
    let refresh_hash = hash_token(&refresh_token);

    auth_repo::insert_refresh_token(&state.db, user.id, &refresh_hash, refresh_expires_at)
        .await
        .map_err(AppError::from)?;

    Ok(AuthResponse {
        user: UserProfileResponse::from_user_and_roles(user, roles),
        access_token,
        refresh_token,
        token_type: "Bearer".to_string(),
        expires_in: state.config.access_token_expires_in,
    })
}

/// Rotate a valid, non-revoked refresh token and issue a fresh token pair.
pub async fn refresh(state: &AppState, req: RefreshTokenRequest) -> Result<AuthResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let claims = decode_refresh_token(&req.refresh_token, &state.config)?;
    let token_hash = hash_token(&req.refresh_token);

    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let record = auth_repo::find_refresh_token_for_update(&mut *tx, &token_hash)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::Unauthorized("Invalid or revoked refresh token".to_string()))?;

    if record.revoked_at.is_some()
        || record.expires_at <= Utc::now()
        || record.user_id != claims.sub
    {
        return Err(AppError::Unauthorized(
            "Invalid or expired refresh token".to_string(),
        ));
    }

    auth_repo::revoke_refresh_token_by_id(&mut *tx, record.id)
        .await
        .map_err(AppError::from)?;

    let user = users_repo::find_by_id(&mut *tx, claims.sub)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::Unauthorized("User no longer exists".to_string()))?;

    if !user.is_active {
        return Err(AppError::Forbidden("Account is suspended".to_string()));
    }

    let roles = roles_repo::find_user_roles(&mut *tx, user.id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(|r| r.name)
        .collect();

    let access_token = encode_access_token(user.id, &state.config)?;
    let (new_refresh_token, new_refresh_expires_at) = encode_refresh_token(user.id, &state.config)?;
    let new_refresh_hash = hash_token(&new_refresh_token);

    auth_repo::insert_refresh_token(&mut *tx, user.id, &new_refresh_hash, new_refresh_expires_at)
        .await
        .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    Ok(AuthResponse {
        user: UserProfileResponse::from_user_and_roles(user, roles),
        access_token,
        refresh_token: new_refresh_token,
        token_type: "Bearer".to_string(),
        expires_in: state.config.access_token_expires_in,
    })
}

/// Revoke either a specific refresh token or all active refresh tokens for the user.
pub async fn logout(
    state: &AppState,
    user_id: Uuid,
    req: Option<LogoutRequest>,
) -> Result<(), AppError> {
    if let Some(refresh_token) = req
        .and_then(|r| r.refresh_token)
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
    {
        let token_hash = hash_token(&refresh_token);
        auth_repo::revoke_refresh_token_by_hash_for_user(&state.db, user_id, &token_hash)
            .await
            .map_err(AppError::from)?;
    } else {
        auth_repo::revoke_all_user_refresh_tokens(&state.db, user_id)
            .await
            .map_err(AppError::from)?;
    }

    Ok(())
}

/// Normalize an identifier (email or Indonesian WhatsApp number) into a stable key for rate limiting.
pub fn normalize_reset_identifier_key(raw: &str) -> String {
    let trimmed = raw.trim();
    let canonical = if trimmed.contains('@') {
        trimmed.to_lowercase()
    } else {
        normalize_indonesian_phone(trimmed).unwrap_or_else(|| trimmed.to_lowercase())
    };
    hash_token(&format!("reset_id:{canonical}"))
}

async fn find_user_by_identifier<'e, E>(
    executor: E,
    raw_identifier: &str,
) -> Result<Option<User>, AppError>
where
    E: sqlx::PgExecutor<'e>,
{
    let trimmed = raw_identifier.trim();
    if trimmed.contains('@') {
        users_repo::find_by_email(executor, &trimmed.to_lowercase())
            .await
            .map_err(AppError::from)
    } else if let Some(phone) = normalize_indonesian_phone(trimmed) {
        users_repo::find_by_normalized_phone(executor, &phone)
            .await
            .map_err(AppError::from)
    } else {
        Ok(None)
    }
}

/// Initiate password reset by sending a 1-minute WhatsApp OTP to the account's registered number.
/// Always returns a generic response to prevent account enumeration.
pub async fn forgot_password(
    state: &AppState,
    req: ForgotPasswordRequest,
) -> Result<ForgotPasswordResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let response = ForgotPasswordResponse {
        expires_in_seconds: state.config.password_reset_otp_ttl_seconds,
        cooldown_seconds: state.config.password_reset_cooldown_seconds,
    };

    let Some(user) = find_user_by_identifier(&state.db, &req.identifier).await? else {
        return Ok(response);
    };

    if !user.is_active {
        return Ok(response);
    }

    let Some(recipient) = user
        .phone_number
        .as_deref()
        .and_then(normalize_indonesian_phone)
    else {
        tracing::warn!(user_id = %user.id, "password reset requested but user has no valid WhatsApp number");
        return Ok(response);
    };

    let code = generate_6_digit_otp();
    let code_hash = hash_otp(&state.config.jwt_access_secret, user.id, &code);
    let expires_at =
        Utc::now() + Duration::seconds(state.config.password_reset_otp_ttl_seconds as i64);

    let mut tx = state.db.begin().await.map_err(AppError::from)?;
    auth_repo::invalidate_active_password_reset_tokens(&mut *tx, user.id)
        .await
        .map_err(AppError::from)?;
    auth_repo::insert_password_reset_token(
        &mut *tx,
        user.id,
        &code_hash,
        state.config.password_reset_max_attempts,
        expires_at,
    )
    .await
    .map_err(AppError::from)?;
    tx.commit().await.map_err(AppError::from)?;

    let message = OtpMessage {
        recipient,
        code,
        ttl_seconds: state.config.password_reset_otp_ttl_seconds,
        user_name: user.name,
    };
    if let Err(err) = state.otp_sender.send_otp(&message).await {
        tracing::error!(user_id = %user.id, error = %err, "failed to dispatch password reset OTP");
    }

    Ok(response)
}

/// Verify a 6-digit OTP, update the user's password hash, and revoke all existing sessions.
pub async fn reset_password(state: &AppState, req: ResetPasswordRequest) -> Result<(), AppError> {
    req.validate().map_err(AppError::from)?;

    let code = req.code.trim();
    if code.len() != 6 || !code.bytes().all(|b| b.is_ascii_digit()) {
        return Err(AppError::BadRequest(
            "Kode OTP harus berupa 6 digit angka".to_string(),
        ));
    }

    let invalid_err =
        || AppError::BadRequest("Kode OTP tidak valid atau sudah kedaluwarsa".to_string());

    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let Some(user) = find_user_by_identifier(&mut *tx, &req.identifier).await? else {
        return Err(invalid_err());
    };

    if !user.is_active {
        return Err(invalid_err());
    }

    let Some(record) =
        auth_repo::find_latest_active_password_reset_token_for_update(&mut *tx, user.id)
            .await
            .map_err(AppError::from)?
    else {
        return Err(invalid_err());
    };

    if record.expires_at <= Utc::now() || record.attempt_count >= record.max_attempts {
        auth_repo::mark_password_reset_token_used(&mut *tx, record.id)
            .await
            .map_err(AppError::from)?;
        tx.commit().await.map_err(AppError::from)?;
        return Err(invalid_err());
    }

    let expected_hash = hash_otp(&state.config.jwt_access_secret, user.id, code);
    if !constant_time_eq(expected_hash.as_bytes(), record.code_hash.as_bytes()) {
        auth_repo::increment_password_reset_attempt(&mut *tx, record.id)
            .await
            .map_err(AppError::from)?;
        if record.attempt_count + 1 >= record.max_attempts {
            auth_repo::mark_password_reset_token_used(&mut *tx, record.id)
                .await
                .map_err(AppError::from)?;
        }
        tx.commit().await.map_err(AppError::from)?;
        return Err(invalid_err());
    }

    let new_hash = hash_password(req.new_password).await?;
    users_repo::update_password_hash(&mut *tx, user.id, &new_hash)
        .await
        .map_err(AppError::from)?;
    auth_repo::mark_password_reset_token_used(&mut *tx, record.id)
        .await
        .map_err(AppError::from)?;
    auth_repo::invalidate_active_password_reset_tokens(&mut *tx, user.id)
        .await
        .map_err(AppError::from)?;
    auth_repo::revoke_all_user_refresh_tokens(&mut *tx, user.id)
        .await
        .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn argon2id_hash_and_verify_roundtrip() {
        let hashed = hash_password("StrongPassword123!".to_string())
            .await
            .unwrap();
        assert!(hashed.starts_with("$argon2id$"));
        assert!(
            verify_password("StrongPassword123!".to_string(), hashed.clone())
                .await
                .unwrap()
        );
        assert!(!verify_password("WrongPassword!".to_string(), hashed)
            .await
            .unwrap());
    }
}

pub mod fonnte;
pub mod log;

use std::future::Future;
use std::pin::Pin;
use std::sync::Arc;

use argon2::password_hash::rand_core::{OsRng, RngCore};
use sha2::{Digest, Sha256};
use thiserror::Error;
use uuid::Uuid;

use crate::config::Config;
use crate::infrastructure::otp::fonnte::FonnteWhatsAppSender;
use crate::infrastructure::otp::log::LogOtpSender;

/// Outbound OTP payload passed to any concrete delivery channel.
#[derive(Debug, Clone)]
pub struct OtpMessage {
    pub recipient: String,
    pub code: String,
    pub ttl_seconds: u64,
    pub user_name: String,
}

#[derive(Debug, Error)]
pub enum OtpDeliveryError {
    #[error("OTP delivery configuration error: {0}")]
    Config(String),

    #[error("OTP delivery transport error: {0}")]
    Transport(String),

    #[error("OTP provider rejected request: {0}")]
    Rejected(String),
}

/// Pluggable OTP delivery interface (Fonnte WhatsApp, Log, or future SMTP/Meta Cloud API).
pub trait OtpChannel: Send + Sync {
    fn send_otp<'a>(
        &'a self,
        msg: &'a OtpMessage,
    ) -> Pin<Box<dyn Future<Output = Result<(), OtpDeliveryError>> + Send + 'a>>;
}

/// Build the configured OTP delivery provider from application config.
pub fn build_otp_sender(config: &Config) -> Arc<dyn OtpChannel> {
    match config.otp_provider.as_str() {
        "fonnte" => Arc::new(FonnteWhatsAppSender::new(
            config.fonnte_api_url.clone(),
            config.fonnte_api_token.clone().unwrap_or_default(),
        )),
        _ => Arc::new(LogOtpSender),
    }
}

/// Normalize Indonesian mobile numbers into international digit-only `628...` format.
/// Returns `None` if the input does not resemble a valid phone number.
pub fn normalize_indonesian_phone(raw: &str) -> Option<String> {
    let digits: String = raw.chars().filter(|c| c.is_ascii_digit()).collect();
    if digits.is_empty() {
        return None;
    }

    let normalized = if let Some(rest) = digits.strip_prefix("0") {
        format!("62{rest}")
    } else if digits.starts_with("8") {
        format!("62{digits}")
    } else {
        digits
    };

    if !normalized.starts_with("62") || normalized.len() < 10 || normalized.len() > 15 {
        return None;
    }

    Some(normalized)
}

/// Generate a cryptographically secure 6-digit OTP using rejection sampling.
pub fn generate_6_digit_otp() -> String {
    const RANGE: u32 = 1_000_000;
    const LIMIT: u32 = (u32::MAX / RANGE) * RANGE;

    loop {
        let value = OsRng.next_u32();
        if value < LIMIT {
            return format!("{:06}", value % RANGE);
        }
    }
}

/// Hash an OTP code scoped to server secret and user ID (SHA-256 hex).
pub fn hash_otp(secret: &str, user_id: Uuid, code: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(format!("dekatin:otp:v1:{secret}:{user_id}:{code}").as_bytes());
    hex::encode(hasher.finalize())
}

/// Constant-time byte slice equality check to prevent timing side-channels.
pub fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut diff = 0u8;
    for (x, y) in a.iter().zip(b.iter()) {
        diff |= x ^ y;
    }
    diff == 0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalize_indonesian_phone_handles_common_formats() {
        assert_eq!(
            normalize_indonesian_phone("0812-3456-7890"),
            Some("6281234567890".to_string())
        );
        assert_eq!(
            normalize_indonesian_phone("+62 812 3456 7890"),
            Some("6281234567890".to_string())
        );
        assert_eq!(
            normalize_indonesian_phone("81234567890"),
            Some("6281234567890".to_string())
        );
        assert_eq!(
            normalize_indonesian_phone("6281234567890"),
            Some("6281234567890".to_string())
        );

        assert!(normalize_indonesian_phone("").is_none());
        assert!(normalize_indonesian_phone("08123").is_none());
        assert!(normalize_indonesian_phone("12345678901").is_none());
        assert!(normalize_indonesian_phone("081234567890123456").is_none());
    }

    #[test]
    fn generate_6_digit_otp_always_returns_six_digits() {
        for _ in 0..32 {
            let code = generate_6_digit_otp();
            assert_eq!(code.len(), 6);
            assert!(code.bytes().all(|b| b.is_ascii_digit()));
        }
    }

    #[test]
    fn hash_otp_is_deterministic_and_scoped() {
        let user_a = Uuid::new_v4();
        let user_b = Uuid::new_v4();
        let h1 = hash_otp("secret", user_a, "123456");
        let h2 = hash_otp("secret", user_a, "123456");
        let h3 = hash_otp("secret", user_b, "123456");
        let h4 = hash_otp("secret", user_a, "654321");

        assert_eq!(h1.len(), 64);
        assert!(constant_time_eq(h1.as_bytes(), h2.as_bytes()));
        assert!(!constant_time_eq(h1.as_bytes(), h3.as_bytes()));
        assert!(!constant_time_eq(h1.as_bytes(), h4.as_bytes()));
        assert!(!constant_time_eq(b"abc", b"abcd"));
    }
}

use std::future::Future;
use std::pin::Pin;
use std::time::Duration;

use uuid::Uuid;

use crate::infrastructure::otp::{OtpChannel, OtpDeliveryError, OtpMessage};

/// WhatsApp OTP sender backed by the Fonnte HTTP API (`https://api.fonnte.com/send`).
pub struct FonnteWhatsAppSender {
    client: reqwest::Client,
    api_url: String,
    api_token: String,
}

impl FonnteWhatsAppSender {
    pub fn new(api_url: String, api_token: String) -> Self {
        let client = reqwest::Client::builder()
            .timeout(Duration::from_secs(10))
            .build()
            .unwrap_or_else(|_| reqwest::Client::new());

        Self {
            client,
            api_url,
            api_token,
        }
    }

    fn format_message(msg: &OtpMessage) -> String {
        let ttl_label = if msg.ttl_seconds == 60 {
            "1 menit".to_string()
        } else {
            format!("{} detik", msg.ttl_seconds)
        };
        let greeting = if msg.user_name.trim().is_empty() {
            "Halo".to_string()
        } else {
            format!("Halo {}", msg.user_name.trim())
        };

        format!(
            "{greeting}, kode verifikasi reset password Dekat.in Anda adalah:\n\n*{code}*\n\nBerlaku {ttl_label}. Jangan bagikan kode ini kepada siapa pun.",
            code = msg.code
        )
    }

    fn build_multipart_body(boundary: &str, fields: &[(&str, &str)]) -> Vec<u8> {
        let mut body = Vec::new();
        for (name, value) in fields {
            body.extend_from_slice(format!("--{boundary}\r\n").as_bytes());
            body.extend_from_slice(
                format!("Content-Disposition: form-data; name=\"{name}\"\r\n\r\n").as_bytes(),
            );
            body.extend_from_slice(value.as_bytes());
            body.extend_from_slice(b"\r\n");
        }
        body.extend_from_slice(format!("--{boundary}--\r\n").as_bytes());
        body
    }
}

impl OtpChannel for FonnteWhatsAppSender {
    fn send_otp<'a>(
        &'a self,
        msg: &'a OtpMessage,
    ) -> Pin<Box<dyn Future<Output = Result<(), OtpDeliveryError>> + Send + 'a>> {
        Box::pin(async move {
            if self.api_token.trim().is_empty() {
                return Err(OtpDeliveryError::Config(
                    "FONNTE_API_TOKEN is empty".to_string(),
                ));
            }

            let message = Self::format_message(msg);
            let boundary = format!("----DekatInFonnte{}", Uuid::new_v4().simple());
            let body = Self::build_multipart_body(
                &boundary,
                &[
                    ("target", msg.recipient.as_str()),
                    ("message", message.as_str()),
                    ("countryCode", "62"),
                ],
            );

            let response = self
                .client
                .post(&self.api_url)
                .header("Authorization", self.api_token.trim())
                .header(
                    "Content-Type",
                    format!("multipart/form-data; boundary={boundary}"),
                )
                .body(body)
                .send()
                .await
                .map_err(|err| OtpDeliveryError::Transport(err.to_string()))?;

            let status = response.status();
            let raw_text = response
                .text()
                .await
                .map_err(|err| OtpDeliveryError::Transport(err.to_string()))?;

            if !status.is_success() {
                return Err(OtpDeliveryError::Rejected(format!(
                    "HTTP {status}: {raw_text}"
                )));
            }

            if let Ok(parsed) = serde_json::from_str::<serde_json::Value>(&raw_text) {
                if parsed.get("status").and_then(|v| v.as_bool()) == Some(false) {
                    let reason = parsed
                        .get("reason")
                        .and_then(|v| v.as_str())
                        .unwrap_or("unknown provider rejection");
                    return Err(OtpDeliveryError::Rejected(reason.to_string()));
                }
            }

            tracing::info!(
                recipient = %msg.recipient,
                response = %raw_text,
                "OTP dispatched via Fonnte WhatsApp"
            );

            Ok(())
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn build_multipart_body_encodes_fonnte_fields_per_rfc7578() {
        let msg = OtpMessage {
            recipient: "6281234567890".to_string(),
            code: "123456".to_string(),
            ttl_seconds: 60,
            user_name: "Budi".to_string(),
        };
        let message = FonnteWhatsAppSender::format_message(&msg);
        let boundary = "----DekatInTestBoundary";

        let bytes = FonnteWhatsAppSender::build_multipart_body(
            boundary,
            &[
                ("target", msg.recipient.as_str()),
                ("message", message.as_str()),
                ("countryCode", "62"),
            ],
        );
        let body = String::from_utf8(bytes).expect("multipart payload should be valid utf-8");

        assert!(body.contains(&format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"target\"\r\n\r\n6281234567890\r\n"
        )));
        assert!(body.contains(&format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"message\"\r\n\r\n{message}\r\n"
        )));
        assert!(body.contains(&format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"countryCode\"\r\n\r\n62\r\n"
        )));
        assert!(body.ends_with(&format!("--{boundary}--\r\n")));
    }
}

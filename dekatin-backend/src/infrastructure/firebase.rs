use std::fs;

use anyhow::Context;
use chrono::Utc;
use jsonwebtoken::{encode, Algorithm, EncodingKey, Header};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::config::Config;

const FCM_SCOPE: &str = "https://www.googleapis.com/auth/firebase.messaging";
const OAUTH_TOKEN_URL: &str = "https://oauth2.googleapis.com/token";

/// Push notification payload delivered via Firebase Cloud Messaging (HTTP v1).
#[derive(Debug, Clone)]
pub struct FcmPayload {
    pub title: String,
    pub body: String,
    pub notification_type: String,
    pub reference_id: Option<Uuid>,
}

#[derive(Debug, Deserialize)]
struct ServiceAccount {
    client_email: String,
    private_key: String,
    token_uri: Option<String>,
}

#[derive(Debug, Serialize)]
struct OAuthClaims<'a> {
    iss: &'a str,
    scope: &'a str,
    aud: &'a str,
    iat: usize,
    exp: usize,
}

#[derive(Debug, Deserialize)]
struct OAuthTokenResponse {
    access_token: String,
}

/// Firebase Cloud Messaging HTTP v1 client configuration.
#[derive(Debug, Clone)]
pub struct FirebaseClientConfig {
    pub project_id: Option<String>,
    pub service_account_path: Option<String>,
    http_client: reqwest::Client,
}

impl FirebaseClientConfig {
    pub fn from_config(config: &Config) -> Self {
        Self {
            project_id: config.fcm_project_id.clone(),
            service_account_path: config.fcm_service_account_path.clone(),
            http_client: reqwest::Client::new(),
        }
    }

    pub fn is_configured(&self) -> bool {
        self.project_id.is_some() && self.service_account_path.is_some()
    }

    /// Send a push notification to multiple FCM device tokens.
    /// Returns a list of unregistered/invalid tokens that should be pruned from the database.
    pub async fn send_to_tokens(
        &self,
        tokens: &[String],
        payload: &FcmPayload,
    ) -> Result<Vec<String>, anyhow::Error> {
        if tokens.is_empty() {
            return Ok(Vec::new());
        }

        let (Some(project_id), Some(sa_path)) = (
            self.project_id.as_deref(),
            self.service_account_path.as_deref(),
        ) else {
            tracing::debug!(
                notification_type = %payload.notification_type,
                token_count = tokens.len(),
                "FCM not configured; skipping push delivery"
            );
            return Ok(Vec::new());
        };

        let access_token = self.fetch_oauth_token(sa_path).await?;
        let url = format!("https://fcm.googleapis.com/v1/projects/{project_id}/messages:send");
        let mut unregistered = Vec::new();

        for token in tokens {
            let mut data = serde_json::Map::new();
            data.insert(
                "type".to_string(),
                serde_json::Value::String(payload.notification_type.clone()),
            );
            if let Some(ref_id) = payload.reference_id {
                data.insert(
                    "reference_id".to_string(),
                    serde_json::Value::String(ref_id.to_string()),
                );
            }

            let body = serde_json::json!({
                "message": {
                    "token": token,
                    "notification": {
                        "title": payload.title,
                        "body": payload.body,
                    },
                    "data": data,
                }
            });

            match self
                .http_client
                .post(&url)
                .bearer_auth(&access_token)
                .json(&body)
                .send()
                .await
            {
                Ok(resp) if resp.status().is_success() => {}
                Ok(resp) => {
                    let status = resp.status();
                    let text = resp.text().await.unwrap_or_default();
                    if text.contains("UNREGISTERED") || status.as_u16() == 404 {
                        unregistered.push(token.clone());
                    } else {
                        tracing::warn!(status = %status, body = %text, "FCM push delivery rejected");
                    }
                }
                Err(err) => {
                    tracing::warn!(error = %err, "FCM HTTP request failed");
                }
            }
        }

        Ok(unregistered)
    }

    async fn fetch_oauth_token(&self, sa_path: &str) -> Result<String, anyhow::Error> {
        let content = fs::read_to_string(sa_path)
            .with_context(|| format!("failed to read FCM service account file at '{sa_path}'"))?;
        let sa: ServiceAccount =
            serde_json::from_str(&content).context("failed to parse FCM service account JSON")?;

        let token_uri = sa.token_uri.as_deref().unwrap_or(OAUTH_TOKEN_URL);
        let now = Utc::now().timestamp() as usize;
        let claims = OAuthClaims {
            iss: &sa.client_email,
            scope: FCM_SCOPE,
            aud: token_uri,
            iat: now,
            exp: now + 3600,
        };

        let key = EncodingKey::from_rsa_pem(sa.private_key.as_bytes())
            .context("invalid RSA private key in FCM service account")?;
        let assertion = encode(&Header::new(Algorithm::RS256), &claims, &key)
            .context("failed to sign FCM OAuth2 JWT assertion")?;

        let resp = self
            .http_client
            .post(token_uri)
            .form(&[
                ("grant_type", "urn:ietf:params:oauth:grant-type:jwt-bearer"),
                ("assertion", assertion.as_str()),
            ])
            .send()
            .await
            .context("failed to exchange JWT for Google OAuth2 access token")?;

        let status = resp.status();
        if !status.is_success() {
            let text = resp.text().await.unwrap_or_default();
            anyhow::bail!("OAuth2 token exchange failed ({status}): {text}");
        }

        let token_resp: OAuthTokenResponse = resp
            .json()
            .await
            .context("failed to parse Google OAuth2 token response")?;
        Ok(token_resp.access_token)
    }
}

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::{IntoParams, ToSchema};
use uuid::Uuid;
use validator::Validate;

use crate::modules::notifications::model::{DeviceToken, Notification};

/// Query parameters for listing user notifications.
#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct ListNotificationsQuery {
    pub unread_only: Option<bool>,
    pub page: Option<u32>,
    pub per_page: Option<u32>,
}

/// In-app notification response DTO.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct NotificationResponse {
    pub id: Uuid,
    pub title: String,
    pub body: String,
    #[serde(rename = "type")]
    pub notification_type: String,
    pub reference_id: Option<Uuid>,
    pub is_read: bool,
    pub created_at: DateTime<Utc>,
}

impl From<Notification> for NotificationResponse {
    fn from(n: Notification) -> Self {
        Self {
            id: n.id,
            title: n.title,
            body: n.body,
            notification_type: n.notification_type,
            reference_id: n.reference_id,
            is_read: n.is_read,
            created_at: n.created_at,
        }
    }
}

/// Request payload to register an FCM device token.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct RegisterDeviceTokenRequest {
    #[validate(length(min = 10, max = 4096, message = "Invalid FCM token length"))]
    pub token: String,

    #[validate(length(min = 1, max = 20, message = "Platform is required"))]
    pub platform: String,
}

/// Request payload or query parameter for removing an FCM device token.
#[derive(Debug, Clone, Default, Deserialize, ToSchema)]
pub struct RemoveDeviceTokenRequest {
    pub token: Option<String>,
}

/// Registered FCM device token response DTO.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct DeviceTokenResponse {
    pub id: Uuid,
    pub platform: String,
    pub updated_at: DateTime<Utc>,
}

impl From<DeviceToken> for DeviceTokenResponse {
    fn from(dt: DeviceToken) -> Self {
        Self {
            id: dt.id,
            platform: dt.platform,
            updated_at: dt.updated_at,
        }
    }
}

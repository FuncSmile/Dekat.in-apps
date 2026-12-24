use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

pub const PLATFORM_ANDROID: &str = "ANDROID";
pub const PLATFORM_IOS: &str = "IOS";
pub const PLATFORM_WEB: &str = "WEB";

/// Domain model for `notifications` table.
#[derive(Debug, Clone, FromRow)]
pub struct Notification {
    pub id: Uuid,
    pub user_id: Uuid,
    pub title: String,
    pub body: String,
    #[sqlx(rename = "type")]
    pub notification_type: String,
    pub reference_id: Option<Uuid>,
    pub is_read: bool,
    pub created_at: DateTime<Utc>,
}

/// Domain model for `device_tokens` table.
#[derive(Debug, Clone, FromRow)]
pub struct DeviceToken {
    pub id: Uuid,
    pub user_id: Uuid,
    pub token: String,
    pub platform: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

pub const ALLOWED_CATEGORIES: &[&str] = &[
    "FAKE_VENDOR",
    "INCORRECT_LOCATION",
    "INAPPROPRIATE_CONTENT",
    "FRAUD",
    "OTHER",
];

/// Report row joined with target vendor business name.
#[derive(Debug, Clone, FromRow)]
pub struct ReportRow {
    pub id: Uuid,
    pub reporter_id: Uuid,
    pub vendor_id: Uuid,
    pub vendor_business_name: String,
    pub category: String,
    pub description: String,
    pub status: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

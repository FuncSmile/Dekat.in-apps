use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

/// Domain model for `vendor_categories` table.
#[derive(Debug, Clone, FromRow)]
pub struct VendorCategory {
    pub id: Uuid,
    pub name: String,
    pub slug: String,
    pub description: Option<String>,
    pub icon: Option<String>,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
}

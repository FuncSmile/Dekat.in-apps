use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

pub const VERIFICATION_PENDING: &str = "PENDING";
pub const VERIFICATION_VERIFIED: &str = "VERIFIED";
pub const VERIFICATION_REJECTED: &str = "REJECTED";

pub const AVAILABILITY_OFFLINE: &str = "OFFLINE";
pub const AVAILABILITY_ACTIVE: &str = "ACTIVE";
pub const AVAILABILITY_PAUSED: &str = "PAUSED";

pub const SESSION_ACTIVE: &str = "ACTIVE";
pub const SESSION_PAUSED: &str = "PAUSED";
pub const SESSION_ENDED: &str = "ENDED";

/// Domain model for `vendors` table.
#[derive(Debug, Clone, FromRow)]
pub struct Vendor {
    pub id: Uuid,
    pub user_id: Uuid,
    pub category_id: Uuid,
    pub business_name: String,
    pub description: Option<String>,
    pub profile_image: Option<String>,
    pub phone_number: Option<String>,
    pub verification_status: String,
    pub availability_status: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// Domain model for `vendor_sessions` table.
#[derive(Debug, Clone, FromRow)]
pub struct VendorSession {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub started_at: DateTime<Utc>,
    pub paused_at: Option<DateTime<Utc>>,
    pub ended_at: Option<DateTime<Utc>>,
    pub status: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// Aggregated review statistics for a vendor.
#[derive(Debug, Clone, FromRow)]
pub struct VendorRatingSummary {
    pub average_rating: Option<f64>,
    pub review_count: i64,
}

/// Schedule item projection with formatted `HH:MM` times.
#[derive(Debug, Clone, FromRow)]
pub struct VendorScheduleItem {
    pub id: Uuid,
    pub day_of_week: i16,
    pub start_time: String,
    pub end_time: String,
    pub is_active: bool,
}

/// Latest GPS location row projection.
#[derive(Debug, Clone, FromRow)]
pub struct VendorLatestLocation {
    pub latitude: f64,
    pub longitude: f64,
    pub accuracy: Option<f64>,
    pub location_updated_at: DateTime<Utc>,
}

use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

pub const STATUS_PENDING: &str = "PENDING";
pub const STATUS_ACCEPTED: &str = "ACCEPTED";
pub const STATUS_REJECTED: &str = "REJECTED";
pub const STATUS_CANCELLED: &str = "CANCELLED";
pub const STATUS_EXPIRED: &str = "EXPIRED";
pub const STATUS_COMPLETED: &str = "COMPLETED";

pub const ALL_STATUSES: &[&str] = &[
    STATUS_PENDING,
    STATUS_ACCEPTED,
    STATUS_REJECTED,
    STATUS_CANCELLED,
    STATUS_EXPIRED,
    STATUS_COMPLETED,
];

/// Enriched wait request projection joined with buyer, vendor, and live vendor distance.
#[derive(Debug, Clone, FromRow)]
pub struct WaitRequestRow {
    pub id: Uuid,
    pub buyer_id: Uuid,
    pub buyer_name: String,
    pub vendor_id: Uuid,
    pub vendor_user_id: Uuid,
    pub vendor_business_name: String,
    pub latitude: f64,
    pub longitude: f64,
    pub distance_meters: Option<f64>,
    pub note: Option<String>,
    pub status: String,
    pub expires_at: DateTime<Utc>,
    pub responded_at: Option<DateTime<Utc>>,
    pub completed_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// Minimal row locked with `FOR UPDATE` during status transitions.
#[derive(Debug, Clone, FromRow)]
pub struct LockedWaitRequest {
    pub id: Uuid,
    pub buyer_id: Uuid,
    pub vendor_id: Uuid,
    pub status: String,
    pub expires_at: DateTime<Utc>,
}

/// Returned by the expiration batch query so notifications and WS events can be dispatched.
#[derive(Debug, Clone, FromRow)]
pub struct ExpiredRequestInfo {
    pub id: Uuid,
    pub buyer_id: Uuid,
    pub vendor_id: Uuid,
    pub vendor_user_id: Uuid,
    pub business_name: String,
}

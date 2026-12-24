use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

/// Projected row from `vendor_schedules` with formatted `HH:MM` time strings.
#[derive(Debug, Clone, FromRow)]
pub struct VendorScheduleRow {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub day_of_week: i16,
    pub start_time: String,
    pub end_time: String,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
}

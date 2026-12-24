use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;

use crate::modules::schedules::model::VendorScheduleRow;

/// Request payload to create a vendor selling schedule.
#[derive(Debug, Clone, Deserialize, ToSchema)]
pub struct CreateScheduleRequest {
    /// Day of week: 0 (Sunday) through 6 (Saturday).
    pub day_of_week: i16,
    /// Start time in `HH:MM` 24-hour format (e.g. `"06:00"`).
    pub start_time: String,
    /// End time in `HH:MM` 24-hour format (e.g. `"11:00"`).
    pub end_time: String,
    /// Whether this schedule entry is active (defaults to `true`).
    pub is_active: Option<bool>,
}

/// Request payload to partially update a vendor selling schedule.
#[derive(Debug, Clone, Deserialize, ToSchema)]
pub struct UpdateScheduleRequest {
    pub day_of_week: Option<i16>,
    pub start_time: Option<String>,
    pub end_time: Option<String>,
    pub is_active: Option<bool>,
}

/// Public vendor schedule response DTO.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct ScheduleResponse {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub day_of_week: i16,
    pub start_time: String,
    pub end_time: String,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
}

impl From<VendorScheduleRow> for ScheduleResponse {
    fn from(row: VendorScheduleRow) -> Self {
        Self {
            id: row.id,
            vendor_id: row.vendor_id,
            day_of_week: row.day_of_week,
            start_time: row.start_time,
            end_time: row.end_time,
            is_active: row.is_active,
            created_at: row.created_at,
        }
    }
}

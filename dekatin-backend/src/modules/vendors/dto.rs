use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;
use validator::Validate;

use crate::modules::categories::model::VendorCategory;
use crate::modules::vendors::model::VendorScheduleItem;

/// Request payload for creating a vendor profile.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct CreateVendorRequest {
    #[validate(length(
        min = 2,
        max = 150,
        message = "Business name must be between 2 and 150 characters"
    ))]
    pub business_name: String,

    pub category_id: Uuid,

    #[validate(length(max = 1000, message = "Description must not exceed 1000 characters"))]
    pub description: Option<String>,

    #[validate(length(max = 30, message = "Phone number must not exceed 30 characters"))]
    pub phone_number: Option<String>,

    #[validate(length(
        max = 1000,
        message = "Profile image URL must not exceed 1000 characters"
    ))]
    pub profile_image: Option<String>,
}

/// Request payload for updating the authenticated vendor's profile.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct UpdateVendorRequest {
    #[validate(length(
        min = 2,
        max = 150,
        message = "Business name must be between 2 and 150 characters"
    ))]
    pub business_name: Option<String>,

    pub category_id: Option<Uuid>,

    #[validate(length(max = 1000, message = "Description must not exceed 1000 characters"))]
    pub description: Option<String>,

    #[validate(length(max = 30, message = "Phone number must not exceed 30 characters"))]
    pub phone_number: Option<String>,

    #[validate(length(
        max = 1000,
        message = "Profile image URL must not exceed 1000 characters"
    ))]
    pub profile_image: Option<String>,
}

/// Compact category projection embedded inside vendor responses.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorCategorySummary {
    pub id: Uuid,
    pub name: String,
    pub slug: String,
    pub icon: Option<String>,
}

impl From<VendorCategory> for VendorCategorySummary {
    fn from(cat: VendorCategory) -> Self {
        Self {
            id: cat.id,
            name: cat.name,
            slug: cat.slug,
            icon: cat.icon,
        }
    }
}

/// Public location summary shown on vendor detail when vendor is actively sharing a non-expired position.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorLocationSummary {
    pub latitude: f64,
    pub longitude: f64,
    pub accuracy: Option<f64>,
    pub location_status: String,
    pub location_updated_at: DateTime<Utc>,
}

/// Active schedule entry displayed on vendor detail.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorScheduleSummary {
    pub id: Uuid,
    pub day_of_week: i16,
    pub start_time: String,
    pub end_time: String,
    pub is_active: bool,
}

impl From<VendorScheduleItem> for VendorScheduleSummary {
    fn from(item: VendorScheduleItem) -> Self {
        Self {
            id: item.id,
            day_of_week: item.day_of_week,
            start_time: item.start_time,
            end_time: item.end_time,
            is_active: item.is_active,
        }
    }
}

/// Vendor profile returned to the vendor owner (`/vendors`, `/vendors/me`).
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorProfileResponse {
    pub id: Uuid,
    pub user_id: Uuid,
    pub business_name: String,
    pub description: Option<String>,
    pub profile_image: Option<String>,
    pub phone_number: Option<String>,
    pub category: VendorCategorySummary,
    pub verification_status: String,
    pub availability_status: String,
    pub average_rating: Option<f64>,
    pub review_count: i64,
    pub active_since: Option<DateTime<Utc>>,
    pub active_duration_seconds: Option<i64>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// Public vendor detail returned to buyers (`GET /vendors/{id}`).
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorDetailResponse {
    pub id: Uuid,
    pub business_name: String,
    pub description: Option<String>,
    pub profile_image: Option<String>,
    pub phone_number: Option<String>,
    pub category: VendorCategorySummary,
    pub verification_status: String,
    pub availability_status: String,
    pub average_rating: Option<f64>,
    pub review_count: i64,
    pub active_since: Option<DateTime<Utc>>,
    pub active_duration_seconds: Option<i64>,
    pub schedules: Vec<VendorScheduleSummary>,
    pub latest_location: Option<VendorLocationSummary>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// Response returned after start/pause/stop selling actions.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorAvailabilityResponse {
    pub vendor_id: Uuid,
    pub availability_status: String,
    pub active_since: Option<DateTime<Utc>>,
    pub active_duration_seconds: Option<i64>,
    pub updated_at: DateTime<Utc>,
}

/// Selling session activity history item (`GET /api/v1/vendors/me/sessions`).
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorSessionResponse {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub started_at: DateTime<Utc>,
    pub paused_at: Option<DateTime<Utc>>,
    pub ended_at: Option<DateTime<Utc>>,
    pub status: String,
    pub duration_seconds: i64,
}

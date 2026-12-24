use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::{IntoParams, ToSchema};
use uuid::Uuid;

/// Request payload for a vendor updating their live GPS location.
#[derive(Debug, Clone, Deserialize, ToSchema)]
pub struct UpdateLocationRequest {
    pub latitude: f64,
    pub longitude: f64,
    pub accuracy: f64,
    pub speed: Option<f64>,
    pub heading: Option<f64>,
    pub recorded_at: Option<DateTime<Utc>>,
}

/// Vendor location response returned to owners and authorized buyers.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct VendorLocationResponse {
    pub vendor_id: Uuid,
    pub latitude: f64,
    pub longitude: f64,
    pub accuracy: Option<f64>,
    pub speed: Option<f64>,
    pub heading: Option<f64>,
    pub location_status: String,
    pub location_updated_at: DateTime<Utc>,
    pub received_at: DateTime<Utc>,
}

/// Query parameters for nearby vendor discovery (`GET /api/v1/locations/nearby`).
#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct NearbyVendorsQuery {
    pub latitude: f64,
    pub longitude: f64,
    /// Search radius in meters (default: 500, range: 1..=5000).
    pub radius: Option<f64>,
    /// Optional vendor category filter.
    pub category_id: Option<Uuid>,
}

/// Nearby active vendor item ordered by ascending distance.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct NearbyVendorResponse {
    pub vendor_id: Uuid,
    pub business_name: String,
    pub category_id: Uuid,
    pub category_name: String,
    pub category_slug: String,
    pub profile_image: Option<String>,
    pub latitude: f64,
    pub longitude: f64,
    pub accuracy: Option<f64>,
    pub distance_meters: f64,
    pub location_status: String,
    pub location_updated_at: DateTime<Utc>,
}

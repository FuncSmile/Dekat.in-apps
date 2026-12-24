use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

/// Projected row from `vendor_locations` using PostGIS coordinate extraction.
#[derive(Debug, Clone, FromRow)]
pub struct VendorLocationRow {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub latitude: f64,
    pub longitude: f64,
    pub accuracy: Option<f64>,
    pub speed: Option<f64>,
    pub heading: Option<f64>,
    pub location_updated_at: DateTime<Utc>,
    pub received_at: DateTime<Utc>,
}

/// Projected row from nearby vendor PostGIS discovery query.
#[derive(Debug, Clone, FromRow)]
pub struct NearbyVendorRow {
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
    pub location_updated_at: DateTime<Utc>,
}

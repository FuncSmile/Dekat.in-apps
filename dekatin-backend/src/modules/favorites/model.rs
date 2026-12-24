use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

/// Enriched favorite vendor projection.
#[derive(Debug, Clone, FromRow)]
pub struct FavoriteVendorRow {
    pub vendor_id: Uuid,
    pub business_name: String,
    pub category_id: Uuid,
    pub category_name: String,
    pub category_slug: String,
    pub profile_image: Option<String>,
    pub verification_status: String,
    pub availability_status: String,
    pub average_rating: Option<f64>,
    pub favorited_at: DateTime<Utc>,
}

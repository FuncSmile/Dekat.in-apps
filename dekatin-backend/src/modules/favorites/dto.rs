use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;

use crate::modules::favorites::model::FavoriteVendorRow;

/// Favorite vendor response item.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct FavoriteVendorResponse {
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

impl From<FavoriteVendorRow> for FavoriteVendorResponse {
    fn from(row: FavoriteVendorRow) -> Self {
        Self {
            vendor_id: row.vendor_id,
            business_name: row.business_name,
            category_id: row.category_id,
            category_name: row.category_name,
            category_slug: row.category_slug,
            profile_image: row.profile_image,
            verification_status: row.verification_status,
            availability_status: row.availability_status,
            average_rating: row.average_rating,
            favorited_at: row.favorited_at,
        }
    }
}

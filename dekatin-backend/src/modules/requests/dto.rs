use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::{IntoParams, ToSchema};
use uuid::Uuid;
use validator::Validate;

use crate::modules::requests::model::WaitRequestRow;

/// Request payload for creating a "Tunggu di Sini" wait request.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct CreateWaitRequestDto {
    pub vendor_id: Uuid,
    pub latitude: f64,
    pub longitude: f64,

    #[validate(length(max = 500, message = "Note must not exceed 500 characters"))]
    pub note: Option<String>,
}

/// Query parameters for listing the authenticated user's wait requests.
#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct ListMyRequestsQuery {
    /// Filter perspective: `buyer` or `vendor`. Omit to see both.
    pub role: Option<String>,
    /// Optional status filter (`PENDING`, `ACCEPTED`, `REJECTED`, `CANCELLED`, `EXPIRED`, `COMPLETED`).
    pub status: Option<String>,
    /// Page number (default: 1).
    pub page: Option<u32>,
    /// Items per page (default: 20, max: 100).
    pub per_page: Option<u32>,
}

/// Public representation of a wait request.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct WaitRequestResponse {
    pub id: Uuid,
    pub buyer_id: Uuid,
    pub buyer_name: String,
    pub vendor_id: Uuid,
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

impl From<WaitRequestRow> for WaitRequestResponse {
    fn from(row: WaitRequestRow) -> Self {
        Self {
            id: row.id,
            buyer_id: row.buyer_id,
            buyer_name: row.buyer_name,
            vendor_id: row.vendor_id,
            vendor_business_name: row.vendor_business_name,
            latitude: row.latitude,
            longitude: row.longitude,
            distance_meters: row.distance_meters,
            note: row.note,
            status: row.status,
            expires_at: row.expires_at,
            responded_at: row.responded_at,
            completed_at: row.completed_at,
            created_at: row.created_at,
            updated_at: row.updated_at,
        }
    }
}

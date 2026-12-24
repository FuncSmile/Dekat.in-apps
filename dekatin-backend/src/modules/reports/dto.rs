use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;
use validator::Validate;

use crate::modules::reports::model::ReportRow;

/// Request payload to report a vendor.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct CreateReportRequest {
    pub vendor_id: Uuid,

    #[validate(length(min = 1, max = 40, message = "Report category is required"))]
    pub category: String,

    #[validate(length(
        min = 10,
        max = 1000,
        message = "Description must be between 10 and 1000 characters"
    ))]
    pub description: String,
}

/// Public report response DTO.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct ReportResponse {
    pub id: Uuid,
    pub reporter_id: Uuid,
    pub vendor_id: Uuid,
    pub vendor_business_name: String,
    pub category: String,
    pub description: String,
    pub status: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

impl From<ReportRow> for ReportResponse {
    fn from(row: ReportRow) -> Self {
        Self {
            id: row.id,
            reporter_id: row.reporter_id,
            vendor_id: row.vendor_id,
            vendor_business_name: row.vendor_business_name,
            category: row.category,
            description: row.description,
            status: row.status,
            created_at: row.created_at,
            updated_at: row.updated_at,
        }
    }
}

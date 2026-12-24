use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;
use validator::Validate;

use crate::modules::reviews::model::ReviewRow;

/// Request payload to submit a vendor review tied to a completed wait request.
#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct CreateReviewRequest {
    pub wait_request_id: Uuid,

    #[validate(range(min = 1, max = 5, message = "Rating must be between 1 and 5"))]
    pub rating: i16,

    #[validate(length(max = 1000, message = "Comment must not exceed 1000 characters"))]
    pub comment: Option<String>,
}

/// Public review response DTO.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct ReviewResponse {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub user_id: Uuid,
    pub user_name: String,
    pub wait_request_id: Uuid,
    pub rating: i16,
    pub comment: Option<String>,
    pub created_at: DateTime<Utc>,
}

impl From<ReviewRow> for ReviewResponse {
    fn from(row: ReviewRow) -> Self {
        Self {
            id: row.id,
            vendor_id: row.vendor_id,
            user_id: row.user_id,
            user_name: row.user_name,
            wait_request_id: row.wait_request_id,
            rating: row.rating,
            comment: row.comment,
            created_at: row.created_at,
        }
    }
}

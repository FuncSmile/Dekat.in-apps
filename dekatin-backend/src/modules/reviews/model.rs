use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

/// Review row joined with author name.
#[derive(Debug, Clone, FromRow)]
pub struct ReviewRow {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub user_id: Uuid,
    pub user_name: String,
    pub wait_request_id: Uuid,
    pub rating: i16,
    pub comment: Option<String>,
    pub created_at: DateTime<Utc>,
}

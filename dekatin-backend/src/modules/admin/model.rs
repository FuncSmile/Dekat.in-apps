use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

pub const ALLOWED_VERIFICATION_STATUSES: &[&str] = &["PENDING", "VERIFIED", "REJECTED"];
pub const ALLOWED_REPORT_STATUSES: &[&str] = &["PENDING", "REVIEWED", "RESOLVED", "REJECTED"];

#[derive(Debug, Clone, FromRow)]
pub struct OverviewCountsRow {
    pub total_users: i64,
    pub active_users: i64,
    pub suspended_users: i64,
    pub total_vendors: i64,
    pub pending_vendors: i64,
    pub verified_vendors: i64,
    pub rejected_vendors: i64,
    pub active_selling_vendors: i64,
    pub total_categories: i64,
    pub active_categories: i64,
    pub total_wait_requests: i64,
    pub pending_wait_requests: i64,
    pub completed_wait_requests: i64,
    pub total_reviews: i64,
    pub average_rating: Option<f64>,
    pub total_reports: i64,
    pub pending_reports: i64,
}

#[derive(Debug, Clone, FromRow)]
pub struct RecentWaitRequestRow {
    pub id: Uuid,
    pub buyer_name: String,
    pub vendor_id: Uuid,
    pub vendor_business_name: String,
    pub status: String,
    pub note: Option<String>,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Clone, FromRow)]
pub struct AdminVendorRow {
    pub id: Uuid,
    pub user_id: Uuid,
    pub owner_name: String,
    pub owner_email: String,
    pub category_id: Uuid,
    pub category_name: String,
    pub business_name: String,
    pub description: Option<String>,
    pub profile_image: Option<String>,
    pub phone_number: Option<String>,
    pub verification_status: String,
    pub verification_note: Option<String>,
    pub availability_status: String,
    pub average_rating: Option<f64>,
    pub total_reviews: i64,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, FromRow)]
pub struct AdminUserRow {
    pub id: Uuid,
    pub name: String,
    pub email: String,
    pub phone_number: Option<String>,
    pub profile_image: Option<String>,
    pub is_active: bool,
    pub roles: Vec<String>,
    pub vendor_id: Option<Uuid>,
    pub vendor_business_name: Option<String>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, FromRow)]
pub struct AdminCategoryRow {
    pub id: Uuid,
    pub name: String,
    pub slug: String,
    pub description: Option<String>,
    pub icon: Option<String>,
    pub is_active: bool,
    pub vendor_count: i64,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Clone, FromRow)]
pub struct AdminReportRow {
    pub id: Uuid,
    pub reporter_id: Uuid,
    pub reporter_name: String,
    pub reporter_email: String,
    pub vendor_id: Uuid,
    pub vendor_business_name: String,
    pub category: String,
    pub description: String,
    pub status: String,
    pub admin_note: Option<String>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, FromRow)]
pub struct AdminReviewRow {
    pub id: Uuid,
    pub vendor_id: Uuid,
    pub vendor_business_name: String,
    pub user_id: Uuid,
    pub user_name: String,
    pub user_email: String,
    pub wait_request_id: Uuid,
    pub rating: i16,
    pub comment: Option<String>,
    pub created_at: DateTime<Utc>,
}

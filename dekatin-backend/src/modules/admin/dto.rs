use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::{IntoParams, ToSchema};
use uuid::Uuid;
use validator::Validate;

use crate::modules::admin::model::{
    AdminCategoryRow, AdminReportRow, AdminReviewRow, AdminUserRow, AdminVendorRow,
    OverviewCountsRow, RecentWaitRequestRow,
};

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminRecentWaitRequestResponse {
    pub id: Uuid,
    pub buyer_name: String,
    pub vendor_id: Uuid,
    pub vendor_business_name: String,
    pub status: String,
    pub note: Option<String>,
    pub created_at: DateTime<Utc>,
}

impl From<RecentWaitRequestRow> for AdminRecentWaitRequestResponse {
    fn from(r: RecentWaitRequestRow) -> Self {
        Self {
            id: r.id,
            buyer_name: r.buyer_name,
            vendor_id: r.vendor_id,
            vendor_business_name: r.vendor_business_name,
            status: r.status,
            note: r.note,
            created_at: r.created_at,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminVendorResponse {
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

impl From<AdminVendorRow> for AdminVendorResponse {
    fn from(v: AdminVendorRow) -> Self {
        Self {
            id: v.id,
            user_id: v.user_id,
            owner_name: v.owner_name,
            owner_email: v.owner_email,
            category_id: v.category_id,
            category_name: v.category_name,
            business_name: v.business_name,
            description: v.description,
            profile_image: v.profile_image,
            phone_number: v.phone_number,
            verification_status: v.verification_status,
            verification_note: v.verification_note,
            availability_status: v.availability_status,
            average_rating: v.average_rating,
            total_reviews: v.total_reviews,
            created_at: v.created_at,
            updated_at: v.updated_at,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminReportResponse {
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

impl From<AdminReportRow> for AdminReportResponse {
    fn from(r: AdminReportRow) -> Self {
        Self {
            id: r.id,
            reporter_id: r.reporter_id,
            reporter_name: r.reporter_name,
            reporter_email: r.reporter_email,
            vendor_id: r.vendor_id,
            vendor_business_name: r.vendor_business_name,
            category: r.category,
            description: r.description,
            status: r.status,
            admin_note: r.admin_note,
            created_at: r.created_at,
            updated_at: r.updated_at,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminOverviewResponse {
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
    pub recent_wait_requests: Vec<AdminRecentWaitRequestResponse>,
    pub recent_pending_vendors: Vec<AdminVendorResponse>,
    pub recent_pending_reports: Vec<AdminReportResponse>,
}

impl AdminOverviewResponse {
    pub fn from_parts(
        counts: OverviewCountsRow,
        recent_wait_requests: Vec<RecentWaitRequestRow>,
        recent_pending_vendors: Vec<AdminVendorRow>,
        recent_pending_reports: Vec<AdminReportRow>,
    ) -> Self {
        Self {
            total_users: counts.total_users,
            active_users: counts.active_users,
            suspended_users: counts.suspended_users,
            total_vendors: counts.total_vendors,
            pending_vendors: counts.pending_vendors,
            verified_vendors: counts.verified_vendors,
            rejected_vendors: counts.rejected_vendors,
            active_selling_vendors: counts.active_selling_vendors,
            total_categories: counts.total_categories,
            active_categories: counts.active_categories,
            total_wait_requests: counts.total_wait_requests,
            pending_wait_requests: counts.pending_wait_requests,
            completed_wait_requests: counts.completed_wait_requests,
            total_reviews: counts.total_reviews,
            average_rating: counts.average_rating,
            total_reports: counts.total_reports,
            pending_reports: counts.pending_reports,
            recent_wait_requests: recent_wait_requests.into_iter().map(Into::into).collect(),
            recent_pending_vendors: recent_pending_vendors.into_iter().map(Into::into).collect(),
            recent_pending_reports: recent_pending_reports.into_iter().map(Into::into).collect(),
        }
    }
}

#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct AdminVendorsQuery {
    pub page: Option<u32>,
    pub per_page: Option<u32>,
    pub verification_status: Option<String>,
    pub availability_status: Option<String>,
    pub search: Option<String>,
}

#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct UpdateVendorVerificationRequest {
    pub verification_status: String,
    #[validate(length(max = 500, message = "Note must be at most 500 characters"))]
    pub note: Option<String>,
}

#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct AdminUsersQuery {
    pub page: Option<u32>,
    pub per_page: Option<u32>,
    pub search: Option<String>,
    pub role: Option<String>,
    pub is_active: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminUserResponse {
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

impl From<AdminUserRow> for AdminUserResponse {
    fn from(u: AdminUserRow) -> Self {
        Self {
            id: u.id,
            name: u.name,
            email: u.email,
            phone_number: u.phone_number,
            profile_image: u.profile_image,
            is_active: u.is_active,
            roles: u.roles,
            vendor_id: u.vendor_id,
            vendor_business_name: u.vendor_business_name,
            created_at: u.created_at,
            updated_at: u.updated_at,
        }
    }
}

#[derive(Debug, Clone, Deserialize, ToSchema)]
pub struct UpdateUserStatusRequest {
    pub is_active: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminCategoryResponse {
    pub id: Uuid,
    pub name: String,
    pub slug: String,
    pub description: Option<String>,
    pub icon: Option<String>,
    pub is_active: bool,
    pub vendor_count: i64,
    pub created_at: DateTime<Utc>,
}

impl From<AdminCategoryRow> for AdminCategoryResponse {
    fn from(c: AdminCategoryRow) -> Self {
        Self {
            id: c.id,
            name: c.name,
            slug: c.slug,
            description: c.description,
            icon: c.icon,
            is_active: c.is_active,
            vendor_count: c.vendor_count,
            created_at: c.created_at,
        }
    }
}

#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct CreateCategoryRequest {
    #[validate(length(
        min = 2,
        max = 100,
        message = "Name must be between 2 and 100 characters"
    ))]
    pub name: String,
    #[validate(length(
        min = 2,
        max = 100,
        message = "Slug must be between 2 and 100 characters"
    ))]
    pub slug: String,
    #[validate(length(max = 500, message = "Description must be at most 500 characters"))]
    pub description: Option<String>,
    #[validate(length(max = 100, message = "Icon must be at most 100 characters"))]
    pub icon: Option<String>,
    pub is_active: Option<bool>,
}

#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct UpdateCategoryRequest {
    #[validate(length(
        min = 2,
        max = 100,
        message = "Name must be between 2 and 100 characters"
    ))]
    pub name: Option<String>,
    #[validate(length(
        min = 2,
        max = 100,
        message = "Slug must be between 2 and 100 characters"
    ))]
    pub slug: Option<String>,
    #[validate(length(max = 500, message = "Description must be at most 500 characters"))]
    pub description: Option<String>,
    #[validate(length(max = 100, message = "Icon must be at most 100 characters"))]
    pub icon: Option<String>,
    pub is_active: Option<bool>,
}

#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct AdminReportsQuery {
    pub page: Option<u32>,
    pub per_page: Option<u32>,
    pub status: Option<String>,
    pub category: Option<String>,
}

#[derive(Debug, Clone, Deserialize, Validate, ToSchema)]
pub struct UpdateReportRequest {
    pub status: String,
    #[validate(length(max = 500, message = "Admin note must be at most 500 characters"))]
    pub admin_note: Option<String>,
}

#[derive(Debug, Clone, Deserialize, IntoParams)]
pub struct AdminReviewsQuery {
    pub page: Option<u32>,
    pub per_page: Option<u32>,
    pub vendor_id: Option<Uuid>,
    pub rating: Option<i16>,
    pub search: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AdminReviewResponse {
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

impl From<AdminReviewRow> for AdminReviewResponse {
    fn from(r: AdminReviewRow) -> Self {
        Self {
            id: r.id,
            vendor_id: r.vendor_id,
            vendor_business_name: r.vendor_business_name,
            user_id: r.user_id,
            user_name: r.user_name,
            user_email: r.user_email,
            wait_request_id: r.wait_request_id,
            rating: r.rating,
            comment: r.comment,
            created_at: r.created_at,
        }
    }
}

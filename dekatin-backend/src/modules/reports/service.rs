use sqlx::PgPool;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::ErrorDetail;
use crate::modules::reports::dto::{CreateReportRequest, ReportResponse};
use crate::modules::reports::model::ALLOWED_CATEGORIES;
use crate::modules::reports::repository;
use crate::modules::vendors::repository as vendors_repo;

/// Submit a report against a vendor.
pub async fn create_report(
    pool: &PgPool,
    reporter_id: Uuid,
    req: CreateReportRequest,
) -> Result<ReportResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let category = req.category.trim().to_ascii_uppercase();
    if !ALLOWED_CATEGORIES.contains(&category.as_str()) {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "category".to_string(),
                message: format!("Category must be one of: {}", ALLOWED_CATEGORIES.join(", ")),
            }],
        ));
    }

    let vendor = vendors_repo::find_by_id(pool, req.vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    if vendor.user_id == reporter_id {
        return Err(AppError::BadRequest(
            "You cannot report your own vendor account".to_string(),
        ));
    }

    let description = req.description.trim();
    let report_id = repository::create(pool, reporter_id, req.vendor_id, &category, description)
        .await
        .map_err(AppError::from)?;

    let created = repository::find_by_id(pool, report_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Report not found".to_string()))?;

    Ok(ReportResponse::from(created))
}

/// List reports submitted by the authenticated user.
pub async fn list_my_reports(
    pool: &PgPool,
    reporter_id: Uuid,
    pagination: PaginationParams,
) -> Result<PaginatedData<ReportResponse>, AppError> {
    let (rows, total) =
        repository::list_for_reporter(pool, reporter_id, pagination.limit(), pagination.offset())
            .await
            .map_err(AppError::from)?;

    let items = rows.into_iter().map(ReportResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

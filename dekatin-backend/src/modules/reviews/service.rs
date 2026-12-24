use sqlx::PgPool;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::modules::requests::model::STATUS_COMPLETED;
use crate::modules::requests::repository as requests_repo;
use crate::modules::reviews::dto::{CreateReviewRequest, ReviewResponse};
use crate::modules::reviews::repository;
use crate::modules::vendors::repository as vendors_repo;

/// List reviews for a vendor with pagination.
pub async fn list_vendor_reviews(
    pool: &PgPool,
    vendor_id: Uuid,
    pagination: PaginationParams,
) -> Result<PaginatedData<ReviewResponse>, AppError> {
    vendors_repo::find_by_id(pool, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    let (rows, total) =
        repository::list_for_vendor(pool, vendor_id, pagination.limit(), pagination.offset())
            .await
            .map_err(AppError::from)?;

    let items = rows.into_iter().map(ReviewResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

/// Create a review tied to a COMPLETED wait request between the buyer and vendor.
pub async fn create_review(
    pool: &PgPool,
    user_id: Uuid,
    vendor_id: Uuid,
    req: CreateReviewRequest,
) -> Result<ReviewResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let vendor = vendors_repo::find_by_id(pool, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    if vendor.user_id == user_id {
        return Err(AppError::BadRequest(
            "You cannot review your own vendor account".to_string(),
        ));
    }

    let wait_req = requests_repo::find_by_id_enriched(pool, req.wait_request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    if wait_req.vendor_id != vendor_id || wait_req.buyer_id != user_id {
        return Err(AppError::Forbidden(
            "Only the buyer of this wait request can submit a review for this vendor".to_string(),
        ));
    }

    if wait_req.status != STATUS_COMPLETED {
        return Err(AppError::Conflict(
            "Reviews can only be submitted for COMPLETED wait requests".to_string(),
        ));
    }

    let comment = req
        .comment
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);

    let review_id = repository::create(
        pool,
        vendor_id,
        user_id,
        req.wait_request_id,
        req.rating,
        comment.as_deref(),
    )
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(ref db_err) if db_err.code().as_deref() == Some("23505") => {
            AppError::Conflict(
                "A review has already been submitted for this wait request".to_string(),
            )
        }
        other => AppError::from(other),
    })?;

    let created = repository::find_by_id(pool, review_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Review not found".to_string()))?;

    Ok(ReviewResponse::from(created))
}

/// Delete a review authored by the authenticated user.
pub async fn delete_review(pool: &PgPool, user_id: Uuid, review_id: Uuid) -> Result<(), AppError> {
    let existing = repository::find_by_id(pool, review_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Review not found".to_string()))?;

    if existing.user_id != user_id {
        return Err(AppError::Forbidden(
            "You can only delete your own reviews".to_string(),
        ));
    }

    repository::delete(pool, review_id)
        .await
        .map_err(AppError::from)?;

    Ok(())
}

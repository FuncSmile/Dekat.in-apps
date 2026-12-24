use sqlx::PgPool;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::ErrorDetail;
use crate::config::Config;
use crate::infrastructure::firebase::FcmPayload;
use crate::modules::admin::dto::{
    AdminCategoryResponse, AdminOverviewResponse, AdminReportResponse, AdminReportsQuery,
    AdminReviewResponse, AdminReviewsQuery, AdminUserResponse, AdminUsersQuery,
    AdminVendorResponse, AdminVendorsQuery, CreateCategoryRequest, UpdateCategoryRequest,
    UpdateReportRequest, UpdateUserStatusRequest, UpdateVendorVerificationRequest,
};
use crate::modules::admin::model::{ALLOWED_REPORT_STATUSES, ALLOWED_VERIFICATION_STATUSES};
use crate::modules::admin::repository;
use crate::modules::auth::repository as auth_repo;
use crate::modules::auth::service::hash_password;
use crate::modules::notifications::repository as notifications_repo;
use crate::modules::reports::model::ALLOWED_CATEGORIES as ALLOWED_REPORT_CATEGORIES;
use crate::modules::reviews::repository as reviews_repo;
use crate::modules::roles::model::{ROLE_ADMIN, ROLE_CUSTOMER};
use crate::modules::roles::repository as roles_repo;
use crate::modules::users::repository as users_repo;
use crate::modules::vendors::model::{
    AVAILABILITY_OFFLINE, VERIFICATION_REJECTED, VERIFICATION_VERIFIED,
};
use crate::state::AppState;
use crate::workers::notification::dispatch_push_async;

/// Idempotently seed the bootstrap admin account when `ADMIN_SEED_EMAIL` and
/// `ADMIN_SEED_PASSWORD` are configured. Never overwrites an existing user's password.
pub async fn ensure_seed_admin(pool: &PgPool, config: &Config) -> anyhow::Result<()> {
    let (Some(raw_email), Some(password)) = (
        config.admin_seed_email.as_deref(),
        config.admin_seed_password.as_deref(),
    ) else {
        return Ok(());
    };

    let email_lower = raw_email.trim().to_lowercase();
    if email_lower.is_empty() || password.is_empty() {
        return Ok(());
    }

    let admin_role = roles_repo::find_by_name(pool, ROLE_ADMIN)
        .await?
        .ok_or_else(|| anyhow::anyhow!("ADMIN role missing in database"))?;
    let customer_role = roles_repo::find_by_name(pool, ROLE_CUSTOMER)
        .await?
        .ok_or_else(|| anyhow::anyhow!("CUSTOMER role missing in database"))?;

    let existing = users_repo::find_by_email(pool, &email_lower).await?;
    let user_id = if let Some(user) = existing {
        user.id
    } else {
        let password_hash = hash_password(password.to_string())
            .await
            .map_err(|err| anyhow::anyhow!("failed to hash seed admin password: {err}"))?;
        let user = users_repo::create(
            pool,
            &config.admin_seed_name,
            &email_lower,
            &password_hash,
            None,
        )
        .await?;
        tracing::info!(email = %email_lower, user_id = %user.id, "seeded bootstrap admin user");
        user.id
    };

    roles_repo::assign_role(pool, user_id, customer_role.id).await?;
    roles_repo::assign_role(pool, user_id, admin_role.id).await?;

    Ok(())
}

pub async fn get_overview(pool: &PgPool) -> Result<AdminOverviewResponse, AppError> {
    let counts = repository::get_overview_counts(pool)
        .await
        .map_err(AppError::from)?;
    let recent_wait_requests = repository::list_recent_wait_requests(pool, 10)
        .await
        .map_err(AppError::from)?;
    let (recent_pending_vendors, _) =
        repository::list_vendors(pool, Some("PENDING"), None, None, 5, 0)
            .await
            .map_err(AppError::from)?;
    let (recent_pending_reports, _) = repository::list_reports(pool, Some("PENDING"), None, 5, 0)
        .await
        .map_err(AppError::from)?;

    Ok(AdminOverviewResponse::from_parts(
        counts,
        recent_wait_requests,
        recent_pending_vendors,
        recent_pending_reports,
    ))
}

pub async fn list_vendors(
    pool: &PgPool,
    query: AdminVendorsQuery,
) -> Result<PaginatedData<AdminVendorResponse>, AppError> {
    let pagination = PaginationParams {
        page: query.page,
        per_page: query.per_page,
    };

    let verification_status = normalize_optional_upper(query.verification_status);
    let availability_status = normalize_optional_upper(query.availability_status);
    let search = normalize_optional_text(query.search);

    let (rows, total) = repository::list_vendors(
        pool,
        verification_status.as_deref(),
        availability_status.as_deref(),
        search.as_deref(),
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let items = rows.into_iter().map(AdminVendorResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

pub async fn update_vendor_verification(
    state: &AppState,
    vendor_id: Uuid,
    req: UpdateVendorVerificationRequest,
) -> Result<AdminVendorResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let status = req.verification_status.trim().to_ascii_uppercase();
    if !ALLOWED_VERIFICATION_STATUSES.contains(&status.as_str()) {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "verification_status".to_string(),
                message: "Must be one of PENDING, VERIFIED, or REJECTED".to_string(),
            }],
        ));
    }

    let note = normalize_optional_text(req.note);

    let existing = repository::find_vendor_by_id(&state.db, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    let force_offline =
        status == VERIFICATION_REJECTED && existing.availability_status != AVAILABILITY_OFFLINE;

    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    repository::update_vendor_verification(
        &mut *tx,
        vendor_id,
        &status,
        note.as_deref(),
        force_offline,
    )
    .await
    .map_err(AppError::from)?;

    if force_offline {
        repository::end_open_vendor_sessions(&mut *tx, vendor_id)
            .await
            .map_err(AppError::from)?;
    }

    let (title, body) = match status.as_str() {
        VERIFICATION_VERIFIED => (
            "Akun Penjual Terverifikasi".to_string(),
            format!(
                "Selamat! Usaha \"{}\" telah diverifikasi admin dan kini tampil di radar pembeli.",
                existing.business_name
            ),
        ),
        VERIFICATION_REJECTED => {
            let reason_suffix = note
                .as_deref()
                .map(|n| format!(" Catatan: {n}"))
                .unwrap_or_default();
            (
                "Verifikasi Usaha Ditolak".to_string(),
                format!(
                    "Pengajuan usaha \"{}\" belum dapat disetujui.{reason_suffix}",
                    existing.business_name
                ),
            )
        }
        _ => (
            "Status Verifikasi Diperbarui".to_string(),
            format!(
                "Status verifikasi usaha \"{}\" dikembalikan ke PENDING untuk peninjauan ulang.",
                existing.business_name
            ),
        ),
    };

    notifications_repo::create(
        &mut *tx,
        existing.user_id,
        &title,
        &body,
        "VENDOR_VERIFICATION",
        Some(vendor_id),
    )
    .await
    .map_err(AppError::from)?;

    let updated = repository::find_vendor_by_id(&mut *tx, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    tx.commit().await.map_err(AppError::from)?;

    dispatch_push_async(
        state.clone(),
        existing.user_id,
        FcmPayload {
            title,
            body,
            notification_type: "VENDOR_VERIFICATION".to_string(),
            reference_id: Some(vendor_id),
        },
    );

    Ok(AdminVendorResponse::from(updated))
}

pub async fn list_users(
    pool: &PgPool,
    query: AdminUsersQuery,
) -> Result<PaginatedData<AdminUserResponse>, AppError> {
    let pagination = PaginationParams {
        page: query.page,
        per_page: query.per_page,
    };

    let search = normalize_optional_text(query.search);
    let role = normalize_optional_upper(query.role);

    let (rows, total) = repository::list_users(
        pool,
        search.as_deref(),
        role.as_deref(),
        query.is_active,
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let items = rows.into_iter().map(AdminUserResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

pub async fn update_user_status(
    pool: &PgPool,
    admin_user_id: Uuid,
    target_user_id: Uuid,
    req: UpdateUserStatusRequest,
) -> Result<AdminUserResponse, AppError> {
    if admin_user_id == target_user_id && !req.is_active {
        return Err(AppError::BadRequest(
            "You cannot suspend your own admin account".to_string(),
        ));
    }

    let mut tx = pool.begin().await.map_err(AppError::from)?;

    let affected = repository::update_user_is_active(&mut *tx, target_user_id, req.is_active)
        .await
        .map_err(AppError::from)?;

    if affected == 0 {
        return Err(AppError::NotFound("User not found".to_string()));
    }

    if !req.is_active {
        auth_repo::revoke_all_user_refresh_tokens(&mut *tx, target_user_id)
            .await
            .map_err(AppError::from)?;
    }

    let updated = repository::find_user_by_id(&mut *tx, target_user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

    tx.commit().await.map_err(AppError::from)?;

    Ok(AdminUserResponse::from(updated))
}

pub async fn list_categories(pool: &PgPool) -> Result<Vec<AdminCategoryResponse>, AppError> {
    let rows = repository::list_categories(pool)
        .await
        .map_err(AppError::from)?;
    Ok(rows.into_iter().map(AdminCategoryResponse::from).collect())
}

pub async fn create_category(
    pool: &PgPool,
    req: CreateCategoryRequest,
) -> Result<AdminCategoryResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let name = req.name.trim().to_string();
    let slug = validate_and_normalize_slug(&req.slug)?;
    let description = normalize_optional_text(req.description);
    let icon = normalize_optional_text(req.icon);
    let is_active = req.is_active.unwrap_or(true);

    let id = repository::create_category(
        pool,
        &name,
        &slug,
        description.as_deref(),
        icon.as_deref(),
        is_active,
    )
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(ref db_err) if db_err.code().as_deref() == Some("23505") => {
            AppError::Conflict(format!("Category slug '{slug}' already exists"))
        }
        other => AppError::from(other),
    })?;

    let created = repository::find_category_by_id(pool, id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Category not found".to_string()))?;

    Ok(AdminCategoryResponse::from(created))
}

pub async fn update_category(
    pool: &PgPool,
    category_id: Uuid,
    req: UpdateCategoryRequest,
) -> Result<AdminCategoryResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let name = normalize_optional_text(req.name);
    let slug = match req.slug {
        Some(raw) => Some(validate_and_normalize_slug(&raw)?),
        None => None,
    };
    let description = normalize_optional_text(req.description);
    let icon = normalize_optional_text(req.icon);

    let affected = repository::update_category(
        pool,
        category_id,
        name.as_deref(),
        slug.as_deref(),
        description.as_deref(),
        icon.as_deref(),
        req.is_active,
    )
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(ref db_err) if db_err.code().as_deref() == Some("23505") => {
            AppError::Conflict("Category slug already exists".to_string())
        }
        other => AppError::from(other),
    })?;

    if affected == 0 {
        return Err(AppError::NotFound("Category not found".to_string()));
    }

    let updated = repository::find_category_by_id(pool, category_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Category not found".to_string()))?;

    Ok(AdminCategoryResponse::from(updated))
}

pub async fn delete_category(pool: &PgPool, category_id: Uuid) -> Result<(), AppError> {
    let category = repository::find_category_by_id(pool, category_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Category not found".to_string()))?;

    if category.vendor_count > 0 {
        return Err(AppError::Conflict(format!(
            "Category is used by {} vendor(s). Deactivate it instead of deleting.",
            category.vendor_count
        )));
    }

    repository::delete_category(pool, category_id)
        .await
        .map_err(AppError::from)?;

    Ok(())
}

pub async fn list_reports(
    pool: &PgPool,
    query: AdminReportsQuery,
) -> Result<PaginatedData<AdminReportResponse>, AppError> {
    let pagination = PaginationParams {
        page: query.page,
        per_page: query.per_page,
    };

    let status = normalize_optional_upper(query.status);
    let category = normalize_optional_upper(query.category);

    if let Some(ref cat) = category {
        if !ALLOWED_REPORT_CATEGORIES.contains(&cat.as_str()) {
            return Err(AppError::validation(
                "Validation failed",
                vec![ErrorDetail {
                    field: "category".to_string(),
                    message: "Unsupported report category".to_string(),
                }],
            ));
        }
    }

    let (rows, total) = repository::list_reports(
        pool,
        status.as_deref(),
        category.as_deref(),
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let items = rows.into_iter().map(AdminReportResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

pub async fn update_report(
    pool: &PgPool,
    report_id: Uuid,
    req: UpdateReportRequest,
) -> Result<AdminReportResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let status = req.status.trim().to_ascii_uppercase();
    if !ALLOWED_REPORT_STATUSES.contains(&status.as_str()) {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "status".to_string(),
                message: "Must be one of PENDING, REVIEWED, RESOLVED, or REJECTED".to_string(),
            }],
        ));
    }

    let admin_note = normalize_optional_text(req.admin_note);

    let affected = repository::update_report(pool, report_id, &status, admin_note.as_deref())
        .await
        .map_err(AppError::from)?;

    if affected == 0 {
        return Err(AppError::NotFound("Report not found".to_string()));
    }

    let updated = repository::find_report_by_id(pool, report_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Report not found".to_string()))?;

    Ok(AdminReportResponse::from(updated))
}

pub async fn list_reviews(
    pool: &PgPool,
    query: AdminReviewsQuery,
) -> Result<PaginatedData<AdminReviewResponse>, AppError> {
    let pagination = PaginationParams {
        page: query.page,
        per_page: query.per_page,
    };

    if let Some(rating) = query.rating {
        if !(1..=5).contains(&rating) {
            return Err(AppError::validation(
                "Validation failed",
                vec![ErrorDetail {
                    field: "rating".to_string(),
                    message: "Rating filter must be between 1 and 5".to_string(),
                }],
            ));
        }
    }

    let search = normalize_optional_text(query.search);

    let (rows, total) = repository::list_reviews(
        pool,
        query.vendor_id,
        query.rating,
        search.as_deref(),
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let items = rows.into_iter().map(AdminReviewResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

pub async fn delete_review(pool: &PgPool, review_id: Uuid) -> Result<(), AppError> {
    let affected = reviews_repo::delete(pool, review_id)
        .await
        .map_err(AppError::from)?;

    if affected == 0 {
        return Err(AppError::NotFound("Review not found".to_string()));
    }

    Ok(())
}

fn normalize_optional_text(value: Option<String>) -> Option<String> {
    value
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
}

fn normalize_optional_upper(value: Option<String>) -> Option<String> {
    value
        .map(|s| s.trim().to_ascii_uppercase())
        .filter(|s| !s.is_empty())
}

fn validate_and_normalize_slug(raw: &str) -> Result<String, AppError> {
    let normalized = raw.trim().to_ascii_uppercase().replace(' ', "_");
    let valid = !normalized.is_empty()
        && normalized.len() <= 100
        && normalized
            .chars()
            .all(|c| c.is_ascii_uppercase() || c.is_ascii_digit() || c == '_' || c == '-');

    if !valid {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "slug".to_string(),
                message:
                    "Slug must contain only uppercase letters, numbers, underscores, or hyphens"
                        .to_string(),
            }],
        ));
    }

    Ok(normalized)
}

use std::path::Path;

use chrono::{DateTime, Utc};
use sqlx::PgPool;
use tokio::fs;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::validation::validate_image_upload;
use crate::infrastructure::firebase::FcmPayload;
use crate::modules::categories::repository as categories_repo;
use crate::modules::favorites::repository as favorites_repo;
use crate::modules::notifications::repository as notifications_repo;
use crate::modules::roles::model::ROLE_VENDOR;
use crate::modules::roles::repository as roles_repo;
use crate::modules::vendors::dto::{
    CreateVendorRequest, UpdateVendorRequest, VendorAvailabilityResponse, VendorCategorySummary,
    VendorDetailResponse, VendorLocationSummary, VendorProfileResponse, VendorScheduleSummary,
    VendorSessionResponse,
};
use crate::modules::vendors::model::{
    Vendor, VendorSession, AVAILABILITY_ACTIVE, AVAILABILITY_OFFLINE, AVAILABILITY_PAUSED,
    SESSION_ACTIVE, SESSION_ENDED, SESSION_PAUSED, VERIFICATION_REJECTED, VERIFICATION_VERIFIED,
};
use crate::modules::vendors::repository;
use crate::state::AppState;
use crate::websocket::events::{publish_event, PubSubEnvelope};
use crate::workers::notification::dispatch_push_async;

/// Classify location freshness into `"FRESH"`, `"STALE"`, or `None` when expired.
pub fn classify_location_freshness(
    updated_at: DateTime<Utc>,
    now: DateTime<Utc>,
    stale_seconds: u64,
    expired_seconds: u64,
) -> Option<&'static str> {
    let age_seconds = (now - updated_at).num_seconds().max(0) as u64;
    if age_seconds > expired_seconds {
        None
    } else if age_seconds > stale_seconds {
        Some("STALE")
    } else {
        Some("FRESH")
    }
}

fn session_metrics(session: Option<&VendorSession>) -> (Option<DateTime<Utc>>, Option<i64>) {
    match session {
        Some(s) => {
            let duration = (Utc::now() - s.started_at).num_seconds().max(0);
            (Some(s.started_at), Some(duration))
        }
        None => (None, None),
    }
}

async fn build_vendor_profile(
    pool: &PgPool,
    vendor: Vendor,
) -> Result<VendorProfileResponse, AppError> {
    let category = categories_repo::find_by_id(pool, vendor.category_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor category not found".to_string()))?;

    let rating = repository::get_rating_summary(pool, vendor.id)
        .await
        .map_err(AppError::from)?;

    let session = repository::find_open_session(pool, vendor.id)
        .await
        .map_err(AppError::from)?;

    let (active_since, active_duration_seconds) = session_metrics(session.as_ref());

    Ok(VendorProfileResponse {
        id: vendor.id,
        user_id: vendor.user_id,
        business_name: vendor.business_name,
        description: vendor.description,
        profile_image: vendor.profile_image,
        phone_number: vendor.phone_number,
        category: VendorCategorySummary::from(category),
        verification_status: vendor.verification_status,
        availability_status: vendor.availability_status,
        average_rating: rating.average_rating,
        review_count: rating.review_count,
        active_since,
        active_duration_seconds,
        created_at: vendor.created_at,
        updated_at: vendor.updated_at,
    })
}

/// Create a vendor profile for the authenticated user and automatically assign the `VENDOR` role.
pub async fn create_vendor(
    pool: &PgPool,
    user_id: Uuid,
    req: CreateVendorRequest,
) -> Result<VendorProfileResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let business_name = req.business_name.trim().to_string();
    let description = req
        .description
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);
    let phone_number = req
        .phone_number
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);
    let profile_image = req
        .profile_image
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);

    // Ensure selected category exists and is active
    categories_repo::find_active_by_id(pool, req.category_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor category not found or inactive".to_string()))?;

    if repository::find_by_user_id(pool, user_id)
        .await
        .map_err(AppError::from)?
        .is_some()
    {
        return Err(AppError::Conflict(
            "Vendor profile already exists for this user".to_string(),
        ));
    }

    let mut tx = pool.begin().await.map_err(AppError::from)?;

    let vendor = repository::create(
        &mut *tx,
        user_id,
        req.category_id,
        &business_name,
        description.as_deref(),
        phone_number.as_deref(),
        profile_image.as_deref(),
    )
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(ref db_err) if db_err.code().as_deref() == Some("23505") => {
            AppError::Conflict("Vendor profile already exists for this user".to_string())
        }
        other => AppError::from(other),
    })?;

    let vendor_role = roles_repo::find_by_name(&mut *tx, ROLE_VENDOR)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::internal(anyhow::anyhow!("VENDOR role missing in database")))?;

    roles_repo::assign_role(&mut *tx, user_id, vendor_role.id)
        .await
        .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    build_vendor_profile(pool, vendor).await
}

/// Fetch the authenticated user's own vendor profile.
pub async fn get_own_vendor(
    pool: &PgPool,
    user_id: Uuid,
) -> Result<VendorProfileResponse, AppError> {
    let vendor = repository::find_by_user_id(pool, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    build_vendor_profile(pool, vendor).await
}

/// Update mutable fields on the authenticated user's vendor profile.
pub async fn update_own_vendor(
    pool: &PgPool,
    user_id: Uuid,
    req: UpdateVendorRequest,
) -> Result<VendorProfileResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let existing = repository::find_by_user_id(pool, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    if let Some(category_id) = req.category_id {
        categories_repo::find_active_by_id(pool, category_id)
            .await
            .map_err(AppError::from)?
            .ok_or_else(|| {
                AppError::NotFound("Vendor category not found or inactive".to_string())
            })?;
    }

    let business_name = req.business_name.as_deref().map(str::trim);
    let description = req.description.as_deref().map(str::trim);
    let phone_number = req.phone_number.as_deref().map(str::trim);
    let profile_image = req.profile_image.as_deref().map(str::trim);

    let updated = repository::update(
        pool,
        existing.id,
        req.category_id,
        business_name,
        description,
        phone_number,
        profile_image,
    )
    .await
    .map_err(AppError::from)?;

    build_vendor_profile(pool, updated).await
}

/// Upload and attach a business profile image for the authenticated user's vendor.
pub async fn upload_vendor_avatar(
    pool: &PgPool,
    upload_dir: &str,
    user_id: Uuid,
    bytes: &[u8],
) -> Result<VendorProfileResponse, AppError> {
    let existing = repository::find_by_user_id(pool, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    let ext = validate_image_upload(bytes, "avatar")?;

    let vendor_dir = Path::new(upload_dir).join("vendors");
    fs::create_dir_all(&vendor_dir)
        .await
        .map_err(|err| AppError::internal(anyhow::anyhow!("failed to create vendor dir: {err}")))?;

    let filename = format!("{}-{}.{ext}", existing.id, Uuid::new_v4());
    let file_path = vendor_dir.join(&filename);
    fs::write(&file_path, bytes).await.map_err(|err| {
        AppError::internal(anyhow::anyhow!("failed to write vendor image: {err}"))
    })?;

    let public_path = format!("/uploads/vendors/{filename}");
    let updated = repository::update_profile_image(pool, existing.id, &public_path)
        .await
        .map_err(AppError::from)?;

    build_vendor_profile(pool, updated).await
}

/// Fetch public vendor detail for buyers. Hides location when offline, paused, or expired.
pub async fn get_vendor_detail(
    state: &AppState,
    vendor_id: Uuid,
) -> Result<VendorDetailResponse, AppError> {
    let vendor = repository::find_by_id(&state.db, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    let category = categories_repo::find_by_id(&state.db, vendor.category_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor category not found".to_string()))?;

    let rating = repository::get_rating_summary(&state.db, vendor.id)
        .await
        .map_err(AppError::from)?;

    let schedules = repository::get_active_schedules(&state.db, vendor.id)
        .await
        .map_err(AppError::from)?
        .into_iter()
        .map(VendorScheduleSummary::from)
        .collect();

    let session = repository::find_open_session(&state.db, vendor.id)
        .await
        .map_err(AppError::from)?;
    let (active_since, active_duration_seconds) = session_metrics(session.as_ref());

    // Privacy rule: only expose location while vendor is ACTIVE and location is not expired.
    let latest_location = if vendor.availability_status == AVAILABILITY_ACTIVE {
        let loc_opt = repository::get_latest_location(&state.db, vendor.id)
            .await
            .map_err(AppError::from)?;

        loc_opt.and_then(|loc| {
            let freshness = classify_location_freshness(
                loc.location_updated_at,
                Utc::now(),
                state.config.location_stale_seconds,
                state.config.location_expired_seconds,
            )?;
            Some(VendorLocationSummary {
                latitude: loc.latitude,
                longitude: loc.longitude,
                accuracy: loc.accuracy,
                location_status: freshness.to_string(),
                location_updated_at: loc.location_updated_at,
            })
        })
    } else {
        None
    };

    Ok(VendorDetailResponse {
        id: vendor.id,
        business_name: vendor.business_name,
        description: vendor.description,
        profile_image: vendor.profile_image,
        phone_number: vendor.phone_number,
        category: VendorCategorySummary::from(category),
        verification_status: vendor.verification_status,
        availability_status: vendor.availability_status,
        average_rating: rating.average_rating,
        review_count: rating.review_count,
        active_since,
        active_duration_seconds,
        schedules,
        latest_location,
        created_at: vendor.created_at,
        updated_at: vendor.updated_at,
    })
}

/// Start (or resume) selling mode for the authenticated vendor.
pub async fn start_selling(
    state: &AppState,
    user_id: Uuid,
) -> Result<VendorAvailabilityResponse, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let vendor = repository::find_by_user_id_for_update(&mut *tx, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    if vendor.verification_status == VERIFICATION_REJECTED {
        return Err(AppError::Forbidden(
            "Rejected vendor cannot start selling".to_string(),
        ));
    }

    let was_offline = vendor.availability_status == AVAILABILITY_OFFLINE;

    let updated = repository::update_availability_status(&mut *tx, vendor.id, AVAILABILITY_ACTIVE)
        .await
        .map_err(AppError::from)?;

    let session = match repository::find_open_session(&mut *tx, vendor.id)
        .await
        .map_err(AppError::from)?
    {
        Some(open) if open.status == SESSION_ACTIVE => open,
        Some(open) => {
            repository::update_session_status(&mut *tx, open.id, SESSION_ACTIVE, None, None)
                .await
                .map_err(AppError::from)?
        }
        None => repository::create_session(&mut *tx, vendor.id)
            .await
            .map_err(AppError::from)?,
    };

    // Notify favoriting buyers ONLY on fresh OFFLINE -> ACTIVE transition to prevent spam (PRD Section 6.12).
    let followers_to_notify = if was_offline {
        let followers = favorites_repo::find_follower_user_ids(&mut *tx, updated.id)
            .await
            .map_err(AppError::from)?;
        let title = format!("{} Mulai Berjualan", updated.business_name);
        let body = format!(
            "{} kini aktif dan mulai membagikan lokasi.",
            updated.business_name
        );
        for follower_id in &followers {
            notifications_repo::create(
                &mut *tx,
                *follower_id,
                &title,
                &body,
                "FAVORITE_VENDOR_ACTIVE",
                Some(updated.id),
            )
            .await
            .map_err(AppError::from)?;
        }
        Some((followers, title, body))
    } else {
        None
    };

    tx.commit().await.map_err(AppError::from)?;

    if let Some((followers, title, body)) = followers_to_notify {
        for follower_id in followers {
            dispatch_push_async(
                state.clone(),
                follower_id,
                FcmPayload {
                    title: title.clone(),
                    body: body.clone(),
                    notification_type: "FAVORITE_VENDOR_ACTIVE".to_string(),
                    reference_id: Some(updated.id),
                },
            );
        }
    }

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::VendorStatusChanged {
            vendor_id: updated.id,
            is_verified: updated.verification_status == VERIFICATION_VERIFIED,
            availability_status: updated.availability_status.clone(),
            updated_at: updated.updated_at,
        },
    )
    .await;

    let (active_since, active_duration_seconds) = session_metrics(Some(&session));
    Ok(VendorAvailabilityResponse {
        vendor_id: updated.id,
        availability_status: updated.availability_status,
        active_since,
        active_duration_seconds,
        updated_at: updated.updated_at,
    })
}

/// Temporarily pause selling mode without ending the current session.
pub async fn pause_selling(
    state: &AppState,
    user_id: Uuid,
) -> Result<VendorAvailabilityResponse, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let vendor = repository::find_by_user_id_for_update(&mut *tx, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    if vendor.availability_status == AVAILABILITY_OFFLINE {
        return Err(AppError::Conflict(
            "Cannot pause while vendor is offline".to_string(),
        ));
    }

    let updated = repository::update_availability_status(&mut *tx, vendor.id, AVAILABILITY_PAUSED)
        .await
        .map_err(AppError::from)?;

    let now = Utc::now();
    let session = match repository::find_open_session(&mut *tx, vendor.id)
        .await
        .map_err(AppError::from)?
    {
        Some(open) => {
            let paused_at = open.paused_at.unwrap_or(now);
            Some(
                repository::update_session_status(
                    &mut *tx,
                    open.id,
                    SESSION_PAUSED,
                    Some(paused_at),
                    None,
                )
                .await
                .map_err(AppError::from)?,
            )
        }
        None => None,
    };

    tx.commit().await.map_err(AppError::from)?;

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::VendorStatusChanged {
            vendor_id: updated.id,
            is_verified: updated.verification_status == VERIFICATION_VERIFIED,
            availability_status: updated.availability_status.clone(),
            updated_at: updated.updated_at,
        },
    )
    .await;

    let (active_since, active_duration_seconds) = session_metrics(session.as_ref());
    Ok(VendorAvailabilityResponse {
        vendor_id: updated.id,
        availability_status: updated.availability_status,
        active_since,
        active_duration_seconds,
        updated_at: updated.updated_at,
    })
}

/// Stop selling mode (idempotent), end any open session, and remove active location row.
pub async fn stop_selling(
    state: &AppState,
    user_id: Uuid,
) -> Result<VendorAvailabilityResponse, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let vendor = repository::find_by_user_id_for_update(&mut *tx, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    let updated = repository::update_availability_status(&mut *tx, vendor.id, AVAILABILITY_OFFLINE)
        .await
        .map_err(AppError::from)?;

    if let Some(open) = repository::find_open_session(&mut *tx, vendor.id)
        .await
        .map_err(AppError::from)?
    {
        repository::update_session_status(
            &mut *tx,
            open.id,
            SESSION_ENDED,
            open.paused_at,
            Some(Utc::now()),
        )
        .await
        .map_err(AppError::from)?;
    }

    // Location privacy rule: remove active position when vendor stops selling.
    repository::delete_vendor_location(&mut *tx, vendor.id)
        .await
        .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::VendorStatusChanged {
            vendor_id: updated.id,
            is_verified: updated.verification_status == VERIFICATION_VERIFIED,
            availability_status: updated.availability_status.clone(),
            updated_at: updated.updated_at,
        },
    )
    .await;

    Ok(VendorAvailabilityResponse {
        vendor_id: updated.id,
        availability_status: updated.availability_status,
        active_since: None,
        active_duration_seconds: None,
        updated_at: updated.updated_at,
    })
}

/// List selling session activity history for the authenticated vendor.
pub async fn list_my_sessions(
    pool: &PgPool,
    user_id: Uuid,
    pagination: PaginationParams,
) -> Result<PaginatedData<VendorSessionResponse>, AppError> {
    let vendor = repository::find_by_user_id(pool, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    let (rows, total) = repository::list_sessions_for_vendor(
        pool,
        vendor.id,
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let now = Utc::now();
    let items = rows
        .into_iter()
        .map(|s| {
            let end_ref = s.ended_at.unwrap_or(now);
            let duration_seconds = (end_ref - s.started_at).num_seconds().max(0);
            VendorSessionResponse {
                id: s.id,
                vendor_id: s.vendor_id,
                started_at: s.started_at,
                paused_at: s.paused_at,
                ended_at: s.ended_at,
                status: s.status,
                duration_seconds,
            }
        })
        .collect();

    Ok(PaginatedData::new(items, pagination, total))
}

#[cfg(test)]
mod tests {
    use chrono::Duration;

    use super::*;

    #[test]
    fn classifies_location_freshness_thresholds() {
        let now = Utc::now();
        assert_eq!(
            classify_location_freshness(now - Duration::seconds(15), now, 60, 120),
            Some("FRESH")
        );
        assert_eq!(
            classify_location_freshness(now - Duration::seconds(60), now, 60, 120),
            Some("FRESH")
        );
        assert_eq!(
            classify_location_freshness(now - Duration::seconds(90), now, 60, 120),
            Some("STALE")
        );
        assert_eq!(
            classify_location_freshness(now - Duration::seconds(120), now, 60, 120),
            Some("STALE")
        );
        assert_eq!(
            classify_location_freshness(now - Duration::seconds(121), now, 60, 120),
            None
        );
    }
}

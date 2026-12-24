use chrono::{Duration, Utc};
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::response::ErrorDetail;
use crate::common::validation::validate_coordinates;
use crate::modules::locations::dto::{
    NearbyVendorResponse, NearbyVendorsQuery, UpdateLocationRequest, VendorLocationResponse,
};
use crate::modules::locations::repository;
use crate::modules::vendors::model::{AVAILABILITY_ACTIVE, VERIFICATION_VERIFIED};
use crate::modules::vendors::repository as vendors_repo;
use crate::modules::vendors::service::classify_location_freshness;
use crate::state::AppState;
use crate::websocket::events::{publish_event, PubSubEnvelope};

pub const DEFAULT_NEARBY_RADIUS_METERS: f64 = 500.0;
pub const MAX_NEARBY_RADIUS_METERS: f64 = 5000.0;
const MAX_FUTURE_TIMESTAMP_SKEW_SECONDS: i64 = 60;

/// Validate and persist a vendor's live GPS location, then publish real-time update via Redis.
pub async fn update_my_location(
    state: &AppState,
    user_id: Uuid,
    req: UpdateLocationRequest,
) -> Result<VendorLocationResponse, AppError> {
    validate_coordinates(req.latitude, req.longitude)?;
    validate_location_metrics(req.accuracy, req.speed, req.heading)?;

    let now = Utc::now();
    let recorded_at = req.recorded_at.unwrap_or(now);
    if recorded_at > now + Duration::seconds(MAX_FUTURE_TIMESTAMP_SKEW_SECONDS) {
        return Err(AppError::validation(
            "Invalid location timestamp",
            vec![ErrorDetail {
                field: "recorded_at".to_string(),
                message: "Location timestamp must not be more than 60 seconds in the future"
                    .to_string(),
            }],
        ));
    }

    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let vendor = vendors_repo::find_by_user_id_for_update(&mut *tx, user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    if vendor.availability_status != AVAILABILITY_ACTIVE {
        return Err(AppError::Conflict(
            "Vendor must be ACTIVE to update location".to_string(),
        ));
    }

    // Ignore/reject stale out-of-order GPS updates.
    if let Some(existing) = repository::find_by_vendor_id_for_update(&mut *tx, vendor.id)
        .await
        .map_err(AppError::from)?
    {
        if recorded_at < existing.location_updated_at {
            return Err(AppError::Conflict(
                "Location timestamp is older than the latest recorded location".to_string(),
            ));
        }
    }

    let saved = repository::upsert_location(
        &mut *tx,
        vendor.id,
        req.latitude,
        req.longitude,
        req.accuracy,
        req.speed,
        req.heading,
        recorded_at,
    )
    .await
    .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    let freshness = classify_location_freshness(
        saved.location_updated_at,
        Utc::now(),
        state.config.location_stale_seconds,
        state.config.location_expired_seconds,
    )
    .unwrap_or("EXPIRED");

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::VendorLocationUpdated {
            vendor_id: vendor.id,
            business_name: vendor.business_name,
            category_id: vendor.category_id,
            is_verified: vendor.verification_status == VERIFICATION_VERIFIED,
            latitude: saved.latitude,
            longitude: saved.longitude,
            accuracy: saved.accuracy,
            updated_at: saved.location_updated_at,
        },
    )
    .await;

    Ok(VendorLocationResponse {
        vendor_id: saved.vendor_id,
        latitude: saved.latitude,
        longitude: saved.longitude,
        accuracy: saved.accuracy,
        speed: saved.speed,
        heading: saved.heading,
        location_status: freshness.to_string(),
        location_updated_at: saved.location_updated_at,
        received_at: saved.received_at,
    })
}

/// Find active, non-expired vendors within the specified radius using PostGIS.
pub async fn find_nearby_vendors(
    state: &AppState,
    query: NearbyVendorsQuery,
) -> Result<Vec<NearbyVendorResponse>, AppError> {
    validate_coordinates(query.latitude, query.longitude)?;

    let radius = query.radius.unwrap_or(DEFAULT_NEARBY_RADIUS_METERS);
    if !radius.is_finite() || !(1.0..=MAX_NEARBY_RADIUS_METERS).contains(&radius) {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "radius".to_string(),
                message: "Radius must be between 1 and 5000 meters".to_string(),
            }],
        ));
    }

    let rows = repository::find_nearby_vendors(
        &state.db,
        query.longitude,
        query.latitude,
        radius,
        query.category_id,
        state.config.location_expired_seconds as f64,
        state.config.allow_unverified_vendors_in_discovery,
    )
    .await
    .map_err(AppError::from)?;

    let now = Utc::now();
    let results = rows
        .into_iter()
        .filter_map(|row| {
            let freshness = classify_location_freshness(
                row.location_updated_at,
                now,
                state.config.location_stale_seconds,
                state.config.location_expired_seconds,
            )?;

            Some(NearbyVendorResponse {
                vendor_id: row.vendor_id,
                business_name: row.business_name,
                category_id: row.category_id,
                category_name: row.category_name,
                category_slug: row.category_slug,
                profile_image: row.profile_image,
                latitude: row.latitude,
                longitude: row.longitude,
                accuracy: row.accuracy,
                distance_meters: row.distance_meters,
                location_status: freshness.to_string(),
                location_updated_at: row.location_updated_at,
            })
        })
        .collect();

    Ok(results)
}

/// Fetch the latest non-expired location for a specific active vendor.
pub async fn get_vendor_latest_location(
    state: &AppState,
    requester_user_id: Uuid,
    vendor_id: Uuid,
) -> Result<VendorLocationResponse, AppError> {
    let vendor = vendors_repo::find_by_id(&state.db, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    let is_owner = vendor.user_id == requester_user_id;
    let is_visible = vendor.verification_status == VERIFICATION_VERIFIED
        || state.config.allow_unverified_vendors_in_discovery
        || is_owner;

    if vendor.availability_status != AVAILABILITY_ACTIVE || !is_visible {
        return Err(AppError::NotFound(
            "Active vendor location not available".to_string(),
        ));
    }

    let loc = repository::find_by_vendor_id(&state.db, vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Active vendor location not available".to_string()))?;

    let freshness = classify_location_freshness(
        loc.location_updated_at,
        Utc::now(),
        state.config.location_stale_seconds,
        state.config.location_expired_seconds,
    )
    .ok_or_else(|| AppError::NotFound("Active vendor location not available".to_string()))?;

    Ok(VendorLocationResponse {
        vendor_id: loc.vendor_id,
        latitude: loc.latitude,
        longitude: loc.longitude,
        accuracy: loc.accuracy,
        speed: loc.speed,
        heading: loc.heading,
        location_status: freshness.to_string(),
        location_updated_at: loc.location_updated_at,
        received_at: loc.received_at,
    })
}

fn validate_location_metrics(
    accuracy: f64,
    speed: Option<f64>,
    heading: Option<f64>,
) -> Result<(), AppError> {
    let mut details = Vec::new();

    if !accuracy.is_finite() || accuracy < 0.0 {
        details.push(ErrorDetail {
            field: "accuracy".to_string(),
            message: "Accuracy must be a finite non-negative number".to_string(),
        });
    }

    if let Some(s) = speed {
        if !s.is_finite() || s < 0.0 {
            details.push(ErrorDetail {
                field: "speed".to_string(),
                message: "Speed must be a finite non-negative number".to_string(),
            });
        }
    }

    if let Some(h) = heading {
        if !h.is_finite() || !(0.0..=360.0).contains(&h) {
            details.push(ErrorDetail {
                field: "heading".to_string(),
                message: "Heading must be a finite number between 0 and 360".to_string(),
            });
        }
    }

    if !details.is_empty() {
        return Err(AppError::validation("Validation failed", details));
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_location_metrics_properly() {
        assert!(validate_location_metrics(5.0, Some(2.5), Some(180.0)).is_ok());
        assert!(validate_location_metrics(-1.0, None, None).is_err());
        assert!(validate_location_metrics(5.0, Some(-0.1), None).is_err());
        assert!(validate_location_metrics(5.0, None, Some(361.0)).is_err());
    }
}

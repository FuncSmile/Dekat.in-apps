use chrono::{Duration, Utc};
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::ErrorDetail;
use crate::common::validation::validate_coordinates;
use crate::infrastructure::firebase::FcmPayload;
use crate::modules::notifications::repository as notifications_repo;
use crate::modules::requests::dto::{
    CreateWaitRequestDto, ListMyRequestsQuery, WaitRequestResponse,
};
use crate::modules::requests::model::{
    ALL_STATUSES, STATUS_ACCEPTED, STATUS_CANCELLED, STATUS_COMPLETED, STATUS_EXPIRED,
    STATUS_PENDING, STATUS_REJECTED,
};
use crate::modules::requests::repository;
use crate::modules::vendors::model::{AVAILABILITY_ACTIVE, VERIFICATION_VERIFIED};
use crate::modules::vendors::repository as vendors_repo;
use crate::state::AppState;
use crate::websocket::events::{publish_event, PubSubEnvelope, ServerEvent};
use crate::workers::notification::dispatch_push_async;

/// Create a new "Tunggu di Sini" request from a buyer to an active vendor.
pub async fn create_request(
    state: &AppState,
    buyer_id: Uuid,
    req: CreateWaitRequestDto,
) -> Result<WaitRequestResponse, AppError> {
    req.validate().map_err(AppError::from)?;
    validate_coordinates(req.latitude, req.longitude)?;

    let vendor = vendors_repo::find_by_id(&state.db, req.vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    if vendor.user_id == buyer_id {
        return Err(AppError::BadRequest(
            "You cannot send a wait request to your own vendor account".to_string(),
        ));
    }

    let is_visible = vendor.verification_status == VERIFICATION_VERIFIED
        || state.config.allow_unverified_vendors_in_discovery;
    if vendor.availability_status != AVAILABILITY_ACTIVE || !is_visible {
        return Err(AppError::Conflict(
            "Vendor is not currently active".to_string(),
        ));
    }

    let note = req
        .note
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);

    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    if repository::has_active_pending_request(&mut *tx, buyer_id, vendor.id)
        .await
        .map_err(AppError::from)?
    {
        return Err(AppError::Conflict(
            "You already have a pending wait request for this vendor".to_string(),
        ));
    }

    let expires_at =
        Utc::now() + Duration::minutes(state.config.wait_request_expires_minutes as i64);

    let request_id = repository::create(
        &mut *tx,
        buyer_id,
        vendor.id,
        req.latitude,
        req.longitude,
        note.as_deref(),
        expires_at,
    )
    .await
    .map_err(AppError::from)?;

    notifications_repo::create(
        &mut *tx,
        vendor.user_id,
        "Permintaan Tunggu Baru",
        "Ada pembeli yang meminta Anda menunggu di lokasi pertemuan.",
        "WAIT_REQUEST_CREATED",
        Some(request_id),
    )
    .await
    .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    dispatch_push_async(
        state.clone(),
        vendor.user_id,
        FcmPayload {
            title: "Permintaan Tunggu Baru".to_string(),
            body: "Ada pembeli yang meminta Anda menunggu di lokasi pertemuan.".to_string(),
            notification_type: "WAIT_REQUEST_CREATED".to_string(),
            reference_id: Some(request_id),
        },
    );

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::UserDirectEvent {
            user_id: vendor.user_id,
            event: ServerEvent::WaitRequestCreated {
                request_id,
                buyer_id,
                vendor_id: vendor.id,
                status: STATUS_PENDING.to_string(),
            },
        },
    )
    .await;

    let enriched = repository::find_by_id_enriched(&state.db, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    Ok(WaitRequestResponse::from(enriched))
}

/// List wait requests belonging to the authenticated user (as buyer, vendor, or both).
pub async fn list_my_requests(
    state: &AppState,
    user_id: Uuid,
    query: ListMyRequestsQuery,
) -> Result<PaginatedData<WaitRequestResponse>, AppError> {
    let role_filter = match query
        .role
        .as_deref()
        .map(|s| s.trim().to_ascii_lowercase())
        .filter(|s| !s.is_empty())
    {
        None => None,
        Some(r) if r == "buyer" || r == "vendor" => Some(r),
        Some(_) => {
            return Err(AppError::validation(
                "Validation failed",
                vec![ErrorDetail {
                    field: "role".to_string(),
                    message: "Role filter must be 'buyer' or 'vendor'".to_string(),
                }],
            ));
        }
    };

    let status_filter = match query
        .status
        .as_deref()
        .map(|s| s.trim().to_ascii_uppercase())
        .filter(|s| !s.is_empty())
    {
        None => None,
        Some(s) if ALL_STATUSES.contains(&s.as_str()) => Some(s),
        Some(_) => {
            return Err(AppError::validation(
                "Validation failed",
                vec![ErrorDetail {
                    field: "status".to_string(),
                    message: "Invalid wait request status filter".to_string(),
                }],
            ));
        }
    };

    let pagination = PaginationParams {
        page: query.page,
        per_page: query.per_page,
    };

    let (rows, total) = repository::list_for_user(
        &state.db,
        user_id,
        role_filter.as_deref(),
        status_filter.as_deref(),
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let items = rows.into_iter().map(WaitRequestResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

/// Get a single wait request detail; only the buyer or the target vendor may view it.
pub async fn get_request_detail(
    state: &AppState,
    user_id: Uuid,
    request_id: Uuid,
) -> Result<WaitRequestResponse, AppError> {
    let row = repository::find_by_id_enriched(&state.db, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    if row.buyer_id != user_id && row.vendor_user_id != user_id {
        return Err(AppError::Forbidden(
            "You do not have access to this wait request".to_string(),
        ));
    }

    Ok(WaitRequestResponse::from(row))
}

/// Accept a PENDING wait request on behalf of the target vendor.
pub async fn accept_request(
    state: &AppState,
    vendor_user_id: Uuid,
    request_id: Uuid,
) -> Result<WaitRequestResponse, AppError> {
    respond_to_request(state, vendor_user_id, request_id, STATUS_ACCEPTED).await
}

/// Reject a PENDING wait request on behalf of the target vendor.
pub async fn reject_request(
    state: &AppState,
    vendor_user_id: Uuid,
    request_id: Uuid,
) -> Result<WaitRequestResponse, AppError> {
    respond_to_request(state, vendor_user_id, request_id, STATUS_REJECTED).await
}

async fn respond_to_request(
    state: &AppState,
    vendor_user_id: Uuid,
    request_id: Uuid,
    target_status: &str,
) -> Result<WaitRequestResponse, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let locked = repository::find_by_id_for_update(&mut *tx, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    let vendor = vendors_repo::find_by_id(&mut *tx, locked.vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    if vendor.user_id != vendor_user_id {
        return Err(AppError::Forbidden(
            "You can only respond to wait requests addressed to your vendor account".to_string(),
        ));
    }

    if locked.status != STATUS_PENDING {
        return Err(AppError::Conflict(format!(
            "Cannot transition wait request from '{}' to '{target_status}'",
            locked.status
        )));
    }

    if locked.expires_at <= Utc::now() {
        repository::update_status(&mut *tx, request_id, STATUS_EXPIRED, false, false)
            .await
            .map_err(AppError::from)?;
        notifications_repo::create(
            &mut *tx,
            locked.buyer_id,
            "Permintaan Kedaluwarsa",
            &format!(
                "Permintaan tunggu ke {} telah kedaluwarsa.",
                vendor.business_name
            ),
            "WAIT_REQUEST_EXPIRED",
            Some(request_id),
        )
        .await
        .map_err(AppError::from)?;
        tx.commit().await.map_err(AppError::from)?;

        let mut redis_conn = state.redis.clone();
        publish_event(
            &mut redis_conn,
            &PubSubEnvelope::UserDirectEvent {
                user_id: locked.buyer_id,
                event: ServerEvent::WaitRequestExpired {
                    request_id,
                    buyer_id: locked.buyer_id,
                    vendor_id: locked.vendor_id,
                    status: STATUS_EXPIRED.to_string(),
                },
            },
        )
        .await;

        return Err(AppError::Conflict("Wait request has expired".to_string()));
    }

    repository::update_status(&mut *tx, request_id, target_status, true, false)
        .await
        .map_err(AppError::from)?;

    let (title, body, notif_type, ws_event) = if target_status == STATUS_ACCEPTED {
        (
            "Permintaan Diterima",
            format!("{} menerima permintaan tunggu Anda.", vendor.business_name),
            "WAIT_REQUEST_ACCEPTED",
            ServerEvent::WaitRequestAccepted {
                request_id,
                buyer_id: locked.buyer_id,
                vendor_id: locked.vendor_id,
                status: STATUS_ACCEPTED.to_string(),
            },
        )
    } else {
        (
            "Permintaan Ditolak",
            format!(
                "{} tidak dapat memenuhi permintaan tunggu Anda saat ini.",
                vendor.business_name
            ),
            "WAIT_REQUEST_REJECTED",
            ServerEvent::WaitRequestRejected {
                request_id,
                buyer_id: locked.buyer_id,
                vendor_id: locked.vendor_id,
                status: STATUS_REJECTED.to_string(),
            },
        )
    };

    notifications_repo::create(
        &mut *tx,
        locked.buyer_id,
        title,
        &body,
        notif_type,
        Some(request_id),
    )
    .await
    .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    dispatch_push_async(
        state.clone(),
        locked.buyer_id,
        FcmPayload {
            title: title.to_string(),
            body,
            notification_type: notif_type.to_string(),
            reference_id: Some(request_id),
        },
    );

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::UserDirectEvent {
            user_id: locked.buyer_id,
            event: ws_event,
        },
    )
    .await;

    let enriched = repository::find_by_id_enriched(&state.db, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    Ok(WaitRequestResponse::from(enriched))
}

/// Cancel a PENDING wait request on behalf of its owning buyer.
pub async fn cancel_request(
    state: &AppState,
    buyer_user_id: Uuid,
    request_id: Uuid,
) -> Result<WaitRequestResponse, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let locked = repository::find_by_id_for_update(&mut *tx, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    if locked.buyer_id != buyer_user_id {
        return Err(AppError::Forbidden(
            "You can only cancel your own wait requests".to_string(),
        ));
    }

    if locked.status != STATUS_PENDING {
        return Err(AppError::Conflict(
            "Only PENDING wait requests can be cancelled".to_string(),
        ));
    }

    if locked.expires_at <= Utc::now() {
        repository::update_status(&mut *tx, request_id, STATUS_EXPIRED, false, false)
            .await
            .map_err(AppError::from)?;
        tx.commit().await.map_err(AppError::from)?;
        return Err(AppError::Conflict("Wait request has expired".to_string()));
    }

    let vendor = vendors_repo::find_by_id(&mut *tx, locked.vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    repository::update_status(&mut *tx, request_id, STATUS_CANCELLED, false, false)
        .await
        .map_err(AppError::from)?;

    notifications_repo::create(
        &mut *tx,
        vendor.user_id,
        "Permintaan Dibatalkan",
        "Pembeli membatalkan permintaan tunggu.",
        "WAIT_REQUEST_CANCELLED",
        Some(request_id),
    )
    .await
    .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    dispatch_push_async(
        state.clone(),
        vendor.user_id,
        FcmPayload {
            title: "Permintaan Dibatalkan".to_string(),
            body: "Pembeli membatalkan permintaan tunggu.".to_string(),
            notification_type: "WAIT_REQUEST_CANCELLED".to_string(),
            reference_id: Some(request_id),
        },
    );

    let mut redis_conn = state.redis.clone();
    publish_event(
        &mut redis_conn,
        &PubSubEnvelope::UserDirectEvent {
            user_id: vendor.user_id,
            event: ServerEvent::WaitRequestCancelled {
                request_id,
                buyer_id: locked.buyer_id,
                vendor_id: locked.vendor_id,
                status: STATUS_CANCELLED.to_string(),
            },
        },
    )
    .await;

    let enriched = repository::find_by_id_enriched(&state.db, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    Ok(WaitRequestResponse::from(enriched))
}

/// Mark an ACCEPTED wait request as COMPLETED by either the buyer or target vendor.
pub async fn complete_request(
    state: &AppState,
    actor_user_id: Uuid,
    request_id: Uuid,
) -> Result<WaitRequestResponse, AppError> {
    let mut tx = state.db.begin().await.map_err(AppError::from)?;

    let locked = repository::find_by_id_for_update(&mut *tx, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    let vendor = vendors_repo::find_by_id(&mut *tx, locked.vendor_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor not found".to_string()))?;

    if locked.buyer_id != actor_user_id && vendor.user_id != actor_user_id {
        return Err(AppError::Forbidden(
            "You do not have permission to complete this wait request".to_string(),
        ));
    }

    if locked.status != STATUS_ACCEPTED {
        return Err(AppError::Conflict(
            "Only ACCEPTED wait requests can be completed".to_string(),
        ));
    }

    repository::update_status(&mut *tx, request_id, STATUS_COMPLETED, false, true)
        .await
        .map_err(AppError::from)?;

    let counterpart_user_id = if actor_user_id == locked.buyer_id {
        vendor.user_id
    } else {
        locked.buyer_id
    };

    notifications_repo::create(
        &mut *tx,
        counterpart_user_id,
        "Permintaan Selesai",
        "Aktivitas permintaan tunggu telah ditandai selesai.",
        "WAIT_REQUEST_COMPLETED",
        Some(request_id),
    )
    .await
    .map_err(AppError::from)?;

    tx.commit().await.map_err(AppError::from)?;

    let completed_event = ServerEvent::WaitRequestCompleted {
        request_id,
        buyer_id: locked.buyer_id,
        vendor_id: locked.vendor_id,
        status: STATUS_COMPLETED.to_string(),
    };

    let mut redis_conn = state.redis.clone();
    for target in [locked.buyer_id, vendor.user_id] {
        publish_event(
            &mut redis_conn,
            &PubSubEnvelope::UserDirectEvent {
                user_id: target,
                event: completed_event.clone(),
            },
        )
        .await;
    }

    let enriched = repository::find_by_id_enriched(&state.db, request_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Wait request not found".to_string()))?;

    Ok(WaitRequestResponse::from(enriched))
}

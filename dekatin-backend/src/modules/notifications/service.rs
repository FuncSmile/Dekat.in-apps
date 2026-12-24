use sqlx::PgPool;
use uuid::Uuid;
use validator::Validate;

use crate::common::error::AppError;
use crate::common::pagination::{PaginatedData, PaginationParams};
use crate::common::response::ErrorDetail;
use crate::modules::notifications::dto::{
    DeviceTokenResponse, ListNotificationsQuery, NotificationResponse, RegisterDeviceTokenRequest,
};
use crate::modules::notifications::model::{PLATFORM_ANDROID, PLATFORM_IOS, PLATFORM_WEB};
use crate::modules::notifications::repository;

/// List notifications for the authenticated user.
pub async fn list_notifications(
    pool: &PgPool,
    user_id: Uuid,
    query: ListNotificationsQuery,
) -> Result<PaginatedData<NotificationResponse>, AppError> {
    let pagination = PaginationParams {
        page: query.page,
        per_page: query.per_page,
    };

    let (rows, total) = repository::list_for_user(
        pool,
        user_id,
        query.unread_only.unwrap_or(false),
        pagination.limit(),
        pagination.offset(),
    )
    .await
    .map_err(AppError::from)?;

    let items = rows.into_iter().map(NotificationResponse::from).collect();
    Ok(PaginatedData::new(items, pagination, total))
}

/// Mark a notification as read (ownership enforced).
pub async fn mark_as_read(
    pool: &PgPool,
    user_id: Uuid,
    notification_id: Uuid,
) -> Result<NotificationResponse, AppError> {
    let existing = repository::find_by_id(pool, notification_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Notification not found".to_string()))?;

    if existing.user_id != user_id {
        return Err(AppError::Forbidden(
            "You can only update your own notifications".to_string(),
        ));
    }

    let updated = repository::mark_read(pool, notification_id)
        .await
        .map_err(AppError::from)?;

    Ok(NotificationResponse::from(updated))
}

/// Register or reassign an FCM device token for the authenticated user.
pub async fn register_device_token(
    pool: &PgPool,
    user_id: Uuid,
    req: RegisterDeviceTokenRequest,
) -> Result<DeviceTokenResponse, AppError> {
    req.validate().map_err(AppError::from)?;

    let platform = req.platform.trim().to_ascii_uppercase();
    if platform != PLATFORM_ANDROID && platform != PLATFORM_IOS && platform != PLATFORM_WEB {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "platform".to_string(),
                message: "Platform must be ANDROID, IOS, or WEB".to_string(),
            }],
        ));
    }

    let token = req.token.trim();
    let saved = repository::upsert_device_token(pool, user_id, token, &platform)
        .await
        .map_err(AppError::from)?;

    Ok(DeviceTokenResponse::from(saved))
}

/// Remove an FCM device token owned by the authenticated user.
pub async fn remove_device_token(
    pool: &PgPool,
    user_id: Uuid,
    token: &str,
) -> Result<(), AppError> {
    let trimmed = token.trim();
    if trimmed.is_empty() {
        return Err(AppError::BadRequest("Device token is required".to_string()));
    }

    let deleted = repository::delete_device_token_for_user(pool, user_id, trimmed)
        .await
        .map_err(AppError::from)?;

    if deleted == 0 {
        return Err(AppError::NotFound("Device token not found".to_string()));
    }

    Ok(())
}

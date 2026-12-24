use chrono::NaiveTime;
use sqlx::PgPool;
use uuid::Uuid;

use crate::common::error::AppError;
use crate::common::response::ErrorDetail;
use crate::modules::schedules::dto::{
    CreateScheduleRequest, ScheduleResponse, UpdateScheduleRequest,
};
use crate::modules::schedules::repository;
use crate::modules::vendors::repository as vendors_repo;

fn parse_hh_mm(raw: &str, field: &str) -> Result<NaiveTime, AppError> {
    NaiveTime::parse_from_str(raw.trim(), "%H:%M").map_err(|_| {
        AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: field.to_string(),
                message: "Time must use HH:MM 24-hour format (e.g. 06:00)".to_string(),
            }],
        )
    })
}

fn validate_day_of_week(day: i16) -> Result<(), AppError> {
    if !(0..=6).contains(&day) {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "day_of_week".to_string(),
                message: "day_of_week must be between 0 (Sunday) and 6 (Saturday)".to_string(),
            }],
        ));
    }
    Ok(())
}

fn validate_time_range(start: NaiveTime, end: NaiveTime) -> Result<(), AppError> {
    if end <= start {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: "end_time".to_string(),
                message: "end_time must be after start_time".to_string(),
            }],
        ));
    }
    Ok(())
}

/// List all selling schedules belonging to the authenticated vendor.
pub async fn list_my_schedules(
    pool: &PgPool,
    vendor_user_id: Uuid,
) -> Result<Vec<ScheduleResponse>, AppError> {
    let vendor = vendors_repo::find_by_user_id(pool, vendor_user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    let rows = repository::find_all_for_vendor(pool, vendor.id)
        .await
        .map_err(AppError::from)?;

    Ok(rows.into_iter().map(ScheduleResponse::from).collect())
}

/// Create a new selling schedule for the authenticated vendor.
pub async fn create_schedule(
    pool: &PgPool,
    vendor_user_id: Uuid,
    req: CreateScheduleRequest,
) -> Result<ScheduleResponse, AppError> {
    let vendor = vendors_repo::find_by_user_id(pool, vendor_user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    validate_day_of_week(req.day_of_week)?;
    let start = parse_hh_mm(&req.start_time, "start_time")?;
    let end = parse_hh_mm(&req.end_time, "end_time")?;
    validate_time_range(start, end)?;

    let start_sql = start.format("%H:%M:%S").to_string();
    let end_sql = end.format("%H:%M:%S").to_string();

    let created = repository::create(
        pool,
        vendor.id,
        req.day_of_week,
        &start_sql,
        &end_sql,
        req.is_active.unwrap_or(true),
    )
    .await
    .map_err(AppError::from)?;

    Ok(ScheduleResponse::from(created))
}

/// Update an existing schedule owned by the authenticated vendor.
pub async fn update_schedule(
    pool: &PgPool,
    vendor_user_id: Uuid,
    schedule_id: Uuid,
    req: UpdateScheduleRequest,
) -> Result<ScheduleResponse, AppError> {
    let vendor = vendors_repo::find_by_user_id(pool, vendor_user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    let existing = repository::find_by_id(pool, schedule_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Schedule not found".to_string()))?;

    if existing.vendor_id != vendor.id {
        return Err(AppError::Forbidden(
            "You can only modify your own vendor schedules".to_string(),
        ));
    }

    let day_of_week = req.day_of_week.unwrap_or(existing.day_of_week);
    validate_day_of_week(day_of_week)?;

    let start = match req.start_time.as_deref() {
        Some(raw) => parse_hh_mm(raw, "start_time")?,
        None => parse_hh_mm(&existing.start_time, "start_time")?,
    };
    let end = match req.end_time.as_deref() {
        Some(raw) => parse_hh_mm(raw, "end_time")?,
        None => parse_hh_mm(&existing.end_time, "end_time")?,
    };
    validate_time_range(start, end)?;

    let is_active = req.is_active.unwrap_or(existing.is_active);
    let start_sql = start.format("%H:%M:%S").to_string();
    let end_sql = end.format("%H:%M:%S").to_string();

    let updated = repository::update(
        pool,
        schedule_id,
        day_of_week,
        &start_sql,
        &end_sql,
        is_active,
    )
    .await
    .map_err(AppError::from)?;

    Ok(ScheduleResponse::from(updated))
}

/// Delete a schedule owned by the authenticated vendor.
pub async fn delete_schedule(
    pool: &PgPool,
    vendor_user_id: Uuid,
    schedule_id: Uuid,
) -> Result<(), AppError> {
    let vendor = vendors_repo::find_by_user_id(pool, vendor_user_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Vendor profile not found".to_string()))?;

    let existing = repository::find_by_id(pool, schedule_id)
        .await
        .map_err(AppError::from)?
        .ok_or_else(|| AppError::NotFound("Schedule not found".to_string()))?;

    if existing.vendor_id != vendor.id {
        return Err(AppError::Forbidden(
            "You can only delete your own vendor schedules".to_string(),
        ));
    }

    repository::delete(pool, schedule_id)
        .await
        .map_err(AppError::from)?;

    Ok(())
}

use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::modules::locations::model::{NearbyVendorRow, VendorLocationRow};

/// Fetch the latest recorded location for a vendor.
pub async fn find_by_vendor_id<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Option<VendorLocationRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorLocationRow>(
        r#"
        SELECT
            id,
            vendor_id,
            ST_Y(location::geometry) AS latitude,
            ST_X(location::geometry) AS longitude,
            accuracy,
            speed,
            heading,
            location_updated_at,
            received_at
        FROM vendor_locations
        WHERE vendor_id = $1
        "#,
    )
    .bind(vendor_id)
    .fetch_optional(executor)
    .await
}

/// Fetch the latest recorded location with a row lock (`FOR UPDATE`) inside a transaction.
pub async fn find_by_vendor_id_for_update<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Option<VendorLocationRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorLocationRow>(
        r#"
        SELECT
            id,
            vendor_id,
            ST_Y(location::geometry) AS latitude,
            ST_X(location::geometry) AS longitude,
            accuracy,
            speed,
            heading,
            location_updated_at,
            received_at
        FROM vendor_locations
        WHERE vendor_id = $1
        FOR UPDATE
        "#,
    )
    .bind(vendor_id)
    .fetch_optional(executor)
    .await
}

/// Insert or replace the vendor's latest location using PostGIS `GEOGRAPHY(POINT, 4326)`.
/// Note: `ST_MakePoint(longitude, latitude)` takes longitude FIRST.
#[allow(clippy::too_many_arguments)]
pub async fn upsert_location<'e, E>(
    executor: E,
    vendor_id: Uuid,
    latitude: f64,
    longitude: f64,
    accuracy: f64,
    speed: Option<f64>,
    heading: Option<f64>,
    recorded_at: DateTime<Utc>,
) -> Result<VendorLocationRow, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, VendorLocationRow>(
        r#"
        INSERT INTO vendor_locations (
            vendor_id,
            location,
            accuracy,
            speed,
            heading,
            location_updated_at,
            received_at
        )
        VALUES (
            $1,
            ST_SetSRID(ST_MakePoint($3, $2), 4326)::geography,
            $4,
            $5,
            $6,
            $7,
            NOW()
        )
        ON CONFLICT (vendor_id) DO UPDATE SET
            location = EXCLUDED.location,
            accuracy = EXCLUDED.accuracy,
            speed = EXCLUDED.speed,
            heading = EXCLUDED.heading,
            location_updated_at = EXCLUDED.location_updated_at,
            received_at = NOW()
        RETURNING
            id,
            vendor_id,
            ST_Y(location::geometry) AS latitude,
            ST_X(location::geometry) AS longitude,
            accuracy,
            speed,
            heading,
            location_updated_at,
            received_at
        "#,
    )
    .bind(vendor_id)
    .bind(latitude)
    .bind(longitude)
    .bind(accuracy)
    .bind(speed)
    .bind(heading)
    .bind(recorded_at)
    .fetch_one(executor)
    .await
}

/// Query nearby active, non-expired vendors using PostGIS GiST-indexed `ST_DWithin`.
pub async fn find_nearby_vendors<'e, E>(
    executor: E,
    longitude: f64,
    latitude: f64,
    radius_meters: f64,
    category_id: Option<Uuid>,
    expired_seconds: f64,
    allow_unverified: bool,
) -> Result<Vec<NearbyVendorRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, NearbyVendorRow>(
        r#"
        SELECT
            v.id AS vendor_id,
            v.business_name,
            c.id AS category_id,
            c.name AS category_name,
            c.slug AS category_slug,
            v.profile_image,
            ST_Y(vl.location::geometry) AS latitude,
            ST_X(vl.location::geometry) AS longitude,
            vl.accuracy,
            ST_Distance(
                vl.location,
                ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography
            ) AS distance_meters,
            vl.location_updated_at
        FROM vendors v
        INNER JOIN vendor_categories c ON c.id = v.category_id
        INNER JOIN vendor_locations vl ON vl.vendor_id = v.id
        WHERE
            v.availability_status = 'ACTIVE'
            AND ($6 OR v.verification_status = 'VERIFIED')
            AND ($4::UUID IS NULL OR v.category_id = $4)
            AND vl.location_updated_at >= NOW() - make_interval(secs => $5)
            AND ST_DWithin(
                vl.location,
                ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography,
                $3
            )
        ORDER BY distance_meters ASC
        "#,
    )
    .bind(longitude)
    .bind(latitude)
    .bind(radius_meters)
    .bind(category_id)
    .bind(expired_seconds)
    .bind(allow_unverified)
    .fetch_all(executor)
    .await
}

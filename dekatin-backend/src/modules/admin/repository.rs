use sqlx::{PgExecutor, PgPool};
use uuid::Uuid;

use crate::modules::admin::model::{
    AdminCategoryRow, AdminReportRow, AdminReviewRow, AdminUserRow, AdminVendorRow,
    OverviewCountsRow, RecentWaitRequestRow,
};

pub async fn get_overview_counts(pool: &PgPool) -> Result<OverviewCountsRow, sqlx::Error> {
    sqlx::query_as::<_, OverviewCountsRow>(
        r#"
        SELECT
            (SELECT COUNT(*)::BIGINT FROM users) AS total_users,
            (SELECT COUNT(*)::BIGINT FROM users WHERE is_active = TRUE) AS active_users,
            (SELECT COUNT(*)::BIGINT FROM users WHERE is_active = FALSE) AS suspended_users,
            (SELECT COUNT(*)::BIGINT FROM vendors) AS total_vendors,
            (SELECT COUNT(*)::BIGINT FROM vendors WHERE verification_status = 'PENDING') AS pending_vendors,
            (SELECT COUNT(*)::BIGINT FROM vendors WHERE verification_status = 'VERIFIED') AS verified_vendors,
            (SELECT COUNT(*)::BIGINT FROM vendors WHERE verification_status = 'REJECTED') AS rejected_vendors,
            (SELECT COUNT(*)::BIGINT FROM vendors WHERE availability_status = 'ACTIVE') AS active_selling_vendors,
            (SELECT COUNT(*)::BIGINT FROM vendor_categories) AS total_categories,
            (SELECT COUNT(*)::BIGINT FROM vendor_categories WHERE is_active = TRUE) AS active_categories,
            (SELECT COUNT(*)::BIGINT FROM wait_requests) AS total_wait_requests,
            (SELECT COUNT(*)::BIGINT FROM wait_requests WHERE status = 'PENDING') AS pending_wait_requests,
            (SELECT COUNT(*)::BIGINT FROM wait_requests WHERE status = 'COMPLETED') AS completed_wait_requests,
            (SELECT COUNT(*)::BIGINT FROM reviews) AS total_reviews,
            (SELECT ROUND(AVG(rating)::numeric, 2)::float8 FROM reviews) AS average_rating,
            (SELECT COUNT(*)::BIGINT FROM reports) AS total_reports,
            (SELECT COUNT(*)::BIGINT FROM reports WHERE status = 'PENDING') AS pending_reports
        "#,
    )
    .fetch_one(pool)
    .await
}

pub async fn list_recent_wait_requests(
    pool: &PgPool,
    limit: i64,
) -> Result<Vec<RecentWaitRequestRow>, sqlx::Error> {
    sqlx::query_as::<_, RecentWaitRequestRow>(
        r#"
        SELECT
            wr.id,
            u.name AS buyer_name,
            wr.vendor_id,
            v.business_name AS vendor_business_name,
            wr.status,
            wr.note,
            wr.created_at
        FROM wait_requests wr
        INNER JOIN users u ON u.id = wr.buyer_id
        INNER JOIN vendors v ON v.id = wr.vendor_id
        ORDER BY wr.created_at DESC
        LIMIT $1
        "#,
    )
    .bind(limit)
    .fetch_all(pool)
    .await
}

pub async fn list_vendors(
    pool: &PgPool,
    verification_status: Option<&str>,
    availability_status: Option<&str>,
    search: Option<&str>,
    limit: i64,
    offset: i64,
) -> Result<(Vec<AdminVendorRow>, i64), sqlx::Error> {
    let search_pattern = search.map(|s| format!("%{s}%"));

    let rows = sqlx::query_as::<_, AdminVendorRow>(
        r#"
        SELECT
            v.id,
            v.user_id,
            u.name AS owner_name,
            u.email AS owner_email,
            v.category_id,
            c.name AS category_name,
            v.business_name,
            v.description,
            v.profile_image,
            v.phone_number,
            v.verification_status,
            v.verification_note,
            v.availability_status,
            (SELECT ROUND(AVG(r.rating)::numeric, 2)::float8 FROM reviews r WHERE r.vendor_id = v.id) AS average_rating,
            (SELECT COUNT(*)::BIGINT FROM reviews r WHERE r.vendor_id = v.id) AS total_reviews,
            v.created_at,
            v.updated_at
        FROM vendors v
        INNER JOIN users u ON u.id = v.user_id
        INNER JOIN vendor_categories c ON c.id = v.category_id
        WHERE ($1::text IS NULL OR v.verification_status = $1)
          AND ($2::text IS NULL OR v.availability_status = $2)
          AND (
              $3::text IS NULL
              OR v.business_name ILIKE $3
              OR u.name ILIKE $3
              OR u.email ILIKE $3
          )
        ORDER BY
            CASE v.verification_status WHEN 'PENDING' THEN 0 WHEN 'VERIFIED' THEN 1 ELSE 2 END,
            v.created_at DESC
        LIMIT $4 OFFSET $5
        "#,
    )
    .bind(verification_status)
    .bind(availability_status)
    .bind(search_pattern.as_deref())
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) = sqlx::query_as(
        r#"
        SELECT COUNT(*)::BIGINT
        FROM vendors v
        INNER JOIN users u ON u.id = v.user_id
        WHERE ($1::text IS NULL OR v.verification_status = $1)
          AND ($2::text IS NULL OR v.availability_status = $2)
          AND (
              $3::text IS NULL
              OR v.business_name ILIKE $3
              OR u.name ILIKE $3
              OR u.email ILIKE $3
          )
        "#,
    )
    .bind(verification_status)
    .bind(availability_status)
    .bind(search_pattern.as_deref())
    .fetch_one(pool)
    .await?;

    Ok((rows, total))
}

pub async fn find_vendor_by_id<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<Option<AdminVendorRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, AdminVendorRow>(
        r#"
        SELECT
            v.id,
            v.user_id,
            u.name AS owner_name,
            u.email AS owner_email,
            v.category_id,
            c.name AS category_name,
            v.business_name,
            v.description,
            v.profile_image,
            v.phone_number,
            v.verification_status,
            v.verification_note,
            v.availability_status,
            (SELECT ROUND(AVG(r.rating)::numeric, 2)::float8 FROM reviews r WHERE r.vendor_id = v.id) AS average_rating,
            (SELECT COUNT(*)::BIGINT FROM reviews r WHERE r.vendor_id = v.id) AS total_reviews,
            v.created_at,
            v.updated_at
        FROM vendors v
        INNER JOIN users u ON u.id = v.user_id
        INNER JOIN vendor_categories c ON c.id = v.category_id
        WHERE v.id = $1
        "#,
    )
    .bind(vendor_id)
    .fetch_optional(executor)
    .await
}

pub async fn update_vendor_verification<'e, E>(
    executor: E,
    vendor_id: Uuid,
    verification_status: &str,
    verification_note: Option<&str>,
    force_offline: bool,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE vendors
        SET
            verification_status = $2,
            verification_note = $3,
            availability_status = CASE WHEN $4 THEN 'OFFLINE' ELSE availability_status END,
            updated_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(vendor_id)
    .bind(verification_status)
    .bind(verification_note)
    .bind(force_offline)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

pub async fn end_open_vendor_sessions<'e, E>(
    executor: E,
    vendor_id: Uuid,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE vendor_sessions
        SET
            status = 'ENDED',
            ended_at = NOW(),
            updated_at = NOW()
        WHERE vendor_id = $1 AND ended_at IS NULL
        "#,
    )
    .bind(vendor_id)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

pub async fn list_users(
    pool: &PgPool,
    search: Option<&str>,
    role: Option<&str>,
    is_active: Option<bool>,
    limit: i64,
    offset: i64,
) -> Result<(Vec<AdminUserRow>, i64), sqlx::Error> {
    let search_pattern = search.map(|s| format!("%{s}%"));

    let rows = sqlx::query_as::<_, AdminUserRow>(
        r#"
        SELECT
            u.id,
            u.name,
            u.email,
            u.phone_number,
            u.profile_image,
            u.is_active,
            COALESCE(
                (
                    SELECT ARRAY_AGG(r.name ORDER BY r.name ASC)
                    FROM user_roles ur
                    INNER JOIN roles r ON r.id = ur.role_id
                    WHERE ur.user_id = u.id
                ),
                ARRAY[]::VARCHAR[]
            ) AS roles,
            v.id AS vendor_id,
            v.business_name AS vendor_business_name,
            u.created_at,
            u.updated_at
        FROM users u
        LEFT JOIN vendors v ON v.user_id = u.id
        WHERE (
            $1::text IS NULL
            OR u.name ILIKE $1
            OR u.email ILIKE $1
        )
        AND ($2::boolean IS NULL OR u.is_active = $2)
        AND (
            $3::text IS NULL
            OR EXISTS (
                SELECT 1
                FROM user_roles ur2
                INNER JOIN roles r2 ON r2.id = ur2.role_id
                WHERE ur2.user_id = u.id AND r2.name = $3
            )
        )
        ORDER BY u.created_at DESC
        LIMIT $4 OFFSET $5
        "#,
    )
    .bind(search_pattern.as_deref())
    .bind(is_active)
    .bind(role)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) = sqlx::query_as(
        r#"
        SELECT COUNT(*)::BIGINT
        FROM users u
        WHERE (
            $1::text IS NULL
            OR u.name ILIKE $1
            OR u.email ILIKE $1
        )
        AND ($2::boolean IS NULL OR u.is_active = $2)
        AND (
            $3::text IS NULL
            OR EXISTS (
                SELECT 1
                FROM user_roles ur2
                INNER JOIN roles r2 ON r2.id = ur2.role_id
                WHERE ur2.user_id = u.id AND r2.name = $3
            )
        )
        "#,
    )
    .bind(search_pattern.as_deref())
    .bind(is_active)
    .bind(role)
    .fetch_one(pool)
    .await?;

    Ok((rows, total))
}

pub async fn find_user_by_id<'e, E>(
    executor: E,
    user_id: Uuid,
) -> Result<Option<AdminUserRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, AdminUserRow>(
        r#"
        SELECT
            u.id,
            u.name,
            u.email,
            u.phone_number,
            u.profile_image,
            u.is_active,
            COALESCE(
                (
                    SELECT ARRAY_AGG(r.name ORDER BY r.name ASC)
                    FROM user_roles ur
                    INNER JOIN roles r ON r.id = ur.role_id
                    WHERE ur.user_id = u.id
                ),
                ARRAY[]::VARCHAR[]
            ) AS roles,
            v.id AS vendor_id,
            v.business_name AS vendor_business_name,
            u.created_at,
            u.updated_at
        FROM users u
        LEFT JOIN vendors v ON v.user_id = u.id
        WHERE u.id = $1
        "#,
    )
    .bind(user_id)
    .fetch_optional(executor)
    .await
}

pub async fn update_user_is_active<'e, E>(
    executor: E,
    user_id: Uuid,
    is_active: bool,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE users
        SET is_active = $2, updated_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(user_id)
    .bind(is_active)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

pub async fn list_categories(pool: &PgPool) -> Result<Vec<AdminCategoryRow>, sqlx::Error> {
    sqlx::query_as::<_, AdminCategoryRow>(
        r#"
        SELECT
            c.id,
            c.name,
            c.slug,
            c.description,
            c.icon,
            c.is_active,
            COUNT(v.id)::BIGINT AS vendor_count,
            c.created_at
        FROM vendor_categories c
        LEFT JOIN vendors v ON v.category_id = c.id
        GROUP BY c.id
        ORDER BY c.name ASC
        "#,
    )
    .fetch_all(pool)
    .await
}

pub async fn find_category_by_id<'e, E>(
    executor: E,
    category_id: Uuid,
) -> Result<Option<AdminCategoryRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, AdminCategoryRow>(
        r#"
        SELECT
            c.id,
            c.name,
            c.slug,
            c.description,
            c.icon,
            c.is_active,
            COUNT(v.id)::BIGINT AS vendor_count,
            c.created_at
        FROM vendor_categories c
        LEFT JOIN vendors v ON v.category_id = c.id
        WHERE c.id = $1
        GROUP BY c.id
        "#,
    )
    .bind(category_id)
    .fetch_optional(executor)
    .await
}

pub async fn create_category<'e, E>(
    executor: E,
    name: &str,
    slug: &str,
    description: Option<&str>,
    icon: Option<&str>,
    is_active: bool,
) -> Result<Uuid, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let (id,): (Uuid,) = sqlx::query_as(
        r#"
        INSERT INTO vendor_categories (name, slug, description, icon, is_active)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING id
        "#,
    )
    .bind(name)
    .bind(slug)
    .bind(description)
    .bind(icon)
    .bind(is_active)
    .fetch_one(executor)
    .await?;

    Ok(id)
}

pub async fn update_category<'e, E>(
    executor: E,
    category_id: Uuid,
    name: Option<&str>,
    slug: Option<&str>,
    description: Option<&str>,
    icon: Option<&str>,
    is_active: Option<bool>,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE vendor_categories
        SET
            name = COALESCE($2, name),
            slug = COALESCE($3, slug),
            description = COALESCE($4, description),
            icon = COALESCE($5, icon),
            is_active = COALESCE($6, is_active)
        WHERE id = $1
        "#,
    )
    .bind(category_id)
    .bind(name)
    .bind(slug)
    .bind(description)
    .bind(icon)
    .bind(is_active)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

pub async fn delete_category<'e, E>(executor: E, category_id: Uuid) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query("DELETE FROM vendor_categories WHERE id = $1")
        .bind(category_id)
        .execute(executor)
        .await?;

    Ok(result.rows_affected())
}

pub async fn list_reports(
    pool: &PgPool,
    status: Option<&str>,
    category: Option<&str>,
    limit: i64,
    offset: i64,
) -> Result<(Vec<AdminReportRow>, i64), sqlx::Error> {
    let rows = sqlx::query_as::<_, AdminReportRow>(
        r#"
        SELECT
            r.id,
            r.reporter_id,
            u.name AS reporter_name,
            u.email AS reporter_email,
            r.vendor_id,
            v.business_name AS vendor_business_name,
            r.category,
            r.description,
            r.status,
            r.admin_note,
            r.created_at,
            r.updated_at
        FROM reports r
        INNER JOIN users u ON u.id = r.reporter_id
        INNER JOIN vendors v ON v.id = r.vendor_id
        WHERE ($1::text IS NULL OR r.status = $1)
          AND ($2::text IS NULL OR r.category = $2)
        ORDER BY
            CASE r.status WHEN 'PENDING' THEN 0 WHEN 'REVIEWED' THEN 1 ELSE 2 END,
            r.created_at DESC
        LIMIT $3 OFFSET $4
        "#,
    )
    .bind(status)
    .bind(category)
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) = sqlx::query_as(
        r#"
        SELECT COUNT(*)::BIGINT
        FROM reports r
        WHERE ($1::text IS NULL OR r.status = $1)
          AND ($2::text IS NULL OR r.category = $2)
        "#,
    )
    .bind(status)
    .bind(category)
    .fetch_one(pool)
    .await?;

    Ok((rows, total))
}

pub async fn find_report_by_id<'e, E>(
    executor: E,
    report_id: Uuid,
) -> Result<Option<AdminReportRow>, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    sqlx::query_as::<_, AdminReportRow>(
        r#"
        SELECT
            r.id,
            r.reporter_id,
            u.name AS reporter_name,
            u.email AS reporter_email,
            r.vendor_id,
            v.business_name AS vendor_business_name,
            r.category,
            r.description,
            r.status,
            r.admin_note,
            r.created_at,
            r.updated_at
        FROM reports r
        INNER JOIN users u ON u.id = r.reporter_id
        INNER JOIN vendors v ON v.id = r.vendor_id
        WHERE r.id = $1
        "#,
    )
    .bind(report_id)
    .fetch_optional(executor)
    .await
}

pub async fn update_report<'e, E>(
    executor: E,
    report_id: Uuid,
    status: &str,
    admin_note: Option<&str>,
) -> Result<u64, sqlx::Error>
where
    E: PgExecutor<'e>,
{
    let result = sqlx::query(
        r#"
        UPDATE reports
        SET
            status = $2,
            admin_note = $3,
            updated_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(report_id)
    .bind(status)
    .bind(admin_note)
    .execute(executor)
    .await?;

    Ok(result.rows_affected())
}

pub async fn list_reviews(
    pool: &PgPool,
    vendor_id: Option<Uuid>,
    rating: Option<i16>,
    search: Option<&str>,
    limit: i64,
    offset: i64,
) -> Result<(Vec<AdminReviewRow>, i64), sqlx::Error> {
    let search_pattern = search.map(|s| format!("%{s}%"));

    let rows = sqlx::query_as::<_, AdminReviewRow>(
        r#"
        SELECT
            r.id,
            r.vendor_id,
            v.business_name AS vendor_business_name,
            r.user_id,
            u.name AS user_name,
            u.email AS user_email,
            r.wait_request_id,
            r.rating,
            r.comment,
            r.created_at
        FROM reviews r
        INNER JOIN vendors v ON v.id = r.vendor_id
        INNER JOIN users u ON u.id = r.user_id
        WHERE ($1::uuid IS NULL OR r.vendor_id = $1)
          AND ($2::smallint IS NULL OR r.rating = $2)
          AND (
              $3::text IS NULL
              OR COALESCE(r.comment, '') ILIKE $3
              OR v.business_name ILIKE $3
              OR u.name ILIKE $3
          )
        ORDER BY r.created_at DESC
        LIMIT $4 OFFSET $5
        "#,
    )
    .bind(vendor_id)
    .bind(rating)
    .bind(search_pattern.as_deref())
    .bind(limit)
    .bind(offset)
    .fetch_all(pool)
    .await?;

    let (total,): (i64,) = sqlx::query_as(
        r#"
        SELECT COUNT(*)::BIGINT
        FROM reviews r
        INNER JOIN vendors v ON v.id = r.vendor_id
        INNER JOIN users u ON u.id = r.user_id
        WHERE ($1::uuid IS NULL OR r.vendor_id = $1)
          AND ($2::smallint IS NULL OR r.rating = $2)
          AND (
              $3::text IS NULL
              OR COALESCE(r.comment, '') ILIKE $3
              OR v.business_name ILIKE $3
              OR u.name ILIKE $3
          )
        "#,
    )
    .bind(vendor_id)
    .bind(rating)
    .bind(search_pattern.as_deref())
    .fetch_one(pool)
    .await?;

    Ok((rows, total))
}

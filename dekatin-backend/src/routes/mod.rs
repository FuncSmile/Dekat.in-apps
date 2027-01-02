pub mod app_version;
pub mod health;

use axum::http::{header, HeaderValue, Method};
use axum::routing::get;
use axum::Router;
use tower_http::cors::{AllowOrigin, CorsLayer};
use tower_http::limit::RequestBodyLimitLayer;
use tower_http::services::ServeDir;
use tower_http::trace::TraceLayer;
use utoipa::openapi::security::{HttpAuthScheme, HttpBuilder, SecurityScheme};
use utoipa::{Modify, OpenApi};
use utoipa_swagger_ui::SwaggerUi;

use crate::common::pagination::{PaginatedData, PaginationMeta};
use crate::common::response::{
    ApiErrorBody, ApiErrorResponse, ApiResponse, EmptyData, ErrorDetail,
};
use crate::middleware::request_id::{propagate_request_id_layer, set_request_id_layer};
use crate::modules::admin::dto::{
    AdminCategoryResponse, AdminOverviewResponse, AdminRecentWaitRequestResponse,
    AdminReportResponse, AdminReviewResponse, AdminUserResponse, AdminVendorResponse,
    CreateCategoryRequest, UpdateCategoryRequest, UpdateReportRequest, UpdateUserStatusRequest,
    UpdateVendorVerificationRequest,
};
use crate::modules::auth::dto::{
    AuthResponse, ForgotPasswordRequest, ForgotPasswordResponse, LoginRequest, LogoutRequest,
    RefreshTokenRequest, RegisterRequest, ResetPasswordRequest,
};
use crate::modules::categories::dto::CategoryResponse;
use crate::modules::favorites::dto::FavoriteVendorResponse;
use crate::modules::locations::dto::{
    NearbyVendorResponse, UpdateLocationRequest, VendorLocationResponse,
};
use crate::modules::notifications::dto::{
    DeviceTokenResponse, NotificationResponse, RegisterDeviceTokenRequest, RemoveDeviceTokenRequest,
};
use crate::modules::reports::dto::{CreateReportRequest, ReportResponse};
use crate::modules::requests::dto::{CreateWaitRequestDto, WaitRequestResponse};
use crate::modules::reviews::dto::{CreateReviewRequest, ReviewResponse};
use crate::modules::roles::dto::{ActivateRoleRequest, RoleResponse, UserRolesResponse};
use crate::modules::schedules::dto::{
    CreateScheduleRequest, ScheduleResponse, UpdateScheduleRequest,
};
use crate::modules::users::dto::{UpdateProfileRequest, UserProfileResponse};
use crate::modules::vendors::dto::{
    CreateVendorRequest, UpdateVendorRequest, VendorAvailabilityResponse, VendorCategorySummary,
    VendorDetailResponse, VendorLocationSummary, VendorProfileResponse, VendorScheduleSummary,
    VendorSessionResponse,
};
use crate::modules::{
    admin, auth, categories, favorites, locations, notifications, reports, requests, reviews,
    roles, schedules, users, vendors,
};
use crate::routes::app_version::{download_android_apk, get_app_version, AppVersionResponse};
use crate::routes::health::{health_check, HealthResponse};
use crate::state::AppState;
use crate::websocket;

const MAX_REQUEST_BODY_BYTES: usize = 2 * 1024 * 1024 + 64 * 1024; // 2 MiB + multipart overhead

struct SecurityAddon;

impl Modify for SecurityAddon {
    fn modify(&self, openapi: &mut utoipa::openapi::OpenApi) {
        if let Some(components) = openapi.components.as_mut() {
            components.add_security_scheme(
                "bearer_auth",
                SecurityScheme::Http(
                    HttpBuilder::new()
                        .scheme(HttpAuthScheme::Bearer)
                        .bearer_format("JWT")
                        .build(),
                ),
            );
        }
    }
}

#[derive(OpenApi)]
#[openapi(
    info(
        title = "Dekat.in API",
        version = "1.0.0",
        description = "REST API for Dekat.in — Platform Radar Pedagang Keliling Berbasis Lokasi"
    ),
    modifiers(&SecurityAddon),
    paths(
        health::health_check,
        app_version::get_app_version,
        app_version::download_android_apk,
        auth::handler::register,
        auth::handler::login,
        auth::handler::refresh,
        auth::handler::logout,
        auth::handler::me,
        auth::handler::forgot_password,
        auth::handler::reset_password,
        users::handler::get_me,
        users::handler::update_me,
        users::handler::upload_avatar,
        roles::handler::get_my_roles,
        roles::handler::activate_my_role,
        categories::handler::list_categories,
        categories::handler::get_category,
        vendors::handler::create_vendor,
        vendors::handler::get_my_vendor,
        vendors::handler::update_my_vendor,
        vendors::handler::upload_vendor_avatar,
        vendors::handler::get_vendor_detail,
        vendors::handler::start_selling,
        vendors::handler::pause_selling,
        vendors::handler::stop_selling,
        vendors::handler::list_my_sessions,
        schedules::handler::list_my_schedules,
        schedules::handler::create_schedule,
        schedules::handler::update_schedule,
        schedules::handler::delete_schedule,
        locations::handler::update_my_location,
        locations::handler::find_nearby_vendors,
        locations::handler::get_vendor_location,
        requests::handler::create_request,
        requests::handler::list_my_requests,
        requests::handler::get_request_detail,
        requests::handler::accept_request,
        requests::handler::reject_request,
        requests::handler::cancel_request,
        requests::handler::complete_request,
        favorites::handler::list_favorites,
        favorites::handler::add_favorite,
        favorites::handler::remove_favorite,
        notifications::handler::list_notifications,
        notifications::handler::mark_as_read,
        notifications::handler::register_device_token,
        notifications::handler::remove_device_token,
        reviews::handler::list_vendor_reviews,
        reviews::handler::create_review,
        reviews::handler::delete_review,
        reports::handler::create_report,
        reports::handler::list_my_reports,
        admin::handler::get_overview,
        admin::handler::list_vendors,
        admin::handler::update_vendor_verification,
        admin::handler::list_users,
        admin::handler::update_user_status,
        admin::handler::list_categories,
        admin::handler::create_category,
        admin::handler::update_category,
        admin::handler::delete_category,
        admin::handler::list_reports,
        admin::handler::update_report,
        admin::handler::list_reviews,
        admin::handler::delete_review
    ),
    components(
        schemas(
            HealthResponse,
            AppVersionResponse,
            ApiResponse<HealthResponse>,
            ApiResponse<AppVersionResponse>,
            ApiResponse<AuthResponse>,
            ApiResponse<ForgotPasswordResponse>,
            ApiResponse<UserProfileResponse>,
            ApiResponse<UserRolesResponse>,
            ApiResponse<Vec<CategoryResponse>>,
            ApiResponse<CategoryResponse>,
            ApiResponse<VendorProfileResponse>,
            ApiResponse<VendorDetailResponse>,
            ApiResponse<VendorAvailabilityResponse>,
            ApiResponse<PaginatedData<VendorSessionResponse>>,
            ApiResponse<Vec<ScheduleResponse>>,
            ApiResponse<ScheduleResponse>,
            ApiResponse<VendorLocationResponse>,
            ApiResponse<Vec<NearbyVendorResponse>>,
            ApiResponse<WaitRequestResponse>,
            ApiResponse<PaginatedData<WaitRequestResponse>>,
            ApiResponse<Vec<FavoriteVendorResponse>>,
            ApiResponse<PaginatedData<NotificationResponse>>,
            ApiResponse<NotificationResponse>,
            ApiResponse<DeviceTokenResponse>,
            ApiResponse<PaginatedData<ReviewResponse>>,
            ApiResponse<ReviewResponse>,
            ApiResponse<ReportResponse>,
            ApiResponse<PaginatedData<ReportResponse>>,
            ApiResponse<AdminOverviewResponse>,
            ApiResponse<AdminVendorResponse>,
            ApiResponse<PaginatedData<AdminVendorResponse>>,
            ApiResponse<AdminUserResponse>,
            ApiResponse<PaginatedData<AdminUserResponse>>,
            ApiResponse<AdminCategoryResponse>,
            ApiResponse<Vec<AdminCategoryResponse>>,
            ApiResponse<AdminReportResponse>,
            ApiResponse<PaginatedData<AdminReportResponse>>,
            ApiResponse<PaginatedData<AdminReviewResponse>>,
            ApiResponse<EmptyData>,
            PaginatedData<VendorSessionResponse>,
            PaginatedData<WaitRequestResponse>,
            PaginatedData<NotificationResponse>,
            PaginatedData<ReviewResponse>,
            PaginatedData<ReportResponse>,
            PaginatedData<AdminVendorResponse>,
            PaginatedData<AdminUserResponse>,
            PaginatedData<AdminReportResponse>,
            PaginatedData<AdminReviewResponse>,
            PaginationMeta,
            EmptyData,
            ApiErrorResponse,
            ApiErrorBody,
            ErrorDetail,
            RegisterRequest,
            LoginRequest,
            ForgotPasswordRequest,
            ForgotPasswordResponse,
            ResetPasswordRequest,
            RefreshTokenRequest,
            LogoutRequest,
            AuthResponse,
            UserProfileResponse,
            UpdateProfileRequest,
            ActivateRoleRequest,
            RoleResponse,
            UserRolesResponse,
            CategoryResponse,
            CreateVendorRequest,
            UpdateVendorRequest,
            VendorCategorySummary,
            VendorLocationSummary,
            VendorScheduleSummary,
            VendorProfileResponse,
            VendorDetailResponse,
            VendorAvailabilityResponse,
            VendorSessionResponse,
            CreateScheduleRequest,
            UpdateScheduleRequest,
            ScheduleResponse,
            UpdateLocationRequest,
            VendorLocationResponse,
            NearbyVendorResponse,
            CreateWaitRequestDto,
            WaitRequestResponse,
            FavoriteVendorResponse,
            NotificationResponse,
            RegisterDeviceTokenRequest,
            RemoveDeviceTokenRequest,
            DeviceTokenResponse,
            CreateReviewRequest,
            ReviewResponse,
            CreateReportRequest,
            ReportResponse,
            AdminOverviewResponse,
            AdminRecentWaitRequestResponse,
            AdminVendorResponse,
            UpdateVendorVerificationRequest,
            AdminUserResponse,
            UpdateUserStatusRequest,
            AdminCategoryResponse,
            CreateCategoryRequest,
            UpdateCategoryRequest,
            AdminReportResponse,
            UpdateReportRequest,
            AdminReviewResponse
        )
    ),
    tags(
        (name = "Health", description = "Service health and readiness endpoints"),
        (name = "Auth", description = "Authentication and session management"),
        (name = "Users", description = "User profile management"),
        (name = "Roles", description = "Multi-role management"),
        (name = "Categories", description = "Vendor category catalog"),
        (name = "Vendors", description = "Vendor profile, availability, and session history"),
        (name = "Schedules", description = "Vendor selling schedules"),
        (name = "Locations", description = "Live GPS updates and PostGIS nearby discovery"),
        (name = "Requests", description = "Wait request (Tunggu di Sini) lifecycle"),
        (name = "Favorites", description = "Favorite vendors"),
        (name = "Notifications", description = "In-app notifications and FCM device tokens"),
        (name = "Reviews", description = "Vendor ratings and reviews"),
        (name = "Reports", description = "User and vendor reports"),
        (name = "Admin", description = "Platform administration and moderation")
    )
)]
pub struct ApiDoc;

/// Build the application router with middleware, OpenAPI docs, WebSocket, static uploads, and versioned API routes.
pub fn create_router(state: AppState) -> Router {
    let cors_layer = build_cors_layer(
        &state.config.cors_allowed_origins,
        state.config.app_env.is_production(),
    );
    let upload_dir = state.config.upload_dir.clone();

    let api_v1 = Router::new()
        .route("/health", get(health_check))
        .route("/app/version", get(get_app_version))
        .route("/app/download/android", get(download_android_apk))
        .nest("/auth", auth::router())
        .nest("/users", users::router())
        .nest("/categories", categories::router())
        .nest("/vendors", vendors::router())
        .nest("/locations", locations::router())
        .nest("/requests", requests::router())
        .nest("/favorites", favorites::router())
        .nest("/notifications", notifications::router())
        .nest("/reviews", reviews::router())
        .nest("/reports", reports::router())
        .nest("/admin", admin::router());

    Router::new()
        .route("/health", get(health_check))
        .route("/ws", get(websocket::handler::ws_handler))
        .nest("/api/v1", api_v1)
        .nest_service("/uploads", ServeDir::new(upload_dir))
        .merge(SwaggerUi::new("/docs").url("/api-docs/openapi.json", ApiDoc::openapi()))
        .layer(RequestBodyLimitLayer::new(MAX_REQUEST_BODY_BYTES))
        .layer(cors_layer)
        .layer(TraceLayer::new_for_http())
        .layer(propagate_request_id_layer())
        .layer(set_request_id_layer())
        .with_state(state)
}

fn build_cors_layer(origins: &[String], is_production: bool) -> CorsLayer {
    let parsed_origins: Vec<HeaderValue> = origins
        .iter()
        .filter_map(|origin| match HeaderValue::from_str(origin) {
            Ok(val) => Some(val),
            Err(err) => {
                tracing::warn!(origin = %origin, error = %err, "ignoring invalid CORS origin");
                None
            }
        })
        .collect();

    let layer = CorsLayer::new()
        .allow_methods([
            Method::GET,
            Method::POST,
            Method::PUT,
            Method::PATCH,
            Method::DELETE,
            Method::OPTIONS,
        ])
        .allow_headers([header::AUTHORIZATION, header::CONTENT_TYPE, header::ACCEPT]);

    if is_production {
        if parsed_origins.is_empty() {
            layer
        } else {
            layer.allow_origin(parsed_origins)
        }
    } else {
        let allowed = parsed_origins;
        layer.allow_origin(AllowOrigin::predicate(move |origin, _| {
            if allowed.iter().any(|o| o == origin) {
                return true;
            }
            if let Ok(origin_str) = origin.to_str() {
                return origin_str == "http://localhost"
                    || origin_str.starts_with("http://localhost:")
                    || origin_str == "http://127.0.0.1"
                    || origin_str.starts_with("http://127.0.0.1:");
            }
            false
        }))
    }
}

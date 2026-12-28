use std::fs;
use std::path::{Path, PathBuf};

use axum::body::Body;
use axum::extract::State;
use axum::http::{header, HeaderValue, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::Json;
use futures_util::stream;
use serde::{Deserialize, Serialize};
use tokio::fs::File;
use tokio::io::AsyncReadExt;
use utoipa::ToSchema;

use crate::common::response::{ApiErrorResponse, ApiResponse};
use crate::state::AppState;

const MANIFEST_FILENAME: &str = "latest.json";
const DOWNLOAD_ANDROID_PATH: &str = "/api/v1/app/download/android";
const STREAM_CHUNK_BYTES: usize = 64 * 1024;

/// Atomic release manifest written by `scripts/release_apk.sh` into `<RELEASES_DIR>/latest.json`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ReleaseManifest {
    pub latest_version: String,
    pub build_number: Option<u64>,
    pub min_supported_version: String,
    #[serde(default)]
    pub force_update: bool,
    pub apk_filename: String,
    pub apk_sha256: Option<String>,
    pub apk_size_bytes: Option<u64>,
    #[serde(default)]
    pub release_notes: String,
    pub released_at: Option<String>,
}

/// Mobile application version metadata used by the client update popup.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct AppVersionResponse {
    pub latest_version: String,
    pub build_number: Option<u64>,
    pub min_supported_version: String,
    pub force_update: bool,
    pub android_url: String,
    pub ios_url: String,
    pub apk_sha256: Option<String>,
    pub apk_size_bytes: Option<u64>,
    pub release_notes: String,
}

/// Strictly validates APK filenames to prevent path traversal and header injection.
pub fn validate_apk_filename(name: &str) -> bool {
    if name.len() < 5 || name.len() > 128 {
        return false;
    }
    if !name.ends_with(".apk") {
        return false;
    }
    if name.contains("..") || name.contains('/') || name.contains('\\') {
        return false;
    }
    name.bytes()
        .all(|b| b.is_ascii_alphanumeric() || b == b'.' || b == b'_' || b == b'-')
}

/// Resolves and canonicalizes an APK path strictly inside `releases_dir`.
pub fn resolve_release_apk_path(releases_dir: &str, filename: &str) -> Option<PathBuf> {
    if !validate_apk_filename(filename) {
        return None;
    }
    let canonical_dir = fs::canonicalize(releases_dir).ok()?;
    let candidate = Path::new(&canonical_dir).join(filename);
    let canonical_apk = fs::canonicalize(candidate).ok()?;
    if !canonical_apk.starts_with(&canonical_dir) || !canonical_apk.is_file() {
        return None;
    }
    Some(canonical_apk)
}

/// Reads and parses `<releases_dir>/latest.json` if present and valid.
pub fn load_release_manifest(releases_dir: &str) -> Option<ReleaseManifest> {
    let manifest_path = Path::new(releases_dir).join(MANIFEST_FILENAME);
    let raw = fs::read_to_string(manifest_path).ok()?;
    serde_json::from_str::<ReleaseManifest>(&raw).ok()
}

fn build_android_download_url(public_base_url: Option<&str>) -> String {
    match public_base_url {
        Some(base) if !base.trim().is_empty() => {
            format!("{}{}", base.trim_end_matches('/'), DOWNLOAD_ANDROID_PATH)
        }
        _ => DOWNLOAD_ANDROID_PATH.to_string(),
    }
}

/// Return current mobile app version metadata and update policy.
#[utoipa::path(
    get,
    path = "/api/v1/app/version",
    tag = "Health",
    responses(
        (status = 200, description = "Current mobile app version policy", body = ApiResponse<AppVersionResponse>)
    )
)]
pub async fn get_app_version(
    State(state): State<AppState>,
) -> Json<ApiResponse<AppVersionResponse>> {
    if let Some(manifest) = load_release_manifest(&state.config.releases_dir) {
        if let Some(apk_path) =
            resolve_release_apk_path(&state.config.releases_dir, &manifest.apk_filename)
        {
            let size_bytes = manifest
                .apk_size_bytes
                .or_else(|| fs::metadata(&apk_path).ok().map(|m| m.len()));
            let release_notes = if manifest.release_notes.trim().is_empty() {
                state.config.mobile_release_notes.clone()
            } else {
                manifest.release_notes
            };
            let payload = AppVersionResponse {
                latest_version: manifest.latest_version,
                build_number: manifest.build_number,
                min_supported_version: manifest.min_supported_version,
                force_update: manifest.force_update,
                android_url: build_android_download_url(
                    state.config.app_public_base_url.as_deref(),
                ),
                ios_url: state.config.mobile_update_url_ios.clone(),
                apk_sha256: manifest.apk_sha256,
                apk_size_bytes: size_bytes,
                release_notes,
            };
            return Json(ApiResponse::success("App version metadata", payload));
        }
    }

    let payload = AppVersionResponse {
        latest_version: state.config.mobile_latest_version.clone(),
        build_number: None,
        min_supported_version: state.config.mobile_min_supported_version.clone(),
        force_update: state.config.mobile_force_update,
        android_url: state.config.mobile_update_url_android.clone(),
        ios_url: state.config.mobile_update_url_ios.clone(),
        apk_sha256: None,
        apk_size_bytes: None,
        release_notes: state.config.mobile_release_notes.clone(),
    };

    Json(ApiResponse::success("App version metadata", payload))
}

/// Stream the currently active Android release APK safely with integrity headers.
#[utoipa::path(
    get,
    path = "/api/v1/app/download/android",
    tag = "Health",
    responses(
        (status = 200, description = "Android APK binary stream", content_type = "application/vnd.android.package-archive"),
        (status = 404, description = "No release APK published", body = ApiErrorResponse)
    )
)]
pub async fn download_android_apk(State(state): State<AppState>) -> Response {
    let Some(manifest) = load_release_manifest(&state.config.releases_dir) else {
        return not_found_response("Belum ada rilis APK yang dipublikasikan.");
    };

    let Some(apk_path) =
        resolve_release_apk_path(&state.config.releases_dir, &manifest.apk_filename)
    else {
        return not_found_response("File rilis APK tidak ditemukan di server.");
    };

    let file = match File::open(&apk_path).await {
        Ok(f) => f,
        Err(err) => {
            tracing::error!(error = %err, path = %apk_path.display(), "failed to open release APK");
            return not_found_response("File rilis APK tidak dapat dibaca.");
        }
    };

    let file_size = match file.metadata().await {
        Ok(meta) => meta.len(),
        Err(err) => {
            tracing::error!(error = %err, "failed to read release APK metadata");
            return not_found_response("Metadata rilis APK tidak tersedia.");
        }
    };

    let chunk_stream = stream::try_unfold(file, |mut f| async move {
        let mut buf = vec![0u8; STREAM_CHUNK_BYTES];
        match f.read(&mut buf).await {
            Ok(0) => Ok::<_, std::io::Error>(None),
            Ok(n) => {
                buf.truncate(n);
                Ok(Some((buf, f)))
            }
            Err(err) => Err(err),
        }
    });

    let mut response = Response::builder()
        .status(StatusCode::OK)
        .header(
            header::CONTENT_TYPE,
            "application/vnd.android.package-archive",
        )
        .header(
            header::CONTENT_DISPOSITION,
            format!("attachment; filename=\"{}\"", manifest.apk_filename),
        )
        .header(header::CONTENT_LENGTH, file_size.to_string())
        .header(header::X_CONTENT_TYPE_OPTIONS, "nosniff")
        .header(header::CACHE_CONTROL, "no-store")
        .body(Body::from_stream(chunk_stream))
        .unwrap_or_else(|_| StatusCode::INTERNAL_SERVER_ERROR.into_response());

    if let Some(sha) = manifest.apk_sha256.as_deref() {
        let cleaned = sha.trim();
        if !cleaned.is_empty() && cleaned.bytes().all(|b| b.is_ascii_hexdigit()) {
            if let Ok(val) = HeaderValue::from_str(cleaned) {
                response.headers_mut().insert("x-apk-sha256", val);
            }
        }
    }

    response
}

fn not_found_response(message: &str) -> Response {
    (
        StatusCode::NOT_FOUND,
        Json(ApiErrorResponse::new("RELEASE_NOT_FOUND", message, vec![])),
    )
        .into_response()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn unique_temp_dir(prefix: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir = std::env::temp_dir().join(format!("dekatin_{prefix}_{nanos}"));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn validate_apk_filename_accepts_safe_names_and_rejects_traversal() {
        assert!(validate_apk_filename("dekatin-v1.1.0.apk"));
        assert!(validate_apk_filename("app_release-12.apk"));

        assert!(!validate_apk_filename(".apk"));
        assert!(!validate_apk_filename("../evil.apk"));
        assert!(!validate_apk_filename("dir/evil.apk"));
        assert!(!validate_apk_filename("dir\\evil.apk"));
        assert!(!validate_apk_filename("dekatin.exe"));
        assert!(!validate_apk_filename("bad\"quote.apk"));
        assert!(!validate_apk_filename("has space.apk"));
    }

    #[test]
    fn resolve_release_apk_path_enforces_containment_and_loads_manifest() {
        let dir = unique_temp_dir("releases");
        let apk_path = dir.join("dekatin-v1.2.0.apk");
        fs::write(&apk_path, b"fake-apk-content").unwrap();

        let manifest = ReleaseManifest {
            latest_version: "1.2.0".to_string(),
            build_number: Some(2),
            min_supported_version: "1.0.0".to_string(),
            force_update: false,
            apk_filename: "dekatin-v1.2.0.apk".to_string(),
            apk_sha256: Some("abcd1234".to_string()),
            apk_size_bytes: Some(16),
            release_notes: "Pembaruan uji".to_string(),
            released_at: Some("2026-12-28T13:00:00Z".to_string()),
        };
        fs::write(
            dir.join(MANIFEST_FILENAME),
            serde_json::to_string(&manifest).unwrap(),
        )
        .unwrap();

        let dir_str = dir.to_str().unwrap();
        let loaded = load_release_manifest(dir_str).expect("manifest should load");
        assert_eq!(loaded.latest_version, "1.2.0");
        assert_eq!(loaded.apk_filename, "dekatin-v1.2.0.apk");

        let resolved = resolve_release_apk_path(dir_str, &loaded.apk_filename)
            .expect("apk path should resolve");
        assert!(resolved.ends_with("dekatin-v1.2.0.apk"));

        assert!(resolve_release_apk_path(dir_str, "../secret.apk").is_none());
        assert!(resolve_release_apk_path(dir_str, "missing.apk").is_none());

        fs::remove_dir_all(&dir).ok();
    }
}

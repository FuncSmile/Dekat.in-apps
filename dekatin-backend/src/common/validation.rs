use crate::common::error::AppError;
use crate::common::response::ErrorDetail;

pub const MAX_IMAGE_UPLOAD_BYTES: usize = 2 * 1024 * 1024; // 2 MiB

/// Validate geographic coordinates (WGS 84 / SRID 4326).
pub fn validate_coordinates(latitude: f64, longitude: f64) -> Result<(), AppError> {
    let mut details = Vec::new();

    if !latitude.is_finite() || !(-90.0..=90.0).contains(&latitude) {
        details.push(ErrorDetail {
            field: "latitude".to_string(),
            message: "Latitude must be a finite number between -90 and 90".to_string(),
        });
    }

    if !longitude.is_finite() || !(-180.0..=180.0).contains(&longitude) {
        details.push(ErrorDetail {
            field: "longitude".to_string(),
            message: "Longitude must be a finite number between -180 and 180".to_string(),
        });
    }

    if !details.is_empty() {
        return Err(AppError::validation("Invalid coordinates", details));
    }

    Ok(())
}

/// Inspect file header magic bytes rather than trusting client-supplied MIME types.
pub fn detect_image_extension(bytes: &[u8]) -> Option<&'static str> {
    if bytes.len() >= 8 && bytes[..8] == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] {
        Some("png")
    } else if bytes.len() >= 3 && bytes[..3] == [0xFF, 0xD8, 0xFF] {
        Some("jpg")
    } else if bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        Some("webp")
    } else {
        None
    }
}

/// Validate uploaded image size and magic bytes, returning the canonical file extension.
pub fn validate_image_upload(bytes: &[u8], field_name: &str) -> Result<&'static str, AppError> {
    if bytes.is_empty() {
        return Err(AppError::BadRequest(format!("{field_name} file is empty")));
    }

    if bytes.len() > MAX_IMAGE_UPLOAD_BYTES {
        return Err(AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: field_name.to_string(),
                message: "Image size must not exceed 2 MiB".to_string(),
            }],
        ));
    }

    detect_image_extension(bytes).ok_or_else(|| {
        AppError::validation(
            "Validation failed",
            vec![ErrorDetail {
                field: field_name.to_string(),
                message: "Image must be a valid PNG, JPEG, or WebP file".to_string(),
            }],
        )
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_valid_coordinates() {
        assert!(validate_coordinates(-6.200000, 106.816666).is_ok());
        assert!(validate_coordinates(-90.0, -180.0).is_ok());
        assert!(validate_coordinates(90.0, 180.0).is_ok());
    }

    #[test]
    fn rejects_out_of_range_or_non_finite_coordinates() {
        assert!(validate_coordinates(91.0, 106.0).is_err());
        assert!(validate_coordinates(-6.2, 181.0).is_err());
        assert!(validate_coordinates(f64::NAN, 106.0).is_err());
        assert!(validate_coordinates(-6.2, f64::INFINITY).is_err());
    }

    #[test]
    fn detects_valid_image_magic_bytes() {
        let png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00];
        let jpg = [0xFF, 0xD8, 0xFF, 0xE0];
        let webp = b"RIFF\x00\x00\x00\x00WEBPextra";
        let text = b"not an image at all";

        assert_eq!(detect_image_extension(&png), Some("png"));
        assert_eq!(detect_image_extension(&jpg), Some("jpg"));
        assert_eq!(detect_image_extension(webp), Some("webp"));
        assert_eq!(detect_image_extension(text), None);
    }
}

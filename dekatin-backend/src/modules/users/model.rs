use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

/// Domain model for `users` table.
/// Deliberately does NOT derive `Serialize` so `password_hash` can never leak to API responses.
#[derive(Debug, Clone, FromRow)]
pub struct User {
    pub id: Uuid,
    pub name: String,
    pub email: String,
    pub password_hash: String,
    pub phone_number: Option<String>,
    pub profile_image: Option<String>,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

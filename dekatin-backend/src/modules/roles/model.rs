use sqlx::FromRow;
use uuid::Uuid;

pub const ROLE_CUSTOMER: &str = "CUSTOMER";
pub const ROLE_VENDOR: &str = "VENDOR";
pub const ROLE_ADMIN: &str = "ADMIN";

/// Domain model representing a role in the system.
#[derive(Debug, Clone, FromRow)]
pub struct Role {
    pub id: Uuid,
    pub name: String,
}

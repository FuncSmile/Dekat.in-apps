use serde::{Deserialize, Serialize};
use utoipa::{IntoParams, ToSchema};

pub const DEFAULT_PAGE: u32 = 1;
pub const DEFAULT_PER_PAGE: u32 = 20;
pub const MAX_PER_PAGE: u32 = 100;

/// Query parameters for paginated endpoints.
#[derive(Debug, Clone, Copy, Deserialize, IntoParams)]
pub struct PaginationParams {
    pub page: Option<u32>,
    pub per_page: Option<u32>,
}

impl PaginationParams {
    pub fn page(&self) -> u32 {
        self.page.unwrap_or(DEFAULT_PAGE).max(1)
    }

    pub fn per_page(&self) -> u32 {
        self.per_page
            .unwrap_or(DEFAULT_PER_PAGE)
            .clamp(1, MAX_PER_PAGE)
    }

    pub fn offset(&self) -> i64 {
        (i64::from(self.page()) - 1) * i64::from(self.per_page())
    }

    pub fn limit(&self) -> i64 {
        i64::from(self.per_page())
    }
}

impl Default for PaginationParams {
    fn default() -> Self {
        Self {
            page: Some(DEFAULT_PAGE),
            per_page: Some(DEFAULT_PER_PAGE),
        }
    }
}

/// Paginated response metadata.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct PaginationMeta {
    pub page: u32,
    pub per_page: u32,
    pub total_items: i64,
    pub total_pages: u32,
}

/// Generic paginated payload wrapper.
#[derive(Debug, Clone, Serialize, Deserialize, ToSchema)]
pub struct PaginatedData<T> {
    pub items: Vec<T>,
    pub meta: PaginationMeta,
}

impl<T> PaginatedData<T> {
    pub fn new(items: Vec<T>, params: PaginationParams, total_items: i64) -> Self {
        let per_page = params.per_page();
        let total_pages = if total_items <= 0 {
            0
        } else {
            ((total_items as u64).div_ceil(u64::from(per_page))) as u32
        };

        Self {
            items,
            meta: PaginationMeta {
                page: params.page(),
                per_page,
                total_items,
                total_pages,
            },
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn defaults_and_clamping() {
        let p = PaginationParams {
            page: Some(0),
            per_page: Some(999),
        };
        assert_eq!(p.page(), 1);
        assert_eq!(p.per_page(), MAX_PER_PAGE);
        assert_eq!(p.offset(), 0);
        assert_eq!(p.limit(), i64::from(MAX_PER_PAGE));

        let p2 = PaginationParams {
            page: Some(3),
            per_page: Some(25),
        };
        assert_eq!(p2.offset(), 50);
        assert_eq!(p2.limit(), 25);
    }

    #[test]
    fn total_pages_calculation() {
        let params = PaginationParams {
            page: Some(1),
            per_page: Some(10),
        };
        assert_eq!(
            PaginatedData::<()>::new(vec![], params, 0).meta.total_pages,
            0
        );
        assert_eq!(
            PaginatedData::<()>::new(vec![], params, 1).meta.total_pages,
            1
        );
        assert_eq!(
            PaginatedData::<()>::new(vec![], params, 21)
                .meta
                .total_pages,
            3
        );
    }
}

-- Vendor reviews (one review per completed wait request interaction)
CREATE TABLE reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vendor_id UUID NOT NULL REFERENCES vendors(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    wait_request_id UUID NOT NULL UNIQUE REFERENCES wait_requests(id) ON DELETE CASCADE,
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_reviews_vendor_created
    ON reviews (vendor_id, created_at DESC);
CREATE INDEX idx_reviews_user_id ON reviews (user_id);

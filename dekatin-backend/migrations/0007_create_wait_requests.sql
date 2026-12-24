-- Wait requests ("Tunggu di Sini")
CREATE TABLE wait_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    buyer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    vendor_id UUID NOT NULL REFERENCES vendors(id) ON DELETE CASCADE,
    meeting_location GEOGRAPHY(POINT, 4326) NOT NULL,
    note TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED', 'CANCELLED', 'EXPIRED', 'COMPLETED')),
    expires_at TIMESTAMPTZ NOT NULL,
    responded_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_wait_requests_vendor_status
    ON wait_requests (vendor_id, status);
CREATE INDEX idx_wait_requests_buyer_created
    ON wait_requests (buyer_id, created_at DESC);
CREATE INDEX idx_wait_requests_status_expires
    ON wait_requests (status, expires_at);
CREATE INDEX idx_wait_requests_meeting_location_gist
    ON wait_requests USING GIST (meeting_location);

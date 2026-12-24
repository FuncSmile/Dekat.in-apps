-- Vendor selling sessions for tracking start/pause/stop lifecycle and duration
CREATE TABLE vendor_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vendor_id UUID NOT NULL REFERENCES vendors(id) ON DELETE CASCADE,
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    paused_at TIMESTAMPTZ,
    ended_at TIMESTAMPTZ,
    status VARCHAR(20) NOT NULL CHECK (status IN ('ACTIVE', 'PAUSED', 'ENDED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_vendor_sessions_vendor_started
    ON vendor_sessions (vendor_id, started_at DESC);

-- Ensure at most one open (unended) selling session per vendor
CREATE UNIQUE INDEX uq_vendor_sessions_open_per_vendor
    ON vendor_sessions (vendor_id)
    WHERE ended_at IS NULL;

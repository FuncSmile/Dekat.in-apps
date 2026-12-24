-- Vendor latest location (one row per vendor on MVP; no permanent location history)
CREATE TABLE vendor_locations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vendor_id UUID NOT NULL UNIQUE REFERENCES vendors(id) ON DELETE CASCADE,
    location GEOGRAPHY(POINT, 4326) NOT NULL,
    accuracy DOUBLE PRECISION,
    speed DOUBLE PRECISION,
    heading DOUBLE PRECISION,
    location_updated_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Spatial index for fast ST_DWithin / ST_Distance queries
CREATE INDEX idx_vendor_locations_location_gist
    ON vendor_locations USING GIST (location);

-- Index for freshness / expiration filtering
CREATE INDEX idx_vendor_locations_updated_at
    ON vendor_locations (location_updated_at);

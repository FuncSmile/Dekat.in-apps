-- Vendor selling schedules (approximate operating hours)
CREATE TABLE vendor_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vendor_id UUID NOT NULL REFERENCES vendors(id) ON DELETE CASCADE,
    day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_vendor_schedules_time_range CHECK (end_time > start_time)
);

CREATE INDEX idx_vendor_schedules_vendor_day
    ON vendor_schedules (vendor_id, day_of_week);

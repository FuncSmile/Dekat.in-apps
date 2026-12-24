-- Seed ADMIN role for Web Admin Dashboard
INSERT INTO roles (name) VALUES
    ('ADMIN')
ON CONFLICT (name) DO NOTHING;

-- User suspension support
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- Optional admin moderation notes
ALTER TABLE vendors
    ADD COLUMN IF NOT EXISTS verification_note TEXT;

ALTER TABLE reports
    ADD COLUMN IF NOT EXISTS admin_note TEXT;

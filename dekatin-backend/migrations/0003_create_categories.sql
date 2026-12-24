-- Vendor categories table (ordered before vendors so FK is valid)
CREATE TABLE vendor_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(100) NOT NULL,
    slug VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    icon TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed initial vendor categories from PRD Section 6.4
INSERT INTO vendor_categories (name, slug, description, icon) VALUES
    ('Makanan', 'FOOD', 'Pedagang makanan keliling seperti bakso, mie ayam, nasi goreng, dan lainnya', 'restaurant'),
    ('Minuman', 'BEVERAGE', 'Pedagang minuman keliling seperti es teh, kopi, es cendol, dan jus', 'local_cafe'),
    ('Sayuran', 'VEGETABLE', 'Pedagang sayur keliling dan bumbu dapur segar', 'eco'),
    ('Buah-buahan', 'FRUIT', 'Pedagang buah segar keliling', 'nutrition'),
    ('Jajanan', 'SNACK', 'Pedagang jajanan ringan seperti tahu bulat, siomay, cilok, dan batagor', 'fastfood'),
    ('Roti & Kue', 'BAKERY', 'Pedagang roti, donat, dan kue keliling', 'bakery_dining'),
    ('Kebutuhan Rumah Tangga', 'HOUSEHOLD', 'Pedagang perlengkapan dan kebutuhan rumah tangga harian', 'home'),
    ('Lainnya', 'OTHER', 'Kategori pedagang keliling lainnya', 'storefront')
ON CONFLICT (slug) DO NOTHING;

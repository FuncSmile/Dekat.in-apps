# Dekat.in

> *"Temukan yang Lewat, Temukan yang Dekat."*

Platform hyperlocal berbasis lokasi yang menghubungkan masyarakat dengan pedagang keliling di sekitar mereka secara real-time — **bukan** aplikasi delivery dan **bukan** ojek online.

## Prinsip Utama Produk

- Satu aplikasi Flutter untuk mode **Pembeli (`CUSTOMER`)** dan **Pedagang (`VENDOR`)** tanpa perlu logout saat berganti mode.
- Pedagang memiliki kendali penuh atas berbagi lokasi; lokasi **hanya** dibagikan saat mode berjualan `ACTIVE` dan otomatis dihapus/disembunyikan saat `OFFLINE`/`PAUSED` atau kedaluwarsa.
- Fitur **"Tunggu di Sini"** adalah permintaan titik pertemuan, tanpa komisi dan tanpa pembayaran di dalam aplikasi.
- Backend menggunakan arsitektur **Modular Monolith** (Rust + Axum + PostgreSQL/PostGIS + Redis + WebSocket + FCM).

## Struktur Repositori

```text
Dekat.in/
├── Product Requirements Document (PRD) — Dekat.in.md
├── dekatin-backend/     # Rust + Axum + SQLx + PostGIS + Redis + WebSocket + FCM
│   ├── migrations/      # 14 SQLx database migrations (UUID, UTC TIMESTAMPTZ, GiST indexes)
│   ├── src/             # Modular monolith (auth, users, roles, vendors, categories, locations, requests, schedules, favorites, notifications, reviews, reports, admin, websocket, workers)
│   ├── tests/           # Integration & security test suites
│   ├── deploy/          # Nginx reverse proxy config
│   ├── scripts/         # Load testing script
│   ├── Dockerfile
│   ├── docker-compose.yml
│   └── docker-compose.prod.yml
├── dekatin-admin/       # Next.js + TypeScript + Tailwind CSS Web Admin Dashboard
│   └── src/             # App Router pages (overview, vendors, users, categories, reports, reviews)
└── dekatin_mobile/      # Flutter + Riverpod 3 + GoRouter + Dio + WebSocket + OpenStreetMap
    ├── lib/
    └── test/
```

## Menjalankan di Local Development

### 1. Jalankan Database (PostGIS) & Redis
```bash
cd dekatin-backend
cp .env.example .env
docker compose up -d postgres redis
```
> Default port host: PostgreSQL `5433`, Redis `6380`.

### 2. Jalankan Backend Rust
```bash
cargo run
```
- API Base URL: `http://localhost:8080/api/v1`
- WebSocket: `ws://localhost:8080/ws`
- Swagger UI OpenAPI Docs: `http://localhost:8080/docs`

### 3. Jalankan Web Admin Dashboard (Next.js)
```bash
cd ../dekatin-admin
cp .env.local.example .env.local
npm install
npm run dev
```
- Web Admin URL: `http://localhost:3000`
- Akun Admin Default (dev di `dekatin-backend/.env`): `admin@dekatin.id` / `AdminDekatin123!`

### 4. Jalankan Aplikasi Flutter
```bash
cd ../dekatin_mobile
flutter pub get
flutter run
```
- Android Emulator otomatis terhubung ke `http://10.0.2.2:8080`.
- Perangkat fisik: `flutter run --dart-define=API_BASE_URL=http://<IP_KOMPUTER>:8080`.

## Deployment Production (Docker Compose + Nginx)

```bash
cd dekatin-backend
POSTGRES_PASSWORD="strong_db_password" \
JWT_ACCESS_SECRET="min_32_char_random_access_secret_key" \
JWT_REFRESH_SECRET="min_32_char_random_refresh_secret_key" \
CORS_ALLOWED_ORIGINS="https://admin.dekat.in" \
docker compose -f docker-compose.prod.yml up -d --build
```

Template TLS/HTTPS Let's Encrypt tersedia di [nginx.conf](dekatin-backend/deploy/nginx.conf).

## Pengujian & Quality Checks

### Backend
```bash
cd dekatin-backend
cargo fmt -- --check
cargo check --all-targets
cargo clippy --all-targets -- -D warnings
cargo test
./scripts/load_test.sh http://127.0.0.1:8080 50
```

### Web Admin
```bash
cd dekatin-admin
npx tsc --noEmit
npm run lint
npm run build
```

### Flutter Mobile
```bash
cd dekatin_mobile
flutter analyze
flutter test
```

## Status Fase Pengembangan (PRD Bagian 17)

- [x] **Phase 1:** Backend Foundation
- [x] **Phase 2:** Authentication & User
- [x] **Phase 3:** Vendor Management
- [x] **Phase 4:** Location Tracking & WebSocket
- [x] **Phase 5:** Wait Request ("Tunggu di Sini")
- [x] **Phase 6:** Additional Features (Schedules, Favorites, Activity History, Notifications/FCM, Reviews, Reports)
- [x] **Phase 7:** Flutter Mobile App Integration
- [x] **Phase 8:** Testing & Deployment (Security Tests, Load Benchmark, Prod Docker Compose & Nginx)
- [x] **Phase 9:** Admin Backend API & Web Admin Dashboard (Next.js + TypeScript + Tailwind CSS)

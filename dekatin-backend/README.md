# Dekat.in Backend

Backend API untuk **Dekat.in** — Platform Radar Pedagang Keliling Berbasis Lokasi (*"Temukan yang Lewat, Temukan yang Dekat."*).

Arsitektur menggunakan **Modular Monolith** sesuai PRD v1.0.0:
- **Framework:** Rust + Axum + Tokio
- **Database:** PostgreSQL 16 + PostGIS 3.4 (melalui SQLx)
- **Cache & Pub/Sub:** Redis 7
- **Real-time:** WebSocket (Fase 4)
- **Push Notification:** Firebase Cloud Messaging (Fase 6)
- **API Docs:** OpenAPI / Swagger UI (`utoipa`)

## Struktur Proyek

```text
dekatin-backend/
├── Cargo.toml
├── .env.example
├── Dockerfile
├── docker-compose.yml
├── migrations/          # 12 migration SQLx (PostGIS, UUID, UTC TIMESTAMPTZ, GiST indexes)
├── src/
│   ├── main.rs          # Entry point & graceful shutdown
│   ├── lib.rs           # Tracing init & router builder
│   ├── config.rs        # Validasi environment variables
│   ├── state.rs         # Shared AppState (Config, PgPool, Redis ConnectionManager)
│   ├── common/          # Response envelope, typed AppError, pagination, validation
│   ├── infrastructure/  # PostgreSQL, Redis, Firebase config
│   ├── middleware/      # Request ID propagation
│   ├── routes/          # Health check & OpenAPI Swagger UI
│   ├── modules/         # Domain modules (Phases 2–6)
│   ├── websocket/       # Real-time WebSocket hub (Phase 4)
│   └── workers/         # Background workers (Phases 5–6)
└── tests/
    └── health_test.rs   # Integration tests (health, OpenAPI, seed migrations)
```

## Prasyarat

- Rust & Cargo (stable)
- Docker & Docker Compose

## Menjalankan di Local Development

1. **Salin konfigurasi environment:**
   ```bash
   cp .env.example .env
   ```
   > Catatan: Secara default, `docker-compose.yml` memetakan PostgreSQL ke port host `5433` dan Redis ke `6380` agar tidak bentrok dengan service lokal lain pada port `5432`/`6379`. Anda dapat menyesuaikannya melalui `POSTGRES_HOST_PORT` dan `REDIS_HOST_PORT`.

2. **Jalankan PostgreSQL (PostGIS) dan Redis:**
   ```bash
   docker compose up -d postgres redis
   docker compose ps
   ```

3. **Jalankan backend (migration otomatis dijalankan saat startup):**
   ```bash
   cargo run
   ```

4. **Jalankan seluruh stack via Docker Compose (opsional):**
   ```bash
   docker compose --profile full up -d --build
   ```

## Endpoint Tersedia

### Health & Docs (Fase 1)

| Method | Path | Auth | Deskripsi |
|---|---|---|---|
| `GET` | `/health` | Public | Health check root (PostgreSQL/PostGIS & Redis) |
| `GET` | `/api/v1/health` | Public | Health check API v1 (PostgreSQL/PostGIS & Redis) |
| `GET` | `/docs` | Public | Swagger UI dokumentasi interaktif OpenAPI |
| `GET` | `/api-docs/openapi.json` | Public | Spesifikasi JSON OpenAPI |

### Authentication, Users & Roles (Fase 2)

| Method | Path | Auth | Deskripsi |
|---|---|---|---|
| `POST` | `/api/v1/auth/register` | Public (rate-limited) | Register user baru (Argon2id, default role `CUSTOMER`) |
| `POST` | `/api/v1/auth/login` | Public (rate-limited) | Login email/password, terbitkan JWT access & refresh token |
| `POST` | `/api/v1/auth/refresh` | Public | Rotasi refresh token |
| `POST` | `/api/v1/auth/logout` | Bearer JWT | Revoke refresh token / seluruh sesi aktif |
| `GET` | `/api/v1/auth/me` | Bearer JWT | Info user saat ini beserta role |
| `GET` | `/api/v1/users/me` | Bearer JWT | Ambil profil pengguna |
| `PATCH` | `/api/v1/users/me` | Bearer JWT | Perbarui nama, telepon, atau URL foto profil |
| `POST` | `/api/v1/users/me/avatar` | Bearer JWT | Upload foto profil (`multipart/form-data`, PNG/JPEG/WebP, max 2 MiB) |
| `GET` | `/api/v1/users/me/roles` | Bearer JWT | Lihat daftar role pengguna |
| `POST` | `/api/v1/users/me/roles` | Bearer JWT | Aktivasi role (`CUSTOMER` atau `VENDOR`) |

### Categories & Vendors (Fase 3)

| Method | Path | Auth | Deskripsi |
|---|---|---|---|
| `GET` | `/api/v1/categories` | Public | Daftar kategori pedagang aktif |
| `GET` | `/api/v1/categories/{id}` | Public | Detail kategori pedagang |
| `POST` | `/api/v1/vendors` | Bearer JWT | Buat profil vendor (otomatis mengaktifkan role `VENDOR`) |
| `GET` | `/api/v1/vendors/me` | Bearer JWT (`VENDOR`) | Ambil profil vendor milik sendiri |
| `PATCH` | `/api/v1/vendors/me` | Bearer JWT (`VENDOR`) | Perbarui profil vendor milik sendiri |
| `POST` | `/api/v1/vendors/me/avatar` | Bearer JWT (`VENDOR`) | Upload foto usaha (`multipart/form-data`, PNG/JPEG/WebP, max 2 MiB) |
| `GET` | `/api/v1/vendors/{id}` | Bearer JWT | Detail publik vendor (lokasi disembunyikan bila offline/expired) |
| `POST` | `/api/v1/vendors/me/start` | Bearer JWT (`VENDOR`) | Mulai atau lanjutkan mode berjualan (`ACTIVE`) |
| `POST` | `/api/v1/vendors/me/pause` | Bearer JWT (`VENDOR`) | Jeda sementara mode berjualan (`PAUSED`) |
| `POST` | `/api/v1/vendors/me/stop` | Bearer JWT (`VENDOR`) | Hentikan mode berjualan (`OFFLINE`) dan hapus lokasi aktif |

### Locations & WebSocket (Fase 4)

| Method | Path | Auth | Deskripsi |
|---|---|---|---|
| `POST` | `/api/v1/locations/me` | Bearer JWT (`VENDOR`, rate-limited) | Kirim pembaruan lokasi GPS (validasi koordinat, timestamp, dan status `ACTIVE`) |
| `GET` | `/api/v1/locations/nearby` | Bearer JWT | Cari pedagang aktif terdekat dengan PostGIS `ST_DWithin` (filter radius & kategori) |
| `GET` | `/api/v1/locations/vendors/{id}` | Bearer JWT | Ambil lokasi terbaru vendor aktif yang belum kedaluwarsa |
| `WS` | `/ws` | Header `Authorization: Bearer` atau frame `AUTH` | Real-time update `VENDOR_LOCATION_UPDATED` & `VENDOR_STATUS_CHANGED` per area subscription |

### Wait Requests — "Tunggu di Sini" (Fase 5)

| Method | Path | Auth | Deskripsi |
|---|---|---|---|
| `POST` | `/api/v1/requests` | Bearer JWT (rate-limited) | Kirim permintaan tunggu ke vendor aktif |
| `GET` | `/api/v1/requests/me` | Bearer JWT | Daftar permintaan (`?role=buyer\|vendor`, `?status=...`, pagination) |
| `GET` | `/api/v1/requests/{id}` | Bearer JWT | Detail permintaan (hanya pembeli atau vendor terkait) |
| `POST` | `/api/v1/requests/{id}/accept` | Bearer JWT (`VENDOR`) | Terima permintaan tunggu (`FOR UPDATE` concurrency control) |
| `POST` | `/api/v1/requests/{id}/reject` | Bearer JWT (`VENDOR`) | Tolak permintaan tunggu |
| `POST` | `/api/v1/requests/{id}/cancel` | Bearer JWT | Batalkan permintaan `PENDING` (pembeli pemilik) |
| `POST` | `/api/v1/requests/{id}/complete` | Bearer JWT | Tandai permintaan `ACCEPTED` selesai (pembeli atau vendor) |

### Schedules, Favorites, Notifications, Reviews, Reports & Activity History (Fase 6)

| Method | Path | Auth | Deskripsi |
|---|---|---|---|
| `GET` | `/api/v1/vendors/me/sessions` | Bearer JWT (`VENDOR`) | Riwayat sesi mulai/selesai berjualan |
| `GET` | `/api/v1/vendors/me/schedules` | Bearer JWT (`VENDOR`) | Daftar jadwal berjualan vendor |
| `POST` | `/api/v1/vendors/me/schedules` | Bearer JWT (`VENDOR`) | Tambah jadwal berjualan (`HH:MM`, `day_of_week` 0–6) |
| `PATCH` | `/api/v1/vendors/me/schedules/{id}` | Bearer JWT (`VENDOR`) | Ubah jadwal berjualan |
| `DELETE` | `/api/v1/vendors/me/schedules/{id}` | Bearer JWT (`VENDOR`) | Hapus jadwal berjualan |
| `GET` | `/api/v1/favorites` | Bearer JWT | Daftar pedagang favorit |
| `POST` | `/api/v1/favorites/{vendor_id}` | Bearer JWT | Tambahkan pedagang ke favorit |
| `DELETE` | `/api/v1/favorites/{vendor_id}` | Bearer JWT | Hapus pedagang dari favorit |
| `GET` | `/api/v1/notifications` | Bearer JWT | Daftar notifikasi in-app (`?unread_only=true`, pagination) |
| `PATCH` | `/api/v1/notifications/{id}/read` | Bearer JWT | Tandai notifikasi sudah dibaca |
| `POST` | `/api/v1/notifications/device-token` | Bearer JWT | Daftarkan/update token FCM (`ANDROID`/`IOS`/`WEB`) |
| `DELETE` | `/api/v1/notifications/device-token` | Bearer JWT | Hapus token FCM (JSON body atau `?token=...`) |
| `GET` | `/api/v1/vendors/{id}/reviews` | Bearer JWT | Daftar ulasan vendor (pagination) |
| `POST` | `/api/v1/vendors/{id}/reviews` | Bearer JWT | Kirim ulasan (wajib dari wait request `COMPLETED`) |
| `DELETE` | `/api/v1/reviews/{id}` | Bearer JWT | Hapus ulasan milik sendiri |
| `POST` | `/api/v1/reports` | Bearer JWT | Kirim laporan terhadap pedagang |
| `GET` | `/api/v1/reports/me` | Bearer JWT | Daftar laporan yang dikirim pengguna |

## Quality Checks & Pengujian

Pastikan container `postgres` dan `redis` sudah berjalan (`healthy`), lalu jalankan:

```bash
cargo fmt -- --check
cargo check --all-targets
cargo clippy --all-targets -- -D warnings
cargo test
```

## Status Fase Pengembangan

- [x] **Phase 1:** Backend Foundation (Axum, SQLx, PostGIS, Redis, Migrations, Config, Error Handling, Logging, Health Check, OpenAPI, Docker Compose)
- [x] **Phase 2:** Authentication & User (Argon2id, JWT Access/Refresh Rotation, Logout Revocation, Rate Limiting, User Profile, Avatar Upload, Multi-Role Management)
- [x] **Phase 3:** Vendor Management (Categories, Vendor Profile, Image Upload, Session Tracking, Start/Pause/Stop Availability & Location Privacy)
- [x] **Phase 4:** Location Tracking & WebSocket (PostGIS Upsert & `ST_DWithin` Discovery, Freshness/Expiration, Rate Limiting, Redis Pub/Sub, WebSocket Hub `/ws`)
- [x] **Phase 5:** Wait Request ("Tunggu di Sini") (Transactional Lifecycle, `FOR UPDATE` Concurrency Control, Auto-Expiration Worker, In-App Notifications, Real-Time WS Events)
- [x] **Phase 6:** Additional Features (Schedules, Session History, Favorites & Active Alerts, Notifications & FCM HTTP v1 Worker, Reviews, Reports)
- [x] **Phase 7:** Flutter Mobile App Integration (`dekatin_mobile/` — Riverpod, GoRouter, Dio, WebSocket, OpenStreetMap `flutter_map`, Customer & Vendor 5-Tab Mode Switching)
- [x] **Phase 8:** Testing & Deployment (Security Test Suite, Load Test Script `scripts/load_test.sh`, Production Docker Compose & Nginx Reverse Proxy)

## Deployment Production & Load Test

```bash
# Jalankan load benchmark p95 < 500 ms
./scripts/load_test.sh http://127.0.0.1:8080 50

# Validasi dan jalankan production stack (PostGIS + Redis + Rust Backend + Nginx)
docker compose -f docker-compose.prod.yml up -d --build
```

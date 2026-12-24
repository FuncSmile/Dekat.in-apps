# Dekat.in Web Admin Dashboard

Dashboard web internal untuk mengelola platform **Dekat.in** sesuai PRD Bagian 3.3 & 4.3.

## Fitur

- **Autentikasi Admin (`ROLE = ADMIN`)** — Login berbasis JWT dengan *automatic refresh token* saat `401`.
- **Dashboard Overview (`/`)** — Ringkasan metrik KPI platform, banner antrean moderasi, pedagang menunggu verifikasi (dengan aksi cepat), laporan pending terbaru, dan aktivitas permintaan tunggu terbaru.
- **Verifikasi Pedagang (`/vendors`)** — Filter status (`PENDING`, `VERIFIED`, `REJECTED`), status jualan, pencarian, detail usaha, verifikasi dengan catatan opsional, dan penolakan (otomatis mengubah pedagang ke `OFFLINE` dan mengirim notifikasi).
- **Manajemen Pengguna (`/users`)** — Filter role & status aktif, pencarian, tangguhkan/aktifkan akun (akun sendiri terlindungi dari penangguhan).
- **Manajemen Kategori (`/categories`)** — Tambah, edit, aktif/nonaktifkan, dan hapus kategori (dilindungi jika masih digunakan pedagang).
- **Penanganan Laporan (`/reports`)** — Filter status & kategori laporan, proses tindak lanjut dengan catatan admin.
- **Moderasi Ulasan (`/reviews`)** — Filter rating & pencarian, hapus ulasan spam/melanggar pedoman.

## Persyaratan

- Node.js 20+ & npm
- `dekatin-backend` berjalan di `http://localhost:8080` dengan migrasi `0014_add_admin_role_and_moderation.sql` sudah diterapkan.

## Konfigurasi & Menjalankan

1. Salin environment example jika belum ada `.env.local`:
   ```bash
   cp .env.local.example .env.local
   ```
   Sesuaikan `NEXT_PUBLIC_API_BASE_URL` (default `http://localhost:8080`).

2. Install dependensi dan jalankan mode development:
   ```bash
   npm install
   npm run dev
   ```
   Dashboard akan berjalan di **http://localhost:3000**.

3. Kredensial Admin (mode development dari `dekatin-backend/.env`):
   - **Email:** `admin@dekatin.id`
   - **Password:** `AdminDekatin123!`

## Verifikasi Build

```bash
npx tsc --noEmit && npm run lint && npm run build
```

# PRODUCT REQUIREMENTS DOCUMENT (PRD)
# DEKAT.IN
### Platform Radar Pedagang Keliling Berbasis Lokasi

**Versi:** 1.0.0  
**Status:** Initial Development Specification  
**Platform:** Android (MVP), iOS (Future Development)  
**Mobile Framework:** Flutter  
**Backend:** Rust + Axum  
**Database:** PostgreSQL + PostGIS  
**Cache & Pub/Sub:** Redis  
**Real-time Communication:** WebSocket  
**Push Notification:** Firebase Cloud Messaging (FCM)

---

# 1. PRODUCT OVERVIEW

## 1.1. Nama Produk

**Dekat.in**

## 1.2. Tagline

"Temukan yang Lewat, Temukan yang Dekat."

## 1.3. Deskripsi Produk

Dekat.in adalah aplikasi berbasis lokasi yang menghubungkan masyarakat dengan pedagang keliling di sekitar mereka secara lebih mudah dan praktis.

Aplikasi ini memungkinkan pembeli mengetahui keberadaan pedagang keliling seperti:

- Pedagang sayur.
- Pedagang bakso.
- Pedagang tahu bulat.
- Pedagang roti.
- Pedagang es krim.
- Pedagang jajanan.
- Pedagang makanan keliling.
- Pedagang kebutuhan rumah tangga.

Pedagang dapat mengaktifkan mode berjualan untuk membagikan lokasi mereka kepada pengguna di sekitarnya.

Pembeli dapat melihat posisi pedagang melalui peta, mengetahui kategori dagangan, melihat status aktivitas, serta mengirim permintaan agar pedagang menunggu di lokasi tertentu.

Dekat.in bukan aplikasi pesan-antar makanan dan bukan aplikasi ojek online.

Fokus utama produk adalah membantu pembeli menemukan pedagang keliling dan membantu pedagang menjangkau calon pembeli di sekitar mereka.

## 1.4. Permasalahan yang Ingin Diselesaikan

### Permasalahan Pembeli

1. Sulit mengetahui keberadaan pedagang keliling.
2. Sering melewatkan pedagang yang sedang melintas.
3. Tidak mengetahui kapan pedagang biasanya berjualan.
4. Kesulitan menghubungi pedagang yang berada di sekitar.
5. Tidak memiliki informasi lokasi pedagang secara praktis.

### Permasalahan Penjual

1. Pedagang sulit menjangkau pelanggan baru.
2. Pedagang mengandalkan pelanggan yang kebetulan melihat mereka.
3. Tidak memiliki media untuk membagikan lokasi berjualan.
4. Sulit mendapatkan informasi permintaan dari calon pembeli di sekitar.
5. Tidak memiliki media digital sederhana untuk memperkenalkan dagangan.

## 1.5. Solusi

Dekat.in menyediakan:

1. Peta lokasi pedagang keliling.
2. Pembaruan lokasi pedagang secara real-time.
3. Informasi kategori dan profil pedagang.
4. Fitur permintaan "Tunggu di Sini".
5. Notifikasi kepada pedagang dan pembeli.
6. Jadwal berjualan.
7. Favorit pedagang.
8. Riwayat aktivitas dan permintaan.

---

# 2. PRODUCT GOALS

## 2.1. Tujuan Utama

Membangun platform hyperlocal yang membantu masyarakat menemukan pedagang keliling di sekitar mereka tanpa mengubah model bisnis tradisional pedagang.

## 2.2. Tujuan untuk Pembeli

- Menemukan pedagang terdekat.
- Melihat lokasi pedagang melalui peta.
- Mengetahui apakah pedagang sedang aktif.
- Mengirim permintaan kepada pedagang.
- Menyimpan pedagang favorit.

## 2.3. Tujuan untuk Penjual

- Membagikan lokasi ketika sedang berjualan.
- Menerima permintaan dari pembeli.
- Mengatur jadwal berjualan.
- Mengelola profil dan informasi dagangan.
- Mendapatkan pelanggan potensial di sekitar.

## 2.4. Prinsip Produk

Dekat.in harus mengikuti prinsip berikut:

1. Tidak mewajibkan pedagang menerima pesanan.
2. Tidak mewajibkan pedagang menyediakan layanan pengantaran.
3. Tidak menerapkan komisi transaksi pada MVP.
4. Tidak mengharuskan pedagang memiliki katalog produk digital.
5. Pedagang memiliki kendali penuh atas aktivasi berbagi lokasi.
6. Lokasi hanya dibagikan ketika pedagang mengaktifkan mode berjualan.
7. Aplikasi harus sederhana dan mudah digunakan oleh pedagang yang tidak terbiasa menggunakan aplikasi digital.

---

# 3. TARGET USERS

## 3.1. Buyer

Pembeli adalah masyarakat yang ingin menemukan pedagang keliling di sekitarnya.

Contoh:

- Mahasiswa yang ingin membeli makanan.
- Ibu rumah tangga yang mencari pedagang sayur.
- Masyarakat yang ingin membeli jajanan.
- Warga perumahan yang ingin mengetahui pedagang yang sedang melintas.

## 3.2. Seller

Penjual adalah pedagang keliling yang menggunakan aplikasi untuk membagikan lokasi berjualan.

Contoh:

- Pedagang bakso keliling.
- Pedagang sayur keliling.
- Pedagang tahu bulat.
- Pedagang roti keliling.
- Pedagang makanan dan minuman keliling.

## 3.3. Admin

Admin adalah pengguna internal yang bertugas mengelola dan mengawasi platform.

Admin menggunakan web dashboard yang dikembangkan pada fase pengembangan admin.

Tugas admin:

- Mengelola pengguna.
- Memverifikasi pedagang.
- Mengelola kategori dagangan.
- Menangani laporan pengguna.
- Memoderasi ulasan.
- Memantau aktivitas platform.

---

# 4. PLATFORM STRATEGY

## 4.1. Satu Aplikasi untuk Pembeli dan Penjual

Dekat.in menggunakan satu aplikasi Flutter untuk kedua jenis pengguna.

Tidak perlu membuat dua aplikasi berbeda.

Satu pengguna dapat memiliki satu atau dua role:

- CUSTOMER
- VENDOR

Contoh:

Pengguna A hanya menjadi pembeli.

Pengguna B hanya menjadi penjual.

Pengguna C dapat menjadi pembeli sekaligus penjual.

## 4.2. Role-Based Navigation

Navigasi aplikasi disesuaikan dengan role pengguna.

### Customer Navigation

1. Beranda
2. Peta
3. Favorit
4. Aktivitas
5. Profil

### Vendor Navigation

1. Dashboard
2. Lokasi
3. Permintaan
4. Jadwal
5. Profil

Jika pengguna memiliki kedua role, aplikasi menyediakan fitur pergantian mode.

Pergantian mode tidak memerlukan logout.

## 4.3. Admin Dashboard

Admin dashboard merupakan aplikasi web terpisah.

Teknologi yang direkomendasikan:

- Next.js
- TypeScript
- Tailwind CSS

Admin dashboard tidak termasuk prioritas implementasi MVP mobile, tetapi API backend harus dirancang agar dapat digunakan oleh dashboard tersebut.

---

# 5. SCOPE OF DEVELOPMENT

## 5.1. MVP Scope

Fitur berikut wajib tersedia pada versi pertama.

| ID | Fitur | Prioritas |
|---|---|---|
| MVP-01 | Authentication | Must Have |
| MVP-02 | User Profile | Must Have |
| MVP-03 | Role Management | Must Have |
| MVP-04 | Vendor Profile | Must Have |
| MVP-05 | Vendor Category | Must Have |
| MVP-06 | Live Vendor Location | Must Have |
| MVP-07 | Nearby Vendor Discovery | Must Have |
| MVP-08 | Vendor Detail | Must Have |
| MVP-09 | Wait Request | Must Have |
| MVP-10 | Push Notification | Must Have |
| MVP-11 | Vendor Schedule | Should Have |
| MVP-12 | Favorite Vendor | Should Have |
| MVP-13 | Activity History | Should Have |
| MVP-14 | Vendor Rating | Could Have |
| MVP-15 | Report User/Vendor | Should Have |

## 5.2. Out of Scope

Fitur berikut tidak boleh menjadi bagian dari MVP.

- Online payment.
- Payment gateway.
- Food delivery.
- Driver atau kurir.
- Marketplace checkout.
- Shopping cart.
- Komisi transaksi.
- Sistem pemesanan produk kompleks.
- Inventory management.
- Live chat kompleks.
- AI recommendation.
- Prediksi rute pedagang.
- Sistem jasa rumahan.
- Loyalty points.
- Subscription berbayar.

Fitur tersebut dapat dipertimbangkan pada versi berikutnya.

---

# 6. FUNCTIONAL REQUIREMENTS

# 6.1. Authentication Module

Module ini mengelola autentikasi dan identitas pengguna.

### Fitur

- Register menggunakan nama, email, dan password.
- Login menggunakan email dan password.
- Logout.
- Refresh access token.
- Melihat profil pengguna.
- Mengubah profil pengguna.
- Mengelola role pengguna.

### Business Rules

1. Email harus unik.
2. Password harus disimpan menggunakan password hashing yang aman.
3. Password tidak boleh disimpan dalam bentuk plaintext.
4. Access token harus memiliki masa berlaku.
5. Refresh token harus dapat dicabut ketika pengguna logout.
6. Endpoint privat harus memerlukan autentikasi.

### Acceptance Criteria

- Pengguna dapat mendaftar dengan data valid.
- Pengguna tidak dapat mendaftar menggunakan email yang sudah terdaftar.
- Pengguna dapat login menggunakan kredensial valid.
- Pengguna dengan kredensial tidak valid mendapatkan respons error yang sesuai.
- Pengguna yang belum login tidak dapat mengakses endpoint privat.

---

# 6.2. User Profile Module

Setiap pengguna memiliki profil dasar.

### Data Profil

- User ID
- Full Name
- Email
- Phone Number
- Profile Picture
- Created At
- Updated At

### Fitur

- Melihat profil.
- Mengubah nama.
- Mengubah nomor telepon.
- Mengubah foto profil.
- Melihat role yang dimiliki.

---

# 6.3. Role Management Module

Satu akun dapat memiliki beberapa role.

### Role

CUSTOMER  
VENDOR

### Business Rules

1. Pengguna baru secara default mendapatkan role CUSTOMER.
2. Pengguna dapat mengaktifkan role VENDOR.
3. Pengguna yang menjadi VENDOR tetap dapat menggunakan fitur CUSTOMER.
4. Perubahan role tidak memerlukan pembuatan akun baru.
5. Role harus diverifikasi pada backend, bukan hanya pada frontend.

### Acceptance Criteria

Pengguna yang mengaktifkan mode penjual harus memiliki profil vendor sebelum dapat mengaktifkan mode berjualan.

---

# 6.4. Vendor Profile Module

Module ini mengelola identitas dan informasi pedagang.

### Vendor Data

- Vendor ID
- User ID
- Business Name
- Description
- Category ID
- Profile Image
- Phone Number
- Verification Status
- Average Rating
- Created At
- Updated At

### Vendor Category

Contoh kategori:

- FOOD
- BEVERAGE
- VEGETABLE
- FRUIT
- SNACK
- BAKERY
- HOUSEHOLD
- OTHER

Kategori dapat dikelola oleh admin.

### Fitur

- Membuat profil pedagang.
- Mengubah informasi pedagang.
- Mengubah kategori dagangan.
- Mengunggah foto profil.
- Melihat profil sendiri.
- Melihat profil pedagang lain.

### Verification Status

- PENDING
- VERIFIED
- REJECTED

Pada MVP, proses verifikasi dapat dilakukan melalui admin.

Vendor yang belum diverifikasi dapat memiliki batasan visibilitas sesuai kebijakan platform.

---

# 6.5. Vendor Availability Module

Module ini mengatur status pedagang.

### Status

- OFFLINE
- ACTIVE
- PAUSED

### Deskripsi

OFFLINE:
Pedagang tidak sedang berjualan dan tidak membagikan lokasi.

ACTIVE:
Pedagang sedang berjualan dan membagikan lokasi.

PAUSED:
Pedagang menghentikan sementara pembaruan lokasi tanpa menghapus profilnya.

### Fitur

- Mulai berjualan.
- Berhenti berjualan.
- Menjeda aktivitas.
- Melihat status aktivitas.
- Melihat durasi aktivitas.

### Business Rules

1. Vendor hanya dapat mengaktifkan status ACTIVE jika memiliki profil vendor.
2. Vendor harus memberikan izin lokasi.
3. Vendor harus mengaktifkan fitur berbagi lokasi secara eksplisit.
4. Ketika vendor berhenti berjualan, lokasi aktif tidak lagi ditampilkan pada pencarian pedagang aktif.
5. Ketika koneksi terputus, sistem tidak boleh terus menampilkan lokasi lama sebagai lokasi real-time.
6. Lokasi harus memiliki timestamp pembaruan.
7. Status ACTIVE dapat berubah menjadi OFFLINE jika sesi berjualan berakhir atau mengalami timeout sesuai konfigurasi server.
8. Status aplikasi tidak boleh dianggap aktif hanya berdasarkan status online WebSocket.

### Acceptance Criteria

- Vendor dapat memulai aktivitas berjualan.
- Vendor dapat menghentikan aktivitas berjualan.
- Pembeli hanya dapat menemukan vendor yang sedang aktif dan memenuhi ketentuan visibilitas.
- Lokasi yang kedaluwarsa tidak ditampilkan sebagai lokasi aktif.

---

# 6.6. Location Tracking Module

Ini merupakan salah satu fitur utama Dekat.in.

### Tujuan

Menampilkan lokasi pedagang keliling kepada pembeli berdasarkan posisi GPS terbaru.

### Teknologi

- Flutter Location Service
- PostgreSQL + PostGIS
- Redis
- WebSocket

### Location Data

- Vendor ID
- Latitude
- Longitude
- Accuracy
- Speed (optional)
- Heading (optional)
- Recorded At
- Received At

### Alur

1. Vendor menekan tombol MULAI BERJUALAN.
2. Aplikasi meminta izin lokasi jika belum diberikan.
3. Flutter mengambil koordinat GPS.
4. Flutter mengirim lokasi ke backend.
5. Backend memvalidasi lokasi dan sesi vendor.
6. Backend menyimpan posisi terbaru.
7. Backend mempublikasikan perubahan lokasi melalui Redis.
8. Backend mengirim pembaruan kepada pembeli yang berlangganan area terkait melalui WebSocket.

### Location Update Policy

Konfigurasi awal:

- Interval normal: 10–15 detik saat pedagang aktif.
- Pembaruan berdasarkan perubahan jarak dapat digunakan untuk mengurangi request.
- Lokasi tidak perlu dikirim ketika pedagang tidak aktif.
- Backend harus mengabaikan lokasi dengan timestamp yang lebih lama dari posisi terakhir yang valid.
- Lokasi harus divalidasi agar koordinat tidak berada di luar rentang geografis yang sah.

Angka interval merupakan konfigurasi awal dan harus dievaluasi melalui pengujian baterai serta penggunaan jaringan.

### Stale Location

Lokasi harus memiliki status:

- FRESH
- STALE
- EXPIRED

Aturan awal:

- FRESH: pembaruan lokasi masih baru.
- STALE: lokasi sudah cukup lama tidak diperbarui.
- EXPIRED: lokasi terlalu lama tidak diperbarui dan tidak boleh ditampilkan sebagai posisi aktif.

Ambang waktu harus dapat diubah melalui konfigurasi backend.

### Privacy Rules

1. Lokasi hanya dibagikan ketika vendor mengaktifkan mode berjualan.
2. Jangan mengambil lokasi secara terus-menerus ketika vendor offline.
3. Jangan menampilkan alamat rumah vendor.
4. Jangan menyimpan riwayat lokasi detail tanpa kebutuhan dan kebijakan retensi yang jelas.
5. Pengguna tidak boleh dapat melacak lokasi vendor yang offline.
6. Jangan mengirim lokasi vendor kepada pengguna yang tidak memiliki akses sesuai kebijakan sistem.

---

# 6.7. Nearby Vendor Discovery Module

Module ini memungkinkan pembeli mencari pedagang berdasarkan jarak.

### Fitur

- Menampilkan pedagang aktif di sekitar pembeli.
- Mencari berdasarkan kategori.
- Memfilter berdasarkan radius.
- Melihat lokasi melalui peta.
- Melihat jarak pembeli dengan pedagang.
- Melihat status pembaruan lokasi.

### Default Radius

500 meter.

Pilihan radius:

- 500 meter
- 1 kilometer
- 3 kilometer
- 5 kilometer

Radius dapat disesuaikan pengguna.

### Geospatial Query

Gunakan PostGIS.

Contoh SQL:

```sql
SELECT
    v.id,
    v.business_name,
    ST_Y(vl.location::geometry) AS latitude,
    ST_X(vl.location::geometry) AS longitude,
    ST_Distance(
        vl.location,
        ST_SetSRID(
            ST_MakePoint($1, $2),
            4326
        )::geography
    ) AS distance_meters
FROM vendors v
JOIN vendor_locations vl
    ON vl.vendor_id = v.id
WHERE
    v.verification_status = 'VERIFIED'
    AND v.availability_status = 'ACTIVE'
    AND vl.location_updated_at > NOW() - INTERVAL '2 minutes'
    AND ST_DWithin(
        vl.location,
        ST_SetSRID(
            ST_MakePoint($1, $2),
            4326
        )::geography,
        $3
    )
ORDER BY distance_meters ASC;
```

Catatan:

- `$1`: longitude pembeli.
- `$2`: latitude pembeli.
- `$3`: radius dalam meter.

Query tersebut merupakan contoh dasar. Implementasi final harus mengikuti skema database dan kebijakan status lokasi yang digunakan.

### Acceptance Criteria

- Pembeli dapat melihat pedagang di sekitar.
- Pedagang di luar radius tidak ditampilkan.
- Pedagang offline tidak ditampilkan sebagai pedagang aktif.
- Lokasi kedaluwarsa tidak dianggap real-time.
- Hasil pencarian diurutkan berdasarkan jarak.

---

# 6.8. Vendor Detail Module

Pembeli dapat membuka detail pedagang.

### Informasi yang Ditampilkan

- Foto pedagang.
- Nama usaha.
- Kategori.
- Deskripsi.
- Status aktivitas.
- Jarak.
- Lokasi terbaru.
- Waktu terakhir diperbarui.
- Rating (jika tersedia).
- Jadwal berjualan.
- Nomor kontak jika dibagikan oleh vendor.

### Actions

- Kirim permintaan tunggu.
- Tambahkan ke favorit.
- Lihat lokasi di peta.
- Laporkan pedagang.

---

# 6.9. Wait Request Module

Fitur utama yang memungkinkan pembeli meminta pedagang untuk menunggu di lokasi tertentu.

Nama fitur pada aplikasi:

**Tunggu di Sini**

### Deskripsi

Pembeli dapat mengirimkan permintaan kepada pedagang agar menunggu di titik lokasi yang telah ditentukan.

Fitur ini bukan pemesanan produk dan bukan layanan pengantaran.

Pedagang memiliki kebebasan untuk menerima atau menolak permintaan.

### Buyer Flow

1. Pembeli membuka detail pedagang.
2. Pembeli memilih tombol TUNGGU DI SINI.
3. Aplikasi mengambil lokasi pembeli.
4. Pembeli menentukan titik pertemuan.
5. Pembeli menambahkan catatan opsional.
6. Pembeli mengirim permintaan.
7. Backend menyimpan permintaan.
8. Pedagang menerima notifikasi.
9. Pedagang dapat menerima atau menolak.
10. Pembeli mendapatkan notifikasi hasil keputusan.

### Vendor Flow

1. Pedagang menerima notifikasi.
2. Pedagang membuka detail permintaan.
3. Pedagang melihat lokasi pertemuan.
4. Pedagang dapat menerima atau menolak.
5. Jika menerima, pedagang dapat memperkirakan apakah lokasi tersebut memungkinkan untuk didatangi.
6. Pembeli mendapatkan informasi keputusan pedagang.

### Request Status

- PENDING
- ACCEPTED
- REJECTED
- CANCELLED
- EXPIRED
- COMPLETED

### Business Rules

1. Pembeli hanya dapat mengirim permintaan kepada pedagang aktif.
2. Permintaan harus memiliki koordinat lokasi pertemuan.
3. Pedagang dapat menolak tanpa memberikan alasan.
4. Pedagang tidak diwajibkan menerima permintaan.
5. Pembeli dapat membatalkan permintaan selama masih PENDING.
6. Permintaan yang tidak direspons akan kedaluwarsa.
7. Durasi kedaluwarsa harus configurable.
8. Pembeli tidak boleh membuat permintaan berulang tanpa batas.
9. Permintaan yang sudah ACCEPTED tidak otomatis berarti transaksi berhasil.
10. Tidak ada pembayaran di dalam aplikasi.
11. Pedagang tidak diwajibkan mengantarkan produk.
12. Status COMPLETED dapat diberikan setelah aktivitas selesai atau berdasarkan konfirmasi kedua pihak.

### Suggested Expiration

10 menit.

Nilai ini dapat diubah melalui konfigurasi.

### Acceptance Criteria

- Pembeli berhasil mengirim permintaan kepada vendor aktif.
- Vendor menerima notifikasi.
- Vendor dapat menerima permintaan.
- Vendor dapat menolak permintaan.
- Pembeli mendapatkan pembaruan status.
- Permintaan kedaluwarsa secara otomatis jika tidak direspons.
- Permintaan yang sudah dibatalkan tidak dapat diterima.

---

# 6.10. Vendor Schedule Module

Pedagang dapat mengatur jadwal berjualan.

### Schedule Data

- Vendor ID
- Day Of Week
- Start Time
- End Time
- Is Active

### Contoh

Senin:
06:00 - 11:00

Selasa:
06:00 - 11:00

Rabu:
06:00 - 11:00

### Fitur

- Membuat jadwal.
- Mengubah jadwal.
- Menghapus jadwal.
- Mengaktifkan atau menonaktifkan jadwal.
- Melihat jadwal pedagang.

### Business Rules

Jadwal merupakan informasi perkiraan, bukan jaminan pedagang selalu berada di lokasi tertentu.

---

# 6.11. Favorite Vendor Module

Pembeli dapat menyimpan pedagang favorit.

### Fitur

- Menambahkan pedagang ke favorit.
- Menghapus pedagang dari favorit.
- Melihat daftar favorit.

### Business Rules

- Satu pembeli tidak dapat menyimpan pedagang yang sama lebih dari satu kali.
- Pengguna tidak dapat memfavoritkan akun vendor miliknya sendiri.

---

# 6.12. Notification Module

Notifikasi digunakan untuk menyampaikan informasi penting.

### Teknologi

Firebase Cloud Messaging.

### Notification Events

Untuk pembeli:

- Permintaan diterima.
- Permintaan ditolak.
- Permintaan kedaluwarsa.
- Pedagang favorit mulai berjualan.

Untuk pedagang:

- Permintaan tunggu baru.
- Permintaan dibatalkan.
- Informasi aktivitas penting.

### Business Rules

1. Notifikasi tidak boleh dikirim berulang tanpa alasan.
2. Notifikasi harus menyimpan event ID.
3. Pengguna dapat mengatur preferensi notifikasi.
4. Notifikasi push tidak boleh menjadi satu-satunya sumber kebenaran status.
5. Status sebenarnya harus selalu dapat diambil dari API backend.

---

# 6.13. Activity History Module

Menyimpan riwayat aktivitas pengguna.

### Buyer Activity

- Permintaan yang dikirim.
- Permintaan yang diterima.
- Permintaan yang ditolak.
- Permintaan yang dibatalkan.
- Permintaan yang kedaluwarsa.

### Vendor Activity

- Aktivitas mulai berjualan.
- Aktivitas selesai berjualan.
- Permintaan masuk.
- Permintaan diterima.
- Permintaan ditolak.

---

# 6.14. Review Module

Fitur ulasan direncanakan sebagai pengembangan MVP lanjutan.

### Fitur

- Memberikan rating.
- Menulis komentar.
- Melihat rating pedagang.
- Melaporkan ulasan.

### Business Rules

1. Hanya pengguna yang memiliki aktivitas interaksi yang memenuhi syarat yang dapat memberikan ulasan.
2. Satu aktivitas hanya dapat menghasilkan satu ulasan dari pembeli.
3. Pengguna tidak dapat memberikan ulasan kepada dirinya sendiri.
4. Ulasan dapat dilaporkan.
5. Admin dapat memoderasi ulasan.

---

# 6.15. Reporting Module

Pengguna dapat melaporkan pedagang atau aktivitas yang mencurigakan.

### Report Categories

- FAKE_VENDOR
- INCORRECT_LOCATION
- INAPPROPRIATE_CONTENT
- FRAUD
- OTHER

### Report Data

- Reporter ID
- Target Vendor ID
- Category
- Description
- Status
- Created At

Status:

- PENDING
- REVIEWED
- RESOLVED
- REJECTED

---

# 7. USER FLOWS

## 7.1. Buyer Flow

```text
OPEN APPLICATION
       |
       v
    LOGIN
       |
       v
REQUEST LOCATION PERMISSION
       |
       v
    HOME MAP
       |
       v
FIND NEARBY VENDORS
       |
       v
SELECT VENDOR
       |
       v
VIEW VENDOR DETAIL
       |
       v
   WAIT HERE
       |
       v
SELECT MEETING LOCATION
       |
       v
SEND REQUEST
       |
       v
WAIT FOR RESPONSE
       |
       v
VENDOR ACCEPT / REJECT
       |
       v
SHOW RESULT TO BUYER
```

## 7.2. Vendor Flow

```text
OPEN APPLICATION
       |
       v
     LOGIN
       |
       v
ACTIVATE VENDOR MODE
       |
       v
COMPLETE VENDOR PROFILE
       |
       v
PRESS START SELLING
       |
       v
REQUEST GPS PERMISSION
       |
       v
START LOCATION TRACKING
       |
       v
SEND LOCATION TO BACKEND
       |
       v
RECEIVE BUYER REQUEST
       |
       v
VIEW REQUEST DETAIL
       |
       v
 ACCEPT / REJECT
       |
       v
UPDATE REQUEST STATUS
       |
       v
CONTINUE SELLING
       |
       v
STOP SELLING
```

---

# 8. SYSTEM ARCHITECTURE

## 8.1. Architecture Style

Gunakan **Modular Monolith**.

Jangan menggunakan microservices untuk MVP.

Seluruh modul backend berada dalam satu aplikasi Rust yang memiliki batas tanggung jawab jelas.

## 8.2. Technology Stack

### Mobile Application

- Flutter
- Dart
- Riverpod untuk state management
- GoRouter untuk navigation
- Dio untuk HTTP client
- WebSocket client
- Firebase Messaging
- Google Maps atau Mapbox SDK
- Geolocator untuk GPS

### Backend

- Rust
- Axum
- Tokio
- SQLx
- Serde
- Validator
- jsonwebtoken atau library JWT yang terpelihara
- Tracing
- Tower HTTP
- Utoipa untuk OpenAPI

### Database

- PostgreSQL
- PostGIS

### Cache

- Redis

### Infrastructure

- Docker
- Docker Compose
- Nginx atau reverse proxy lain
- Environment Variables

## 8.3. Architecture Diagram

```text
                 FLUTTER MOBILE APP
                /                   \
               /                     \
        CUSTOMER MODE             VENDOR MODE
               \                     /
                \                   /
                 HTTPS / WEBSOCKET
                         |
                         v
                 RUST AXUM API
                         |
        +----------------+----------------+
        |                |                |
        v                v                v
   AUTH MODULE      VENDOR MODULE    LOCATION MODULE
        |                |                |
        v                v                v
   USER MODULE      REQUEST MODULE   WEBSOCKET HUB
        |                |                |
        +----------------+----------------+
                         |
              +----------+----------+
              |                     |
              v                     v
        POSTGRESQL                REDIS
         + POSTGIS             CACHE/PUBSUB
              |                     |
              +----------+----------+
                         |
                         v
                  BACKGROUND WORKER
                         |
                         v
                        FCM
```

---

# 9. BACKEND PROJECT STRUCTURE

Gunakan struktur berikut sebagai acuan awal.

```text
dekatin-backend/
│
├── Cargo.toml
├── Cargo.lock
├── .env.example
├── Dockerfile
├── docker-compose.yml
├── README.md
│
├── migrations/
│   ├── 0001_create_users.sql
│   ├── 0002_create_roles.sql
│   ├── 0003_create_vendors.sql
│   ├── 0004_create_categories.sql
│   ├── 0005_create_vendor_locations.sql
│   ├── 0006_create_vendor_schedules.sql
│   ├── 0007_create_wait_requests.sql
│   ├── 0008_create_favorites.sql
│   ├── 0009_create_notifications.sql
│   ├── 0010_create_reviews.sql
│   └── 0011_create_reports.sql
│
└── src/
    │
    ├── main.rs
    ├── lib.rs
    ├── config.rs
    ├── state.rs
    │
    ├── routes/
    │   ├── mod.rs
    │   └── health.rs
    │
    ├── modules/
    │   │
    │   ├── auth/
    │   │   ├── mod.rs
    │   │   ├── handler.rs
    │   │   ├── service.rs
    │   │   ├── repository.rs
    │   │   ├── dto.rs
    │   │   └── model.rs
    │   │
    │   ├── users/
    │   ├── roles/
    │   ├── vendors/
    │   ├── categories/
    │   ├── locations/
    │   ├── requests/
    │   ├── schedules/
    │   ├── favorites/
    │   ├── notifications/
    │   ├── reviews/
    │   └── reports/
    │
    ├── middleware/
    │   ├── mod.rs
    │   ├── auth.rs
    │   └── request_id.rs
    │
    ├── websocket/
    │   ├── mod.rs
    │   ├── handler.rs
    │   ├── connection.rs
    │   └── events.rs
    │
    ├── workers/
    │   ├── mod.rs
    │   ├── request_expiration.rs
    │   └── notification.rs
    │
    ├── infrastructure/
    │   ├── mod.rs
    │   ├── database.rs
    │   ├── redis.rs
    │   └── firebase.rs
    │
    └── common/
        ├── mod.rs
        ├── error.rs
        ├── response.rs
        ├── pagination.rs
        └── validation.rs
```

Catatan:

Setiap module menggunakan pemisahan tanggung jawab:

- Handler: menangani HTTP request dan response.
- Service: menjalankan business logic.
- Repository: berinteraksi dengan database.
- DTO: struktur request dan response.
- Model: representasi data domain.

Hindari menempatkan seluruh business logic di dalam handler.

---

# 10. DATABASE DESIGN

Database menggunakan PostgreSQL dengan ekstensi PostGIS.

## 10.1. users

Menyimpan informasi pengguna.

| Column | Type | Description |
|---|---|---|
| id | UUID | Primary Key |
| name | VARCHAR | Nama pengguna |
| email | VARCHAR | Email unik |
| password_hash | TEXT | Password hash |
| phone_number | VARCHAR | Nomor telepon |
| profile_image | TEXT | Foto profil |
| created_at | TIMESTAMPTZ | Waktu dibuat |
| updated_at | TIMESTAMPTZ | Waktu diperbarui |

## 10.2. roles

| Column | Type |
|---|---|
| id | UUID |
| name | VARCHAR |

Data awal:

- CUSTOMER
- VENDOR

## 10.3. user_roles

Menghubungkan pengguna dengan role.

| Column | Type |
|---|---|
| id | UUID |
| user_id | UUID |
| role_id | UUID |
| created_at | TIMESTAMPTZ |

Unique constraint:

(user_id, role_id)

## 10.4. vendor_categories

| Column | Type |
|---|---|
| id | UUID |
| name | VARCHAR |
| slug | VARCHAR |
| description | TEXT |
| icon | TEXT |
| is_active | BOOLEAN |
| created_at | TIMESTAMPTZ |

## 10.5. vendors

| Column | Type |
|---|---|
| id | UUID |
| user_id | UUID |
| category_id | UUID |
| business_name | VARCHAR |
| description | TEXT |
| profile_image | TEXT |
| verification_status | VARCHAR |
| availability_status | VARCHAR |
| created_at | TIMESTAMPTZ |
| updated_at | TIMESTAMPTZ |

Constraint:

- user_id harus unik jika satu pengguna hanya boleh memiliki satu profil vendor.
- category_id harus mengacu pada kategori yang valid.

## 10.6. vendor_locations

Menyimpan posisi terbaru vendor.

| Column | Type |
|---|---|
| id | UUID |
| vendor_id | UUID |
| location | GEOGRAPHY(POINT, 4326) |
| accuracy | DOUBLE PRECISION |
| speed | DOUBLE PRECISION |
| heading | DOUBLE PRECISION |
| location_updated_at | TIMESTAMPTZ |
| received_at | TIMESTAMPTZ |

Gunakan unique constraint pada vendor_id untuk menyimpan satu posisi terbaru per vendor.

Tambahkan spatial index menggunakan GiST.

Jangan menyimpan seluruh histori lokasi secara permanen pada MVP.

## 10.7. vendor_schedules

| Column | Type |
|---|---|
| id | UUID |
| vendor_id | UUID |
| day_of_week | SMALLINT |
| start_time | TIME |
| end_time | TIME |
| is_active | BOOLEAN |
| created_at | TIMESTAMPTZ |

## 10.8. wait_requests

| Column | Type |
|---|---|
| id | UUID |
| buyer_id | UUID |
| vendor_id | UUID |
| meeting_location | GEOGRAPHY(POINT, 4326) |
| note | TEXT |
| status | VARCHAR |
| expires_at | TIMESTAMPTZ |
| responded_at | TIMESTAMPTZ |
| completed_at | TIMESTAMPTZ |
| created_at | TIMESTAMPTZ |
| updated_at | TIMESTAMPTZ |

## 10.9. favorites

| Column | Type |
|---|---|
| id | UUID |
| user_id | UUID |
| vendor_id | UUID |
| created_at | TIMESTAMPTZ |

Unique constraint:

(user_id, vendor_id)

## 10.10. device_tokens

Menyimpan token FCM.

| Column | Type |
|---|---|
| id | UUID |
| user_id | UUID |
| token | TEXT |
| platform | VARCHAR |
| created_at | TIMESTAMPTZ |
| updated_at | TIMESTAMPTZ |

## 10.11. notifications

| Column | Type |
|---|---|
| id | UUID |
| user_id | UUID |
| title | VARCHAR |
| body | TEXT |
| type | VARCHAR |
| reference_id | UUID |
| is_read | BOOLEAN |
| created_at | TIMESTAMPTZ |

## 10.12. reviews

| Column | Type |
|---|---|
| id | UUID |
| vendor_id | UUID |
| user_id | UUID |
| wait_request_id | UUID |
| rating | SMALLINT |
| comment | TEXT |
| created_at | TIMESTAMPTZ |

## 10.13. reports

| Column | Type |
|---|---|
| id | UUID |
| reporter_id | UUID |
| vendor_id | UUID |
| category | VARCHAR |
| description | TEXT |
| status | VARCHAR |
| created_at | TIMESTAMPTZ |
| updated_at | TIMESTAMPTZ |

---

# 11. REST API SPECIFICATION

Base URL:

```text
/api/v1
```

Semua response menggunakan JSON.

## 11.1. Standard Response

Success:

```json
{
  "success": true,
  "message": "Request successful",
  "data": {}
}
```

Error:

```json
{
  "success": false,
  "message": "Validation failed",
  "error": {
    "code": "VALIDATION_ERROR",
    "details": []
  }
}
```

Gunakan HTTP status code yang sesuai.

Contoh:

- 200 OK
- 201 Created
- 204 No Content
- 400 Bad Request
- 401 Unauthorized
- 403 Forbidden
- 404 Not Found
- 409 Conflict
- 422 Unprocessable Entity
- 429 Too Many Requests
- 500 Internal Server Error

## 11.2. Authentication

| Method | Endpoint | Description |
|---|---|---|
| POST | /auth/register | Register |
| POST | /auth/login | Login |
| POST | /auth/refresh | Refresh token |
| POST | /auth/logout | Logout |
| GET | /auth/me | Current user |

## 11.3. Users

| Method | Endpoint | Description |
|---|---|---|
| GET | /users/me | Get profile |
| PATCH | /users/me | Update profile |
| POST | /users/me/avatar | Upload avatar |
| GET | /users/me/roles | Get user roles |
| POST | /users/me/roles | Activate role |

## 11.4. Vendors

| Method | Endpoint | Description |
|---|---|---|
| POST | /vendors | Create vendor profile |
| GET | /vendors/me | Get own vendor profile |
| PATCH | /vendors/me | Update vendor profile |
| GET | /vendors/{id} | Get vendor detail |
| POST | /vendors/me/start | Start selling |
| POST | /vendors/me/pause | Pause selling |
| POST | /vendors/me/stop | Stop selling |

## 11.5. Categories

| Method | Endpoint | Description |
|---|---|---|
| GET | /categories | Get categories |
| GET | /categories/{id} | Get category detail |

## 11.6. Locations

| Method | Endpoint | Description |
|---|---|---|
| POST | /locations/me | Update vendor location |
| GET | /locations/nearby | Find nearby vendors |
| GET | /locations/vendors/{id} | Get latest vendor location |

Nearby request example:

```text
GET /api/v1/locations/nearby
    ?latitude=-6.200000
    &longitude=106.816666
    &radius=1000
    &category_id=uuid
```

Response example:

```json
{
  "success": true,
  "message": "Nearby vendors retrieved",
  "data": [
    {
      "vendor_id": "uuid",
      "business_name": "Bakso Keliling Pak Budi",
      "latitude": -6.201,
      "longitude": 106.817,
      "distance_meters": 125,
      "location_status": "FRESH",
      "location_updated_at": "2026-12-24T10:00:00Z"
    }
  ]
}
```

## 11.7. Wait Requests

| Method | Endpoint | Description |
|---|---|---|
| POST | /requests | Create request |
| GET | /requests/me | Get own requests |
| GET | /requests/{id} | Get request detail |
| POST | /requests/{id}/accept | Accept request |
| POST | /requests/{id}/reject | Reject request |
| POST | /requests/{id}/cancel | Cancel request |
| POST | /requests/{id}/complete | Complete request |

Create request:

```json
{
  "vendor_id": "uuid",
  "latitude": -6.2001,
  "longitude": 106.8167,
  "note": "Tolong tunggu sebentar di depan minimarket."
}
```

## 11.8. Schedules

| Method | Endpoint | Description |
|---|---|---|
| GET | /vendors/me/schedules | Get schedules |
| POST | /vendors/me/schedules | Create schedule |
| PATCH | /vendors/me/schedules/{id} | Update schedule |
| DELETE | /vendors/me/schedules/{id} | Delete schedule |

## 11.9. Favorites

| Method | Endpoint | Description |
|---|---|---|
| GET | /favorites | Get favorites |
| POST | /favorites/{vendor_id} | Add favorite |
| DELETE | /favorites/{vendor_id} | Remove favorite |

## 11.10. Notifications

| Method | Endpoint | Description |
|---|---|---|
| GET | /notifications | Get notifications |
| PATCH | /notifications/{id}/read | Mark as read |
| POST | /notifications/device-token | Register FCM token |
| DELETE | /notifications/device-token | Remove FCM token |

## 11.11. Reviews

| Method | Endpoint | Description |
|---|---|---|
| GET | /vendors/{id}/reviews | Get reviews |
| POST | /vendors/{id}/reviews | Create review |
| DELETE | /reviews/{id} | Delete own review, subject to policy |

## 11.12. Reports

| Method | Endpoint | Description |
|---|---|---|
| POST | /reports | Create report |
| GET | /reports/me | Get own reports |

Admin endpoints will be specified separately when the admin dashboard enters development.

---

# 12. WEBSOCKET SPECIFICATION

WebSocket digunakan untuk pembaruan lokasi dan status permintaan secara real-time.

Endpoint:

```text
/ws
```

Authentication harus menggunakan token yang aman. Hindari menaruh access token dalam query string karena dapat masuk ke log URL.

## 12.1. Connection

Client melakukan koneksi WebSocket setelah mendapatkan access token.

Backend harus:

1. Memvalidasi token.
2. Mengidentifikasi user.
3. Mengidentifikasi role dan hak akses.
4. Mendaftarkan koneksi.
5. Mengatur subscription yang diizinkan.
6. Membersihkan koneksi ketika terputus.

## 12.2. Client Subscription

Contoh:

```json
{
  "type": "SUBSCRIBE_NEARBY",
  "payload": {
    "latitude": -6.200,
    "longitude": 106.816,
    "radius": 1000
  }
}
```

## 12.3. Location Update Event

```json
{
  "type": "VENDOR_LOCATION_UPDATED",
  "payload": {
    "vendor_id": "uuid",
    "latitude": -6.201,
    "longitude": 106.817,
    "accuracy": 8.5,
    "updated_at": "2026-12-24T10:00:00Z"
  }
}
```

## 12.4. Request Event

```json
{
  "type": "WAIT_REQUEST_CREATED",
  "payload": {
    "request_id": "uuid",
    "buyer_id": "uuid",
    "vendor_id": "uuid",
    "status": "PENDING"
  }
}
```

Event lain:

- WAIT_REQUEST_ACCEPTED
- WAIT_REQUEST_REJECTED
- WAIT_REQUEST_CANCELLED
- WAIT_REQUEST_EXPIRED
- VENDOR_STATUS_CHANGED

## 12.5. WebSocket Rules

1. Jangan mengirim semua lokasi vendor kepada semua pengguna.
2. Pengguna hanya menerima event sesuai subscription area dan hak akses.
3. Backend harus memvalidasi ulang subscription.
4. Koneksi yang terputus harus dapat melakukan reconnect.
5. Client harus mengambil ulang data melalui REST API setelah reconnect.
6. WebSocket tidak menjadi sumber penyimpanan data utama.
7. Redis Pub/Sub dapat digunakan untuk distribusi event jika backend berjalan pada beberapa instance.

---

# 13. SECURITY REQUIREMENTS

Keamanan harus menjadi bagian dari implementasi sejak awal.

## 13.1. Authentication Security

- Password hashing menggunakan Argon2id.
- JWT access token memiliki masa berlaku terbatas.
- Refresh token harus dapat dicabut.
- Jangan menyimpan password plaintext.
- Jangan mengembalikan password hash pada API.
- Implementasikan rate limiting untuk login dan registrasi.

## 13.2. Authorization

- Gunakan middleware authentication.
- Terapkan role-based authorization.
- User hanya dapat mengubah profil miliknya.
- Vendor hanya dapat mengubah profil vendor miliknya.
- Vendor hanya dapat mengelola permintaan yang ditujukan kepadanya.
- Buyer hanya dapat membatalkan permintaannya sendiri.
- Semua validasi hak akses wajib dilakukan backend.

## 13.3. Location Privacy

- Lokasi hanya dibagikan ketika vendor aktif.
- Lokasi offline tidak boleh ditampilkan sebagai posisi aktif.
- Jangan mengungkap alamat pribadi vendor.
- Validasi timestamp lokasi.
- Terapkan rate limit pembaruan lokasi.
- Batasi akses terhadap lokasi berdasarkan kebutuhan fitur.

## 13.4. API Security

- HTTPS wajib pada production.
- Validasi seluruh input.
- Gunakan prepared statements melalui SQLx.
- Terapkan rate limiting.
- Batasi ukuran request.
- Gunakan CORS dengan konfigurasi yang sesuai.
- Jangan mengekspos stack trace pada production.
- Simpan secret melalui environment atau secret manager.

---

# 14. NON-FUNCTIONAL REQUIREMENTS

## 14.1. Performance

Target awal:

- API response time p95 di bawah 500 ms untuk endpoint biasa dalam kondisi pengujian yang ditentukan.
- Nearby vendor query harus menggunakan spatial index.
- Location update harus dapat diproses tanpa menghambat request API lainnya.
- WebSocket harus dapat menangani reconnect.
- Database query harus dioptimalkan melalui indexing.

Target tersebut merupakan sasaran pengujian, bukan jaminan kapasitas sebelum dilakukan load testing.

## 14.2. Reliability

- Backend harus menangani database connection failure.
- Backend harus menangani Redis connection failure.
- Background worker harus dapat dijalankan ulang.
- Request expiration tidak boleh bergantung pada aplikasi mobile yang tetap aktif.
- Sistem harus dapat memulihkan status setelah restart.

## 14.3. Scalability

- Gunakan connection pooling.
- Gunakan Redis untuk cache dan Pub/Sub.
- Gunakan PostGIS untuk pencarian geospasial.
- Hindari menyimpan histori lokasi berlebihan.
- Pisahkan business logic berdasarkan module.

## 14.4. Maintainability

- Gunakan struktur kode modular.
- Gunakan migration database.
- Gunakan automated tests.
- Gunakan OpenAPI documentation.
- Gunakan structured logging.
- Sediakan README untuk development dan deployment.

---

# 15. UI/UX REQUIREMENTS

## 15.1. Design Direction

Dekat.in harus memiliki tampilan:

- Modern.
- Minimalis.
- Ramah pengguna.
- Mudah digunakan.
- Tidak terlalu banyak elemen.
- Mengutamakan peta sebagai elemen utama.

Hindari tampilan yang terlalu kompleks seperti marketplace besar.

## 15.2. Customer Screens

### Screen 1: Splash Screen

Menampilkan:

- Logo Dekat.in.
- Tagline.
- Loading indicator.

### Screen 2: Onboarding

Menjelaskan:

1. Temukan pedagang di sekitar.
2. Lihat lokasi pedagang.
3. Minta pedagang menunggu di lokasi tertentu.

### Screen 3: Login

Komponen:

- Email.
- Password.
- Login button.
- Register link.

### Screen 4: Register

Komponen:

- Nama.
- Email.
- Nomor telepon.
- Password.
- Konfirmasi password.

### Screen 5: Home Map

Komponen:

- Map.
- Current location button.
- Search bar.
- Category filter.
- Vendor markers.
- Nearby vendor list.
- Bottom navigation.

### Screen 6: Vendor Detail

Komponen:

- Foto vendor.
- Nama usaha.
- Kategori.
- Status aktif.
- Jarak.
- Lokasi terakhir diperbarui.
- Jadwal.
- Tombol Tunggu di Sini.
- Tombol Favorit.

### Screen 7: Wait Request

Komponen:

- Map.
- Meeting location marker.
- Note input.
- Submit request button.

### Screen 8: Activity

Menampilkan riwayat permintaan.

### Screen 9: Favorite

Menampilkan pedagang favorit.

### Screen 10: Profile

Menampilkan:

- Informasi pengguna.
- Role.
- Edit profile.
- Settings.
- Logout.

## 15.3. Vendor Screens

### Screen 1: Vendor Onboarding

Komponen:

- Nama usaha.
- Kategori.
- Deskripsi.
- Foto usaha.
- Nomor telepon.

### Screen 2: Vendor Dashboard

Komponen:

- Status berjualan.
- Tombol Mulai Berjualan.
- Tombol Berhenti Berjualan.
- Lokasi saat ini.
- Jumlah permintaan.
- Ringkasan aktivitas.

### Screen 3: Vendor Requests

Menampilkan:

- Nama pembeli.
- Lokasi pertemuan.
- Jarak.
- Catatan.
- Waktu permintaan.
- Tombol Terima.
- Tombol Tolak.

### Screen 4: Vendor Schedule

Komponen:

- Daftar hari.
- Jam mulai.
- Jam selesai.
- Toggle aktif/nonaktif.

### Screen 5: Vendor Profile

Komponen:

- Foto usaha.
- Nama usaha.
- Kategori.
- Deskripsi.
- Nomor telepon.
- Status verifikasi.

---

# 16. ENVIRONMENT CONFIGURATION

Backend harus menggunakan environment variables.

Contoh `.env.example`:

```env
APP_ENV=development
APP_HOST=0.0.0.0
APP_PORT=8080

DATABASE_URL=postgres://postgres:password@localhost:5432/dekatin

REDIS_URL=redis://localhost:6379

JWT_ACCESS_SECRET=change_me
JWT_REFRESH_SECRET=change_me

ACCESS_TOKEN_EXPIRES_IN=900
REFRESH_TOKEN_EXPIRES_IN=604800

FCM_PROJECT_ID=
FCM_SERVICE_ACCOUNT_PATH=

LOCATION_STALE_SECONDS=60
LOCATION_EXPIRED_SECONDS=120

WAIT_REQUEST_EXPIRES_MINUTES=10

CORS_ALLOWED_ORIGINS=http://localhost:3000
```

Nilai konfigurasi harus divalidasi ketika aplikasi dijalankan.

Jangan menggunakan secret production dalam repository.

---

# 17. DEVELOPMENT PHASES

Implementasikan proyek secara bertahap.

Jangan mengembangkan seluruh fitur sekaligus.

## Phase 1: Backend Foundation

Tujuan:

Membangun fondasi backend Rust.

Task:

- Membuat project Rust.
- Mengintegrasikan Axum.
- Mengintegrasikan PostgreSQL.
- Mengintegrasikan SQLx.
- Mengintegrasikan Redis.
- Membuat migration.
- Membuat configuration module.
- Membuat error handling.
- Membuat logging.
- Membuat health check endpoint.
- Membuat Docker Compose.

Acceptance Criteria:

- Backend dapat dijalankan.
- PostgreSQL dapat diakses.
- Redis dapat diakses.
- Migration berhasil.
- Health check mengembalikan status healthy.

## Phase 2: Authentication & User

Task:

- Register.
- Login.
- JWT.
- Refresh token.
- Logout.
- User profile.
- Role management.

Acceptance Criteria:

- Semua fitur autentikasi berjalan.
- Token dapat diverifikasi.
- Endpoint privat terlindungi.
- User dapat memiliki lebih dari satu role.

## Phase 3: Vendor Management

Task:

- Create vendor profile.
- Update vendor profile.
- Vendor category.
- Vendor availability.
- Start selling.
- Stop selling.

Acceptance Criteria:

- User dapat membuat profil vendor.
- Vendor dapat mengaktifkan mode berjualan.
- Vendor dapat menghentikan mode berjualan.

## Phase 4: Location Tracking

Task:

- GPS update endpoint.
- PostGIS integration.
- Nearby vendor query.
- Location validation.
- Location expiration.
- Redis integration.
- WebSocket implementation.

Acceptance Criteria:

- Vendor dapat mengirim lokasi.
- Pembeli dapat mencari vendor terdekat.
- Lokasi dapat diperbarui secara real-time.
- Lokasi kedaluwarsa tidak ditampilkan sebagai lokasi aktif.

## Phase 5: Wait Request

Task:

- Create wait request.
- Accept request.
- Reject request.
- Cancel request.
- Expiration worker.
- Request notification.

Acceptance Criteria:

- Pembeli dapat mengirim permintaan.
- Vendor dapat menerima atau menolak.
- Status permintaan berubah dengan benar.
- Permintaan kedaluwarsa secara otomatis.

## Phase 6: Additional Features

Task:

- Schedule.
- Favorite.
- Activity history.
- FCM.
- Review.
- Report.

Acceptance Criteria:

Semua fitur berfungsi sesuai business rules.

## Phase 7: Flutter Integration

Task:

- Authentication UI.
- Role-based navigation.
- Home map.
- Nearby vendors.
- Vendor dashboard.
- Location tracking.
- Wait request UI.
- Push notifications.
- Activity history.
- Favorites.

Acceptance Criteria:

Aplikasi Flutter berhasil menggunakan backend melalui REST API dan WebSocket.

## Phase 8: Testing & Deployment

Task:

- Unit testing.
- Integration testing.
- API testing.
- WebSocket testing.
- Location testing.
- Security testing.
- Load testing.
- Production Docker deployment.

Acceptance Criteria:

- Tidak terdapat bug kritis.
- Semua endpoint penting memiliki automated tests.
- Backend dapat dijalankan di environment production.
- Aplikasi dapat digunakan untuk uji coba terbatas.

---

# 18. TESTING REQUIREMENTS

## 18.1. Authentication Testing

- Register dengan data valid.
- Register dengan email duplikat.
- Login dengan password salah.
- Refresh token valid.
- Refresh token kedaluwarsa.
- Logout dan pencabutan token.

## 18.2. Location Testing

- Mengirim lokasi valid.
- Mengirim koordinat tidak valid.
- Mengirim lokasi dengan timestamp lama.
- Mencari vendor dalam radius.
- Mencari vendor di luar radius.
- Vendor berhenti berjualan.
- Lokasi kedaluwarsa.
- WebSocket reconnect.

## 18.3. Wait Request Testing

- Buyer membuat permintaan.
- Vendor menerima permintaan.
- Vendor menolak permintaan.
- Buyer membatalkan permintaan.
- Permintaan kedaluwarsa.
- Buyer mencoba membatalkan permintaan milik orang lain.
- Vendor mencoba menerima permintaan milik vendor lain.
- Dua request mencoba mengubah status secara bersamaan.

Gunakan database transaction dan mekanisme concurrency control agar perubahan status tidak saling menimpa.

## 18.4. Security Testing

- Unauthorized access.
- Privilege escalation.
- SQL injection.
- Invalid JWT.
- Rate limit.
- Data ownership validation.
- Location privacy.

---

# 19. MVP SUCCESS METRICS

Indikator keberhasilan awal:

| Metric | Target Eksperimen |
|---|---|
| Pedagang terdaftar | 20 |
| Pembeli terdaftar | 50 |
| Pedagang aktif | Minimal 10 |
| Successful location updates | Minimal 90% dari sesi pengujian yang memenuhi kondisi jaringan |
| Successful wait requests | Minimal 80% dari permintaan yang ditujukan kepada pedagang aktif |
| Crash-free sessions | Minimal 99% |
| Pilot area | 1 kelurahan |

Angka tersebut adalah target awal untuk validasi produk, bukan klaim hasil yang sudah tercapai.

Lakukan wawancara dengan pembeli dan pedagang untuk mengetahui apakah fitur benar-benar membantu aktivitas mereka.

---

# 20. FUTURE ROADMAP

Fitur yang dapat dikembangkan setelah MVP tervalidasi:

## Version 1.1

- Community Radar.
- Laporan keberadaan pedagang oleh warga.
- Riwayat pola waktu berjualan.
- Peningkatan sistem notifikasi.
- Peningkatan performa peta.

Community Radar harus dibedakan secara visual dari GPS live location.

Setiap laporan warga wajib menampilkan waktu laporan dan sumber laporan.

Jangan menampilkan laporan komunitas sebagai lokasi GPS real-time.

## Version 1.2

- Neighborhood Trust Score.
- Vendor route pattern.
- Area-based notifications.
- Admin dashboard.
- Moderation dashboard.

## Version 2.0

- Local Service Network.
- Direktori jasa rumahan.
- Tukang AC.
- Tukang listrik.
- Tukang kunci.
- Servis pompa air.
- Servis kendaraan.

Fitur jasa rumahan merupakan ekosistem berbeda dan harus memiliki kebutuhan produk serta business rules tersendiri.

---

# 21. INSTRUCTIONS FOR AI CODING AGENT

Bagian ini wajib diikuti oleh AI Coding Agent ketika mengembangkan Dekat.in.

## 21.1. General Instructions

Kamu bertindak sebagai Senior Rust Backend Engineer yang bertanggung jawab mengembangkan backend Dekat.in.

Gunakan:

- Rust.
- Axum.
- Tokio.
- SQLx.
- PostgreSQL.
- PostGIS.
- Redis.
- WebSocket.

Jangan mengganti teknologi utama tanpa persetujuan.

## 21.2. Development Rules

1. Baca seluruh PRD sebelum memulai implementasi.
2. Jangan langsung membuat seluruh fitur.
3. Implementasikan berdasarkan development phases.
4. Selesaikan satu fase sebelum melanjutkan ke fase berikutnya.
5. Jangan mengarang requirement yang tidak ada dalam PRD.
6. Jika ada requirement ambigu, tanyakan sebelum membuat keputusan yang mengubah business logic.
7. Gunakan modular monolith.
8. Pisahkan handler, service, repository, DTO, dan model.
9. Gunakan SQLx untuk database access.
10. Gunakan migration untuk seluruh perubahan schema.
11. Jangan menggunakan query SQL yang tidak tervalidasi dari input pengguna.
12. Implementasikan error handling secara konsisten.
13. Buat unit test dan integration test.
14. Dokumentasikan seluruh endpoint menggunakan OpenAPI.
15. Jangan menyimpan secret dalam source code.
16. Gunakan UUID sebagai primary identifier.
17. Gunakan UTC untuk penyimpanan timestamp.
18. Gunakan transaksi database untuk operasi yang membutuhkan konsistensi.
19. Jangan mengimplementasikan microservices pada MVP.
20. Jangan menambahkan fitur pembayaran atau delivery.

## 21.3. Code Quality

Pastikan:

- Kode mudah dibaca.
- Tidak ada business logic besar di handler.
- Tidak ada duplikasi logic yang tidak diperlukan.
- Menggunakan typed error.
- Menggunakan tracing untuk observability.
- Menghindari unwrap dan expect pada jalur runtime yang dapat gagal.
- Menggunakan connection pooling.
- Memiliki validasi input.
- Memiliki dokumentasi untuk fungsi yang kompleks.

## 21.4. API Development Rules

Setiap endpoint harus memiliki:

- HTTP method.
- URL.
- Authentication requirement.
- Authorization requirement.
- Request DTO.
- Response DTO.
- Validation.
- Error response.
- Integration test.

Jangan membuat endpoint yang tidak memiliki kebutuhan jelas.

## 21.5. Database Rules

- Semua tabel harus memiliki primary key.
- Gunakan foreign key.
- Tambahkan unique constraints sesuai kebutuhan.
- Tambahkan index pada kolom pencarian.
- Gunakan GiST index untuk geospatial queries.
- Gunakan database transaction untuk operasi penting.
- Hindari menyimpan data yang sama berulang kali tanpa alasan.
- Gunakan migration yang dapat dilacak.

## 21.6. Implementation Workflow

Untuk setiap fase:

1. Analisis requirement.
2. Buat daftar task.
3. Tentukan file yang akan dibuat atau diubah.
4. Implementasikan fitur.
5. Jalankan cargo fmt.
6. Jalankan cargo check.
7. Jalankan cargo clippy.
8. Jalankan automated tests.
9. Perbaiki seluruh error.
10. Perbarui dokumentasi.
11. Laporkan hasil implementasi.
12. Tunggu persetujuan sebelum memasuki fase besar berikutnya.

## 21.7. Definition of Done

Sebuah fitur dinyatakan selesai apabila:

- Implementasi sesuai PRD.
- Business rules terpenuhi.
- Input telah divalidasi.
- Authorization telah diterapkan.
- Database migration tersedia jika dibutuhkan.
- Automated tests berhasil.
- Dokumentasi API tersedia.
- Tidak ada error kompilasi.
- Tidak ada bug kritis yang diketahui.

---

# 22. FINAL PRODUCT PRINCIPLES

Seluruh pengembangan Dekat.in harus berpedoman pada prinsip berikut:

1. Dekat.in adalah platform penghubung pembeli dan pedagang keliling.
2. Dekat.in bukan aplikasi delivery.
3. Pembeli dan penjual menggunakan satu aplikasi.
4. Satu akun dapat memiliki kedua role.
5. Backend menggunakan Rust + Axum.
6. Database menggunakan PostgreSQL + PostGIS.
7. Real-time communication menggunakan WebSocket.
8. Lokasi hanya dibagikan ketika pedagang mengaktifkan mode berjualan.
9. Pedagang memiliki kendali atas permintaan pembeli.
10. Tidak ada kewajiban transaksi melalui aplikasi.
11. Tidak ada komisi transaksi pada MVP.
12. Pengembangan dilakukan secara bertahap.
13. Modular monolith digunakan untuk MVP.
14. Keamanan dan privasi lokasi menjadi prioritas.
15. Produk harus divalidasi melalui penggunaan nyata oleh pembeli dan pedagang.

---

# END OF DOCUMENT
**Dekat.in — Temukan yang Lewat, Temukan yang Dekat.**
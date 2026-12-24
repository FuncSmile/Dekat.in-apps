# Dekat.in Mobile (Flutter)

Satu aplikasi Flutter untuk **Mode Pembeli (`CUSTOMER`)** dan **Mode Pedagang (`VENDOR`)** dengan perpindahan mode instan tanpa logout sesuai PRD v1.0.0.

## Teknologi

- **Framework:** Flutter (Dart 3) + Material 3 (`material_ui`)
- **State Management:** Riverpod (`Notifier` / `NotifierProvider`)
- **Routing:** GoRouter (`StatefulShellRoute.indexedStack` untuk 5 tab Customer & 5 tab Vendor)
- **HTTP & Real-time:** Dio (auto single-flight JWT refresh) + WebSocket (`AUTH` frame aman, reconnect otomatis)
- **Peta & Lokasi:** OpenStreetMap (`flutter_map`) + `geolocator`

## Menjalankan Aplikasi

Pastikan backend Rust (`dekatin-backend`) sudah berjalan pada port `8080`.

### Android Emulator (default)
```bash
flutter pub get
flutter run
```
Default `API_BASE_URL` adalah `http://10.0.2.2:8080` (alamat localhost host dari Android Emulator).

### Perangkat Fisik / Custom Host
```bash
flutter run --dart-define=API_BASE_URL=http://<IP_KOMPUTER_ANDA>:8080
```

## Analisis & Pengujian

```bash
flutter analyze
flutter test
```

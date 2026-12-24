/// Formatting helpers for distance, timestamps, schedules, and statuses.
class AppFormatters {
  static String formatDistance(double? meters) {
    if (meters == null) return '-';
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  static String formatRelativeTime(DateTime? dateTime, {DateTime? now}) {
    if (dateTime == null) return '-';
    final ref = now ?? DateTime.now().toUtc();
    final diff = ref.difference(dateTime.toUtc());
    if (diff.inSeconds < 30) return 'Baru saja';
    if (diff.inMinutes < 1) return '${diff.inSeconds} dtk lalu';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  static String formatDuration(int? seconds) {
    if (seconds == null || seconds <= 0) return '0 mnt';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}j ${minutes}m';
    }
    return '$minutes mnt';
  }

  static String dayOfWeekLabel(int day) {
    const labels = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ];
    if (day < 0 || day >= labels.length) return '-';
    return labels[day];
  }

  static String requestStatusLabel(String status) {
    return switch (status) {
      'PENDING' => 'Menunggu',
      'ACCEPTED' => 'Diterima',
      'REJECTED' => 'Ditolak',
      'CANCELLED' => 'Dibatalkan',
      'EXPIRED' => 'Kedaluwarsa',
      'COMPLETED' => 'Selesai',
      _ => status,
    };
  }

  static String availabilityLabel(String status) {
    return switch (status) {
      'ACTIVE' => 'Sedang Berjualan',
      'PAUSED' => 'Dijeda',
      'OFFLINE' => 'Offline',
      _ => status,
    };
  }

  static String reportCategoryLabel(String category) {
    return switch (category) {
      'FAKE_VENDOR' => 'Pedagang Palsu',
      'INCORRECT_LOCATION' => 'Lokasi Tidak Sesuai',
      'INAPPROPRIATE_CONTENT' => 'Konten Tidak Pantas',
      'FRAUD' => 'Indikasi Penipuan',
      'OTHER' => 'Lainnya',
      _ => category,
    };
  }
}

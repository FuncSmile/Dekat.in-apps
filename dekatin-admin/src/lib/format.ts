import type {
  AvailabilityStatus,
  ReportCategory,
  ReportStatus,
  VerificationStatus,
  WaitRequestStatus,
} from '@/types/api';

const dateTimeFormatter = new Intl.DateTimeFormat('id-ID', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
});

const dateFormatter = new Intl.DateTimeFormat('id-ID', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
});

export function formatDateTime(value: string | null | undefined): string {
  if (!value) return '-';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return '-';
  return dateTimeFormatter.format(date);
}

export function formatDate(value: string | null | undefined): string {
  if (!value) return '-';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return '-';
  return dateFormatter.format(date);
}

export function formatRating(value: number | null | undefined): string {
  if (value === null || value === undefined) return 'Belum ada';
  return value.toFixed(1);
}

export function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'AD';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

export function normalizeSlug(value: string): string {
  return value
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9\s_-]+/g, '')
    .replace(/\s+/g, '_')
    .replace(/_+/g, '_');
}

export type BadgeTone = 'emerald' | 'amber' | 'rose' | 'sky' | 'slate' | 'teal';

export function verificationBadge(status: VerificationStatus): {
  label: string;
  tone: BadgeTone;
} {
  switch (status) {
    case 'VERIFIED':
      return { label: 'Terverifikasi', tone: 'emerald' };
    case 'PENDING':
      return { label: 'Menunggu', tone: 'amber' };
    case 'REJECTED':
      return { label: 'Ditolak', tone: 'rose' };
  }
}

export function availabilityBadge(status: AvailabilityStatus): {
  label: string;
  tone: BadgeTone;
} {
  switch (status) {
    case 'ACTIVE':
      return { label: 'Aktif Jualan', tone: 'teal' };
    case 'PAUSED':
      return { label: 'Istirahat', tone: 'amber' };
    case 'OFFLINE':
      return { label: 'Offline', tone: 'slate' };
  }
}

export function reportStatusBadge(status: ReportStatus): {
  label: string;
  tone: BadgeTone;
} {
  switch (status) {
    case 'PENDING':
      return { label: 'Menunggu', tone: 'amber' };
    case 'REVIEWED':
      return { label: 'Ditinjau', tone: 'sky' };
    case 'RESOLVED':
      return { label: 'Selesai', tone: 'emerald' };
    case 'REJECTED':
      return { label: 'Ditolak', tone: 'rose' };
  }
}

export function reportCategoryLabel(category: ReportCategory): string {
  switch (category) {
    case 'FAKE_VENDOR':
      return 'Pedagang Fiktif';
    case 'INCORRECT_LOCATION':
      return 'Lokasi Tidak Akurat';
    case 'INAPPROPRIATE_CONTENT':
      return 'Konten Tidak Pantas';
    case 'FRAUD':
      return 'Indikasi Penipuan';
    case 'OTHER':
      return 'Lainnya';
  }
}

export function waitRequestBadge(status: WaitRequestStatus): {
  label: string;
  tone: BadgeTone;
} {
  switch (status) {
    case 'PENDING':
      return { label: 'Menunggu', tone: 'amber' };
    case 'ACCEPTED':
      return { label: 'Diterima', tone: 'sky' };
    case 'COMPLETED':
      return { label: 'Selesai', tone: 'emerald' };
    case 'REJECTED':
      return { label: 'Ditolak', tone: 'rose' };
    case 'CANCELLED':
      return { label: 'Dibatalkan', tone: 'slate' };
    case 'EXPIRED':
      return { label: 'Kedaluwarsa', tone: 'slate' };
  }
}

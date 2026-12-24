'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import {
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  Clock,
  Flag,
  RefreshCw,
  ShieldCheck,
  Star,
  Store,
  Users,
  XCircle,
} from 'lucide-react';
import { useAdminBadges } from '@/components/AdminShell';
import { useToast } from '@/components/ToastProvider';
import { EmptyState } from '@/components/ui/EmptyState';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { getOverview, updateVendorVerification } from '@/lib/api';
import {
  formatDateTime,
  formatRating,
  reportCategoryLabel,
  waitRequestBadge,
} from '@/lib/format';
import type { AdminOverview } from '@/types/api';

export default function DashboardOverviewPage() {
  const { showToast } = useToast();
  const { refreshBadges } = useAdminBadges();
  const [data, setData] = useState<AdminOverview | null>(null);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [actionVendorId, setActionVendorId] = useState<string | null>(null);

  const loadOverview = useCallback(async (isManual = false) => {
    if (isManual) setRefreshing(true);
    setError(null);
    try {
      const ov = await getOverview();
      setData(ov);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat ringkasan.');
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, []);

  useEffect(() => {
    let cancelled = false;
    async function init() {
      try {
        const ov = await getOverview();
        if (!cancelled) {
          setData(ov);
          setError(null);
        }
      } catch (err) {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : 'Gagal memuat ringkasan.');
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    void init();
    return () => {
      cancelled = true;
    };
  }, []);

  async function handleQuickVerify(vendorId: string, status: 'VERIFIED' | 'REJECTED') {
    setActionVendorId(vendorId);
    try {
      await updateVendorVerification(vendorId, status);
      showToast(
        status === 'VERIFIED'
          ? 'Pedagang berhasil diverifikasi.'
          : 'Pengajuan pedagang telah ditolak.',
        status === 'VERIFIED' ? 'success' : 'info',
      );
      await Promise.all([loadOverview(), refreshBadges()]);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memperbarui status pedagang.',
        'error',
      );
    } finally {
      setActionVendorId(null);
    }
  }

  if (loading) {
    return (
      <div className="space-y-6">
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {Array.from({ length: 6 }).map((_, idx) => (
            <div
              key={idx}
              className="h-28 animate-pulse rounded-2xl border border-slate-200 bg-white"
            />
          ))}
        </div>
        <div className="h-64 animate-pulse rounded-2xl border border-slate-200 bg-white" />
      </div>
    );
  }

  if (error || !data) {
    return (
      <div className="rounded-2xl border border-rose-200 bg-white p-8 text-center">
        <AlertTriangle className="mx-auto mb-3 h-8 w-8 text-rose-500" />
        <p className="text-sm font-semibold text-slate-900">
          Gagal memuat data dashboard
        </p>
        <p className="mt-1 text-xs text-slate-500">{error}</p>
        <button
          type="button"
          onClick={() => void loadOverview(true)}
          className="mt-4 inline-flex items-center gap-2 rounded-xl bg-teal-700 px-4 py-2 text-xs font-semibold text-white hover:bg-teal-800"
        >
          <RefreshCw className="h-3.5 w-3.5" />
          Coba Lagi
        </button>
      </div>
    );
  }

  const kpis = [
    {
      label: 'Total Pengguna',
      value: data.total_users,
      sub: `${data.active_users} aktif · ${data.suspended_users} ditangguhkan`,
      icon: Users,
      iconBg: 'bg-sky-50 text-sky-700',
      href: '/users',
    },
    {
      label: 'Menunggu Verifikasi',
      value: data.pending_vendors,
      sub: `${data.verified_vendors} terverifikasi · ${data.rejected_vendors} ditolak`,
      icon: ShieldCheck,
      iconBg: data.pending_vendors > 0 ? 'bg-amber-50 text-amber-700' : 'bg-emerald-50 text-emerald-700',
      href: '/vendors',
    },
    {
      label: 'Pedagang Aktif Jualan',
      value: data.active_selling_vendors,
      sub: `dari ${data.total_vendors} total pedagang terdaftar`,
      icon: Store,
      iconBg: 'bg-teal-50 text-teal-700',
      href: '/vendors',
    },
    {
      label: 'Laporan Pending',
      value: data.pending_reports,
      sub: `dari ${data.total_reports} total laporan masuk`,
      icon: Flag,
      iconBg: data.pending_reports > 0 ? 'bg-rose-50 text-rose-700' : 'bg-slate-100 text-slate-600',
      href: '/reports',
    },
    {
      label: 'Permintaan Tunggu',
      value: data.total_wait_requests,
      sub: `${data.pending_wait_requests} menunggu · ${data.completed_wait_requests} selesai`,
      icon: Clock,
      iconBg: 'bg-indigo-50 text-indigo-700',
      href: null,
    },
    {
      label: 'Ulasan & Rating',
      value: data.total_reviews,
      sub: `Rata-rata ${formatRating(data.average_rating)} / 5.0 · ${data.active_categories} kategori aktif`,
      icon: Star,
      iconBg: 'bg-amber-50 text-amber-600',
      href: '/reviews',
    },
  ];

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-bold tracking-tight text-slate-900">
            Ringkasan Platform
          </h2>
          <p className="text-xs text-slate-500">
            Pantau aktivitas pedagang, pengguna, permintaan tunggu, dan antrean moderasi secara real-time.
          </p>
        </div>
        <button
          type="button"
          onClick={() => void loadOverview(true)}
          disabled={refreshing}
          className="inline-flex items-center justify-center gap-2 rounded-xl border border-slate-200 bg-white px-3.5 py-2 text-xs font-semibold text-slate-700 shadow-xs transition hover:bg-slate-50 disabled:opacity-60"
        >
          <RefreshCw className={`h-3.5 w-3.5 ${refreshing ? 'animate-spin' : ''}`} />
          {refreshing ? 'Menyegarkan...' : 'Segarkan Data'}
        </button>
      </div>

      {/* Alert Banner when moderation items exist */}
      {(data.pending_vendors > 0 || data.pending_reports > 0) && (
        <div className="flex flex-col gap-3 rounded-2xl border border-amber-200 bg-amber-50/80 p-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-3">
            <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-amber-600" />
            <div>
              <p className="text-sm font-semibold text-amber-900">
                Ada antrean yang perlu ditinjau
              </p>
              <p className="mt-0.5 text-xs text-amber-800">
                {data.pending_vendors > 0 && (
                  <span>
                    <strong>{data.pending_vendors}</strong> pedagang menunggu verifikasi.{' '}
                  </span>
                )}
                {data.pending_reports > 0 && (
                  <span>
                    <strong>{data.pending_reports}</strong> laporan menunggu penanganan.
                  </span>
                )}
              </p>
            </div>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            {data.pending_vendors > 0 && (
              <Link
                href="/vendors"
                className="inline-flex items-center gap-1.5 rounded-xl bg-amber-600 px-3.5 py-2 text-xs font-semibold text-white transition hover:bg-amber-700"
              >
                Tinjau Pedagang
                <ArrowRight className="h-3.5 w-3.5" />
              </Link>
            )}
            {data.pending_reports > 0 && (
              <Link
                href="/reports"
                className="inline-flex items-center gap-1.5 rounded-xl border border-amber-300 bg-white px-3.5 py-2 text-xs font-semibold text-amber-900 transition hover:bg-amber-100"
              >
                Lihat Laporan
              </Link>
            )}
          </div>
        </div>
      )}

      {/* KPI Grid */}
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {kpis.map((kpi) => {
          const Icon = kpi.icon;
          const cardContent = (
            <div className="flex h-full flex-col justify-between rounded-2xl border border-slate-200 bg-white p-5 transition hover:border-teal-200 hover:shadow-sm">
              <div className="flex items-start justify-between gap-3">
                <div>
                  <p className="text-xs font-medium text-slate-500">{kpi.label}</p>
                  <p className="mt-1.5 text-2xl font-bold tracking-tight text-slate-900">
                    {kpi.value.toLocaleString('id-ID')}
                  </p>
                </div>
                <div
                  className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl ${kpi.iconBg}`}
                >
                  <Icon className="h-5 w-5" />
                </div>
              </div>
              <p className="mt-3 text-xs text-slate-500">{kpi.sub}</p>
            </div>
          );

          return kpi.href ? (
            <Link key={kpi.label} href={kpi.href} className="block">
              {cardContent}
            </Link>
          ) : (
            <div key={kpi.label}>{cardContent}</div>
          );
        })}
      </div>

      {/* Action Panels */}
      <div className="grid gap-6 lg:grid-cols-2">
        {/* Pending Vendors */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
          <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
            <div>
              <h3 className="text-sm font-semibold text-slate-900">
                Pedagang Menunggu Verifikasi
              </h3>
              <p className="text-xs text-slate-500">
                5 pengajuan terbaru yang belum tampil di radar pembeli
              </p>
            </div>
            <Link
              href="/vendors"
              className="text-xs font-semibold text-teal-700 hover:text-teal-800"
            >
              Lihat semua
            </Link>
          </div>
          {data.recent_pending_vendors.length === 0 ? (
            <EmptyState
              icon={<CheckCircle2 className="h-6 w-6 text-emerald-500" />}
              title="Semua pedagang sudah ditinjau"
              description="Tidak ada pengajuan pedagang baru yang menunggu verifikasi saat ini."
            />
          ) : (
            <ul className="divide-y divide-slate-100">
              {data.recent_pending_vendors.map((vendor) => (
                <li
                  key={vendor.id}
                  className="flex flex-col gap-3 px-5 py-3.5 sm:flex-row sm:items-center sm:justify-between"
                >
                  <div className="min-w-0">
                    <p className="truncate text-sm font-semibold text-slate-900">
                      {vendor.business_name}
                    </p>
                    <p className="truncate text-xs text-slate-500">
                      {vendor.category_name} · {vendor.owner_name} ({vendor.owner_email})
                    </p>
                    <p className="mt-0.5 text-[11px] text-slate-400">
                      Daftar {formatDateTime(vendor.created_at)}
                    </p>
                  </div>
                  <div className="flex shrink-0 items-center gap-1.5">
                    <button
                      type="button"
                      disabled={actionVendorId === vendor.id}
                      onClick={() => void handleQuickVerify(vendor.id, 'VERIFIED')}
                      className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white transition hover:bg-emerald-700 disabled:opacity-50"
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      Verifikasi
                    </button>
                    <button
                      type="button"
                      disabled={actionVendorId === vendor.id}
                      onClick={() => void handleQuickVerify(vendor.id, 'REJECTED')}
                      className="inline-flex items-center gap-1 rounded-lg border border-rose-200 bg-white px-2.5 py-1.5 text-xs font-semibold text-rose-700 transition hover:bg-rose-50 disabled:opacity-50"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      Tolak
                    </button>
                  </div>
                </li>
              ))}
            </ul>
          )}
        </section>

        {/* Pending Reports */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
          <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
            <div>
              <h3 className="text-sm font-semibold text-slate-900">
                Laporan Pengguna Pending
              </h3>
              <p className="text-xs text-slate-500">
                5 laporan terbaru yang membutuhkan tindak lanjut
              </p>
            </div>
            <Link
              href="/reports"
              className="text-xs font-semibold text-teal-700 hover:text-teal-800"
            >
              Kelola laporan
            </Link>
          </div>
          {data.recent_pending_reports.length === 0 ? (
            <EmptyState
              icon={<Flag className="h-6 w-6 text-slate-400" />}
              title="Tidak ada laporan pending"
              description="Semua laporan pengguna sudah ditinjau dan diselesaikan."
            />
          ) : (
            <ul className="divide-y divide-slate-100">
              {data.recent_pending_reports.map((report) => (
                <li key={report.id} className="px-5 py-3.5">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <p className="truncate text-sm font-semibold text-slate-900">
                        {report.vendor_business_name}
                      </p>
                      <p className="mt-0.5 text-xs text-slate-500">
                        {reportCategoryLabel(report.category)} · Pelapor: {report.reporter_name}
                      </p>
                    </div>
                    <StatusBadge label="Menunggu" tone="amber" />
                  </div>
                  <p className="mt-1.5 line-clamp-2 text-xs text-slate-600">
                    {report.description}
                  </p>
                  <p className="mt-1 text-[11px] text-slate-400">
                    {formatDateTime(report.created_at)}
                  </p>
                </li>
              ))}
            </ul>
          )}
        </section>
      </div>

      {/* Recent Wait Requests */}
      <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
        <div className="border-b border-slate-100 px-5 py-4">
          <h3 className="text-sm font-semibold text-slate-900">
            Aktivitas Permintaan Tunggu Terbaru
          </h3>
          <p className="text-xs text-slate-500">
            10 interaksi terakhir antara pembeli dan pedagang
          </p>
        </div>
        {data.recent_wait_requests.length === 0 ? (
          <EmptyState
            icon={<Clock className="h-6 w-6 text-slate-400" />}
            title="Belum ada permintaan tunggu"
            description="Aktivitas 'Tunggu di Sini' dari pembeli akan muncul di sini."
          />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-semibold tracking-wider text-slate-500 uppercase">
                <tr>
                  <th className="px-5 py-3">Pembeli</th>
                  <th className="px-5 py-3">Pedagang</th>
                  <th className="px-5 py-3">Catatan</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Waktu</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {data.recent_wait_requests.map((item) => {
                  const badge = waitRequestBadge(item.status);
                  return (
                    <tr key={item.id} className="hover:bg-slate-50/60">
                      <td className="px-5 py-3 text-xs font-medium text-slate-900">
                        {item.buyer_name}
                      </td>
                      <td className="px-5 py-3 text-xs text-slate-700">
                        {item.vendor_business_name}
                      </td>
                      <td className="max-w-xs truncate px-5 py-3 text-xs text-slate-500">
                        {item.note || '-'}
                      </td>
                      <td className="px-5 py-3">
                        <StatusBadge label={badge.label} tone={badge.tone} />
                      </td>
                      <td className="whitespace-nowrap px-5 py-3 text-xs text-slate-500">
                        {formatDateTime(item.created_at)}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}

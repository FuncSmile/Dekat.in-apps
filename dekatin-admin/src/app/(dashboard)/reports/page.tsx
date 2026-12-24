'use client';

import { useCallback, useEffect, useState } from 'react';
import { ClipboardCheck, Flag } from 'lucide-react';
import { useAdminBadges } from '@/components/AdminShell';
import { useToast } from '@/components/ToastProvider';
import { EmptyState } from '@/components/ui/EmptyState';
import { Modal } from '@/components/ui/Modal';
import { Pagination } from '@/components/ui/Pagination';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { getReports, updateReport } from '@/lib/api';
import {
  formatDateTime,
  reportCategoryLabel,
  reportStatusBadge,
} from '@/lib/format';
import type {
  AdminReport,
  PaginationMeta,
  ReportCategory,
  ReportStatus,
} from '@/types/api';

export default function ReportsPage() {
  const { showToast } = useToast();
  const { refreshBadges } = useAdminBadges();
  const [reports, setReports] = useState<AdminReport[]>([]);
  const [meta, setMeta] = useState<PaginationMeta>({
    page: 1,
    per_page: 15,
    total_items: 0,
    total_pages: 0,
  });
  const [statusFilter, setStatusFilter] = useState<'' | ReportStatus>('');
  const [categoryFilter, setCategoryFilter] = useState<'' | ReportCategory>('');
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);

  const [selected, setSelected] = useState<AdminReport | null>(null);
  const [nextStatus, setNextStatus] = useState<ReportStatus>('REVIEWED');
  const [adminNote, setAdminNote] = useState('');
  const [saving, setSaving] = useState(false);

  const fetchList = useCallback(async () => {
    setLoading(true);
    try {
      const res = await getReports({
        page,
        per_page: 15,
        status: statusFilter,
        category: categoryFilter,
      });
      setReports(res.items);
      setMeta(res.meta);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memuat daftar laporan.',
        'error',
      );
    } finally {
      setLoading(false);
    }
  }, [page, statusFilter, categoryFilter, showToast]);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      try {
        const res = await getReports({
          page,
          per_page: 15,
          status: statusFilter,
          category: categoryFilter,
        });
        if (!cancelled) {
          setReports(res.items);
          setMeta(res.meta);
        }
      } catch (err) {
        if (!cancelled) {
          showToast(
            err instanceof Error ? err.message : 'Gagal memuat daftar laporan.',
            'error',
          );
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    void load();
    return () => {
      cancelled = true;
    };
  }, [page, statusFilter, categoryFilter, showToast]);

  function openProcessModal(report: AdminReport) {
    setSelected(report);
    setNextStatus(report.status === 'PENDING' ? 'REVIEWED' : report.status);
    setAdminNote(report.admin_note || '');
  }

  async function handleSave() {
    if (!selected) return;
    setSaving(true);
    try {
      await updateReport(selected.id, nextStatus, adminNote);
      showToast('Status laporan berhasil diperbarui.');
      setSelected(null);
      await Promise.all([fetchList(), refreshBadges()]);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memperbarui laporan.',
        'error',
      );
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="space-y-5">
      <div>
        <h2 className="text-lg font-bold tracking-tight text-slate-900">
          Penanganan Laporan Pengguna
        </h2>
        <p className="text-xs text-slate-500">
          Tinjau laporan terhadap pedagang, catat hasil investigasi, dan perbarui status penyelesaian.
        </p>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap items-center gap-2 rounded-2xl border border-slate-200 bg-white p-4">
        <select
          value={statusFilter}
          onChange={(e) => {
            setStatusFilter(e.target.value as '' | ReportStatus);
            setPage(1);
          }}
          className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
        >
          <option value="">Semua Status</option>
          <option value="PENDING">Menunggu (PENDING)</option>
          <option value="REVIEWED">Ditinjau (REVIEWED)</option>
          <option value="RESOLVED">Selesai (RESOLVED)</option>
          <option value="REJECTED">Ditolak (REJECTED)</option>
        </select>

        <select
          value={categoryFilter}
          onChange={(e) => {
            setCategoryFilter(e.target.value as '' | ReportCategory);
            setPage(1);
          }}
          className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
        >
          <option value="">Semua Kategori</option>
          <option value="FAKE_VENDOR">Pedagang Fiktif</option>
          <option value="INCORRECT_LOCATION">Lokasi Tidak Akurat</option>
          <option value="INAPPROPRIATE_CONTENT">Konten Tidak Pantas</option>
          <option value="FRAUD">Indikasi Penipuan</option>
          <option value="OTHER">Lainnya</option>
        </select>
      </div>

      {/* Table */}
      <div className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
        {loading ? (
          <div className="space-y-3 p-6">
            {Array.from({ length: 5 }).map((_, i) => (
              <div key={i} className="h-12 animate-pulse rounded-xl bg-slate-100" />
            ))}
          </div>
        ) : reports.length === 0 ? (
          <EmptyState
            icon={<Flag className="h-6 w-6 text-slate-400" />}
            title="Tidak ada laporan"
            description="Belum ada laporan yang sesuai dengan filter saat ini."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-semibold tracking-wider text-slate-500 uppercase">
                  <tr>
                    <th className="px-5 py-3">Pedagang Dilaporkan</th>
                    <th className="px-4 py-3">Pelapor</th>
                    <th className="px-4 py-3">Kategori &amp; Deskripsi</th>
                    <th className="px-4 py-3">Status</th>
                    <th className="px-4 py-3">Waktu</th>
                    <th className="px-5 py-3 text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {reports.map((report) => {
                    const badge = reportStatusBadge(report.status);
                    return (
                      <tr key={report.id} className="hover:bg-slate-50/60">
                        <td className="px-5 py-3.5 text-sm font-semibold text-slate-900">
                          {report.vendor_business_name}
                        </td>
                        <td className="px-4 py-3.5">
                          <p className="text-xs font-medium text-slate-800">
                            {report.reporter_name}
                          </p>
                          <p className="text-[11px] text-slate-500">
                            {report.reporter_email}
                          </p>
                        </td>
                        <td className="max-w-sm px-4 py-3.5">
                          <p className="text-xs font-semibold text-slate-800">
                            {reportCategoryLabel(report.category)}
                          </p>
                          <p className="mt-0.5 line-clamp-2 text-xs text-slate-600">
                            {report.description}
                          </p>
                          {report.admin_note && (
                            <p className="mt-1 text-[11px] text-teal-700">
                              Catatan admin: {report.admin_note}
                            </p>
                          )}
                        </td>
                        <td className="px-4 py-3.5">
                          <StatusBadge label={badge.label} tone={badge.tone} />
                        </td>
                        <td className="whitespace-nowrap px-4 py-3.5 text-xs text-slate-500">
                          {formatDateTime(report.created_at)}
                        </td>
                        <td className="px-5 py-3.5 text-right">
                          <button
                            type="button"
                            onClick={() => openProcessModal(report)}
                            className="inline-flex items-center gap-1 rounded-lg bg-teal-700 px-3 py-1.5 text-xs font-semibold text-white transition hover:bg-teal-800"
                          >
                            <ClipboardCheck className="h-3.5 w-3.5" />
                            Proses
                          </button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
            <Pagination meta={meta} onPageChange={setPage} />
          </>
        )}
      </div>

      {/* Process Report Modal */}
      <Modal
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        title="Proses Laporan"
        description={selected ? `Pedagang: ${selected.vendor_business_name}` : undefined}
        maxWidth="md"
      >
        {selected && (
          <div className="space-y-4">
            <div className="rounded-xl bg-slate-50 p-3.5 text-xs">
              <p className="font-semibold text-slate-800">
                {reportCategoryLabel(selected.category)}
              </p>
              <p className="mt-1 leading-relaxed text-slate-600">
                {selected.description}
              </p>
              <p className="mt-2 text-[11px] text-slate-400">
                Dilaporkan oleh {selected.reporter_name} ({selected.reporter_email}) ·{' '}
                {formatDateTime(selected.created_at)}
              </p>
            </div>

            <div>
              <label className="mb-1.5 block text-xs font-semibold text-slate-700">
                Status Penanganan
              </label>
              <select
                value={nextStatus}
                onChange={(e) => setNextStatus(e.target.value as ReportStatus)}
                className="w-full rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-800 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
              >
                <option value="PENDING">Menunggu (PENDING)</option>
                <option value="REVIEWED">Sedang Ditinjau (REVIEWED)</option>
                <option value="RESOLVED">Selesai Ditangani (RESOLVED)</option>
                <option value="REJECTED">Laporan Ditolak (REJECTED)</option>
              </select>
            </div>

            <div>
              <label className="mb-1.5 block text-xs font-semibold text-slate-700">
                Catatan Admin
              </label>
              <textarea
                rows={3}
                maxLength={500}
                value={adminNote}
                onChange={(e) => setAdminNote(e.target.value)}
                placeholder="Catat hasil pengecekan atau tindakan yang diambil..."
                className="w-full rounded-xl border border-slate-200 px-3 py-2 text-xs text-slate-900 placeholder:text-slate-400 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
              />
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setSelected(null)}
                disabled={saving}
                className="rounded-xl border border-slate-200 bg-white px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50"
              >
                Batal
              </button>
              <button
                type="button"
                onClick={() => void handleSave()}
                disabled={saving}
                className="rounded-xl bg-teal-700 px-4 py-2 text-xs font-semibold text-white hover:bg-teal-800 disabled:opacity-60"
              >
                {saving ? 'Menyimpan...' : 'Simpan Status'}
              </button>
            </div>
          </div>
        )}
      </Modal>
    </div>
  );
}

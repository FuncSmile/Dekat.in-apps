'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  Eye,
  RotateCcw,
  Search,
  Star,
  Store,
  XCircle,
} from 'lucide-react';
import { useAdminBadges } from '@/components/AdminShell';
import { useToast } from '@/components/ToastProvider';
import { EmptyState } from '@/components/ui/EmptyState';
import { Modal } from '@/components/ui/Modal';
import { Pagination } from '@/components/ui/Pagination';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { getVendors, updateVendorVerification } from '@/lib/api';
import {
  availabilityBadge,
  formatDate,
  formatDateTime,
  formatRating,
  verificationBadge,
} from '@/lib/format';
import type {
  AdminVendor,
  PaginationMeta,
  VerificationStatus,
} from '@/types/api';

const STATUS_TABS: Array<{ value: '' | VerificationStatus; label: string }> = [
  { value: '', label: 'Semua' },
  { value: 'PENDING', label: 'Menunggu' },
  { value: 'VERIFIED', label: 'Terverifikasi' },
  { value: 'REJECTED', label: 'Ditolak' },
];

export default function VendorsPage() {
  const { showToast } = useToast();
  const { refreshBadges } = useAdminBadges();
  const [vendors, setVendors] = useState<AdminVendor[]>([]);
  const [meta, setMeta] = useState<PaginationMeta>({
    page: 1,
    per_page: 15,
    total_items: 0,
    total_pages: 0,
  });
  const [statusFilter, setStatusFilter] = useState<'' | VerificationStatus>('');
  const [availabilityFilter, setAvailabilityFilter] = useState('');
  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);

  const [detailVendor, setDetailVendor] = useState<AdminVendor | null>(null);
  const [verifyModal, setVerifyModal] = useState<{
    vendor: AdminVendor;
    targetStatus: VerificationStatus;
  } | null>(null);
  const [note, setNote] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const fetchList = useCallback(async () => {
    setLoading(true);
    try {
      const res = await getVendors({
        page,
        per_page: 15,
        verification_status: statusFilter,
        availability_status: availabilityFilter,
        search,
      });
      setVendors(res.items);
      setMeta(res.meta);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memuat daftar pedagang.',
        'error',
      );
    } finally {
      setLoading(false);
    }
  }, [page, statusFilter, availabilityFilter, search, showToast]);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setSearch(searchInput.trim());
      setPage(1);
    }, 300);
    return () => window.clearTimeout(timer);
  }, [searchInput]);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      try {
        const res = await getVendors({
          page,
          per_page: 15,
          verification_status: statusFilter,
          availability_status: availabilityFilter,
          search,
        });
        if (!cancelled) {
          setVendors(res.items);
          setMeta(res.meta);
        }
      } catch (err) {
        if (!cancelled) {
          showToast(
            err instanceof Error ? err.message : 'Gagal memuat daftar pedagang.',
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
  }, [page, statusFilter, availabilityFilter, search, showToast]);

  function openVerifyDialog(vendor: AdminVendor, targetStatus: VerificationStatus) {
    setNote(vendor.verification_note || '');
    setVerifyModal({ vendor, targetStatus });
  }

  async function handleConfirmVerification() {
    if (!verifyModal) return;
    setSubmitting(true);
    try {
      await updateVendorVerification(
        verifyModal.vendor.id,
        verifyModal.targetStatus,
        note,
      );
      const msg =
        verifyModal.targetStatus === 'VERIFIED'
          ? `"${verifyModal.vendor.business_name}" berhasil diverifikasi.`
          : verifyModal.targetStatus === 'REJECTED'
            ? `"${verifyModal.vendor.business_name}" ditolak dan diubah ke Offline.`
            : `Status "${verifyModal.vendor.business_name}" dikembalikan ke PENDING.`;
      showToast(msg, verifyModal.targetStatus === 'VERIFIED' ? 'success' : 'info');
      setVerifyModal(null);
      setDetailVendor(null);
      await Promise.all([fetchList(), refreshBadges()]);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memperbarui verifikasi pedagang.',
        'error',
      );
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-5">
      <div>
        <h2 className="text-lg font-bold tracking-tight text-slate-900">
          Verifikasi &amp; Manajemen Pedagang
        </h2>
        <p className="text-xs text-slate-500">
          Pedagang baru otomatis berstatus PENDING dan hanya muncul di peta pembeli setelah diverifikasi.
        </p>
      </div>

      {/* Filters */}
      <div className="flex flex-col gap-3 rounded-2xl border border-slate-200 bg-white p-4 lg:flex-row lg:items-center lg:justify-between">
        <div className="flex flex-wrap items-center gap-1.5">
          {STATUS_TABS.map((tab) => {
            const active = statusFilter === tab.value;
            return (
              <button
                key={tab.label}
                type="button"
                onClick={() => {
                  setStatusFilter(tab.value);
                  setPage(1);
                }}
                className={`rounded-xl px-3 py-1.5 text-xs font-semibold transition ${
                  active
                    ? 'bg-teal-700 text-white shadow-xs'
                    : 'bg-slate-100 text-slate-600 hover:bg-slate-200/70'
                }`}
              >
                {tab.label}
              </button>
            );
          })}
        </div>

        <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
          <div className="relative">
            <Search className="pointer-events-none absolute top-1/2 left-3 h-3.5 w-3.5 -translate-y-1/2 text-slate-400" />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Cari nama usaha atau pemilik..."
              className="w-full rounded-xl border border-slate-200 bg-white py-2 pr-3 pl-9 text-xs text-slate-900 placeholder:text-slate-400 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none sm:w-64"
            />
          </div>
          <select
            value={availabilityFilter}
            onChange={(e) => {
              setAvailabilityFilter(e.target.value);
              setPage(1);
            }}
            className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
          >
            <option value="">Semua Status Jualan</option>
            <option value="ACTIVE">Aktif Jualan</option>
            <option value="PAUSED">Istirahat</option>
            <option value="OFFLINE">Offline</option>
          </select>
        </div>
      </div>

      {/* Table */}
      <div className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
        {loading ? (
          <div className="space-y-3 p-6">
            {Array.from({ length: 5 }).map((_, i) => (
              <div key={i} className="h-12 animate-pulse rounded-xl bg-slate-100" />
            ))}
          </div>
        ) : vendors.length === 0 ? (
          <EmptyState
            icon={<Store className="h-6 w-6 text-slate-400" />}
            title="Tidak ada pedagang ditemukan"
            description="Coba ubah filter status verifikasi atau kata kunci pencarian."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-semibold tracking-wider text-slate-500 uppercase">
                  <tr>
                    <th className="px-5 py-3">Usaha</th>
                    <th className="px-4 py-3">Pemilik</th>
                    <th className="px-4 py-3">Status Jualan</th>
                    <th className="px-4 py-3">Verifikasi</th>
                    <th className="px-4 py-3">Rating</th>
                    <th className="px-4 py-3">Terdaftar</th>
                    <th className="px-5 py-3 text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {vendors.map((vendor) => {
                    const verBadge = verificationBadge(vendor.verification_status);
                    const availBadge = availabilityBadge(vendor.availability_status);

                    return (
                      <tr key={vendor.id} className="hover:bg-slate-50/60">
                        <td className="px-5 py-3.5">
                          <p className="text-sm font-semibold text-slate-900">
                            {vendor.business_name}
                          </p>
                          <p className="text-xs text-slate-500">
                            {vendor.category_name}
                            {vendor.phone_number ? ` · ${vendor.phone_number}` : ''}
                          </p>
                        </td>
                        <td className="px-4 py-3.5">
                          <p className="text-xs font-medium text-slate-800">
                            {vendor.owner_name}
                          </p>
                          <p className="text-[11px] text-slate-500">
                            {vendor.owner_email}
                          </p>
                        </td>
                        <td className="px-4 py-3.5">
                          <StatusBadge
                            label={availBadge.label}
                            tone={availBadge.tone}
                            dot
                          />
                        </td>
                        <td className="px-4 py-3.5">
                          <div className="space-y-1">
                            <StatusBadge label={verBadge.label} tone={verBadge.tone} />
                            {vendor.verification_note && (
                              <p className="max-w-[180px] truncate text-[11px] text-slate-500">
                                {vendor.verification_note}
                              </p>
                            )}
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          <div className="flex items-center gap-1 text-xs font-medium text-slate-700">
                            <Star className="h-3.5 w-3.5 fill-amber-400 text-amber-400" />
                            <span>{formatRating(vendor.average_rating)}</span>
                            <span className="text-slate-400">
                              ({vendor.total_reviews})
                            </span>
                          </div>
                        </td>
                        <td className="whitespace-nowrap px-4 py-3.5 text-xs text-slate-500">
                          {formatDate(vendor.created_at)}
                        </td>
                        <td className="px-5 py-3.5">
                          <div className="flex items-center justify-end gap-1.5">
                            <button
                              type="button"
                              onClick={() => setDetailVendor(vendor)}
                              title="Detail pedagang"
                              className="rounded-lg border border-slate-200 p-1.5 text-slate-500 transition hover:bg-slate-100 hover:text-slate-800"
                            >
                              <Eye className="h-3.5 w-3.5" />
                            </button>
                            {vendor.verification_status !== 'VERIFIED' && (
                              <button
                                type="button"
                                onClick={() => openVerifyDialog(vendor, 'VERIFIED')}
                                className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white transition hover:bg-emerald-700"
                              >
                                <CheckCircle2 className="h-3.5 w-3.5" />
                                Verifikasi
                              </button>
                            )}
                            {vendor.verification_status !== 'REJECTED' && (
                              <button
                                type="button"
                                onClick={() => openVerifyDialog(vendor, 'REJECTED')}
                                className="inline-flex items-center gap-1 rounded-lg border border-rose-200 bg-white px-2.5 py-1.5 text-xs font-semibold text-rose-700 transition hover:bg-rose-50"
                              >
                                <XCircle className="h-3.5 w-3.5" />
                                Tolak
                              </button>
                            )}
                            {vendor.verification_status !== 'PENDING' && (
                              <button
                                type="button"
                                onClick={() => openVerifyDialog(vendor, 'PENDING')}
                                title="Kembalikan ke Pending"
                                className="rounded-lg border border-amber-200 bg-amber-50 p-1.5 text-amber-700 transition hover:bg-amber-100"
                              >
                                <RotateCcw className="h-3.5 w-3.5" />
                              </button>
                            )}
                          </div>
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

      {/* Vendor Detail Modal */}
      <Modal
        open={Boolean(detailVendor)}
        onClose={() => setDetailVendor(null)}
        title={detailVendor?.business_name || 'Detail Pedagang'}
        description={detailVendor?.category_name}
        maxWidth="lg"
      >
        {detailVendor && (
          <div className="space-y-4">
            <div className="flex flex-wrap items-center gap-2">
              <StatusBadge
                label={verificationBadge(detailVendor.verification_status).label}
                tone={verificationBadge(detailVendor.verification_status).tone}
              />
              <StatusBadge
                label={availabilityBadge(detailVendor.availability_status).label}
                tone={availabilityBadge(detailVendor.availability_status).tone}
                dot
              />
            </div>

            <dl className="grid gap-3 rounded-xl bg-slate-50 p-4 text-xs sm:grid-cols-2">
              <div>
                <dt className="text-slate-400">Nama Pemilik</dt>
                <dd className="mt-0.5 font-semibold text-slate-800">
                  {detailVendor.owner_name}
                </dd>
              </div>
              <div>
                <dt className="text-slate-400">Email Pemilik</dt>
                <dd className="mt-0.5 font-medium text-slate-800">
                  {detailVendor.owner_email}
                </dd>
              </div>
              <div>
                <dt className="text-slate-400">Nomor Telepon</dt>
                <dd className="mt-0.5 font-medium text-slate-800">
                  {detailVendor.phone_number || '-'}
                </dd>
              </div>
              <div>
                <dt className="text-slate-400">Rating</dt>
                <dd className="mt-0.5 font-medium text-slate-800">
                  {formatRating(detailVendor.average_rating)} ({detailVendor.total_reviews} ulasan)
                </dd>
              </div>
              <div>
                <dt className="text-slate-400">Tanggal Daftar</dt>
                <dd className="mt-0.5 font-medium text-slate-800">
                  {formatDateTime(detailVendor.created_at)}
                </dd>
              </div>
              <div>
                <dt className="text-slate-400">Terakhir Diperbarui</dt>
                <dd className="mt-0.5 font-medium text-slate-800">
                  {formatDateTime(detailVendor.updated_at)}
                </dd>
              </div>
            </dl>

            <div>
              <p className="text-xs font-semibold text-slate-700">Deskripsi Usaha</p>
              <p className="mt-1 rounded-xl border border-slate-100 bg-white p-3 text-xs leading-relaxed text-slate-600">
                {detailVendor.description || 'Belum ada deskripsi usaha.'}
              </p>
            </div>

            {detailVendor.verification_note && (
              <div>
                <p className="text-xs font-semibold text-slate-700">Catatan Verifikasi</p>
                <p className="mt-1 rounded-xl border border-amber-100 bg-amber-50 p-3 text-xs text-amber-900">
                  {detailVendor.verification_note}
                </p>
              </div>
            )}

            <div className="flex flex-wrap justify-end gap-2 border-t border-slate-100 pt-4">
              {detailVendor.verification_status !== 'VERIFIED' && (
                <button
                  type="button"
                  onClick={() => openVerifyDialog(detailVendor, 'VERIFIED')}
                  className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 px-3.5 py-2 text-xs font-semibold text-white hover:bg-emerald-700"
                >
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  Verifikasi Pedagang
                </button>
              )}
              {detailVendor.verification_status !== 'REJECTED' && (
                <button
                  type="button"
                  onClick={() => openVerifyDialog(detailVendor, 'REJECTED')}
                  className="inline-flex items-center gap-1.5 rounded-xl border border-rose-200 bg-white px-3.5 py-2 text-xs font-semibold text-rose-700 hover:bg-rose-50"
                >
                  <XCircle className="h-3.5 w-3.5" />
                  Tolak Pengajuan
                </button>
              )}
            </div>
          </div>
        )}
      </Modal>

      {/* Verification Action Modal */}
      <Modal
        open={Boolean(verifyModal)}
        onClose={() => setVerifyModal(null)}
        title={
          verifyModal?.targetStatus === 'VERIFIED'
            ? 'Verifikasi Pedagang'
            : verifyModal?.targetStatus === 'REJECTED'
              ? 'Tolak Verifikasi Pedagang'
              : 'Kembalikan ke PENDING'
        }
        description={verifyModal?.vendor.business_name}
        maxWidth="md"
      >
        {verifyModal && (
          <div className="space-y-4">
            <p className="text-xs leading-relaxed text-slate-600">
              {verifyModal.targetStatus === 'VERIFIED'
                ? 'Pedagang akan langsung mendapat notifikasi dan tampil di pencarian/peta pembeli saat mulai berjualan.'
                : verifyModal.targetStatus === 'REJECTED'
                  ? 'Pedagang akan otomatis di-set OFFLINE jika sedang berjualan dan menerima notifikasi penolakan beserta catatan di bawah.'
                  : 'Status verifikasi pedagang akan dikembalikan ke PENDING untuk peninjauan ulang.'}
            </p>
            <div>
              <label
                htmlFor="verification-note"
                className="mb-1.5 block text-xs font-semibold text-slate-700"
              >
                Catatan Admin (Opsional)
              </label>
              <textarea
                id="verification-note"
                rows={3}
                maxLength={500}
                value={note}
                onChange={(e) => setNote(e.target.value)}
                placeholder={
                  verifyModal.targetStatus === 'REJECTED'
                    ? 'Jelaskan alasan penolakan agar pedagang dapat memperbaiki profil...'
                    : 'Tambahkan catatan singkat jika diperlukan...'
                }
                className="w-full rounded-xl border border-slate-200 px-3 py-2 text-xs text-slate-900 placeholder:text-slate-400 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
              />
            </div>
            <div className="flex items-center justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setVerifyModal(null)}
                disabled={submitting}
                className="rounded-xl border border-slate-200 bg-white px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50"
              >
                Batal
              </button>
              <button
                type="button"
                onClick={() => void handleConfirmVerification()}
                disabled={submitting}
                className={`rounded-xl px-4 py-2 text-xs font-semibold text-white transition disabled:opacity-60 ${
                  verifyModal.targetStatus === 'VERIFIED'
                    ? 'bg-emerald-600 hover:bg-emerald-700'
                    : verifyModal.targetStatus === 'REJECTED'
                      ? 'bg-rose-600 hover:bg-rose-700'
                      : 'bg-amber-600 hover:bg-amber-700'
                }`}
              >
                {submitting
                  ? 'Menyimpan...'
                  : verifyModal.targetStatus === 'VERIFIED'
                    ? 'Ya, Verifikasi'
                    : verifyModal.targetStatus === 'REJECTED'
                      ? 'Ya, Tolak'
                      : 'Set PENDING'}
              </button>
            </div>
          </div>
        )}
      </Modal>
    </div>
  );
}

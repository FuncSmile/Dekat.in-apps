'use client';

import { useCallback, useEffect, useState } from 'react';
import { MessageSquareWarning, Search, Star, Trash2 } from 'lucide-react';
import { useToast } from '@/components/ToastProvider';
import { ConfirmDialog } from '@/components/ui/ConfirmDialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pagination } from '@/components/ui/Pagination';
import { deleteReview, getReviews } from '@/lib/api';
import { formatDateTime } from '@/lib/format';
import type { AdminReview, PaginationMeta } from '@/types/api';

function StarRow({ rating }: { rating: number }) {
  return (
    <div className="flex items-center gap-0.5" aria-label={`Rating ${rating} dari 5`}>
      {Array.from({ length: 5 }).map((_, i) => (
        <Star
          key={i}
          className={`h-3.5 w-3.5 ${
            i < rating
              ? 'fill-amber-400 text-amber-400'
              : 'fill-slate-100 text-slate-200'
          }`}
        />
      ))}
    </div>
  );
}

export default function ReviewsPage() {
  const { showToast } = useToast();
  const [reviews, setReviews] = useState<AdminReview[]>([]);
  const [meta, setMeta] = useState<PaginationMeta>({
    page: 1,
    per_page: 15,
    total_items: 0,
    total_pages: 0,
  });
  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');
  const [ratingFilter, setRatingFilter] = useState<'' | number>('');
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [deleteTarget, setDeleteTarget] = useState<AdminReview | null>(null);
  const [deleting, setDeleting] = useState(false);

  const fetchList = useCallback(async () => {
    setLoading(true);
    try {
      const res = await getReviews({
        page,
        per_page: 15,
        rating: ratingFilter,
        search,
      });
      setReviews(res.items);
      setMeta(res.meta);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memuat daftar ulasan.',
        'error',
      );
    } finally {
      setLoading(false);
    }
  }, [page, ratingFilter, search, showToast]);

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
        const res = await getReviews({
          page,
          per_page: 15,
          rating: ratingFilter,
          search,
        });
        if (!cancelled) {
          setReviews(res.items);
          setMeta(res.meta);
        }
      } catch (err) {
        if (!cancelled) {
          showToast(
            err instanceof Error ? err.message : 'Gagal memuat daftar ulasan.',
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
  }, [page, ratingFilter, search, showToast]);

  async function handleConfirmDelete() {
    if (!deleteTarget) return;
    setDeleting(true);
    try {
      await deleteReview(deleteTarget.id);
      showToast('Ulasan berhasil dihapus dari sistem.');
      setDeleteTarget(null);
      await fetchList();
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal menghapus ulasan.',
        'error',
      );
    } finally {
      setDeleting(false);
    }
  }

  return (
    <div className="space-y-5">
      <div>
        <h2 className="text-lg font-bold tracking-tight text-slate-900">
          Moderasi Ulasan
        </h2>
        <p className="text-xs text-slate-500">
          Pantau ulasan pembeli dan hapus komentar yang melanggar pedoman komunitas atau bersifat spam.
        </p>
      </div>

      {/* Filters */}
      <div className="flex flex-col gap-3 rounded-2xl border border-slate-200 bg-white p-4 sm:flex-row sm:items-center sm:justify-between">
        <div className="relative flex-1 sm:max-w-sm">
          <Search className="pointer-events-none absolute top-1/2 left-3 h-3.5 w-3.5 -translate-y-1/2 text-slate-400" />
          <input
            type="text"
            value={searchInput}
            onChange={(e) => setSearchInput(e.target.value)}
            placeholder="Cari komentar, pedagang, atau pembeli..."
            className="w-full rounded-xl border border-slate-200 bg-white py-2 pr-3 pl-9 text-xs text-slate-900 placeholder:text-slate-400 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
          />
        </div>

        <select
          value={ratingFilter}
          onChange={(e) => {
            setRatingFilter(e.target.value ? Number(e.target.value) : '');
            setPage(1);
          }}
          className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
        >
          <option value="">Semua Rating</option>
          <option value="5">5 Bintang</option>
          <option value="4">4 Bintang</option>
          <option value="3">3 Bintang</option>
          <option value="2">2 Bintang</option>
          <option value="1">1 Bintang</option>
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
        ) : reviews.length === 0 ? (
          <EmptyState
            icon={<MessageSquareWarning className="h-6 w-6 text-slate-400" />}
            title="Tidak ada ulasan ditemukan"
            description="Belum ada ulasan pembeli yang cocok dengan filter Anda."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-semibold tracking-wider text-slate-500 uppercase">
                  <tr>
                    <th className="px-5 py-3">Rating</th>
                    <th className="px-4 py-3">Komentar</th>
                    <th className="px-4 py-3">Pedagang</th>
                    <th className="px-4 py-3">Pembeli</th>
                    <th className="px-4 py-3">Waktu</th>
                    <th className="px-5 py-3 text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {reviews.map((rev) => (
                    <tr key={rev.id} className="hover:bg-slate-50/60">
                      <td className="whitespace-nowrap px-5 py-3.5">
                        <StarRow rating={rev.rating} />
                      </td>
                      <td className="max-w-md px-4 py-3.5 text-xs text-slate-700">
                        {rev.comment || (
                          <span className="italic text-slate-400">
                            Tanpa komentar
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-3.5 text-xs font-semibold text-slate-900">
                        {rev.vendor_business_name}
                      </td>
                      <td className="px-4 py-3.5">
                        <p className="text-xs font-medium text-slate-800">
                          {rev.user_name}
                        </p>
                        <p className="text-[11px] text-slate-500">
                          {rev.user_email}
                        </p>
                      </td>
                      <td className="whitespace-nowrap px-4 py-3.5 text-xs text-slate-500">
                        {formatDateTime(rev.created_at)}
                      </td>
                      <td className="px-5 py-3.5 text-right">
                        <button
                          type="button"
                          onClick={() => setDeleteTarget(rev)}
                          className="inline-flex items-center gap-1 rounded-lg border border-rose-200 bg-white px-2.5 py-1.5 text-xs font-semibold text-rose-700 transition hover:bg-rose-50"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                          Hapus
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <Pagination meta={meta} onPageChange={setPage} />
          </>
        )}
      </div>

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        onConfirm={handleConfirmDelete}
        loading={deleting}
        title="Hapus Ulasan"
        message={`Hapus permanen ulasan dari "${deleteTarget?.user_name}" untuk pedagang "${deleteTarget?.vendor_business_name}"?`}
        confirmLabel="Hapus Ulasan"
      />
    </div>
  );
}

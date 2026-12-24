'use client';

import { useCallback, useEffect, useState } from 'react';
import { Ban, CheckCircle2, Search, Users } from 'lucide-react';
import { useAuth } from '@/components/AuthProvider';
import { useToast } from '@/components/ToastProvider';
import { ConfirmDialog } from '@/components/ui/ConfirmDialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pagination } from '@/components/ui/Pagination';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { getUsers, updateUserStatus } from '@/lib/api';
import { formatDate, getInitials } from '@/lib/format';
import type { AdminUser, PaginationMeta } from '@/types/api';

export default function UsersPage() {
  const { user: currentAdmin } = useAuth();
  const { showToast } = useToast();
  const [users, setUsers] = useState<AdminUser[]>([]);
  const [meta, setMeta] = useState<PaginationMeta>({
    page: 1,
    per_page: 15,
    total_items: 0,
    total_pages: 0,
  });
  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');
  const [roleFilter, setRoleFilter] = useState('');
  const [statusFilter, setStatusFilter] = useState<'' | 'true' | 'false'>('');
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [confirmTarget, setConfirmTarget] = useState<AdminUser | null>(null);
  const [updating, setUpdating] = useState(false);

  const fetchUsers = useCallback(async () => {
    setLoading(true);
    try {
      const res = await getUsers({
        page,
        per_page: 15,
        search,
        role: roleFilter,
        is_active: statusFilter === '' ? '' : statusFilter === 'true',
      });
      setUsers(res.items);
      setMeta(res.meta);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memuat daftar pengguna.',
        'error',
      );
    } finally {
      setLoading(false);
    }
  }, [page, search, roleFilter, statusFilter, showToast]);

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
        const res = await getUsers({
          page,
          per_page: 15,
          search,
          role: roleFilter,
          is_active: statusFilter === '' ? '' : statusFilter === 'true',
        });
        if (!cancelled) {
          setUsers(res.items);
          setMeta(res.meta);
        }
      } catch (err) {
        if (!cancelled) {
          showToast(
            err instanceof Error ? err.message : 'Gagal memuat daftar pengguna.',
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
  }, [page, search, roleFilter, statusFilter, showToast]);

  async function handleToggleStatus() {
    if (!confirmTarget) return;
    setUpdating(true);
    const nextActive = !confirmTarget.is_active;
    try {
      await updateUserStatus(confirmTarget.id, nextActive);
      showToast(
        nextActive
          ? `Akun ${confirmTarget.name} diaktifkan kembali.`
          : `Akun ${confirmTarget.name} berhasil ditangguhkan.`,
        nextActive ? 'success' : 'info',
      );
      setConfirmTarget(null);
      await fetchUsers();
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memperbarui status akun.',
        'error',
      );
    } finally {
      setUpdating(false);
    }
  }

  return (
    <div className="space-y-5">
      <div>
        <h2 className="text-lg font-bold tracking-tight text-slate-900">
          Manajemen Pengguna
        </h2>
        <p className="text-xs text-slate-500">
          Kelola akun pembeli, penjual, dan administrator. Akun yang ditangguhkan tidak dapat masuk atau menggunakan API.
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
            placeholder="Cari nama atau email pengguna..."
            className="w-full rounded-xl border border-slate-200 bg-white py-2 pr-3 pl-9 text-xs text-slate-900 placeholder:text-slate-400 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
          />
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <select
            value={roleFilter}
            onChange={(e) => {
              setRoleFilter(e.target.value);
              setPage(1);
            }}
            className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
          >
            <option value="">Semua Role</option>
            <option value="CUSTOMER">CUSTOMER</option>
            <option value="VENDOR">VENDOR</option>
            <option value="ADMIN">ADMIN</option>
          </select>

          <select
            value={statusFilter}
            onChange={(e) => {
              setStatusFilter(e.target.value as '' | 'true' | 'false');
              setPage(1);
            }}
            className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
          >
            <option value="">Semua Status</option>
            <option value="true">Aktif</option>
            <option value="false">Ditangguhkan</option>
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
        ) : users.length === 0 ? (
          <EmptyState
            icon={<Users className="h-6 w-6 text-slate-400" />}
            title="Tidak ada pengguna ditemukan"
            description="Sesuaikan kata kunci atau filter role dan status."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-semibold tracking-wider text-slate-500 uppercase">
                  <tr>
                    <th className="px-5 py-3">Pengguna</th>
                    <th className="px-4 py-3">Role</th>
                    <th className="px-4 py-3">Profil Usaha</th>
                    <th className="px-4 py-3">Status</th>
                    <th className="px-4 py-3">Bergabung</th>
                    <th className="px-5 py-3 text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {users.map((u) => {
                    const isSelf = currentAdmin?.id === u.id;
                    return (
                      <tr key={u.id} className="hover:bg-slate-50/60">
                        <td className="px-5 py-3.5">
                          <div className="flex items-center gap-3">
                            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-slate-100 text-xs font-semibold text-slate-700">
                              {getInitials(u.name)}
                            </div>
                            <div className="min-w-0">
                              <p className="truncate text-sm font-semibold text-slate-900">
                                {u.name}
                                {isSelf && (
                                  <span className="ml-1.5 rounded bg-teal-50 px-1.5 py-0.5 text-[10px] font-semibold text-teal-700">
                                    Anda
                                  </span>
                                )}
                              </p>
                              <p className="truncate text-xs text-slate-500">
                                {u.email}
                                {u.phone_number ? ` · ${u.phone_number}` : ''}
                              </p>
                            </div>
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          <div className="flex flex-wrap gap-1">
                            {u.roles.map((role) => (
                              <StatusBadge
                                key={role}
                                label={role}
                                tone={
                                  role === 'ADMIN'
                                    ? 'teal'
                                    : role === 'VENDOR'
                                      ? 'sky'
                                      : 'slate'
                                }
                              />
                            ))}
                          </div>
                        </td>
                        <td className="px-4 py-3.5 text-xs text-slate-600">
                          {u.vendor_business_name || '-'}
                        </td>
                        <td className="px-4 py-3.5">
                          <StatusBadge
                            label={u.is_active ? 'Aktif' : 'Ditangguhkan'}
                            tone={u.is_active ? 'emerald' : 'rose'}
                            dot
                          />
                        </td>
                        <td className="whitespace-nowrap px-4 py-3.5 text-xs text-slate-500">
                          {formatDate(u.created_at)}
                        </td>
                        <td className="px-5 py-3.5 text-right">
                          {u.is_active ? (
                            <button
                              type="button"
                              disabled={isSelf}
                              onClick={() => setConfirmTarget(u)}
                              title={
                                isSelf
                                  ? 'Tidak dapat menangguhkan akun admin sendiri'
                                  : 'Tangguhkan akun'
                              }
                              className="inline-flex items-center gap-1 rounded-lg border border-rose-200 bg-white px-2.5 py-1.5 text-xs font-semibold text-rose-700 transition hover:bg-rose-50 disabled:cursor-not-allowed disabled:opacity-40"
                            >
                              <Ban className="h-3.5 w-3.5" />
                              Tangguhkan
                            </button>
                          ) : (
                            <button
                              type="button"
                              onClick={() => setConfirmTarget(u)}
                              className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white transition hover:bg-emerald-700"
                            >
                              <CheckCircle2 className="h-3.5 w-3.5" />
                              Aktifkan
                            </button>
                          )}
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

      <ConfirmDialog
        open={Boolean(confirmTarget)}
        onClose={() => setConfirmTarget(null)}
        onConfirm={handleToggleStatus}
        loading={updating}
        variant={confirmTarget?.is_active ? 'danger' : 'primary'}
        title={
          confirmTarget?.is_active ? 'Tangguhkan Akun Pengguna' : 'Aktifkan Kembali Akun'
        }
        message={
          confirmTarget?.is_active
            ? `Apakah Anda yakin ingin menangguhkan akun "${confirmTarget?.name}" (${confirmTarget?.email})? Semua sesi login pengguna ini akan dicabut.`
            : `Aktifkan kembali akun "${confirmTarget?.name}" (${confirmTarget?.email}) agar dapat login dan menggunakan aplikasi?`
        }
        confirmLabel={confirmTarget?.is_active ? 'Tangguhkan' : 'Aktifkan'}
      />
    </div>
  );
}

'use client';

import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { Pencil, Plus, Tags, Trash2 } from 'lucide-react';
import { useToast } from '@/components/ToastProvider';
import { ConfirmDialog } from '@/components/ui/ConfirmDialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { Modal } from '@/components/ui/Modal';
import { StatusBadge } from '@/components/ui/StatusBadge';
import {
  createCategory,
  deleteCategory,
  getCategories,
  updateCategory,
} from '@/lib/api';
import { normalizeSlug } from '@/lib/format';
import type { AdminCategory } from '@/types/api';

interface FormState {
  name: string;
  slug: string;
  description: string;
  icon: string;
  is_active: boolean;
}

const EMPTY_FORM: FormState = {
  name: '',
  slug: '',
  description: '',
  icon: 'storefront',
  is_active: true,
};

export default function CategoriesPage() {
  const { showToast } = useToast();
  const [categories, setCategories] = useState<AdminCategory[]>([]);
  const [loading, setLoading] = useState(true);

  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<AdminCategory | null>(null);
  const [form, setForm] = useState<FormState>(EMPTY_FORM);
  const [slugTouched, setSlugTouched] = useState(false);
  const [saving, setSaving] = useState(false);

  const [deleteTarget, setDeleteTarget] = useState<AdminCategory | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [togglingId, setTogglingId] = useState<string | null>(null);

  const fetchList = useCallback(async () => {
    setLoading(true);
    try {
      const list = await getCategories();
      setCategories(list);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal memuat kategori.',
        'error',
      );
    } finally {
      setLoading(false);
    }
  }, [showToast]);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      try {
        const list = await getCategories();
        if (!cancelled) setCategories(list);
      } catch (err) {
        if (!cancelled) {
          showToast(
            err instanceof Error ? err.message : 'Gagal memuat kategori.',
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
  }, [showToast]);

  function openCreate() {
    setEditing(null);
    setForm(EMPTY_FORM);
    setSlugTouched(false);
    setModalOpen(true);
  }

  function openEdit(cat: AdminCategory) {
    setEditing(cat);
    setForm({
      name: cat.name,
      slug: cat.slug,
      description: cat.description || '',
      icon: cat.icon || '',
      is_active: cat.is_active,
    });
    setSlugTouched(true);
    setModalOpen(true);
  }

  async function handleSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!form.name.trim() || !form.slug.trim()) {
      showToast('Nama dan slug kategori wajib diisi.', 'error');
      return;
    }

    setSaving(true);
    try {
      if (editing) {
        await updateCategory(editing.id, {
          name: form.name.trim(),
          slug: normalizeSlug(form.slug),
          description: form.description.trim() || undefined,
          icon: form.icon.trim() || undefined,
          is_active: form.is_active,
        });
        showToast(`Kategori "${form.name.trim()}" berhasil diperbarui.`);
      } else {
        await createCategory({
          name: form.name.trim(),
          slug: normalizeSlug(form.slug),
          description: form.description.trim() || undefined,
          icon: form.icon.trim() || undefined,
          is_active: form.is_active,
        });
        showToast(`Kategori "${form.name.trim()}" berhasil ditambahkan.`);
      }
      setModalOpen(false);
      await fetchList();
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal menyimpan kategori.',
        'error',
      );
    } finally {
      setSaving(false);
    }
  }

  async function handleToggleActive(cat: AdminCategory) {
    setTogglingId(cat.id);
    try {
      await updateCategory(cat.id, { is_active: !cat.is_active });
      showToast(
        !cat.is_active
          ? `Kategori "${cat.name}" diaktifkan.`
          : `Kategori "${cat.name}" dinonaktifkan.`,
        'info',
      );
      await fetchList();
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal mengubah status kategori.',
        'error',
      );
    } finally {
      setTogglingId(null);
    }
  }

  async function handleConfirmDelete() {
    if (!deleteTarget) return;
    setDeleting(true);
    try {
      await deleteCategory(deleteTarget.id);
      showToast(`Kategori "${deleteTarget.name}" berhasil dihapus.`);
      setDeleteTarget(null);
      await fetchList();
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Gagal menghapus kategori.',
        'error',
      );
    } finally {
      setDeleting(false);
    }
  }

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-bold tracking-tight text-slate-900">
            Manajemen Kategori
          </h2>
          <p className="text-xs text-slate-500">
            Kelola katalog jenis dagangan yang tampil saat pedagang mendaftarkan usaha dan filter peta pembeli.
          </p>
        </div>
        <button
          type="button"
          onClick={openCreate}
          className="inline-flex items-center justify-center gap-1.5 rounded-xl bg-teal-700 px-4 py-2 text-xs font-semibold text-white shadow-xs transition hover:bg-teal-800"
        >
          <Plus className="h-4 w-4" />
          Tambah Kategori
        </button>
      </div>

      <div className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
        {loading ? (
          <div className="space-y-3 p-6">
            {Array.from({ length: 5 }).map((_, i) => (
              <div key={i} className="h-12 animate-pulse rounded-xl bg-slate-100" />
            ))}
          </div>
        ) : categories.length === 0 ? (
          <EmptyState
            icon={<Tags className="h-6 w-6 text-slate-400" />}
            title="Belum ada kategori"
            description="Tambahkan kategori dagangan pertama Anda."
          />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-semibold tracking-wider text-slate-500 uppercase">
                <tr>
                  <th className="px-5 py-3">Nama Kategori</th>
                  <th className="px-4 py-3">Slug</th>
                  <th className="px-4 py-3">Ikon</th>
                  <th className="px-4 py-3">Jumlah Pedagang</th>
                  <th className="px-4 py-3">Status</th>
                  <th className="px-5 py-3 text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {categories.map((cat) => (
                  <tr key={cat.id} className="hover:bg-slate-50/60">
                    <td className="px-5 py-3.5">
                      <p className="text-sm font-semibold text-slate-900">
                        {cat.name}
                      </p>
                      <p className="max-w-xs truncate text-xs text-slate-500">
                        {cat.description || '-'}
                      </p>
                    </td>
                    <td className="px-4 py-3.5">
                      <code className="rounded-md bg-slate-100 px-2 py-0.5 text-[11px] font-medium text-slate-700">
                        {cat.slug}
                      </code>
                    </td>
                    <td className="px-4 py-3.5 text-xs text-slate-500">
                      {cat.icon || '-'}
                    </td>
                    <td className="px-4 py-3.5 text-xs font-semibold text-slate-800">
                      {cat.vendor_count}
                    </td>
                    <td className="px-4 py-3.5">
                      <button
                        type="button"
                        disabled={togglingId === cat.id}
                        onClick={() => void handleToggleActive(cat)}
                        className="disabled:opacity-50"
                        title="Klik untuk ubah status aktif"
                      >
                        <StatusBadge
                          label={cat.is_active ? 'Aktif' : 'Nonaktif'}
                          tone={cat.is_active ? 'emerald' : 'slate'}
                          dot
                        />
                      </button>
                    </td>
                    <td className="px-5 py-3.5">
                      <div className="flex items-center justify-end gap-1.5">
                        <button
                          type="button"
                          onClick={() => openEdit(cat)}
                          title="Edit kategori"
                          className="rounded-lg border border-slate-200 p-1.5 text-slate-600 transition hover:bg-slate-100 hover:text-slate-900"
                        >
                          <Pencil className="h-3.5 w-3.5" />
                        </button>
                        <button
                          type="button"
                          disabled={cat.vendor_count > 0}
                          onClick={() => setDeleteTarget(cat)}
                          title={
                            cat.vendor_count > 0
                              ? 'Tidak dapat dihapus karena masih digunakan pedagang. Nonaktifkan saja.'
                              : 'Hapus kategori'
                          }
                          className="rounded-lg border border-rose-200 p-1.5 text-rose-600 transition hover:bg-rose-50 disabled:cursor-not-allowed disabled:border-slate-200 disabled:text-slate-300 disabled:hover:bg-transparent"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Create/Edit Modal */}
      <Modal
        open={modalOpen}
        onClose={() => setModalOpen(false)}
        title={editing ? 'Edit Kategori' : 'Tambah Kategori Baru'}
        maxWidth="md"
      >
        <form onSubmit={(e) => void handleSubmit(e)} className="space-y-4">
          <div>
            <label className="mb-1.5 block text-xs font-semibold text-slate-700">
              Nama Kategori
            </label>
            <input
              type="text"
              required
              value={form.name}
              onChange={(e) => {
                const name = e.target.value;
                setForm((prev) => ({
                  ...prev,
                  name,
                  slug: slugTouched ? prev.slug : normalizeSlug(name),
                }));
              }}
              placeholder="Contoh: Frozen Food"
              className="w-full rounded-xl border border-slate-200 px-3 py-2 text-sm text-slate-900 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
            />
          </div>

          <div>
            <label className="mb-1.5 block text-xs font-semibold text-slate-700">
              Slug (UPPER_SNAKE_CASE)
            </label>
            <input
              type="text"
              required
              value={form.slug}
              onChange={(e) => {
                setSlugTouched(true);
                setForm((prev) => ({
                  ...prev,
                  slug: normalizeSlug(e.target.value),
                }));
              }}
              placeholder="FROZEN_FOOD"
              className="w-full rounded-xl border border-slate-200 px-3 py-2 font-mono text-xs text-slate-900 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
            />
          </div>

          <div>
            <label className="mb-1.5 block text-xs font-semibold text-slate-700">
              Nama Ikon (Material Icon)
            </label>
            <input
              type="text"
              value={form.icon}
              onChange={(e) => setForm((prev) => ({ ...prev, icon: e.target.value }))}
              placeholder="restaurant, local_cafe, storefront..."
              className="w-full rounded-xl border border-slate-200 px-3 py-2 text-xs text-slate-900 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
            />
          </div>

          <div>
            <label className="mb-1.5 block text-xs font-semibold text-slate-700">
              Deskripsi
            </label>
            <textarea
              rows={3}
              value={form.description}
              onChange={(e) =>
                setForm((prev) => ({ ...prev, description: e.target.value }))
              }
              placeholder="Deskripsi singkat kategori dagangan..."
              className="w-full rounded-xl border border-slate-200 px-3 py-2 text-xs text-slate-900 focus:border-teal-600 focus:ring-2 focus:ring-teal-600/15 focus:outline-none"
            />
          </div>

          <label className="flex cursor-pointer items-center gap-2.5 text-xs font-medium text-slate-700">
            <input
              type="checkbox"
              checked={form.is_active}
              onChange={(e) =>
                setForm((prev) => ({ ...prev, is_active: e.target.checked }))
              }
              className="h-4 w-4 rounded border-slate-300 text-teal-700 focus:ring-teal-600"
            />
            Aktifkan kategori agar tampil di aplikasi
          </label>

          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              onClick={() => setModalOpen(false)}
              disabled={saving}
              className="rounded-xl border border-slate-200 bg-white px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50"
            >
              Batal
            </button>
            <button
              type="submit"
              disabled={saving}
              className="rounded-xl bg-teal-700 px-4 py-2 text-xs font-semibold text-white hover:bg-teal-800 disabled:opacity-60"
            >
              {saving ? 'Menyimpan...' : editing ? 'Simpan Perubahan' : 'Buat Kategori'}
            </button>
          </div>
        </form>
      </Modal>

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        onConfirm={handleConfirmDelete}
        loading={deleting}
        title="Hapus Kategori"
        message={`Hapus permanen kategori "${deleteTarget?.name}"? Tindakan ini tidak dapat dibatalkan.`}
        confirmLabel="Hapus"
      />
    </div>
  );
}

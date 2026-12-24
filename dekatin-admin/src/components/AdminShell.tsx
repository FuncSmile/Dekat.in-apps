'use client';

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from 'react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import {
  Flag,
  LayoutDashboard,
  LogOut,
  MapPin,
  Menu,
  MessageSquareWarning,
  ShieldCheck,
  Tags,
  Users,
  X,
} from 'lucide-react';
import { useAuth } from '@/components/AuthProvider';
import { getOverview } from '@/lib/api';
import { getInitials } from '@/lib/format';

interface PendingCounts {
  pendingVendors: number;
  pendingReports: number;
}

interface AdminShellContextValue {
  refreshBadges: () => Promise<void>;
}

const AdminShellContext = createContext<AdminShellContextValue>({
  refreshBadges: async () => {},
});

export function useAdminBadges() {
  return useContext(AdminShellContext);
}

const NAV_ITEMS = [
  { href: '/', label: 'Dashboard', icon: LayoutDashboard, badgeKey: null },
  {
    href: '/vendors',
    label: 'Verifikasi Pedagang',
    icon: ShieldCheck,
    badgeKey: 'pendingVendors' as const,
  },
  { href: '/users', label: 'Pengguna', icon: Users, badgeKey: null },
  { href: '/categories', label: 'Kategori', icon: Tags, badgeKey: null },
  {
    href: '/reports',
    label: 'Laporan',
    icon: Flag,
    badgeKey: 'pendingReports' as const,
  },
  {
    href: '/reviews',
    label: 'Moderasi Ulasan',
    icon: MessageSquareWarning,
    badgeKey: null,
  },
];

export function AdminShell({ children }: { children: ReactNode }) {
  const { user, isLoading, logout } = useAuth();
  const pathname = usePathname();
  const router = useRouter();
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [counts, setCounts] = useState<PendingCounts>({
    pendingVendors: 0,
    pendingReports: 0,
  });

  useEffect(() => {
    if (!isLoading && !user) {
      router.replace('/login');
    }
  }, [isLoading, user, router]);

  const refreshBadges = useCallback(async () => {
    if (!user) return;
    try {
      const ov = await getOverview();
      setCounts({
        pendingVendors: ov.pending_vendors,
        pendingReports: ov.pending_reports,
      });
    } catch {
      // Non-critical badge refresh failure
    }
  }, [user]);

  useEffect(() => {
    if (!user) return;
    let cancelled = false;
    async function load() {
      try {
        const ov = await getOverview();
        if (!cancelled) {
          setCounts({
            pendingVendors: ov.pending_vendors,
            pendingReports: ov.pending_reports,
          });
        }
      } catch {
        // Ignore initial badge errors
      }
    }
    void load();
    return () => {
      cancelled = true;
    };
  }, [user, pathname]);

  if (isLoading || !user) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-50">
        <div className="flex flex-col items-center gap-3">
          <div className="h-9 w-9 animate-spin rounded-full border-2 border-teal-700 border-t-transparent" />
          <p className="text-sm font-medium text-slate-500">
            Memuat dashboard admin...
          </p>
        </div>
      </div>
    );
  }

  const currentNav =
    NAV_ITEMS.find((item) =>
      item.href === '/' ? pathname === '/' : pathname.startsWith(item.href),
    ) || NAV_ITEMS[0];

  return (
    <AdminShellContext.Provider value={{ refreshBadges }}>
      <div className="flex min-h-screen bg-slate-50 text-slate-900">
        {/* Mobile backdrop */}
        {sidebarOpen && (
          <div
            className="fixed inset-0 z-30 bg-slate-900/40 lg:hidden"
            onClick={() => setSidebarOpen(false)}
            aria-hidden="true"
          />
        )}

        {/* Sidebar */}
        <aside
          className={`fixed inset-y-0 left-0 z-40 flex w-64 flex-col border-r border-slate-200 bg-white transition-transform duration-200 lg:static lg:translate-x-0 ${
            sidebarOpen ? 'translate-x-0' : '-translate-x-full'
          }`}
        >
          <div className="flex h-16 items-center justify-between border-b border-slate-100 px-5">
            <Link href="/" className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-teal-700 text-white shadow-sm">
                <MapPin className="h-5 w-5" />
              </div>
              <div>
                <p className="text-sm font-bold tracking-tight text-slate-900">
                  Dekat.in
                </p>
                <p className="text-[11px] font-medium text-teal-700">
                  Admin Dashboard
                </p>
              </div>
            </Link>
            <button
              type="button"
              onClick={() => setSidebarOpen(false)}
              aria-label="Tutup menu"
              className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100 lg:hidden"
            >
              <X className="h-4 w-4" />
            </button>
          </div>

          <nav className="flex-1 space-y-1 overflow-y-auto px-3 py-4">
            <p className="px-3 pb-1.5 text-[10px] font-semibold tracking-wider text-slate-400 uppercase">
              Manajemen Platform
            </p>
            {NAV_ITEMS.map((item) => {
              const Icon = item.icon;
              const isActive =
                item.href === '/'
                  ? pathname === '/'
                  : pathname.startsWith(item.href);
              const badgeCount = item.badgeKey ? counts[item.badgeKey] : 0;

              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={() => setSidebarOpen(false)}
                  className={`flex items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium transition ${
                    isActive
                      ? 'bg-teal-50 text-teal-800 ring-1 ring-teal-100'
                      : 'text-slate-600 hover:bg-slate-50 hover:text-slate-900'
                  }`}
                >
                  <Icon
                    className={`h-4 w-4 shrink-0 ${
                      isActive ? 'text-teal-700' : 'text-slate-400'
                    }`}
                  />
                  <span className="flex-1 truncate">{item.label}</span>
                  {badgeCount > 0 && (
                    <span className="inline-flex min-w-[20px] items-center justify-center rounded-full bg-amber-100 px-1.5 py-0.5 text-[11px] font-semibold text-amber-800">
                      {badgeCount}
                    </span>
                  )}
                </Link>
              );
            })}
          </nav>

          <div className="border-t border-slate-100 p-4">
            <div className="mb-3 flex items-center gap-2.5 rounded-xl bg-slate-50 p-2.5">
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-teal-700 text-xs font-semibold text-white">
                {getInitials(user.name)}
              </div>
              <div className="min-w-0 flex-1">
                <p className="truncate text-xs font-semibold text-slate-900">
                  {user.name}
                </p>
                <p className="truncate text-[11px] text-slate-500">
                  {user.email}
                </p>
              </div>
            </div>
            <button
              type="button"
              onClick={() => void logout()}
              className="flex w-full items-center justify-center gap-2 rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-medium text-slate-700 transition hover:border-rose-200 hover:bg-rose-50 hover:text-rose-700"
            >
              <LogOut className="h-3.5 w-3.5" />
              Keluar
            </button>
          </div>
        </aside>

        {/* Main Content */}
        <div className="flex min-w-0 flex-1 flex-col">
          <header className="sticky top-0 z-20 flex h-16 items-center justify-between gap-4 border-b border-slate-200 bg-white/95 px-4 backdrop-blur sm:px-6">
            <div className="flex items-center gap-3">
              <button
                type="button"
                onClick={() => setSidebarOpen(true)}
                aria-label="Buka menu"
                className="rounded-lg border border-slate-200 p-2 text-slate-600 hover:bg-slate-50 lg:hidden"
              >
                <Menu className="h-4 w-4" />
              </button>
              <div>
                <h1 className="text-base font-semibold text-slate-900">
                  {currentNav.label}
                </h1>
              </div>
            </div>
            <div className="flex items-center gap-2.5">
              <span className="hidden rounded-full bg-teal-50 px-2.5 py-1 text-[11px] font-medium text-teal-800 ring-1 ring-teal-200 sm:inline-flex">
                Mode Strict Pending
              </span>
              <div className="flex h-8 w-8 items-center justify-center rounded-full bg-slate-100 text-xs font-semibold text-slate-700">
                {getInitials(user.name)}
              </div>
            </div>
          </header>

          <main className="mx-auto w-full max-w-7xl flex-1 p-4 sm:p-6">
            {children}
          </main>
        </div>
      </div>
    </AdminShellContext.Provider>
  );
}

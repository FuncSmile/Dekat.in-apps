import type {
  AdminCategory,
  AdminOverview,
  AdminReport,
  AdminReview,
  AdminUser,
  AdminVendor,
  ApiErrorResponse,
  ApiResponse,
  AuthResponse,
  PaginatedData,
  ReportCategory,
  ReportStatus,
  UserProfile,
  VerificationStatus,
} from '@/types/api';

const API_BASE_URL = (
  process.env.NEXT_PUBLIC_API_BASE_URL || 'http://localhost:8080'
).replace(/\/+$/, '');

const ACCESS_TOKEN_KEY = 'dekatin_admin_access_token';
const REFRESH_TOKEN_KEY = 'dekatin_admin_refresh_token';
const USER_KEY = 'dekatin_admin_user';

export class ApiError extends Error {
  status: number;
  code: string;

  constructor(message: string, status: number, code = 'API_ERROR') {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
  }
}

export function getStoredAccessToken(): string | null {
  if (typeof window === 'undefined') return null;
  return window.localStorage.getItem(ACCESS_TOKEN_KEY);
}

export function getStoredRefreshToken(): string | null {
  if (typeof window === 'undefined') return null;
  return window.localStorage.getItem(REFRESH_TOKEN_KEY);
}

export function getStoredUser(): UserProfile | null {
  if (typeof window === 'undefined') return null;
  const raw = window.localStorage.getItem(USER_KEY);
  if (!raw) return null;
  try {
    return JSON.parse(raw) as UserProfile;
  } catch {
    return null;
  }
}

export function saveAuthSession(auth: AuthResponse): void {
  if (typeof window === 'undefined') return;
  window.localStorage.setItem(ACCESS_TOKEN_KEY, auth.access_token);
  window.localStorage.setItem(REFRESH_TOKEN_KEY, auth.refresh_token);
  window.localStorage.setItem(USER_KEY, JSON.stringify(auth.user));
}

export function saveStoredUser(user: UserProfile): void {
  if (typeof window === 'undefined') return;
  window.localStorage.setItem(USER_KEY, JSON.stringify(user));
}

export function clearAuthSession(): void {
  if (typeof window === 'undefined') return;
  window.localStorage.removeItem(ACCESS_TOKEN_KEY);
  window.localStorage.removeItem(REFRESH_TOKEN_KEY);
  window.localStorage.removeItem(USER_KEY);
}

let refreshPromise: Promise<string | null> | null = null;
let onSessionExpired: (() => void) | null = null;

export function setSessionExpiredHandler(handler: (() => void) | null): void {
  onSessionExpired = handler;
}

async function refreshAccessToken(): Promise<string | null> {
  if (refreshPromise) return refreshPromise;

  refreshPromise = (async () => {
    const refreshToken = getStoredRefreshToken();
    if (!refreshToken) return null;

    try {
      const res = await fetch(`${API_BASE_URL}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh_token: refreshToken }),
      });
      if (!res.ok) return null;
      const json = (await res.json()) as ApiResponse<AuthResponse>;
      if (!json.success || !json.data) return null;
      saveAuthSession(json.data);
      return json.data.access_token;
    } catch {
      return null;
    }
  })();

  try {
    return await refreshPromise;
  } finally {
    refreshPromise = null;
  }
}

function buildQuery(params?: Record<string, string | number | boolean | undefined | null>): string {
  if (!params) return '';
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== null && value !== '') {
      search.set(key, String(value));
    }
  }
  const qs = search.toString();
  return qs ? `?${qs}` : '';
}

async function request<T>(
  path: string,
  options: {
    method?: string;
    body?: unknown;
    auth?: boolean;
    retry?: boolean;
  } = {},
): Promise<T> {
  const { method = 'GET', body, auth = true, retry = true } = options;
  const headers: Record<string, string> = {
    Accept: 'application/json',
  };

  if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
  }

  if (auth) {
    const token = getStoredAccessToken();
    if (token) {
      headers.Authorization = `Bearer ${token}`;
    }
  }

  const res = await fetch(`${API_BASE_URL}${path}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
    cache: 'no-store',
  });

  if (res.status === 401 && auth && retry) {
    const newToken = await refreshAccessToken();
    if (newToken) {
      return request<T>(path, { ...options, retry: false });
    }
    clearAuthSession();
    onSessionExpired?.();
    throw new ApiError('Sesi Anda telah berakhir. Silakan masuk kembali.', 401, 'UNAUTHORIZED');
  }

  const payload = (await res.json().catch(() => null)) as
    | ApiResponse<T>
    | ApiErrorResponse
    | null;

  if (!res.ok || !payload || !payload.success) {
    const errPayload = payload as ApiErrorResponse | null;
    const message =
      errPayload?.message || `Permintaan gagal dengan status ${res.status}`;
    const code = errPayload?.error?.code || 'API_ERROR';
    throw new ApiError(message, res.status, code);
  }

  return (payload as ApiResponse<T>).data;
}

export async function loginAdmin(email: string, password: string): Promise<AuthResponse> {
  return request<AuthResponse>('/api/v1/auth/login', {
    method: 'POST',
    body: { email, password },
    auth: false,
    retry: false,
  });
}

export async function logoutAdmin(): Promise<void> {
  const refreshToken = getStoredRefreshToken();
  try {
    await request<Record<string, never>>('/api/v1/auth/logout', {
      method: 'POST',
      body: refreshToken ? { refresh_token: refreshToken } : {},
      auth: true,
      retry: false,
    });
  } catch {
    // Ignore logout network errors; local session is cleared regardless
  }
}

export async function getMe(): Promise<UserProfile> {
  return request<UserProfile>('/api/v1/users/me');
}

export async function getOverview(): Promise<AdminOverview> {
  return request<AdminOverview>('/api/v1/admin/overview');
}

export async function getVendors(params: {
  page?: number;
  per_page?: number;
  verification_status?: VerificationStatus | '';
  availability_status?: string;
  search?: string;
}): Promise<PaginatedData<AdminVendor>> {
  return request<PaginatedData<AdminVendor>>(`/api/v1/admin/vendors${buildQuery(params)}`);
}

export async function updateVendorVerification(
  vendorId: string,
  verification_status: VerificationStatus,
  note?: string,
): Promise<AdminVendor> {
  return request<AdminVendor>(`/api/v1/admin/vendors/${vendorId}/verification`, {
    method: 'PATCH',
    body: {
      verification_status,
      note: note?.trim() ? note.trim() : undefined,
    },
  });
}

export async function getUsers(params: {
  page?: number;
  per_page?: number;
  search?: string;
  role?: string;
  is_active?: boolean | '';
}): Promise<PaginatedData<AdminUser>> {
  return request<PaginatedData<AdminUser>>(`/api/v1/admin/users${buildQuery(params)}`);
}

export async function updateUserStatus(userId: string, is_active: boolean): Promise<AdminUser> {
  return request<AdminUser>(`/api/v1/admin/users/${userId}/status`, {
    method: 'PATCH',
    body: { is_active },
  });
}

export async function getCategories(): Promise<AdminCategory[]> {
  return request<AdminCategory[]>('/api/v1/admin/categories');
}

export async function createCategory(payload: {
  name: string;
  slug: string;
  description?: string;
  icon?: string;
  is_active?: boolean;
}): Promise<AdminCategory> {
  return request<AdminCategory>('/api/v1/admin/categories', {
    method: 'POST',
    body: {
      name: payload.name.trim(),
      slug: payload.slug.trim(),
      description: payload.description?.trim() || undefined,
      icon: payload.icon?.trim() || undefined,
      is_active: payload.is_active ?? true,
    },
  });
}

export async function updateCategory(
  categoryId: string,
  payload: {
    name?: string;
    slug?: string;
    description?: string;
    icon?: string;
    is_active?: boolean;
  },
): Promise<AdminCategory> {
  return request<AdminCategory>(`/api/v1/admin/categories/${categoryId}`, {
    method: 'PATCH',
    body: payload,
  });
}

export async function deleteCategory(categoryId: string): Promise<void> {
  await request<Record<string, never>>(`/api/v1/admin/categories/${categoryId}`, {
    method: 'DELETE',
  });
}

export async function getReports(params: {
  page?: number;
  per_page?: number;
  status?: ReportStatus | '';
  category?: ReportCategory | '';
}): Promise<PaginatedData<AdminReport>> {
  return request<PaginatedData<AdminReport>>(`/api/v1/admin/reports${buildQuery(params)}`);
}

export async function updateReport(
  reportId: string,
  status: ReportStatus,
  admin_note?: string,
): Promise<AdminReport> {
  return request<AdminReport>(`/api/v1/admin/reports/${reportId}`, {
    method: 'PATCH',
    body: {
      status,
      admin_note: admin_note?.trim() ? admin_note.trim() : undefined,
    },
  });
}

export async function getReviews(params: {
  page?: number;
  per_page?: number;
  vendor_id?: string;
  rating?: number | '';
  search?: string;
}): Promise<PaginatedData<AdminReview>> {
  return request<PaginatedData<AdminReview>>(`/api/v1/admin/reviews${buildQuery(params)}`);
}

export async function deleteReview(reviewId: string): Promise<void> {
  await request<Record<string, never>>(`/api/v1/admin/reviews/${reviewId}`, {
    method: 'DELETE',
  });
}

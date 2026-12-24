'use client';

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from 'react';
import { useRouter } from 'next/navigation';
import {
  clearAuthSession,
  getMe,
  getStoredAccessToken,
  getStoredUser,
  loginAdmin,
  logoutAdmin,
  saveAuthSession,
  saveStoredUser,
  setSessionExpiredHandler,
} from '@/lib/api';
import type { UserProfile } from '@/types/api';

interface AuthContextValue {
  user: UserProfile | null;
  isLoading: boolean;
  login: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

function isAdminUser(user: UserProfile | null): boolean {
  if (!user) return false;
  return user.roles.some((r) => r.toUpperCase() === 'ADMIN');
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const router = useRouter();
  const [user, setUser] = useState<UserProfile | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    setSessionExpiredHandler(() => {
      setUser(null);
      router.replace('/login');
    });

    let cancelled = false;
    async function bootstrapSession() {
      const token = getStoredAccessToken();
      if (!token) {
        if (!cancelled) {
          setUser(null);
          setIsLoading(false);
        }
        return;
      }

      const cached = getStoredUser();
      if (cached && isAdminUser(cached) && !cancelled) {
        setUser(cached);
      }

      try {
        const fresh = await getMe();
        if (!isAdminUser(fresh)) {
          clearAuthSession();
          if (!cancelled) {
            setUser(null);
            setIsLoading(false);
          }
          return;
        }
        saveStoredUser(fresh);
        if (!cancelled) {
          setUser(fresh);
          setIsLoading(false);
        }
      } catch {
        clearAuthSession();
        if (!cancelled) {
          setUser(null);
          setIsLoading(false);
        }
      }
    }

    void bootstrapSession();

    return () => {
      cancelled = true;
      setSessionExpiredHandler(null);
    };
  }, [router]);

  const login = useCallback(async (email: string, password: string) => {
    const auth = await loginAdmin(email, password);
    if (!isAdminUser(auth.user)) {
      clearAuthSession();
      throw new Error(
        'Akun ini tidak memiliki akses Administrator. Gunakan akun dengan role ADMIN.',
      );
    }
    saveAuthSession(auth);
    setUser(auth.user);
  }, []);

  const logout = useCallback(async () => {
    await logoutAdmin();
    clearAuthSession();
    setUser(null);
    router.replace('/login');
  }, [router]);

  return (
    <AuthContext.Provider value={{ user, isLoading, login, logout }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) {
    throw new Error('useAuth must be used within AuthProvider');
  }
  return ctx;
}

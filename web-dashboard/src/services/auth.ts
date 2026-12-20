/**
 * Pesantren AI System - Authentication Service
 * Manages login, logout, and token retention.
 */
import { api, clearStoredSession } from './api';
import type { AuthResponse, User } from '../types';

export const authService = {
  async login(identifier: string, password: string, role?: string): Promise<AuthResponse> {
    const data = await api.post<AuthResponse>('/auth/login', {
      identifier,
      username: identifier, // sent for compatibility
      password,
      role: role && role !== 'all' ? role : undefined,
    });

    if (data?.access_token && data?.user && typeof data.user === 'object') {
      const user = { ...data.user };
      if (!user.role && user.role_nama) {
        user.role = user.role_nama as any;
      }
      localStorage.setItem('access_token', data.access_token);
      if (data.refresh_token) {
        localStorage.setItem('refresh_token', data.refresh_token);
      }
      localStorage.setItem('user_profile', JSON.stringify(user));
    }

    return data;
  },

  logout(): void {
    clearStoredSession();
  },

  getCurrentUser(): User | null {
    const userStr = localStorage.getItem('user_profile');
    if (!userStr) return null;
    try {
      const parsed = JSON.parse(userStr);
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return parsed as User;
      }
      return null;
    } catch {
      return null;
    }
  },

  isAuthenticated(): boolean {
    return !!localStorage.getItem('access_token');
  },

  async updateProfile(data: { nama_lengkap?: string; email?: string; no_telepon?: string; foto_profil?: string }): Promise<User> {
    const updated = await api.put<User & { access_token?: string }>('/users/me', data);
    if (updated.access_token) {
      localStorage.setItem('access_token', updated.access_token);
    }
    if (!updated.role && (updated as any).role_nama) {
      updated.role = (updated as any).role_nama as any;
    }
    localStorage.setItem('user_profile', JSON.stringify(updated));
    return updated;
  },

  async fetchProfile(): Promise<User | null> {
    try {
      const user = await api.get<User>('/users/me');
      if (user && typeof user === 'object' && !Array.isArray(user)) {
        const normalized = { ...user };
        if (!normalized.role && (normalized as any).role_nama) {
          normalized.role = (normalized as any).role_nama as any;
        }
        localStorage.setItem('user_profile', JSON.stringify(normalized));
        return normalized;
      }
      return null;
    } catch {
      return null;
    }
  },

  async changePassword(oldPassword: string, newPassword: string): Promise<{ success: boolean; message: string }> {
    return await api.post('/auth/change-password', {
      old_password: oldPassword,
      new_password: newPassword,
    });
  },
};

/**
 * Pesantren AI System - Auth Context Provider
 */
import React, { createContext, useContext, useState, useEffect } from 'react';
import type { User } from '../types';
import { authService } from '../services/auth';

interface AuthContextType {
  user: User | null;
  isAuthenticated: boolean;
  isLoading: boolean;
  login: (identifier: string, password: string, role?: string) => Promise<User>;
  logout: () => void;
  setUser: React.Dispatch<React.SetStateAction<User | null>>;
  updateUser: (updatedUser: Partial<User>) => void;
  refreshUser: () => Promise<User | null>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<User | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    // Check initial session
    const currentUser = authService.getCurrentUser();
    if (currentUser && authService.isAuthenticated()) {
      setUser(currentUser);
      // Background silent refresh profile from backend PostgreSQL
      authService.fetchProfile().then((fresh) => {
        if (fresh) {
          setUser(fresh);
        }
      }).catch(() => {});
    }
    setIsLoading(false);

    // Sinkronkan auto-logout global ketika API menerima HTTP 401 Unauthorized
    const handleUnauthorizedEvent = () => {
      authService.logout();
      setUser(null);
      setIsLoading(false);
    };
    window.addEventListener('auth:unauthorized', handleUnauthorizedEvent);
    return () => {
      window.removeEventListener('auth:unauthorized', handleUnauthorizedEvent);
    };
  }, []);

  const login = async (identifier: string, password: string, role?: string): Promise<User> => {
    setIsLoading(true);
    try {
      const resp = await authService.login(identifier, password, role);
      setUser(resp.user);
      if (typeof window !== 'undefined' && window.location.pathname === '/login') {
        window.history.replaceState({}, '', '/');
      }
      return resp.user;
    } finally {
      setIsLoading(false);
    }
  };

  const logout = () => {
    authService.logout();
    setUser(null);
    if (typeof window !== 'undefined' && window.location.pathname !== '/login') {
      window.location.href = '/login';
    }
  };

  const updateUser = (updatedFields: Partial<User>) => {
    setUser((prev) => {
      if (!prev) return null;
      const merged = { ...prev, ...updatedFields };
      if (!merged.role && (merged as any).role_nama) {
        merged.role = (merged as any).role_nama as any;
      }
      localStorage.setItem('user_profile', JSON.stringify(merged));
      return merged;
    });
  };

  const refreshUser = async (): Promise<User | null> => {
    try {
      const fresh = await authService.fetchProfile();
      if (fresh) {
        setUser(fresh);
      }
      return fresh;
    } catch {
      return null;
    }
  };

  return (
    <AuthContext.Provider
      value={{
        user,
        isAuthenticated: !!user,
        isLoading,
        login,
        logout,
        setUser,
        updateUser,
        refreshUser,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = () => {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
};

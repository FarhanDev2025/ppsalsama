/**
 * Pesantren AI System - API Client
 * Centralized fetch client with automatic JWT token attachment, timeout interceptor, and global network error handling.
 */

export const getApiBaseUrl = (): string => {
  if (typeof window !== 'undefined') {
    const host = window.location.hostname;
    if (host === 'localhost' || host === '127.0.0.1') {
      return `http://${host}:8000/api/v1`;
    }
    if (host) {
      return `http://${host}:8000/api/v1`;
    }
  }
  return import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000/api/v1';
};

export interface NetworkErrorInfo {
  message: string;
  endpoint: string;
  url: string;
  timestamp: Date;
}

type NetworkErrorListener = (info: NetworkErrorInfo) => void;
const networkListeners = new Set<NetworkErrorListener>();

let isRedirectingToLogin = false;

/**
 * Hapus seluruh token sesi dari localStorage dan cookies.
 */
export const clearStoredSession = (): void => {
  if (typeof window === 'undefined') return;

  try {
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    localStorage.removeItem('user_profile');
    localStorage.removeItem('token');
  } catch {
    // Abaikan jika browser membatasi akses localStorage
  }

  try {
    const authCookies = ['access_token', 'refresh_token', 'token', 'session'];
    for (const cookieName of authCookies) {
      document.cookie = `${cookieName}=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/`;
    }
  } catch {
    // Abaikan jika akses cookie dibatasi
  }
};

/**
 * Penanganan global HTTP 401 Unauthorized:
 * Menghapus token lokal, memberitahu AuthContext agar state logout seketika,
 * dan mengarahkan browser ke halaman /login.
 */
export const handleUnauthorized = (): void => {
  clearStoredSession();

  if (typeof window === 'undefined') return;

  window.dispatchEvent(new CustomEvent('auth:unauthorized'));

  if (!isRedirectingToLogin) {
    isRedirectingToLogin = true;
    if (window.location.pathname !== '/login') {
      window.location.href = '/login';
    }
    setTimeout(() => {
      isRedirectingToLogin = false;
    }, 1500);
  }
};

export const onNetworkError = (listener: NetworkErrorListener): (() => void) => {
  networkListeners.add(listener);
  return () => {
    networkListeners.delete(listener);
  };
};

export const dispatchNetworkError = (endpoint: string, url: string, customMessage?: string) => {
  const message = customMessage || 'Gagal terhubung ke server backend';
  const info: NetworkErrorInfo = {
    message,
    endpoint,
    url,
    timestamp: new Date(),
  };

  networkListeners.forEach((fn) => {
    try {
      fn(info);
    } catch (e) {
      console.error('Error in network error listener:', e);
    }
  });

  if (typeof window !== 'undefined') {
    window.dispatchEvent(
      new CustomEvent('network-error', {
        detail: info,
      })
    );
  }
};

class ApiClient {
  private getHeaders(customHeaders: HeadersInit = {}, isFormData = false): Headers {
    const headers = new Headers(customHeaders);
    if (!isFormData && !headers.has('Content-Type')) {
      headers.set('Content-Type', 'application/json');
    }

    const token = localStorage.getItem('access_token');
    if (token) {
      headers.set('Authorization', `Bearer ${token}`);
    }

    return headers;
  }

  async checkHealth(): Promise<boolean> {
    try {
      const baseUrl = getApiBaseUrl().replace('/api/v1', '');
      const res = await fetch(`${baseUrl}/health`, { method: 'GET' });
      return res.ok;
    } catch {
      return false;
    }
  }

  async request<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
    const baseUrl = getApiBaseUrl();
    const url = `${baseUrl}${endpoint.startsWith('/') ? endpoint : `/${endpoint}`}`;
    const isFormData = options.body instanceof FormData;
    const headers = this.getHeaders(options.headers || {}, isFormData);

    // Timeout interceptor: 12 seconds
    const controller = new AbortController();
    const timeoutId = setTimeout(() => {
      controller.abort();
    }, 12000);

    let response: Response;
    try {
      response = await fetch(url, {
        ...options,
        headers,
        signal: options.signal || controller.signal,
      });
    } catch (networkError: any) {
      clearTimeout(timeoutId);
      console.error(`Network Error [${endpoint}] connecting to ${url}:`, networkError);
      dispatchNetworkError(endpoint, url, 'Gagal terhubung ke server backend');
      throw new Error('Gagal terhubung ke server backend');
    } finally {
      clearTimeout(timeoutId);
    }

    // Intercept server gateway / unavailable errors (502, 503, 504) as network errors
    if ([502, 503, 504].includes(response.status)) {
      dispatchNetworkError(endpoint, url, 'Gagal terhubung ke server backend');
      throw new Error('Gagal terhubung ke server backend');
    }

    const isLoginEndpoint =
      endpoint.includes('/auth/login') || endpoint.includes('/auth/token');
    if (response.status === 401 && !isLoginEndpoint) {
      // Token expired atau tidak valid -> auto-logout & redirect ke /login
      handleUnauthorized();
      throw new Error('Sesi telah berakhir. Silakan login kembali.');
    }

    let data: any = {};
    if (response.status !== 204) {
      const rawText = await response.text();
      if (rawText.trim()) {
        try {
          data = JSON.parse(rawText);
        } catch {
          data = {
            detail: response.ok
              ? rawText
              : `Server error (${response.status} ${response.statusText})`,
          };
        }
      }
    }

    if (!response.ok) {
      const errorDetail = data.detail || data.message || `Terjadi kesalahan (HTTP ${response.status})`;
      throw new Error(typeof errorDetail === 'string' ? errorDetail : JSON.stringify(errorDetail));
    }

    return data as T;
  }

  get<T>(endpoint: string): Promise<T> {
    return this.request<T>(endpoint, { method: 'GET' });
  }

  post<T>(endpoint: string, body?: any, options: RequestInit = {}): Promise<T> {
    const isFormData = body instanceof FormData;
    return this.request<T>(endpoint, {
      method: 'POST',
      body: isFormData ? body : (body !== undefined ? JSON.stringify(body) : undefined),
      ...options,
    });
  }

  put<T>(endpoint: string, body?: any, options: RequestInit = {}): Promise<T> {
    const isFormData = body instanceof FormData;
    return this.request<T>(endpoint, {
      method: 'PUT',
      body: isFormData ? body : (body !== undefined ? JSON.stringify(body) : undefined),
      ...options,
    });
  }

  patch<T>(endpoint: string, body?: any, options: RequestInit = {}): Promise<T> {
    const isFormData = body instanceof FormData;
    return this.request<T>(endpoint, {
      method: 'PATCH',
      body: isFormData ? body : (body !== undefined ? JSON.stringify(body) : undefined),
      ...options,
    });
  }

  delete<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
    return this.request<T>(endpoint, { method: 'DELETE', ...options });
  }

  async downloadBlob(endpoint: string): Promise<{ blob: Blob; filename?: string }> {
    const baseUrl = getApiBaseUrl();
    const url = `${baseUrl}${endpoint.startsWith('/') ? endpoint : `/${endpoint}`}`;
    const headers = this.getHeaders({}, true);

    const controller = new AbortController();
    const timeoutId = setTimeout(() => {
      controller.abort();
    }, 25000);

    let response: Response;
    try {
      response = await fetch(url, {
        method: 'GET',
        headers,
        signal: controller.signal,
      });
    } catch (networkError: any) {
      clearTimeout(timeoutId);
      console.error(`Network Error [${endpoint}] downloading from ${url}:`, networkError);
      dispatchNetworkError(endpoint, url, 'Gagal terhubung ke server backend');
      throw new Error('Gagal terhubung ke server backend');
    } finally {
      clearTimeout(timeoutId);
    }

    if ([502, 503, 504].includes(response.status)) {
      dispatchNetworkError(endpoint, url, 'Gagal terhubung ke server backend');
      throw new Error('Gagal terhubung ke server backend');
    }

    if (response.status === 401) {
      handleUnauthorized();
      throw new Error('Sesi telah berakhir. Silakan login kembali.');
    }

    if (!response.ok) {
      let detail = `Gagal mengunduh file (HTTP ${response.status})`;
      try {
        const errJson = await response.json();
        detail = errJson.detail || errJson.message || detail;
      } catch {
        // non-json error body
      }
      throw new Error(detail);
    }

    const disposition = response.headers.get('Content-Disposition') || '';
    const match = /filename\*?=(?:UTF-8'')?["']?([^"';\n]+)["']?/i.exec(disposition);
    const filename = match?.[1]?.trim();
    const blob = await response.blob();
    return { blob, filename };
  }
}

export const api = new ApiClient();

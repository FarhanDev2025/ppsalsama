import React from 'react';
import { AlertTriangle, RefreshCw, LogOut } from 'lucide-react';

interface ErrorBoundaryProps {
  children: React.ReactNode;
  fallbackTitle?: string;
}

interface ErrorBoundaryState {
  hasError: boolean;
  error: Error | null;
  errorInfo: React.ErrorInfo | null;
}

export class ErrorBoundary extends React.Component<ErrorBoundaryProps, ErrorBoundaryState> {
  constructor(props: ErrorBoundaryProps) {
    super(props);
    this.state = {
      hasError: false,
      error: null,
      errorInfo: null,
    };
  }

  static getDerivedStateFromError(error: Error): Partial<ErrorBoundaryState> {
    return {
      hasError: true,
      error,
    };
  }

  componentDidCatch(error: Error, errorInfo: React.ErrorInfo): void {
    console.error('Terjadi error runtime React (ditangkap ErrorBoundary):', error, errorInfo);
    this.setState({ errorInfo });
  }

  private handleReload = (): void => {
    window.location.reload();
  };

  private handleResetAndReload = (): void => {
    try {
      localStorage.removeItem('access_token');
      localStorage.removeItem('refresh_token');
      localStorage.removeItem('user_profile');
    } catch {
      // Abaikan jika storage dibatasi browser
    }
    window.location.reload();
  };

  private handleRetryRender = (): void => {
    this.setState({
      hasError: false,
      error: null,
      errorInfo: null,
    });
  };

  render(): React.ReactNode {
    if (!this.state.hasError) {
      return this.props.children;
    }

    const message = this.state.error?.message || 'Terjadi kesalahan saat merender antarmuka halaman.';

    return (
      <div
        role="alert"
        style={{
          minHeight: '100vh',
          width: '100%',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          padding: '24px',
          backgroundColor: 'var(--bg-app, #f4f7f5)',
        }}
      >
        <div
          className="card"
          style={{
            maxWidth: '580px',
            width: '100%',
            padding: '32px',
            backgroundColor: '#ffffff',
            borderRadius: '20px',
            border: '1px solid #fecaca',
            boxShadow: '0 20px 40px -12px rgba(15, 23, 42, 0.14)',
            textAlign: 'center',
          }}
        >
          <div
            style={{
              width: '64px',
              height: '64px',
              borderRadius: '50%',
              backgroundColor: '#fef2f2',
              border: '1px solid #fecaca',
              color: '#dc2626',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              margin: '0 auto 18px',
            }}
          >
            <AlertTriangle size={32} />
          </div>

          <h2 style={{ fontSize: '1.35rem', fontWeight: 800, color: '#0f172a', margin: '0 0 8px' }}>
            {this.props.fallbackTitle || 'Terjadi Kendala Saat Memuat Halaman'}
          </h2>
          <p style={{ fontSize: '0.90rem', color: '#475569', lineHeight: 1.6, margin: '0 0 18px' }}>
            Sistem mencegah layar putih agar data tetap aman. Anda dapat mencoba memuat ulang halaman atau mengatur ulang sesi login.
          </p>

          <div
            style={{
              textAlign: 'left',
              backgroundColor: '#f8fafc',
              border: '1px solid #e2e8f0',
              borderRadius: '12px',
              padding: '12px 14px',
              marginBottom: '22px',
              fontFamily: 'monospace',
              fontSize: '0.78rem',
              color: '#991b1b',
              wordBreak: 'break-word',
            }}
          >
            {message}
          </div>

          <div style={{ display: 'flex', gap: '10px', justifyContent: 'center', flexWrap: 'wrap' }}>
            <button
              type="button"
              onClick={this.handleRetryRender}
              className="btn btn-secondary"
              style={{ fontWeight: 700 }}
            >
              Coba Lagi
            </button>
            <button
              type="button"
              onClick={this.handleReload}
              className="btn btn-primary"
              style={{ fontWeight: 700 }}
            >
              <RefreshCw size={16} />
              <span>Muat Ulang Halaman</span>
            </button>
            <button
              type="button"
              onClick={this.handleResetAndReload}
              className="btn btn-danger"
              style={{ fontWeight: 700 }}
            >
              <LogOut size={16} />
              <span>Reset Sesi &amp; Login</span>
            </button>
          </div>
        </div>
      </div>
    );
  }
}


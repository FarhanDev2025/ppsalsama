import React, { useState, useEffect, useRef } from 'react';
import { WifiOff, RefreshCw, X, CheckCircle2 } from 'lucide-react';
import { onNetworkError, api, type NetworkErrorInfo } from '../../services/api';

export const NetworkErrorBanner: React.FC = () => {
  const [visible, setVisible] = useState<boolean>(false);
  const [retrying, setRetrying] = useState<boolean>(false);
  const [recovered, setRecovered] = useState<boolean>(false);
  const [errorDetails, setErrorDetails] = useState<NetworkErrorInfo | null>(null);
  const hideTimeoutRef = useRef<any>(null);

  const triggerError = (info: NetworkErrorInfo) => {
    setErrorDetails(info);
    setRecovered(false);
    setVisible(true);

    if (hideTimeoutRef.current) {
      clearTimeout(hideTimeoutRef.current);
    }

    // Auto-dismiss after 9 seconds, but can be manually dismissed or retried
    hideTimeoutRef.current = setTimeout(() => {
      setVisible(false);
    }, 9000);
  };

  useEffect(() => {
    // 1. Subscribe to api.ts callback
    const unsubscribe = onNetworkError((info) => {
      triggerError(info);
    });

    // 2. Also listen for DOM custom event
    const handleDomEvent = (e: Event) => {
      const customEvent = e as CustomEvent<NetworkErrorInfo>;
      if (customEvent.detail) {
        triggerError(customEvent.detail);
      }
    };
    window.addEventListener('network-error', handleDomEvent);

    return () => {
      unsubscribe();
      window.removeEventListener('network-error', handleDomEvent);
      if (hideTimeoutRef.current) clearTimeout(hideTimeoutRef.current);
    };
  }, []);

  const handleRetry = async () => {
    setRetrying(true);
    try {
      const isHealthy = await api.checkHealth();
      if (isHealthy) {
        setRecovered(true);
        setTimeout(() => {
          setVisible(false);
          setRecovered(false);
        }, 2500);
      } else {
        // Still down
        if (hideTimeoutRef.current) clearTimeout(hideTimeoutRef.current);
        hideTimeoutRef.current = setTimeout(() => setVisible(false), 6000);
      }
    } catch {
      // Still failed
    } finally {
      setRetrying(false);
    }
  };

  if (!visible) return null;

  return (
    <div
      role="alert"
      aria-live="assertive"
      style={{
        position: 'fixed',
        top: '20px',
        left: '50%',
        transform: 'translateX(-50%)',
        zIndex: 999999,
        width: '92%',
        maxWidth: '560px',
        animation: 'slideDown 0.3s cubic-bezier(0.16, 1, 0.3, 1)',
      }}
    >
      <div
        style={{
          borderRadius: '16px',
          padding: '14px 18px',
          background: recovered
            ? 'linear-gradient(135deg, #065f46 0%, #059669 100%)'
            : 'linear-gradient(135deg, #7f1d1d 0%, #b91c1c 50%, #dc2626 100%)',
          color: '#ffffff',
          boxShadow: recovered
            ? '0 12px 30px -4px rgba(5, 150, 105, 0.5), 0 4px 12px rgba(0, 0, 0, 0.15)'
            : '0 14px 35px -4px rgba(220, 38, 38, 0.55), 0 6px 16px rgba(0, 0, 0, 0.25)',
          border: recovered
            ? '1px solid rgba(110, 231, 183, 0.5)'
            : '1px solid rgba(254, 202, 202, 0.45)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '14px',
          backdropFilter: 'blur(12px)',
        }}
      >
        {/* Left: Icon & Exact Warning Text */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flex: 1, minWidth: 0 }}>
          <div
            style={{
              width: '42px',
              height: '42px',
              borderRadius: '12px',
              backgroundColor: recovered ? 'rgba(255, 255, 255, 0.20)' : 'rgba(0, 0, 0, 0.25)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
              boxShadow: 'inset 0 0 8px rgba(0,0,0,0.2)',
            }}
          >
            {recovered ? (
              <CheckCircle2 size={24} color="#6ee7b7" />
            ) : (
              <WifiOff size={22} color="#fecaca" />
            )}
          </div>

          <div style={{ minWidth: 0 }}>
            <div
              style={{
                fontSize: '0.96rem',
                fontWeight: 800,
                letterSpacing: '-0.01em',
                lineHeight: 1.25,
                color: '#ffffff',
              }}
            >
              {recovered ? 'Koneksi ke Server Backend Pulih' : 'Gagal terhubung ke server backend'}
            </div>
            <div
              style={{
                fontSize: '0.78rem',
                color: recovered ? '#d1fae5' : '#fee2e2',
                marginTop: '3px',
                lineHeight: 1.35,
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
              }}
            >
              {recovered
                ? 'Layanan API FastAPI telah merespons normal.'
                : errorDetails?.endpoint
                ? `Koneksi terputus saat mengakses [${errorDetails.endpoint}]. Pastikan FastAPI aktif di port 8000.`
                : 'Server menolak koneksi atau timeout. Pastikan backend FastAPI aktif.'}
            </div>
          </div>
        </div>

        {/* Right: Actions */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexShrink: 0 }}>
          {!recovered && (
            <button
              onClick={handleRetry}
              disabled={retrying}
              style={{
                backgroundColor: 'rgba(255, 255, 255, 0.2)',
                border: '1px solid rgba(255, 255, 255, 0.35)',
                color: '#ffffff',
                padding: '7px 12px',
                borderRadius: '8px',
                fontSize: '0.78rem',
                fontWeight: 700,
                cursor: retrying ? 'not-allowed' : 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
                transition: 'background 0.2s',
              }}
              title="Coba hubungkan kembali ke backend"
            >
              <RefreshCw size={13} className={retrying ? 'animate-spin' : ''} />
              <span>{retrying ? 'Memeriksa...' : 'Coba Lagi'}</span>
            </button>
          )}

          <button
            onClick={() => setVisible(false)}
            style={{
              backgroundColor: 'transparent',
              border: 'none',
              color: 'rgba(255, 255, 255, 0.8)',
              padding: '6px',
              borderRadius: '6px',
              cursor: 'pointer',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
            title="Tutup pemberitahuan"
          >
            <X size={18} />
          </button>
        </div>
      </div>
    </div>
  );
};

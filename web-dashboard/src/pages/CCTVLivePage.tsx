import React, { useState, useEffect, useCallback } from 'react';
import {
  Play,
  Pause,
  RefreshCw,
  Video,
  VideoOff,
  Clock,
  ShieldCheck,
  Activity,
  Sliders,
  CheckCircle2,
  Copy,
  AlertTriangle,
  Power,
  Loader2,
} from 'lucide-react';
import { api, getApiBaseUrl } from '../services/api';
import { useAuth } from '../context/AuthContext';
import type { KameraCCTV, ApiResponse, PresensiRecord } from '../types';

const formatWaktuDeteksi = (rawWaktu?: string | null, rawTanggal?: string | null): string => {
  const candidate = (rawWaktu || '').trim() || (rawTanggal || '').trim();
  if (!candidate) return '-';

  const parsed = new Date(candidate);
  if (Number.isNaN(parsed.getTime())) {
    return candidate;
  }

  try {
    const parts = new Intl.DateTimeFormat('id-ID', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hour12: false,
    }).formatToParts(parsed);

    const getPart = (type: Intl.DateTimeFormatPartTypes) =>
      parts.find((p) => p.type === type)?.value || '';
    const day = getPart('day');
    const month = getPart('month');
    const year = getPart('year');
    const hour = getPart('hour');
    const minute = getPart('minute');
    const second = getPart('second');

    if (day && month && year && hour && minute && second) {
      return `${day} ${month} ${year}, ${hour}:${minute}:${second}`;
    }
  } catch (_) {}

  return parsed.toLocaleString('id-ID');
};

const isProxyRequiredCamera = (streamUrl?: string): boolean => {
  const url = (streamUrl || '').trim().toLowerCase();
  if (!url) return true;
  if (url.startsWith('rtsp://') || url === '0' || /^\d+$/.test(url)) return true;
  // Stream internal CV Lab (port 8765) wajib lewat proxy backend 8000 agar bebas 403 cross-origin
  return url.includes(':8765') || url.includes('127.0.0.1') || url.includes('localhost');
};

export const CCTVLivePage: React.FC = () => {
  const { user } = useAuth();
  const isAdmin = String(user?.role || (user as any)?.role_nama || '').toLowerCase() === 'admin';

  // 1. Data state (Strictly initialized to empty arrays, NO dummy data)
  const [kameras, setKameras] = useState<KameraCCTV[]>([]);
  const [selectedKamera, setSelectedKamera] = useState<KameraCCTV | null>(null);
  const [detectionLogs, setDetectionLogs] = useState<PresensiRecord[]>([]);

  // 2. Control and status states
  const [loading, setLoading] = useState<boolean>(true);
  const [logsLoading, setLogsLoading] = useState<boolean>(false);
  const [isBackendConnected, setIsBackendConnected] = useState<boolean>(true);
  const [isPlaying, setIsPlaying] = useState<boolean>(false);
  const [streamUrl, setStreamUrl] = useState<string>('');
  const [skipFrames, setSkipFrames] = useState<number>(2);
  const [confThreshold, setConfThreshold] = useState<number>(0.50);
  const [streamError, setStreamError] = useState<boolean>(false);
  const [useProxy, setUseProxy] = useState<boolean>(true);
  const [streamKey, setStreamKey] = useState<number>(Date.now());
  const [cvLabReachable, setCvLabReachable] = useState<boolean>(false);
  const [cvLabRunning, setCvLabRunning] = useState<boolean>(false);
  const [cvLabState, setCvLabState] = useState<string>('unknown');
  const [cvLabMode, setCvLabMode] = useState<'lab_active' | 'monitoring'>('lab_active');
  const [scheduleStatus, setScheduleStatus] = useState<{
    strict_schedule_attendance: boolean;
    active_schedules_count: number;
    wib_now?: string;
    hari?: string;
    active_schedules: Array<{
      jadwal_id: number;
      kelas_nama: string;
      guru_nama: string;
      mata_pelajaran_nama: string;
      jam_mulai: string;
      jam_selesai: string;
      ruangan: string;
    }>;
  } | null>(null);
  const [heldRecognitionLogs, setHeldRecognitionLogs] = useState<Array<{
    id: number;
    santri_nama: string;
    reason?: string | null;
    event_type?: string;
    created_at?: string;
  }>>([]);
  const [cvActionBusy, setCvActionBusy] = useState<boolean>(false);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'info' | 'error'; message: string } | null>(null);

  const showToast = useCallback((type: 'success' | 'info' | 'error', message: string) => {
    setFeedback({ type, message });
  }, []);

  useEffect(() => {
    if (!feedback) return;
    const timer = setTimeout(() => setFeedback(null), 3500);
    return () => clearTimeout(timer);
  }, [feedback]);

  // Fetch detection logs & academic schedule status standalone
  const fetchDetectionLogs = useCallback(async (manual = false) => {
    setLogsLoading(true);
    try {
      const [logRes, recRes, liveStatusRes] = await Promise.all([
        api.get<ApiResponse<PresensiRecord[]>>('/presensi-santri/?per_page=15'),
        api.get<any>('/presensi-santri/recognition-events?per_page=10&is_matched=true').catch(() => null),
        api.get<any>('/kamera/live-status').catch(() => null),
      ]);
      if (logRes && logRes.data && Array.isArray(logRes.data)) {
        setDetectionLogs(logRes.data);
      } else {
        setDetectionLogs([]);
      }
      if (recRes && Array.isArray(recRes.data)) {
        setHeldRecognitionLogs(
          recRes.data.filter((item: any) => String(item?.event_type || '').startsWith('rejected_')).slice(0, 5)
        );
      }
      if (liveStatusRes && liveStatusRes.schedule_status) {
        setScheduleStatus(liveStatusRes.schedule_status);
      }
      if (manual) {
        showToast('success', 'Log deteksi presensi berhasil disegarkan.');
      }
    } catch (err) {
      if (manual) {
        showToast('error', 'Gagal memuat ulang log deteksi dari backend.');
      }
    } finally {
      setLogsLoading(false);
    }
  }, [showToast]);

  // Fetch real data from Backend API
  const fetchCCTVData = useCallback(async (manual = false) => {
    setLoading(true);
    try {
      // 1. Fetch real cameras from API
      const camRes = await api.get<any>('/kamera/?per_page=50');
      let camList: KameraCCTV[] = [];
      if (Array.isArray(camRes)) {
        camList = camRes;
      } else if (camRes && Array.isArray(camRes.data)) {
        camList = camRes.data;
      }

      const cvLive = camRes?.cv_lab_live;
      if (cvLive && typeof cvLive === 'object') {
        setCvLabReachable(Boolean(cvLive.reachable));
        setCvLabRunning(Boolean(cvLive.running));
        setCvLabState(String(cvLive.state || 'unknown'));
        if (cvLive.mode === 'monitoring' || cvLive.mode === 'lab_active') {
          setCvLabMode(cvLive.mode);
        }
      } else if (isAdmin) {
        try {
          const st = await api.get<any>('/kamera/cv-lab/status');
          setCvLabReachable(true);
          setCvLabRunning(Boolean(st?.running));
          setCvLabState(String(st?.state || 'unknown'));
          if (st?.mode === 'monitoring' || st?.mode === 'lab_active') {
            setCvLabMode(st.mode);
          }
        } catch {
          setCvLabReachable(false);
          setCvLabRunning(false);
          setCvLabState('unreachable');
        }
      }

      if (camList.length > 0) {
        setKameras(camList);
        const activeCam =
          (selectedKamera ? camList.find((c) => c.id === selectedKamera.id) : null) ||
          camList.find((c) => c.is_active) ||
          camList[0];
        setSelectedKamera(activeCam);
        setStreamUrl(activeCam.stream_url || '');
        setUseProxy(true);
        const isCamLive =
          isProxyRequiredCamera(activeCam.stream_url) && cvLive
            ? Boolean(cvLive.running)
            : Boolean(activeCam.is_active && activeCam.status !== 'inactive' && activeCam.status !== 'error');
        setIsPlaying(isCamLive);
        setStreamError(false);
        setStreamKey(Date.now());
      } else {
        setKameras([]);
        setSelectedKamera(null);
        setStreamUrl('');
        setIsPlaying(false);
        setStreamError(false);
      }

      // 2. Fetch real detection logs from API
      await fetchDetectionLogs(false);

      setIsBackendConnected(true);
      if (manual) {
        showToast('success', `Koneksi CCTV diperbarui (${camList.length} kamera terdaftar).`);
      }
    } catch (err) {
      console.error('Gagal mengambil data CCTV dari backend:', err);
      setKameras([]);
      setSelectedKamera(null);
      setDetectionLogs([]);
      setStreamUrl('');
      setIsPlaying(false);
      setIsBackendConnected(false);
      if (manual) {
        showToast('error', 'Gagal terhubung ke backend port 8000.');
      }
    } finally {
      setLoading(false);
    }
  }, [fetchDetectionLogs, selectedKamera, showToast]);

  useEffect(() => {
    fetchCCTVData(false);
  }, []);

  // Real-time polling for attendance logs while stream is active
  useEffect(() => {
    if (!isPlaying) return;
    const interval = setInterval(async () => {
      try {
        const logRes = await api.get<ApiResponse<PresensiRecord[]>>('/presensi-santri/?per_page=15');
        if (logRes && logRes.data && Array.isArray(logRes.data)) {
          setDetectionLogs(logRes.data);
        }
      } catch (e) {
        // Ignore transient polling error
      }
    }, 3500);
    return () => clearInterval(interval);
  }, [isPlaying]);

  // Handle camera switch
  const handleSelectCamera = (camId: string) => {
    const cam = kameras.find((c) => String(c.id) === camId);
    if (cam) {
      setSelectedKamera(cam);
      setStreamUrl(cam.stream_url || '');
      setUseProxy(true);
      setIsPlaying(Boolean(cam.is_active));
      setStreamError(false);
      setStreamKey(Date.now());
      showToast('info', `Beralih ke kamera "${cam.nama}".`);
    }
  };

  const handleToggleStream = () => {
    if (!selectedKamera) return;
    const nextPlaying = !isPlaying;
    setIsPlaying(nextPlaying);
    setStreamError(false);
    if (nextPlaying) {
      setUseProxy(true);
      setStreamKey(Date.now());
      showToast('success', `Live stream "${selectedKamera.nama}" dimulai.`);
    } else {
      showToast('info', `Live stream "${selectedKamera.nama}" dijeda.`);
    }
  };

  const handleReconnect = () => {
    setUseProxy(true);
    setStreamError(false);
    setIsPlaying(true);
    setStreamKey(Date.now());
    showToast('info', 'Menghubungkan ulang stream via proxy backend (port 8000)...');
  };

  const handleCopyUrl = async () => {
    if (!streamUrl) return;
    try {
      await navigator.clipboard.writeText(streamUrl);
      showToast('success', 'URL stream berhasil disalin.');
    } catch {
      showToast('info', `URL kamera: ${streamUrl}`);
    }
  };

  const handleToggleCameraPower = async () => {
    if (!isAdmin || cvActionBusy) return;
    setCvActionBusy(true);
    try {
      if (cvLabRunning) {
        const res = await api.post<any>('/kamera/cv-lab/stop', {});
        setCvLabReachable(true);
        setCvLabRunning(false);
        setCvLabState(String(res?.state || 'stopped'));
        setIsPlaying(false);
        setStreamError(false);
        showToast('info', res?.message || 'Kamera CV Lab dimatikan (0 / 1 Online).');
      } else {
        const res = await api.post<any>('/kamera/cv-lab/start', {});
        setCvLabReachable(true);
        setCvLabRunning(Boolean(res?.running ?? true));
        setCvLabState(String(res?.state || 'running'));
        if (res?.mode === 'monitoring' || res?.mode === 'lab_active') {
          setCvLabMode(res.mode);
        }
        setUseProxy(true);
        setStreamError(false);
        setStreamKey(Date.now());
        setIsPlaying(true);
        showToast('success', res?.message || 'Kamera CV Lab dinyalakan (1 / 1 Online).');
      }
      await fetchCCTVData(false);
    } catch (err: any) {
      showToast('error', err?.message || 'Gagal mengendalikan kamera CV Lab (pastikan service 8765 aktif).');
    } finally {
      setCvActionBusy(false);
    }
  };

  const handleSwitchMode = async (nextMode: 'lab_active' | 'monitoring') => {
    if (!isAdmin || cvActionBusy || cvLabMode === nextMode) return;
    setCvActionBusy(true);
    try {
      const res = await api.post<any>('/kamera/cv-lab/mode', { mode: nextMode });
      const resolvedMode = res?.mode === 'monitoring' ? 'monitoring' : 'lab_active';
      setCvLabReachable(true);
      setCvLabMode(resolvedMode);
      showToast(
        'success',
        res?.message || `Mode kamera diubah ke ${resolvedMode === 'lab_active' ? 'Lab Aktif' : 'Monitoring'}.`
      );
    } catch (err: any) {
      showToast('error', err?.message || 'Gagal mengubah mode kamera CV Lab.');
    } finally {
      setCvActionBusy(false);
    }
  };

  const forceProxy = selectedKamera ? isProxyRequiredCamera(selectedKamera.stream_url) : true;

  const getActiveStreamUrl = () => {
    if (!selectedKamera) return '';
    if (useProxy || forceProxy || !isAdmin) {
      const token = localStorage.getItem('access_token') || '';
      const tokenParam = token ? `&token=${encodeURIComponent(token)}` : '';
      return `${getApiBaseUrl()}/kamera/${selectedKamera.id}/live-feed?skip_frames=${skipFrames}&conf=${confThreshold}${tokenParam}&t=${streamKey}`;
    }
    return selectedKamera.stream_url;
  };

  const isCvLabCamera = (selectedKamera?.stream_url || '').includes('8765');

  return (
    <div
      className="animate-fade-in"
      style={{ display: 'flex', flexDirection: 'column', gap: '24px', paddingBottom: '96px' }}
    >
      {/* Toast Feedback */}
      {feedback && (
        <div
          style={{
            position: 'fixed',
            top: '20px',
            right: '24px',
            zIndex: 9999,
            padding: '12px 18px',
            borderRadius: 'var(--radius-md)',
            backgroundColor:
              feedback.type === 'success'
                ? 'var(--emerald-800)'
                : feedback.type === 'error'
                  ? '#b91c1c'
                  : '#0f172a',
            color: '#ffffff',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
            fontSize: '0.86rem',
            fontWeight: 700,
            boxShadow: 'var(--shadow-lg)',
          }}
        >
          {feedback.type === 'success' ? (
            <CheckCircle2 size={16} />
          ) : feedback.type === 'error' ? (
            <AlertTriangle size={16} />
          ) : (
            <Activity size={16} />
          )}
          <span>{feedback.message}</span>
        </div>
      )}

      {/* Header Panel */}
      <div
        className="card"
        style={{
          padding: '24px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '16px',
        }}
      >
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
            <span
              style={{
                width: '36px',
                height: '36px',
                borderRadius: 'var(--radius-md)',
                backgroundColor: 'var(--emerald-100)',
                color: 'var(--emerald-700)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Video size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Live Monitoring AI CCTV Presensi
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            Streaming inferensi YOLOv8n-face, tracking Deep SORT (Spatial-Temporal), dan pengenalan wajah ArcFace real-time
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
          {/* Admin Hardware Camera Controls (CV Lab via Proxy Backend 8000) */}
          {isAdmin && (
            <>
              <span
                className={`badge ${cvLabMode === 'lab_active' ? 'badge-emerald' : 'badge-gold'}`}
                style={{ fontSize: '0.74rem', padding: '6px 10px' }}
                title={`Status CV Lab: ${cvLabState} | Mode: ${cvLabMode}`}
              >
                {cvLabMode === 'lab_active' ? 'LAB AKTIF' : 'MONITORING'}
              </span>

              <button
                type="button"
                onClick={handleToggleCameraPower}
                disabled={cvActionBusy}
                className={`btn btn-sm ${cvLabRunning ? 'btn-danger' : 'btn-primary'}`}
                style={{ padding: '8px 14px', fontSize: '0.80rem', display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                title={cvLabRunning ? 'Matikan kamera CV Lab (port 8765)' : 'Nyalakan kamera CV Lab (port 8765)'}
              >
                {cvActionBusy ? <Loader2 size={15} className="animate-spin" /> : <Power size={15} />}
                <span>{cvLabRunning ? 'Matikan Kamera' : 'Nyalakan Kamera'}</span>
              </button>

              <button
                type="button"
                onClick={() => handleSwitchMode(cvLabMode === 'lab_active' ? 'monitoring' : 'lab_active')}
                disabled={cvActionBusy || !cvLabReachable}
                className="btn btn-sm btn-secondary"
                style={{
                  padding: '8px 12px',
                  fontSize: '0.78rem',
                  opacity: !cvLabReachable ? 0.6 : 1,
                  cursor: !cvLabReachable ? 'not-allowed' : 'pointer',
                }}
                title={
                  cvLabMode === 'lab_active'
                    ? 'Pindah ke Mode Monitoring (preview saja tanpa AI)'
                    : 'Pindah ke Mode Lab Aktif (deteksi YOLOv8 + Deep SORT + ArcFace)'
                }
              >
                {cvLabMode === 'lab_active' ? 'Pindah ke Mode Monitoring' : 'Pindah ke Mode Lab Aktif'}
              </button>
            </>
          )}

          {/* Camera Selector Dropdown */}
          {kameras.length > 0 && (
            <select
              value={selectedKamera ? String(selectedKamera.id) : ''}
              onChange={(e) => handleSelectCamera(e.target.value)}
              className="form-select"
              style={{ minWidth: '200px', maxWidth: '260px', fontSize: '0.84rem', fontWeight: 600 }}
              aria-label="Pilih Kamera CCTV"
            >
              {kameras.map((k) => {
                const reason = (k as any).access_reason;
                return (
                  <option key={k.id} value={k.id}>
                    {k.nama} ({k.lokasi || 'Kamera'}){!isAdmin && reason ? ` — ${reason}` : ''}
                  </option>
                );
              })}
            </select>
          )}

          {/* AI Inference Stream / Proxy Mode Control (Admin Only) */}
          {isAdmin && selectedKamera && (
            <button
              type="button"
              onClick={() => {
                if (forceProxy) {
                  handleReconnect();
                  return;
                }
                const nextProxy = !useProxy;
                setUseProxy(nextProxy);
                setStreamError(false);
                setStreamKey(Date.now());
                showToast(
                  'info',
                  nextProxy
                    ? 'Beralih ke Proxy Backend (Port 8000).'
                    : 'Beralih ke URL kamera langsung.'
                );
              }}
              className={`btn btn-sm ${useProxy || forceProxy ? 'btn-gold' : 'btn-secondary'}`}
              style={{ fontSize: '0.78rem', padding: '8px 12px' }}
              title={
                forceProxy
                  ? 'Kamera ini dialirkan aman melalui Proxy Backend port 8000'
                  : 'Beralih antara Proxy Backend 8000 atau Stream Langsung'
              }
            >
              {useProxy || forceProxy ? '⚡ Proxy AI Backend (8000): AKTIF' : '🌐 Stream Langsung'}
            </button>
          )}

          <button
            type="button"
            onClick={handleToggleStream}
            disabled={!selectedKamera}
            className={`btn ${isPlaying ? 'btn-primary' : 'btn-gold'}`}
            style={{ opacity: !selectedKamera ? 0.6 : 1, cursor: !selectedKamera ? 'not-allowed' : 'pointer' }}
          >
            {isPlaying ? <Pause size={18} /> : <Play size={18} />}
            <span>{isPlaying ? 'Jeda Stream' : 'Mulai Stream'}</span>
          </button>

          <button
            type="button"
            onClick={() => fetchCCTVData(true)}
            disabled={loading}
            style={{
              padding: '10px',
              borderRadius: 'var(--radius-md)',
              border: '1px solid var(--border-subtle)',
              backgroundColor: 'var(--bg-app)',
              cursor: loading ? 'not-allowed' : 'pointer',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
            title="Muat Ulang Koneksi CCTV"
          >
            <RefreshCw size={18} color="var(--text-secondary)" className={loading ? 'animate-spin' : ''} />
          </button>
        </div>
      </div>

      {/* Friendly Empty Camera Banner for Guru */}
      {!loading && !isAdmin && kameras.length === 0 && (
        <div
          className="card"
          style={{
            padding: '16px 20px',
            backgroundColor: '#f8fafc',
            border: '1px solid var(--border-subtle)',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            color: 'var(--text-secondary)',
          }}
        >
          <VideoOff size={20} color="var(--text-muted)" />
          <span style={{ fontSize: '0.88rem', fontWeight: 600 }}>
            Saat ini tidak ada jadwal mengajar aktif atau kelas binaan dengan kamera yang tersedia.
          </span>
        </div>
      )}

      {/* Academic Schedule Validation Banner */}
      {scheduleStatus?.strict_schedule_attendance && (
        <div
          className="card"
          style={{
            padding: '14px 20px',
            backgroundColor: scheduleStatus.active_schedules_count > 0 ? '#f0fdf4' : '#fffbeb',
            border:
              scheduleStatus.active_schedules_count > 0
                ? '1px solid #bbf7d0'
                : '1px solid #fde68a',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flex: 1, minWidth: '240px' }}>
            <div
              style={{
                width: '36px',
                height: '36px',
                borderRadius: 'var(--radius-md)',
                backgroundColor:
                  scheduleStatus.active_schedules_count > 0 ? '#dcfce7' : '#fef3c7',
                color: scheduleStatus.active_schedules_count > 0 ? '#15803d' : '#b45309',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                flexShrink: 0,
              }}
            >
              {scheduleStatus.active_schedules_count > 0 ? (
                <CheckCircle2 size={18} />
              ) : (
                <AlertTriangle size={18} />
              )}
            </div>
            <div>
              <div
                style={{
                  fontSize: '0.88rem',
                  fontWeight: 800,
                  color: scheduleStatus.active_schedules_count > 0 ? '#166534' : '#92400e',
                }}
              >
                {scheduleStatus.active_schedules_count > 0
                  ? `Validasi Jadwal Aktif (${scheduleStatus.active_schedules_count} Sesi Pembelajaran Berlangsung)`
                  : 'Belum Ada Jadwal Pembelajaran Aktif Saat Ini (WIB)'}
              </div>
              <div
                style={{
                  fontSize: '0.78rem',
                  color: scheduleStatus.active_schedules_count > 0 ? '#15803d' : '#a16207',
                  marginTop: '2px',
                }}
              >
                {scheduleStatus.active_schedules_count > 0
                  ? scheduleStatus.active_schedules
                      .map(
                        (s) =>
                          `${s.kelas_nama}: ${s.mata_pelajaran_nama} • ${s.guru_nama} (${s.jam_mulai}–${s.jam_selesai})`
                      )
                      .join(' | ')
                  : 'Kamera AI tetap mendeteksi & menampilkan wajah di live feed, namun pencatatan AbsensiSantri ditahan sampai santri memiliki kelas, guru, mata pelajaran, dan jadwal aktif.'}
              </div>
            </div>
          </div>
          {scheduleStatus.hari && (
            <span
              className={`badge ${scheduleStatus.active_schedules_count > 0 ? 'badge-emerald' : 'badge-gold'}`}
              style={{ fontSize: '0.74rem' }}
            >
              {scheduleStatus.hari.toUpperCase()} WIB
            </span>
          )}
        </div>
      )}

      {/* Main Video Stream Container & Controls */}
      <div className="cctv-main-grid">
        {/* Video Canvas / Player Area */}
        <div
          style={{
            backgroundColor: '#020617',
            borderRadius: 'var(--radius-xl)',
            overflow: 'hidden',
            border: isPlaying ? '2px solid rgba(16, 185, 129, 0.40)' : '2px solid rgba(100, 116, 139, 0.30)',
            position: 'relative',
            height: '500px',
            display: 'flex',
            flexDirection: 'column',
            boxShadow: 'var(--shadow-lg)',
          }}
        >
          {isPlaying && selectedKamera ? (
            <>
              {/* Top Video Header Bar (Di Luar Area Frame Video agar Tidak Menumpuk Label Wajah) */}
              <div
                style={{
                  backgroundColor: '#0f172a',
                  borderBottom: '1px solid rgba(255, 255, 255, 0.10)',
                  padding: '10px 16px',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  flexWrap: 'wrap',
                  gap: '8px',
                  flexShrink: 0,
                }}
              >
                <div
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '8px',
                    backgroundColor: 'rgba(0, 0, 0, 0.45)',
                    padding: '5px 12px',
                    borderRadius: 'var(--radius-full)',
                    border: '1px solid rgba(255, 255, 255, 0.14)',
                  }}
                >
                  <span
                    style={{
                      width: '9px',
                      height: '9px',
                      borderRadius: '50%',
                      backgroundColor: '#ef4444',
                      animation: 'pulseGlow 2s infinite',
                    }}
                  />
                  <span style={{ color: '#ffffff', fontWeight: 800, fontSize: '0.76rem', letterSpacing: '0.04em' }}>
                    LIVE • {String(selectedKamera?.nama || 'KAMERA').toUpperCase()}
                  </span>
                </div>

                <div
                  style={{
                    backgroundColor: 'rgba(6, 78, 59, 0.85)',
                    color: '#34d399',
                    padding: '5px 12px',
                    borderRadius: 'var(--radius-md)',
                    fontWeight: 700,
                    fontSize: '0.76rem',
                    border: '1px solid rgba(52, 211, 153, 0.40)',
                  }}
                >
                  {selectedKamera.fps ? `${selectedKamera.fps} FPS` : 'Inferensi Aktif'} • {selectedKamera.lokasi}
                </div>
              </div>

              {/* Video Frame Wrapper */}
              <div
                style={{
                  position: 'relative',
                  flex: 1,
                  minHeight: 0,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  backgroundColor: '#020617',
                }}
              >
              {/* Real Stream Image Feed */}
              {getActiveStreamUrl() ? (
                <>
                  <img
                    key={streamKey}
                    src={getActiveStreamUrl()}
                    alt={selectedKamera.nama}
                    style={{
                      width: '100%',
                      height: '100%',
                      objectFit: 'contain',
                      display: streamError ? 'none' : 'block',
                    }}
                    onLoad={() => setStreamError(false)}
                    onError={() => {
                      setStreamError(true);
                    }}
                  />

                  {streamError && (
                    <div
                      style={{
                        display: 'flex',
                        flexDirection: 'column',
                        alignItems: 'center',
                        justifyContent: 'center',
                        textAlign: 'center',
                        padding: '24px',
                        maxWidth: '520px',
                        color: '#ffffff',
                        zIndex: 5,
                      }}
                    >
                      <VideoOff size={44} color="#f87171" style={{ marginBottom: '12px' }} />
                      <div style={{ fontWeight: 800, fontSize: '1.1rem', marginBottom: '8px' }}>
                        Tidak Dapat Memuat Video Stream Kamera
                      </div>
                      <div
                        style={{
                          fontFamily: 'monospace',
                          fontSize: '0.78rem',
                          background: 'rgba(0,0,0,0.5)',
                          padding: '6px 12px',
                          borderRadius: '6px',
                          border: '1px solid rgba(255,255,255,0.15)',
                          marginBottom: '12px',
                          wordBreak: 'break-all',
                        }}
                      >
                        {getActiveStreamUrl()}
                      </div>
                      <p
                        style={{
                          fontSize: '0.80rem',
                          color: 'rgba(255, 255, 255, 0.78)',
                          lineHeight: 1.5,
                          marginBottom: '16px',
                        }}
                      >
                        {isCvLabCamera
                          ? 'Pastikan CV Lab (port 8765) sedang menyalakan kamera dalam mode aktif dan Backend FastAPI (port 8000) berjalan agar proxy /live-feed dapat mengalir.'
                          : 'Pastikan server kamera (IP Webcam, DroidCam, atau kamera RTSP) sudah aktif dan dapat dijangkau oleh Backend port 8000.'}
                      </p>
                      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', justifyContent: 'center' }}>
                        <button
                          type="button"
                          onClick={handleReconnect}
                          className="btn btn-sm btn-gold"
                          style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                        >
                          <RefreshCw size={14} /> Hubungkan Ulang
                        </button>
                        <button
                          type="button"
                          onClick={() => fetchCCTVData(true)}
                          className="btn btn-sm btn-secondary"
                        >
                          Muat Ulang via Proxy Backend
                        </button>
                      </div>
                    </div>
                  )}
                </>
              ) : (
                <div style={{ textAlign: 'center', color: '#ffffff' }}>
                  <Activity size={40} color="var(--emerald-400)" style={{ margin: '0 auto 8px' }} />
                  <div style={{ fontWeight: 700 }}>Stream Tidak Ditemukan: {selectedKamera.nama}</div>
                  <div style={{ fontSize: '0.78rem', color: 'rgba(255,255,255,0.6)', marginTop: '4px' }}>
                    {selectedKamera.stream_url}
                  </div>
                </div>
              )}

              {/* Bottom HUD Toast */}
              <div
                style={{
                  position: 'absolute',
                  bottom: '16px',
                  left: '20px',
                  right: '20px',
                  backgroundColor: 'rgba(13, 92, 58, 0.85)',
                  border: '1px solid rgba(245, 158, 11, 0.40)',
                  borderRadius: 'var(--radius-md)',
                  padding: '10px 16px',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  flexWrap: 'wrap',
                  gap: '8px',
                  color: '#ffffff',
                  backdropFilter: 'blur(10px)',
                  zIndex: 10,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '0.82rem' }}>
                  <ShieldCheck size={18} color="var(--gold-400)" />
                  <span>YOLOv8n-face + Deep SORT • Skip-Frames: 1:{skipFrames}</span>
                </div>
                <span style={{ fontSize: '0.75rem', color: 'var(--gold-300)', fontWeight: 700 }}>
                  ArcFace 512-d CPU
                </span>
              </div>
              </div>
            </>
          ) : (
            /* Visual Empty State: 'Menunggu koneksi kamera CCTV...' */
            <div
              style={{
                flex: 1,
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                justifyContent: 'center',
                gap: '16px',
                padding: '40px 24px',
                textAlign: 'center',
                color: 'rgba(255, 255, 255, 0.75)',
              }}
            >
              <div
                style={{
                  width: '68px',
                  height: '68px',
                  borderRadius: '50%',
                  backgroundColor: 'rgba(239, 68, 68, 0.15)',
                  border: '1px solid rgba(239, 68, 68, 0.35)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: '#f87171',
                }}
              >
                <VideoOff size={32} />
              </div>

              <div>
                <div
                  style={{
                    color: '#ffffff',
                    fontWeight: 800,
                    fontSize: '1.25rem',
                    letterSpacing: '-0.01em',
                    marginBottom: '6px',
                  }}
                >
                  {cvLabReachable && !cvLabRunning
                    ? 'Kamera Nonaktif'
                    : 'Menunggu koneksi kamera CCTV...'}
                </div>
                <p
                  style={{
                    fontSize: '0.84rem',
                    color: 'rgba(255, 255, 255, 0.55)',
                    maxWidth: '420px',
                    margin: '0 auto',
                    lineHeight: 1.5,
                  }}
                >
                  {!isBackendConnected
                    ? 'Server backend tidak dapat dijangkau. Pastikan FastAPI aktif dan port terhubung.'
                    : cvLabReachable && !cvLabRunning
                      ? 'Kamera CV Lab saat ini dimatikan (0 / 1 Online). Klik "Nyalakan Kamera" untuk memulai preview & AI.'
                      : kameras.length === 0
                        ? 'Belum ada kamera CCTV yang terdaftar pada sistem. Tambahkan konfigurasi IP kamera di menu Pengaturan Kamera.'
                        : 'Stream kamera saat ini dijeda atau offline. Klik "Mulai Stream" atau "Nyalakan Kamera".'}
                </p>
              </div>

              <div style={{ display: 'flex', gap: '10px', marginTop: '8px', flexWrap: 'wrap', justifyContent: 'center' }}>
                {isAdmin && !cvLabRunning && (
                  <button
                    type="button"
                    onClick={handleToggleCameraPower}
                    disabled={cvActionBusy}
                    className="btn btn-primary btn-sm"
                    style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                  >
                    {cvActionBusy ? <Loader2 size={14} className="animate-spin" /> : <Power size={14} />}
                    <span>Nyalakan Kamera</span>
                  </button>
                )}
                <button
                  type="button"
                  onClick={() => fetchCCTVData(true)}
                  className="btn btn-gold btn-sm"
                  style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                >
                  <RefreshCw size={14} />
                  <span>Periksa Koneksi</span>
                </button>
              </div>
            </div>
          )}
        </div>

        {/* Right Side: Stream Configuration Parameters (Admin Only) / Read-Only Info (Guru) */}
        {isAdmin ? (
          <div className="card" style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <div>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
                <Sliders size={18} color="var(--emerald-600)" />
                <h3 style={{ fontSize: '1.05rem', fontWeight: 800, color: 'var(--text-main)' }}>
                  Parameter Engine Kamera
                </h3>
              </div>
              <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)' }}>
                Inferensi real-time hardware lokal melalui proxy backend (port 8000)
              </p>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            <div>
              <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, color: 'var(--text-main)', marginBottom: '6px' }}>
                URL Sumber Kamera (Read-Only):
              </label>
              <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
                <input
                  type="text"
                  value={streamUrl}
                  readOnly
                  placeholder="Menunggu URL dari backend API..."
                  style={{
                    flex: 1,
                    minWidth: 0,
                    padding: '9px 12px',
                    borderRadius: 'var(--radius-md)',
                    border: '1px solid var(--border-subtle)',
                    fontSize: '0.82rem',
                    fontFamily: 'monospace',
                    backgroundColor: '#f8fafc',
                    color: 'var(--text-secondary)',
                  }}
                />
                <button
                  type="button"
                  onClick={handleCopyUrl}
                  disabled={!streamUrl}
                  className="btn btn-secondary btn-sm"
                  title="Salin URL sumber kamera"
                  style={{ flexShrink: 0, padding: '9px 10px' }}
                >
                  <Copy size={14} />
                </button>
              </div>
              <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', display: 'block', marginTop: '4px' }}>
                Diubah melalui menu Konfigurasi Kamera. Stream browser selalu melalui Proxy Backend 8000.
              </span>
            </div>

            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                <span>Rasio Skip-Frame CPU:</span>
                <span style={{ color: 'var(--emerald-700)' }}>
                  1 : {skipFrames} {skipFrames === 1 ? '(Setiap frame, paling responsif)' : '(Seimbang)'}
                </span>
              </div>
              <input
                type="range"
                min="1"
                max="2"
                value={skipFrames}
                onChange={(e) => {
                  setSkipFrames(Number(e.target.value));
                  setStreamKey(Date.now());
                }}
                style={{ width: '100%', accentColor: 'var(--emerald-600)' }}
              />
              <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                Deteksi wajah tiap {skipFrames} frame, gerak di antaranya diprediksi Kalman Filter.
              </span>
            </div>

            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                <span>Ambang Kemiripan ArcFace:</span>
                <span style={{ color: 'var(--gold-600)' }}>{(confThreshold * 100).toFixed(0)}%</span>
              </div>
              <input
                type="range"
                min="0.40"
                max="0.90"
                step="0.05"
                value={confThreshold}
                onChange={(e) => {
                  setConfThreshold(Number(e.target.value));
                  setStreamKey(Date.now());
                }}
                style={{ width: '100%', accentColor: 'var(--gold-500)' }}
              />
            </div>

            <div
              style={{
                marginTop: '6px',
                padding: '14px',
                borderRadius: 'var(--radius-md)',
                backgroundColor: isBackendConnected ? 'var(--emerald-50)' : 'rgba(239, 68, 68, 0.08)',
                border: isBackendConnected ? '1px solid var(--emerald-200)' : '1px solid rgba(239, 68, 68, 0.3)',
                fontSize: '0.78rem',
                color: isBackendConnected ? 'var(--emerald-900)' : '#991b1b',
              }}
            >
              <strong>Status Koneksi CCTV:</strong>{' '}
              {isBackendConnected
                ? `Terhubung ke API (${kameras.length} kamera terdaftar di database).`
                : 'Server backend tidak merespons.'}
            </div>
          </div>
        </div>
        ) : (
          <div className="card" style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '16px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <ShieldCheck size={18} color="var(--emerald-600)" />
              <h3 style={{ fontSize: '1.05rem', fontWeight: 800, color: 'var(--text-main)' }}>
                Mode Pantau Guru (Read-Only)
              </h3>
            </div>
            <p style={{ fontSize: '0.84rem', color: 'var(--text-secondary)', lineHeight: 1.6 }}>
              Anda hanya dapat memantau kamera kelas yang sesuai dengan jadwal mengajar aktif saat ini atau kelas binaan Anda. Pengaturan sumber kamera, mode CV Lab, skip-frame, dan threshold AI dikelola oleh Administrator.
            </p>
            {selectedKamera && (
              <div
                style={{
                  padding: '12px 14px',
                  borderRadius: 'var(--radius-md)',
                  backgroundColor: 'var(--emerald-50)',
                  border: '1px solid var(--emerald-200)',
                  fontSize: '0.82rem',
                  color: 'var(--emerald-900)',
                }}
              >
                <div><strong>Kamera Aktif:</strong> {selectedKamera.nama}</div>
                <div><strong>Alasan Akses:</strong> {(selectedKamera as any).access_reason || 'Kelas Binaan'}</div>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Detection Logs Section */}
      <div className="card" style={{ padding: '24px' }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '12px', marginBottom: '16px' }}>
          <div>
            <h3 style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Log Deteksi Presensi CCTV AI
            </h3>
            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Riwayat pemindaian wajah real-time yang tercatat oleh engine CCTV AI gerbang/masjid
            </p>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <button
              type="button"
              onClick={() => fetchDetectionLogs(true)}
              disabled={logsLoading}
              className="btn btn-secondary btn-sm"
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
              title="Muat ulang log deteksi presensi dari backend"
            >
              <RefreshCw size={14} className={logsLoading ? 'animate-spin' : ''} />
              <span>{logsLoading ? 'Memuat...' : 'Refresh Log'}</span>
            </button>
            <span className="badge badge-emerald">
              <Activity size={14} /> Total: {detectionLogs.length} Log
            </span>
          </div>
        </div>

        {/* Visual Empty State: 'Belum ada log deteksi' */}
        {detectionLogs.length === 0 ? (
          <div
            style={{
              textAlign: 'center',
              padding: '44px 20px',
              backgroundColor: 'var(--bg-app)',
              borderRadius: 'var(--radius-lg)',
              border: '1px dashed var(--border-subtle)',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              gap: '10px',
            }}
          >
            <div
              style={{
                width: '54px',
                height: '54px',
                borderRadius: '50%',
                backgroundColor: 'rgba(13, 92, 58, 0.08)',
                color: 'var(--emerald-700)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Clock size={28} />
            </div>
            <div style={{ fontWeight: 800, fontSize: '1.05rem', color: 'var(--text-main)' }}>
              Belum ada log deteksi
            </div>
            <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary)', maxWidth: '420px' }}>
              Data log deteksi kehadiran santri akan terisi secara otomatis dari respons API setelah wajah teridentifikasi oleh kamera CCTV aktif.
            </div>
          </div>
        ) : (
          <div className="table-responsive">
            <table className="table" style={{ width: '100%', borderCollapse: 'collapse', fontSize: '0.86rem' }}>
              <thead>
                <tr style={{ borderBottom: '2px solid var(--border-subtle)', textAlign: 'left', color: 'var(--text-secondary)' }}>
                  <th style={{ padding: '10px 14px' }}>Waktu Deteksi</th>
                  <th style={{ padding: '10px 14px' }}>Nama Santri</th>
                  <th style={{ padding: '10px 14px' }}>Lokasi CCTV</th>
                  <th style={{ padding: '10px 14px' }}>Tingkat Kemiripan</th>
                  <th style={{ padding: '10px 14px' }}>Status</th>
                </tr>
              </thead>
              <tbody>
                {detectionLogs.map((log) => (
                  <tr key={log.id} style={{ borderBottom: '1px solid var(--border-subtle)' }}>
                    <td style={{ padding: '12px 14px', fontFamily: 'monospace', fontWeight: 600, whiteSpace: 'nowrap' }}>
                      {formatWaktuDeteksi(log.waktu_masuk, log.tanggal)}
                    </td>
                    <td style={{ padding: '12px 14px', fontWeight: 700, color: 'var(--text-main)' }}>
                      {log.santri_nama || (log as any).nama || `Santri #${log.santri_id}`}
                    </td>
                    <td style={{ padding: '12px 14px', color: 'var(--text-secondary)' }}>
                      <div>{log.lokasi_kamera || 'CCTV Area Presensi'}</div>
                      {(log.mata_pelajaran_nama || log.guru_nama) && (
                        <div style={{ fontSize: '0.74rem', color: 'var(--emerald-700)', fontWeight: 600 }}>
                          {log.mata_pelajaran_nama || '-'} {log.guru_nama ? `• ${log.guru_nama}` : ''}
                        </div>
                      )}
                    </td>
                    <td style={{ padding: '12px 14px' }}>
                      <span style={{ color: 'var(--emerald-700)', fontWeight: 700 }}>
                        {log.similarity_score ? `${(log.similarity_score * 100).toFixed(1)}%` : 'ArcFace OK'}
                      </span>
                    </td>
                    <td style={{ padding: '12px 14px' }}>
                      <span className={`badge ${log.status === 'hadir' ? 'badge-emerald' : 'badge-gold'}`}>
                        <CheckCircle2 size={12} />
                        {(log.status || 'hadir').toUpperCase()}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {heldRecognitionLogs.length > 0 && (
          <div
            style={{
              marginTop: '16px',
              padding: '12px 14px',
              borderRadius: 'var(--radius-md)',
              backgroundColor: '#fffbeb',
              border: '1px solid #fde68a',
              fontSize: '0.78rem',
              color: '#92400e',
            }}
          >
            <div style={{ fontWeight: 700, marginBottom: '6px', display: 'flex', alignItems: 'center', gap: '6px' }}>
              <AlertTriangle size={14} />
              <span>Deteksi Wajah Terbaru yang Ditahan (Prasyarat Akademik Belum Terpenuhi):</span>
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '4px' }}>
              {heldRecognitionLogs.map((ev) => (
                <div key={ev.id}>
                  <strong>{ev.santri_nama}</strong>: {ev.reason || 'Jadwal pembelajaran aktif belum tersedia'}{' '}
                  {ev.created_at ? `(${formatWaktuDeteksi(ev.created_at)})` : ''}
                </div>
              ))}
            </div>
          </div>
        )}
      </div>
    </div>
  );
};

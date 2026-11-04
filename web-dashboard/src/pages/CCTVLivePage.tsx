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
} from 'lucide-react';
import { api } from '../services/api';
import type { KameraCCTV, ApiResponse, PresensiRecord } from '../types';

export const CCTVLivePage: React.FC = () => {
  // 1. Data state (Strictly initialized to empty arrays, NO dummy data)
  const [kameras, setKameras] = useState<KameraCCTV[]>([]);
  const [selectedKamera, setSelectedKamera] = useState<KameraCCTV | null>(null);
  const [detectionLogs, setDetectionLogs] = useState<PresensiRecord[]>([]);

  // 2. Control and status states
  const [loading, setLoading] = useState<boolean>(true);
  const [isBackendConnected, setIsBackendConnected] = useState<boolean>(true);
  const [isPlaying, setIsPlaying] = useState<boolean>(false);
  const [streamUrl, setStreamUrl] = useState<string>('');
  const [skipFrames, setSkipFrames] = useState<number>(2);
  const [confThreshold, setConfThreshold] = useState<number>(0.55);

  // Fetch real data from Backend API
  const fetchCCTVData = useCallback(async () => {
    setLoading(true);
    try {
      // 1. Fetch real cameras from API
      const camRes = await api.get<ApiResponse<KameraCCTV[]>>('/kamera/?per_page=50');
      if (camRes && camRes.data && Array.isArray(camRes.data) && camRes.data.length > 0) {
        setKameras(camRes.data);
        const activeCam = camRes.data.find((c) => c.is_active) || camRes.data[0];
        setSelectedKamera(activeCam);
        setStreamUrl(activeCam.stream_url || '');
        setIsPlaying(Boolean(activeCam.is_active));
      } else {
        setKameras([]);
        setSelectedKamera(null);
        setStreamUrl('');
        setIsPlaying(false);
      }

      // 2. Fetch real detection logs from API
      const logRes = await api.get<ApiResponse<PresensiRecord[]>>('/presensi-santri/?per_page=15');
      if (logRes && logRes.data && Array.isArray(logRes.data)) {
        setDetectionLogs(logRes.data);
      } else {
        setDetectionLogs([]);
      }

      setIsBackendConnected(true);
    } catch (err) {
      console.error('Gagal mengambil data CCTV dari backend:', err);
      // Clean slate on error: strictly empty arrays
      setKameras([]);
      setSelectedKamera(null);
      setDetectionLogs([]);
      setStreamUrl('');
      setIsPlaying(false);
      setIsBackendConnected(false);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchCCTVData();
  }, [fetchCCTVData]);

  // Handle camera switch
  const handleSelectCamera = (camId: string) => {
    const cam = kameras.find((c) => String(c.id) === camId);
    if (cam) {
      setSelectedKamera(cam);
      setStreamUrl(cam.stream_url || '');
      setIsPlaying(cam.is_active);
    }
  };

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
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
            Streaming inferensi multi-object tracking (Deep SORT) dan face recognition (ArcFace) real-time
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          {/* Camera Selector Dropdown */}
          {kameras.length > 0 && (
            <select
              value={selectedKamera ? String(selectedKamera.id) : ''}
              onChange={(e) => handleSelectCamera(e.target.value)}
              className="form-select"
              style={{ width: '220px', fontSize: '0.84rem', fontWeight: 600 }}
            >
              {kameras.map((k) => (
                <option key={k.id} value={k.id}>
                  {k.nama} ({k.lokasi || 'Kamera'})
                </option>
              ))}
            </select>
          )}

          <button
            onClick={() => setIsPlaying(!isPlaying)}
            disabled={!selectedKamera}
            className={`btn ${isPlaying ? 'btn-primary' : 'btn-gold'}`}
            style={{ opacity: !selectedKamera ? 0.6 : 1, cursor: !selectedKamera ? 'not-allowed' : 'pointer' }}
          >
            {isPlaying ? <Pause size={18} /> : <Play size={18} />}
            <span>{isPlaying ? 'Jeda Stream' : 'Mulai Stream'}</span>
          </button>

          <button
            onClick={fetchCCTVData}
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

      {/* Main Video Stream Container & Controls */}
      <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr', gap: '24px' }}>
        {/* Video Canvas / Player Area */}
        <div
          style={{
            backgroundColor: '#020617',
            borderRadius: 'var(--radius-xl)',
            overflow: 'hidden',
            border: isPlaying ? '2px solid rgba(16, 185, 129, 0.40)' : '2px solid rgba(100, 116, 139, 0.30)',
            position: 'relative',
            height: '460px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            boxShadow: 'var(--shadow-lg)',
          }}
        >
          {isPlaying && selectedKamera ? (
            <>
              {/* Stream Overlay HUD */}
              <div
                style={{
                  position: 'absolute',
                  top: '16px',
                  left: '20px',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '8px',
                  backgroundColor: 'rgba(0, 0, 0, 0.65)',
                  padding: '6px 14px',
                  borderRadius: 'var(--radius-full)',
                  backdropFilter: 'blur(8px)',
                  border: '1px solid rgba(255, 255, 255, 0.15)',
                  zIndex: 10,
                }}
              >
                <span
                  style={{
                    width: '10px',
                    height: '10px',
                    borderRadius: '50%',
                    backgroundColor: '#ef4444',
                    animation: 'pulseGlow 2s infinite',
                  }}
                />
                <span style={{ color: '#ffffff', fontWeight: 800, fontSize: '0.78rem', letterSpacing: '0.04em' }}>
                  LIVE • {selectedKamera.nama.toUpperCase()}
                </span>
              </div>

              <div
                style={{
                  position: 'absolute',
                  top: '16px',
                  right: '20px',
                  backgroundColor: 'rgba(6, 78, 59, 0.85)',
                  color: '#34d399',
                  padding: '6px 12px',
                  borderRadius: 'var(--radius-md)',
                  fontWeight: 700,
                  fontSize: '0.76rem',
                  border: '1px solid rgba(52, 211, 153, 0.40)',
                  zIndex: 10,
                }}
              >
                {selectedKamera.fps ? `${selectedKamera.fps} FPS` : 'Inferensi Aktif'} • {selectedKamera.lokasi}
              </div>

              {/* Real Stream Image Feed */}
              {streamUrl.startsWith('http') ? (
                <img
                  src={streamUrl}
                  alt={selectedKamera.nama}
                  style={{ width: '100%', height: '100%', objectFit: 'contain' }}
                  onError={() => {
                    // Fallback to waiting state if camera URL unreachable
                    setIsPlaying(false);
                  }}
                />
              ) : (
                <div style={{ textAlign: 'center', color: '#ffffff' }}>
                  <Activity size={40} color="var(--emerald-400)" style={{ margin: '0 auto 8px' }} />
                  <div style={{ fontWeight: 700 }}>Stream RTSP Aktif: {selectedKamera.nama}</div>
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
                  color: '#ffffff',
                  backdropFilter: 'blur(10px)',
                  zIndex: 10,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '0.84rem' }}>
                  <ShieldCheck size={18} color="var(--gold-400)" />
                  <span>Tracking AI: YOLOv8n + Deep SORT • Skip-Frames: 1:{skipFrames}</span>
                </div>
                <span style={{ fontSize: '0.75rem', color: 'var(--gold-300)', fontWeight: 700 }}>
                  Model: ArcFace 512-d Embedding
                </span>
              </div>
            </>
          ) : (
            /* Visual Empty State: 'Menunggu koneksi kamera CCTV...' */
            <div
              style={{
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
                  Menunggu koneksi kamera CCTV...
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
                    : kameras.length === 0
                    ? 'Belum ada kamera CCTV yang terdaftar pada sistem. Tambahkan konfigurasi IP kamera di menu Pengaturan Kamera.'
                    : 'Stream kamera saat ini dijeda atau offline. Klik "Mulai Stream" atau muat ulang koneksi.'}
                </p>
              </div>

              <div style={{ display: 'flex', gap: '10px', marginTop: '8px' }}>
                <button
                  onClick={fetchCCTVData}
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

        {/* Right Side: Stream Configuration Parameters */}
        <div className="card" style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '20px' }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
              <Sliders size={18} color="var(--emerald-600)" />
              <h3 style={{ fontSize: '1.05rem', fontWeight: 800, color: 'var(--text-main)' }}>
                Parameter Engine Kamera
              </h3>
            </div>
            <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)' }}>
              Inferensi real-time hardware lokal berbasis respons server
            </p>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            <div>
              <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, color: 'var(--text-main)', marginBottom: '6px' }}>
                URL IP Camera Aktif:
              </label>
              <input
                type="text"
                value={streamUrl}
                onChange={(e) => setStreamUrl(e.target.value)}
                placeholder="Menunggu URL dari backend API..."
                style={{
                  width: '100%',
                  padding: '9px 12px',
                  borderRadius: 'var(--radius-md)',
                  border: '1px solid var(--border-subtle)',
                  fontSize: '0.84rem',
                  fontFamily: 'monospace',
                  backgroundColor: 'var(--bg-app)',
                }}
              />
            </div>

            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                <span>Rasio Skip-Frame CPU:</span>
                <span style={{ color: 'var(--emerald-700)' }}>1 : {skipFrames} (Hemat beban CPU)</span>
              </div>
              <input
                type="range"
                min="0"
                max="4"
                value={skipFrames}
                onChange={(e) => setSkipFrames(Number(e.target.value))}
                style={{ width: '100%', accentColor: 'var(--emerald-600)' }}
              />
              <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                YOLOv8 inferensi 1 frame, interpolasi gerak {skipFrames} frame via Deep SORT.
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
                max="0.80"
                step="0.05"
                value={confThreshold}
                onChange={(e) => setConfThreshold(Number(e.target.value))}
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
      </div>

      {/* Detection Logs Section */}
      <div className="card" style={{ padding: '24px' }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '16px' }}>
          <div>
            <h3 style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Log Deteksi Presensi CCTV AI
            </h3>
            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Riwayat pemindaian wajah real-time yang tercatat oleh engine CCTV AI gerbang/masjid
            </p>
          </div>

          <span className="badge badge-emerald">
            <Activity size={14} /> Total: {detectionLogs.length} Log
          </span>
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
                    <td style={{ padding: '12px 14px', fontFamily: 'monospace', fontWeight: 600 }}>
                      {log.waktu_masuk || log.tanggal || '-'}
                    </td>
                    <td style={{ padding: '12px 14px', fontWeight: 700, color: 'var(--text-main)' }}>
                      {log.santri_nama || (log as any).nama || `Santri #${log.santri_id}`}
                    </td>
                    <td style={{ padding: '12px 14px', color: 'var(--text-secondary)' }}>
                      {log.lokasi_kamera || 'CCTV Area Presensi'}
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
      </div>
    </div>
  );
};

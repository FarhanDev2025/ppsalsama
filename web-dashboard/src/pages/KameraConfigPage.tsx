import React, { useState, useEffect } from 'react';
import {
  Camera,
  Plus,
  RefreshCw,
  Search,
  CheckCircle2,
  XCircle,
  AlertTriangle,
  Edit2,
  Trash2,
  Radio,
  ShieldAlert,
  Zap,
} from 'lucide-react';
import { api } from '../services/api';
import type { KameraCCTV } from '../types';

interface TestResult {
  kameraId: number;
  loading: boolean;
  connected?: boolean;
  message?: string;
  fps?: number | null;
}

export const KameraConfigPage: React.FC = () => {
  const [kameras, setKameras] = useState<KameraCCTV[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [filterTipe, setFilterTipe] = useState('all');

  // Modal states
  const [showModal, setShowModal] = useState(false);
  const [editingKamera, setEditingKamera] = useState<KameraCCTV | null>(null);
  const [formData, setFormData] = useState({
    nama: '',
    lokasi: '',
    stream_url: '',
    tipe: 'ip_camera',
    protokol: 'rtsp',
    resolution_width: 1280,
    resolution_height: 720,
    fps: 25,
    is_active: true,
  });
  const [formSubmitting, setFormSubmitting] = useState(false);

  // Delete modal
  const [deletingId, setDeletingId] = useState<number | null>(null);

  // Test connection state per camera
  const [testResults, setTestResults] = useState<Record<number, TestResult>>({});

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  // Fetch all cameras
  const fetchKameras = async () => {
    setLoading(true);
    try {
      const res = await api.get<any>('/kamera/?per_page=50');
      let list: KameraCCTV[] = [];
      if (Array.isArray(res)) {
        list = res;
      } else if (res && Array.isArray(res.data)) {
        list = res.data;
      }
      setKameras(list);
    } catch (err: any) {
      console.error('Gagal mengambil daftar kamera:', err);
      showToast('error', err.message || 'Gagal memuat konfigurasi kamera CCTV');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchKameras();
  }, []);

  // Open modal for Create
  const handleOpenCreate = () => {
    setEditingKamera(null);
    setFormData({
      nama: '',
      lokasi: '',
      stream_url: '',
      tipe: 'ip_camera',
      protokol: 'http',
      resolution_width: 1280,
      resolution_height: 720,
      fps: 25,
      is_active: true,
    });
    setShowModal(true);
  };

  // Open modal for Edit
  const handleOpenEdit = (kam: KameraCCTV) => {
    setEditingKamera(kam);
    setFormData({
      nama: kam.nama,
      lokasi: kam.lokasi,
      stream_url: kam.stream_url,
      tipe: kam.tipe || 'ip_camera',
      protokol: kam.protokol || 'http',
      resolution_width: kam.resolution_width || 1280,
      resolution_height: kam.resolution_height || 720,
      fps: kam.fps || 25,
      is_active: kam.is_active,
    });
    setShowModal(true);
  };

  // Submit Create or Update
  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.nama.trim() || !formData.lokasi.trim() || !formData.stream_url.trim()) {
      showToast('error', 'Mohon lengkapi Nama, Lokasi, dan URL Stream.');
      return;
    }

    setFormSubmitting(true);
    try {
      if (editingKamera) {
        await api.put(`/kamera/${editingKamera.id}`, formData);
        showToast('success', `Konfigurasi kamera "${formData.nama}" berhasil diperbarui.`);
      } else {
        await api.post('/kamera/', formData);
        showToast('success', `Kamera baru "${formData.nama}" berhasil ditambahkan.`);
      }
      setShowModal(false);
      await fetchKameras();
    } catch (err: any) {
      showToast('error', err.message || err.response?.data?.detail || 'Gagal menyimpan konfigurasi kamera.');
    } finally {
      setFormSubmitting(false);
    }
  };

  // Apply Presets
  const applyPreset = (preset: 'ipwebcam' | 'droidcam' | 'rtsp' | 'usb') => {
    if (preset === 'ipwebcam') {
      setFormData((prev) => ({
        ...prev,
        nama: prev.nama || 'IP Webcam Android',
        lokasi: prev.lokasi || 'Area Presensi',
        stream_url: 'http://192.168.1.100:8080/video',
        tipe: 'ip_camera',
        protokol: 'http',
        fps: 25,
      }));
    } else if (preset === 'droidcam') {
      setFormData((prev) => ({
        ...prev,
        nama: prev.nama || 'DroidCam Android',
        lokasi: prev.lokasi || 'Gerbang Asrama',
        stream_url: 'http://192.168.1.100:4747/video',
        tipe: 'webcam',
        protokol: 'http',
        fps: 25,
      }));
    } else if (preset === 'rtsp') {
      setFormData((prev) => ({
        ...prev,
        nama: prev.nama || 'Kamera CCTV RTSP',
        lokasi: prev.lokasi || 'Gerbang Utama',
        stream_url: 'rtsp://admin:admin123@192.168.1.100:554/stream1',
        tipe: 'ip_camera',
        protokol: 'rtsp',
        fps: 25,
      }));
    } else if (preset === 'usb') {
      setFormData((prev) => ({
        ...prev,
        nama: prev.nama || 'Webcam USB PC',
        lokasi: prev.lokasi || 'Meja Piket',
        stream_url: '0',
        tipe: 'webcam',
        protokol: 'http',
        fps: 30,
      }));
    }
  };

  // Delete camera
  const handleDelete = async (id: number) => {
    try {
      await api.delete(`/kamera/${id}`);
      showToast('success', 'Kamera CCTV berhasil dihapus dari sistem.');
      setDeletingId(null);
      fetchKameras();
    } catch (err: any) {
      showToast('error', err.response?.data?.detail || 'Gagal menghapus kamera.');
    }
  };

  // Test Connectivity
  const handleTestConnection = async (kam: KameraCCTV) => {
    setTestResults((prev) => ({
      ...prev,
      [kam.id]: { kameraId: kam.id, loading: true },
    }));

    try {
      const res = await api.post<{ success: boolean; connected: boolean; message: string; fps?: number }>(
        `/kamera/${kam.id}/test?timeout_seconds=5.0`,
        {}
      );

      setTestResults((prev) => ({
        ...prev,
        [kam.id]: {
          kameraId: kam.id,
          loading: false,
          connected: res.connected,
          message: res.message,
          fps: res.fps,
        },
      }));

      if (res.connected) {
        showToast('success', `[${kam.nama}] Koneksi stream aktif! FPS: ${res.fps || 'N/A'}`);
      } else {
        showToast('error', `[${kam.nama}] ${res.message}`);
      }
    } catch (err: any) {
      setTestResults((prev) => ({
        ...prev,
        [kam.id]: {
          kameraId: kam.id,
          loading: false,
          connected: false,
          message: err.response?.data?.detail || 'Koneksi gagal atau timeout',
        },
      }));
      showToast('error', `[${kam.nama}] Uji koneksi gagal atau timeout`);
    }
  };

  // Filtered list
  const filteredKameras = kameras.filter((k) => {
    const matchSearch =
      k.nama.toLowerCase().includes(search.toLowerCase()) ||
      k.lokasi.toLowerCase().includes(search.toLowerCase()) ||
      k.stream_url.toLowerCase().includes(search.toLowerCase());
    const matchTipe = filterTipe === 'all' || k.tipe === filterTipe;
    return matchSearch && matchTipe;
  });

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* Toast Notification */}
      {feedback && (
        <div
          style={{
            position: 'fixed',
            top: '24px',
            right: '24px',
            zIndex: 9999,
            padding: '14px 20px',
            borderRadius: '12px',
            backgroundColor: feedback.type === 'success' ? 'var(--emerald-800)' : 'var(--danger-color)',
            color: '#fff',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            boxShadow: '0 10px 25px rgba(0,0,0,0.2)',
            animation: 'slideDown 0.3s ease',
          }}
        >
          {feedback.type === 'success' ? <CheckCircle2 size={20} /> : <AlertTriangle size={20} />}
          <span style={{ fontSize: '0.92rem', fontWeight: 600 }}>{feedback.message}</span>
        </div>
      )}

      {/* Header Bar */}
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'flex-start',
          flexWrap: 'wrap',
          gap: '16px',
        }}
      >
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
            <span
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                justifyContent: 'center',
                width: '36px',
                height: '36px',
                borderRadius: '10px',
                background: 'rgba(13, 92, 58, 0.1)',
                color: 'var(--emerald-700)',
              }}
            >
              <Camera size={20} />
            </span>
            <h1 style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
              Konfigurasi IP Kamera CCTV
            </h1>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', margin: 0 }}>
            Manajemen endpoint RTSP/HTTP kamera CCTV untuk engine YOLOv8 face detection & presensi otomatis.
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <button
            onClick={fetchKameras}
            disabled={loading}
            className="btn btn-secondary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
          >
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
            Segarkan
          </button>
          <button
            onClick={handleOpenCreate}
            className="btn btn-primary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
          >
            <Plus size={16} />
            Tambah Kamera Baru
          </button>
        </div>
      </div>

      {/* Search & Filter Bar */}
      <div
        className="card"
        style={{
          padding: '16px 20px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '12px',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flex: 1, minWidth: '280px' }}>
          <div style={{ position: 'relative', width: '100%', maxWidth: '320px' }}>
            <Search
              size={16}
              style={{ position: 'absolute', left: '12px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }}
            />
            <input
              type="text"
              placeholder="Cari nama kamera, lokasi, stream..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="form-control"
              style={{ paddingLeft: '36px' }}
            />
          </div>

          <select
            value={filterTipe}
            onChange={(e) => setFilterTipe(e.target.value)}
            className="form-control"
            style={{ maxWidth: '180px' }}
          >
            <option value="all">Semua Tipe Kamera</option>
            <option value="ip_camera">IP Camera (RTSP)</option>
            <option value="rtsp">RTSP Stream</option>
            <option value="webcam">USB / Direct Webcam</option>
          </select>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <span className="badge badge-emerald">
            {filteredKameras.filter((k) => k.is_active).length} Aktif
          </span>
          <span className="badge badge-secondary">
            Total {filteredKameras.length} Unit
          </span>
        </div>
      </div>

      {/* Cameras Grid */}
      {loading ? (
        <div className="card" style={{ padding: '60px', textAlign: 'center' }}>
          <div className="spinner" style={{ margin: '0 auto 16px' }} />
          <p style={{ color: 'var(--text-secondary)' }}>Memuat konfigurasi kamera CCTV...</p>
        </div>
      ) : filteredKameras.length === 0 ? (
        <div className="card" style={{ padding: '60px', textAlign: 'center' }}>
          <Camera size={48} style={{ color: 'var(--text-muted)', margin: '0 auto 16px' }} />
          <h3 style={{ fontSize: '1.2rem', fontWeight: 700, color: 'var(--text-main)', margin: '0 0 8px' }}>
            Belum Ada Kamera Ditemukan
          </h3>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem', maxWidth: '420px', margin: '0 auto 20px' }}>
            Tambahkan konfigurasi IP kamera pertama untuk menghubungkan CCTV gerbang atau kelas dengan AI Engine.
          </p>
          <button onClick={handleOpenCreate} className="btn btn-primary">
            <Plus size={16} /> Tambah Kamera Sekarang
          </button>
        </div>
      ) : (
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fill, minmax(340px, 1fr))',
            gap: '20px',
          }}
        >
          {filteredKameras.map((kam) => {
            const test = testResults[kam.id];

            return (
              <div
                key={kam.id}
                className="card"
                style={{
                  display: 'flex',
                  flexDirection: 'column',
                  overflow: 'hidden',
                  borderTop: kam.is_active ? '4px solid var(--emerald-600)' : '4px solid #94a3b8',
                  transition: 'transform 0.2s ease, box-shadow 0.2s ease',
                }}
              >
                {/* Camera Card Header */}
                <div style={{ padding: '16px 20px', borderBottom: '1px solid rgba(0,0,0,0.06)' }}>
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '6px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <span
                        style={{
                          width: '10px',
                          height: '10px',
                          borderRadius: '50%',
                          backgroundColor: kam.is_active ? 'var(--emerald-500)' : '#94a3b8',
                          boxShadow: kam.is_active ? '0 0 8px var(--emerald-500)' : 'none',
                        }}
                      />
                      <span className="badge badge-secondary" style={{ fontSize: '0.72rem', textTransform: 'uppercase' }}>
                        {kam.tipe || 'IP Camera'}
                      </span>
                    </div>

                    <span
                      className={`badge ${kam.is_active ? 'badge-emerald' : 'badge-secondary'}`}
                      style={{ fontSize: '0.75rem' }}
                    >
                      {kam.is_active ? 'ENABLED' : 'DISABLED'}
                    </span>
                  </div>

                  <h3 style={{ fontSize: '1.1rem', fontWeight: 700, color: 'var(--text-main)', margin: '0 0 4px' }}>
                    {kam.nama}
                  </h3>
                  <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', margin: 0, display: 'flex', alignItems: 'center', gap: '4px' }}>
                    <Radio size={13} style={{ color: 'var(--emerald-600)' }} />
                    Lokasi: <b>{kam.lokasi}</b>
                  </p>
                </div>

                {/* Camera Stream Specs */}
                <div style={{ padding: '16px 20px', flex: 1, display: 'flex', flexDirection: 'column', gap: '10px' }}>
                  <div style={{ background: 'rgba(0,0,0,0.03)', padding: '10px 12px', borderRadius: '8px' }}>
                    <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 700, textTransform: 'uppercase' }}>
                      Stream URL
                    </span>
                    <div
                      style={{
                        fontSize: '0.8rem',
                        fontFamily: 'monospace',
                        color: 'var(--emerald-900)',
                        wordBreak: 'break-all',
                        marginTop: '2px',
                      }}
                    >
                      {kam.stream_url}
                    </div>
                  </div>

                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
                    <div style={{ background: 'rgba(0,0,0,0.02)', padding: '8px 10px', borderRadius: '8px' }}>
                      <span style={{ fontSize: '0.7rem', color: 'var(--text-muted)' }}>Resolusi</span>
                      <div style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-main)' }}>
                        {kam.resolution_width || 1280} x {kam.resolution_height || 720}
                      </div>
                    </div>

                    <div style={{ background: 'rgba(0,0,0,0.02)', padding: '8px 10px', borderRadius: '8px' }}>
                      <span style={{ fontSize: '0.7rem', color: 'var(--text-muted)' }}>Target FPS</span>
                      <div style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-main)' }}>
                        {kam.fps || 25} fps
                      </div>
                    </div>
                  </div>

                  {/* Connectivity Test HUD */}
                  {test && (
                    <div
                      style={{
                        padding: '10px 12px',
                        borderRadius: '8px',
                        backgroundColor: test.loading
                          ? 'rgba(217, 119, 6, 0.08)'
                          : test.connected
                          ? 'rgba(13, 92, 58, 0.08)'
                          : 'rgba(239, 68, 68, 0.08)',
                        border: test.loading
                          ? '1px solid rgba(217, 119, 6, 0.2)'
                          : test.connected
                          ? '1px solid rgba(13, 92, 58, 0.2)'
                          : '1px solid rgba(239, 68, 68, 0.2)',
                        display: 'flex',
                        alignItems: 'center',
                        gap: '8px',
                      }}
                    >
                      {test.loading ? (
                        <div className="spinner" style={{ width: '16px', height: '16px' }} />
                      ) : test.connected ? (
                        <CheckCircle2 size={16} style={{ color: 'var(--emerald-600)', flexShrink: 0 }} />
                      ) : (
                        <XCircle size={16} style={{ color: 'var(--danger-color)', flexShrink: 0 }} />
                      )}
                      <div style={{ fontSize: '0.78rem', flex: 1 }}>
                        <span style={{ fontWeight: 600 }}>
                          {test.loading ? 'Menguji konektivitas socket RTSP...' : test.connected ? 'Stream Terhubung' : 'Gagal Terhubung'}
                        </span>
                        {test.message && (
                          <div style={{ color: 'var(--text-secondary)', marginTop: '1px' }}>{test.message}</div>
                        )}
                      </div>
                    </div>
                  )}
                </div>

                {/* Card Action Buttons */}
                <div
                  style={{
                    padding: '12px 20px',
                    borderTop: '1px solid rgba(0,0,0,0.06)',
                    background: 'rgba(0,0,0,0.01)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: '8px',
                  }}
                >
                  <button
                    onClick={() => handleTestConnection(kam)}
                    disabled={test?.loading}
                    className="btn btn-sm btn-secondary"
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px',
                      fontSize: '0.8rem',
                      color: 'var(--emerald-800)',
                      borderColor: 'rgba(13, 92, 58, 0.3)',
                    }}
                    title="Uji konektivitas OpenCV non-blocking"
                  >
                    <Zap size={14} className={test?.loading ? 'animate-spin' : ''} />
                    Uji Koneksi
                  </button>

                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                    <button
                      onClick={() => handleOpenEdit(kam)}
                      className="btn btn-sm btn-secondary"
                      style={{ padding: '6px 10px' }}
                      title="Ubah Konfigurasi"
                    >
                      <Edit2 size={14} />
                    </button>
                    <button
                      onClick={() => setDeletingId(kam.id)}
                      className="btn btn-sm btn-secondary"
                      style={{ padding: '6px 10px', color: 'var(--danger-color)' }}
                      title="Hapus Kamera"
                    >
                      <Trash2 size={14} />
                    </button>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      )}

      {/* Add / Edit Modal */}
      {showModal && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            backgroundColor: 'rgba(0,0,0,0.5)',
            backdropFilter: 'blur(4px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            zIndex: 1000,
            padding: '20px',
          }}
        >
          <div
            className="card animate-fade-in"
            style={{
              width: '100%',
              maxWidth: '560px',
              padding: '24px',
              boxShadow: '0 20px 40px rgba(0,0,0,0.25)',
              maxHeight: '90vh',
              overflowY: 'auto',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <span
                  style={{
                    width: '32px',
                    height: '32px',
                    borderRadius: '8px',
                    background: 'rgba(13,92,58,0.1)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    color: 'var(--emerald-700)',
                  }}
                >
                  <Camera size={18} />
                </span>
                <h2 style={{ fontSize: '1.25rem', fontWeight: 800, margin: 0, color: 'var(--text-main)' }}>
                  {editingKamera ? 'Edit Konfigurasi Kamera' : 'Tambah Kamera Baru'}
                </h2>
              </div>
              <button
                onClick={() => setShowModal(false)}
                className="btn btn-sm btn-secondary"
                style={{ padding: '4px 8px' }}
              >
                ✕
              </button>
            </div>

            <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              {/* Presets Bar */}
              <div
                style={{
                  padding: '10px 14px',
                  borderRadius: '10px',
                  backgroundColor: 'var(--bg-app)',
                  border: '1px solid var(--border-subtle)',
                }}
              >
                <div style={{ fontSize: '0.78rem', fontWeight: 700, color: 'var(--text-secondary)', marginBottom: '8px' }}>
                  PILIH PRESET CEPAT (Klik untuk mengisi otomatis):
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px' }}>
                  <button
                    type="button"
                    onClick={() => applyPreset('ipwebcam')}
                    className="btn btn-sm btn-secondary"
                    style={{ fontSize: '0.75rem', padding: '4px 8px' }}
                  >
                    📱 IP Webcam (Android HTTP)
                  </button>
                  <button
                    type="button"
                    onClick={() => applyPreset('droidcam')}
                    className="btn btn-sm btn-secondary"
                    style={{ fontSize: '0.75rem', padding: '4px 8px' }}
                  >
                    📷 DroidCam (Port 4747)
                  </button>
                  <button
                    type="button"
                    onClick={() => applyPreset('rtsp')}
                    className="btn btn-sm btn-secondary"
                    style={{ fontSize: '0.75rem', padding: '4px 8px' }}
                  >
                    🎥 CCTV RTSP Standar
                  </button>
                  <button
                    type="button"
                    onClick={() => applyPreset('usb')}
                    className="btn btn-sm btn-secondary"
                    style={{ fontSize: '0.75rem', padding: '4px 8px' }}
                  >
                    💻 Webcam USB (Index 0)
                  </button>
                </div>
              </div>

              <div>
                <label className="form-label" style={{ fontWeight: 600, fontSize: '0.88rem' }}>
                  Nama Kamera *
                </label>
                <input
                  type="text"
                  placeholder="Contoh: CCTV Gerbang Utama Asrama"
                  value={formData.nama}
                  onChange={(e) => setFormData({ ...formData, nama: e.target.value })}
                  className="form-control"
                  required
                />
              </div>

              <div>
                <label className="form-label" style={{ fontWeight: 600, fontSize: '0.88rem' }}>
                  Lokasi Pemasangan *
                </label>
                <input
                  type="text"
                  placeholder="Contoh: Gerbang Utama / Gedung Putra Lt. 1"
                  value={formData.lokasi}
                  onChange={(e) => setFormData({ ...formData, lokasi: e.target.value })}
                  className="form-control"
                  required
                />
              </div>

              <div>
                <label className="form-label" style={{ fontWeight: 600, fontSize: '0.88rem' }}>
                  Stream URL (RTSP / HTTP) *
                </label>
                <input
                  type="text"
                  placeholder="rtsp://admin:password@192.168.1.100:554/stream1"
                  value={formData.stream_url}
                  onChange={(e) => setFormData({ ...formData, stream_url: e.target.value })}
                  className="form-control"
                  style={{ fontFamily: 'monospace', fontSize: '0.85rem' }}
                  required
                />
                <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                  Bisa berupa URL RTSP H.264/H.265, MJPEG over HTTP, atau index webcam (contoh: 0).
                </span>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <div>
                  <label className="form-label" style={{ fontWeight: 600, fontSize: '0.88rem' }}>
                    Tipe Kamera
                  </label>
                  <select
                    value={formData.tipe}
                    onChange={(e) => setFormData({ ...formData, tipe: e.target.value })}
                    className="form-control"
                  >
                    <option value="ip_camera">IP Camera (RTSP)</option>
                    <option value="webcam">Webcam USB</option>
                    <option value="rtsp">RTSP Stream</option>
                  </select>
                </div>

                <div>
                  <label className="form-label" style={{ fontWeight: 600, fontSize: '0.88rem' }}>
                    Protokol
                  </label>
                  <select
                    value={formData.protokol}
                    onChange={(e) => setFormData({ ...formData, protokol: e.target.value })}
                    className="form-control"
                  >
                    <option value="rtsp">RTSP (Real-Time)</option>
                    <option value="http">HTTP / MJPEG</option>
                    <option value="mjpeg">Native MJPEG</option>
                  </select>
                </div>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '10px' }}>
                <div>
                  <label className="form-label" style={{ fontWeight: 600, fontSize: '0.82rem' }}>
                    Lebar (Width)
                  </label>
                  <input
                    type="number"
                    value={formData.resolution_width}
                    onChange={(e) => setFormData({ ...formData, resolution_width: parseInt(e.target.value) || 1280 })}
                    className="form-control"
                  />
                </div>
                <div>
                  <label className="form-label" style={{ fontWeight: 600, fontSize: '0.82rem' }}>
                    Tinggi (Height)
                  </label>
                  <input
                    type="number"
                    value={formData.resolution_height}
                    onChange={(e) => setFormData({ ...formData, resolution_height: parseInt(e.target.value) || 720 })}
                    className="form-control"
                  />
                </div>
                <div>
                  <label className="form-label" style={{ fontWeight: 600, fontSize: '0.82rem' }}>
                    Sampling FPS
                  </label>
                  <input
                    type="number"
                    value={formData.fps}
                    onChange={(e) => setFormData({ ...formData, fps: parseInt(e.target.value) || 25 })}
                    className="form-control"
                  />
                </div>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', margin: '4px 0' }}>
                <input
                  type="checkbox"
                  id="cameraActiveCheckbox"
                  checked={formData.is_active}
                  onChange={(e) => setFormData({ ...formData, is_active: e.target.checked })}
                  style={{ width: '16px', height: '16px', accentColor: 'var(--emerald-600)' }}
                />
                <label htmlFor="cameraActiveCheckbox" style={{ fontSize: '0.9rem', fontWeight: 600, cursor: 'pointer' }}>
                  Aktifkan kamera ini untuk pemrosesan AI real-time
                </label>
              </div>

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '16px' }}>
                <button
                  type="button"
                  onClick={() => setShowModal(false)}
                  className="btn btn-secondary"
                  disabled={formSubmitting}
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={formSubmitting}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                >
                  {formSubmitting ? (
                    <>
                      <div className="spinner" style={{ width: '14px', height: '14px' }} />
                      Menyimpan...
                    </>
                  ) : (
                    'Simpan Konfigurasi'
                  )}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Delete Confirmation Modal */}
      {deletingId && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            backgroundColor: 'rgba(0,0,0,0.5)',
            backdropFilter: 'blur(4px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            zIndex: 1000,
            padding: '20px',
          }}
        >
          <div
            className="card animate-fade-in"
            style={{
              width: '100%',
              maxWidth: '420px',
              padding: '24px',
              textAlign: 'center',
            }}
          >
            <ShieldAlert size={44} style={{ color: 'var(--danger-color)', margin: '0 auto 12px' }} />
            <h3 style={{ fontSize: '1.2rem', fontWeight: 800, margin: '0 0 8px', color: 'var(--text-main)' }}>
              Hapus Kamera CCTV?
            </h3>
            <p style={{ color: 'var(--text-secondary)', fontSize: '0.88rem', margin: '0 0 20px' }}>
              Tindakan ini akan menghapus konfigurasi stream kamera dari database. AI Engine tidak akan lagi memproses aliran video dari kamera ini.
            </p>
            <div style={{ display: 'flex', justifyContent: 'center', gap: '12px' }}>
              <button onClick={() => setDeletingId(null)} className="btn btn-secondary">
                Batal
              </button>
              <button
                onClick={() => handleDelete(deletingId)}
                className="btn btn-danger"
                style={{ backgroundColor: 'var(--danger-color)', color: '#fff' }}
              >
                Ya, Hapus Kamera
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

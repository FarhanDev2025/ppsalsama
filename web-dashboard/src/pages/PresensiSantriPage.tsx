import React, { useState, useEffect, useCallback } from 'react';
import {
  Download,
  Filter,
  Search,
  Plus,
  CheckCircle2,
  XCircle,
  X,
  Camera,
  RefreshCw,
  Clock,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';

export const PresensiSantriPage: React.FC = () => {
  const { user } = useAuth();
  const rawRole = (user?.role || (user as any)?.role_nama || '').toLowerCase();
  const isAdmin = rawRole === 'admin';
  const isGuru = rawRole === 'guru' || rawRole === 'dewan_guru';

  const [attendances, setAttendances] = useState<any[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [selectedFilter, setSelectedFilter] = useState('all');

  // Manual fallback attendance modal state
  const [showManualModal, setShowManualModal] = useState<boolean>(false);
  const [manualFormData, setManualFormData] = useState({
    santri_id: '',
    tanggal: new Date().toISOString().slice(0, 10),
    status: 'hadir',
    catatan: 'Hadir manual (wajah santri tidak terbaca kamera CCTV)',
  });
  const [submitting, setSubmitting] = useState<boolean>(false);

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchPresensi = useCallback(async () => {
    setLoading(true);
    try {
      const res = await api.get<any>('/presensi-santri/?per_page=100');
      const list = res?.data || res?.items || (Array.isArray(res) ? res : []);
      setAttendances(Array.isArray(list) ? list : []);
    } catch (err: any) {
      console.error('Gagal mengambil data presensi:', err);
      setAttendances([]);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchPresensi();
  }, [fetchPresensi]);

  const handleManualSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!manualFormData.santri_id) {
      showToast('error', 'Harap isi ID Santri.');
      return;
    }
    setSubmitting(true);
    try {
      await api.post('/presensi-santri/manual', {
        santri_id: Number(manualFormData.santri_id),
        tanggal: manualFormData.tanggal,
        status: manualFormData.status,
        catatan: manualFormData.catatan,
      });
      showToast('success', 'Presensi manual berhasil dicatat (fallback CCTV).');
      setShowManualModal(false);
      fetchPresensi();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan presensi manual.');
    } finally {
      setSubmitting(false);
    }
  };

  const filtered = attendances.filter((item) => {
    const sName = (item.santri_nama || '').toLowerCase();
    const sNis = (item.santri_nis || '').toLowerCase();
    const sKelas = (item.kelas_nama || '').toLowerCase();
    const q = searchTerm.toLowerCase();
    const matchSearch = sName.includes(q) || sNis.includes(q) || sKelas.includes(q);
    const matchFilter = selectedFilter === 'all' || item.status === selectedFilter;
    return matchSearch && matchFilter;
  });

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* Toast Feedback */}
      {feedback && (
        <div
          style={{
            position: 'fixed',
            top: '20px',
            right: '24px',
            zIndex: 9999,
            backgroundColor: feedback.type === 'success' ? 'var(--emerald-800)' : '#dc2626',
            color: '#ffffff',
            padding: '12px 20px',
            borderRadius: 'var(--radius-md)',
            boxShadow: 'var(--shadow-lg)',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
            fontSize: '0.90rem',
            fontWeight: 700,
          }}
        >
          {feedback.type === 'success' ? <CheckCircle2 size={18} /> : <XCircle size={18} />}
          <span>{feedback.message}</span>
        </div>
      )}

      {/* Action Header Card */}
      <div className="card" style={{ padding: '24px', display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '16px' }}>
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
              <Camera size={20} />
            </span>
            <h2 style={{ fontSize: '1.25rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {isGuru ? 'Presensi Kelas yang Diampu (CCTV & Manual)' : 'Monitoring Presensi Santri (Seluruh Kelas)'}
            </h2>
          </div>
          <p style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
            {isGuru
              ? 'Pantauan CCTV AI dan opsi absen manual/koreksi khusus santri di kelas dan jadwal yang Anda ajar.'
              : 'Rekap otomatis deteksi CCTV ArcFace AI seluruh santri pesantren dan input manual fallback.'}
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
          <button onClick={fetchPresensi} className="btn btn-secondary btn-sm" title="Muat Ulang">
            <RefreshCw size={15} />
          </button>
          <button
            type="button"
            onClick={async () => {
              try {
                const { blob, filename } = await api.downloadBlob('/reports/export?period=harian&role=santri&format=csv');
                const url = URL.createObjectURL(blob);
                const link = document.createElement('a');
                link.href = url;
                link.download = filename || `Rekap_Presensi_SANTRI_HARIAN_${new Date().toISOString().slice(0, 10)}.csv`;
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);
                URL.revokeObjectURL(url);
              } catch (err) {
                console.error('Gagal mengunduh CSV:', err);
              }
            }}
            className="btn btn-outline"
            style={{ padding: '8px 16px', display: 'flex', alignItems: 'center', gap: '6px' }}
          >
            <Download size={16} />
            <span>Ekspor CSV</span>
          </button>
          {(isAdmin || isGuru) && (
            <button
              onClick={() => {
                setManualFormData({
                  santri_id: '',
                  tanggal: new Date().toISOString().slice(0, 10),
                  status: 'hadir',
                  catatan: 'Hadir manual (wajah santri tidak terbaca kamera CCTV)',
                });
                setShowManualModal(true);
              }}
              className="btn btn-primary"
            >
              <Plus size={18} />
              <span>Absen Manual (Fallback CCTV)</span>
            </button>
          )}
        </div>
      </div>

      {/* Filter and Search Bar */}
      <div
        className="card"
        style={{
          padding: '16px 20px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '14px',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', width: '320px' }}>
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              backgroundColor: 'var(--bg-app)',
              padding: '8px 14px',
              borderRadius: 'var(--radius-md)',
              border: '1px solid var(--border-subtle)',
              width: '100%',
            }}
          >
            <Search size={16} color="var(--text-muted)" />
            <input
              type="text"
              placeholder="Cari nama santri, NIS..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
            />
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Filter size={16} color="var(--text-muted)" />
          <button
            onClick={() => setSelectedFilter('all')}
            style={{
              padding: '6px 12px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.78rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: selectedFilter === 'all' ? 'var(--emerald-700)' : 'var(--bg-app)',
              color: selectedFilter === 'all' ? '#ffffff' : 'var(--text-secondary)',
            }}
          >
            Semua ({attendances.length})
          </button>
          <button
            onClick={() => setSelectedFilter('hadir')}
            style={{
              padding: '6px 12px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.78rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: selectedFilter === 'hadir' ? 'var(--emerald-600)' : 'var(--bg-app)',
              color: selectedFilter === 'hadir' ? '#ffffff' : 'var(--text-secondary)',
            }}
          >
            Tepat Waktu
          </button>
          <button
            onClick={() => setSelectedFilter('terlambat')}
            style={{
              padding: '6px 12px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.78rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: selectedFilter === 'terlambat' ? 'var(--gold-600)' : 'var(--bg-app)',
              color: selectedFilter === 'terlambat' ? '#ffffff' : 'var(--text-secondary)',
            }}
          >
            Terlambat
          </button>
        </div>
      </div>

      {/* Table Content */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'left', fontSize: '0.86rem' }}>
          <thead>
            <tr style={{ backgroundColor: 'var(--emerald-900)', color: '#ffffff', borderBottom: '1px solid var(--border-subtle)' }}>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>Santri</th>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>NIS</th>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>Kelas</th>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>Waktu Masuk</th>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>Status</th>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>Metode & Catatan</th>
              <th style={{ padding: '14px 18px', fontWeight: 700 }}>Lokasi Kamera</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan={7} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                  <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                    <RefreshCw size={18} className="animate-spin" />
                    <span>Memuat log presensi...</span>
                  </div>
                </td>
              </tr>
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={7} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                  Belum ada catatan presensi hari ini.
                </td>
              </tr>
            ) : (
              filtered.map((item, idx) => (
                <tr
                  key={item.id}
                  style={{
                    borderBottom: '1px solid var(--border-subtle)',
                    backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)',
                    transition: 'background var(--transition-fast)',
                  }}
                >
                  <td style={{ padding: '14px 18px', fontWeight: 700, color: 'var(--text-main)' }}>
                    {item.santri_nama}
                  </td>
                  <td style={{ padding: '14px 18px', color: 'var(--text-secondary)', fontFamily: 'monospace' }}>
                    {item.santri_nis}
                  </td>
                  <td style={{ padding: '14px 18px', color: 'var(--text-secondary)' }}>
                    {item.kelas_nama}
                  </td>
                  <td style={{ padding: '14px 18px', fontWeight: 600, color: 'var(--text-main)' }}>
                    {item.waktu_masuk || '-'} WIB
                  </td>
                  <td style={{ padding: '14px 18px' }}>
                    <span className={`badge ${item.status === 'hadir' ? 'badge-emerald' : 'badge-gold'}`}>
                      {item.status === 'hadir' ? 'Tepat Waktu' : (item.status === 'terlambat' ? 'Terlambat' : item.status)}
                    </span>
                  </td>
                  <td style={{ padding: '14px 18px' }}>
                    <span style={{ fontSize: '0.78rem', color: item.metode === 'manual' ? '#b45309' : 'var(--emerald-700)', fontWeight: 700 }}>
                      {item.metode === 'manual' ? 'Manual (Fallback)' : 'Kamera AI CCTV'}
                    </span>
                    <div style={{ fontSize: '0.70rem', color: 'var(--text-muted)' }}>
                      {item.catatan || (item.similarity_score ? `Akurasi ${(item.similarity_score * 100).toFixed(1)}%` : '-')}
                    </div>
                  </td>
                  <td style={{ padding: '14px 18px', color: 'var(--text-secondary)' }}>
                    {item.lokasi_kamera || 'Ruang Kelas KBM'}
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      {/* Modal Input Absen Manual (Fallback CCTV) */}
      {showManualModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Clock size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>Input Presensi Manual (Fallback CCTV)</h3>
              </div>
              <button
                onClick={() => setShowManualModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleManualSubmit}>
              <div className="modal-body">
                <div className="form-group">
                  <label className="form-label">ID Santri *</label>
                  <input
                    type="number"
                    className="form-input"
                    value={manualFormData.santri_id}
                    onChange={(e) => setManualFormData({ ...manualFormData, santri_id: e.target.value })}
                    placeholder="Masukkan nomor ID santri"
                    required
                  />
                  <span style={{ fontSize: '0.74rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                    * Pastikan santri terdaftar di kelas/jadwal yang Anda ampu.
                  </span>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Tanggal Presensi</label>
                    <input
                      type="date"
                      className="form-input"
                      value={manualFormData.tanggal}
                      onChange={(e) => setManualFormData({ ...manualFormData, tanggal: e.target.value })}
                      required
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Status Kehadiran</label>
                    <select
                      className="form-select"
                      value={manualFormData.status}
                      onChange={(e) => setManualFormData({ ...manualFormData, status: e.target.value })}
                    >
                      <option value="hadir">Hadir (Tepat Waktu)</option>
                      <option value="terlambat">Terlambat</option>
                      <option value="sakit">Sakit</option>
                      <option value="izin">Izin</option>
                      <option value="tidak_hadir">Tidak Hadir (Alpa)</option>
                    </select>
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Alasan / Catatan Koreksi Manual *</label>
                  <textarea
                    className="form-textarea"
                    rows={3}
                    value={manualFormData.catatan}
                    onChange={(e) => setManualFormData({ ...manualFormData, catatan: e.target.value })}
                    placeholder="Contoh: Wajah santri tidak terbaca CCTV karena masker, santri hadir di kelas"
                    required
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowManualModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" disabled={submitting} className="btn btn-primary">
                  {submitting ? 'Menyimpan...' : 'Simpan Presensi Manual'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

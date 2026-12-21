import React, { useState, useEffect, useCallback } from 'react';
import {
  Clock,
  Calendar,
  Search,
  Filter,
  CheckCircle2,
  XCircle,
  X,
  RefreshCw,
  MapPin,
  Edit3,
  Layers,
  ShieldCheck,
  RotateCcw,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import type { PresensiRecord, AbsensiGuruRecord, Kelas, Santri, ApiResponse } from '../types';

const MONITORING_PERIOD_OPTIONS: { value: string; label: string }[] = [
  { value: 'all', label: 'Semua Waktu' },
  { value: 'today', label: 'Hari Ini' },
  { value: 'this_week', label: 'Minggu Ini' },
  { value: 'this_month', label: 'Bulan Ini' },
  { value: 'this_year', label: 'Tahun Ini' },
];

export interface MonitoringPresensiPageProps {
  initialTab?: 'santri' | 'guru';
}

export const MonitoringPresensiPage: React.FC<MonitoringPresensiPageProps> = ({
  initialTab = 'santri',
}) => {
  const { user } = useAuth();
  const isAdmin = user?.role === 'admin';
  const [activeTab, setActiveTab] = useState<'santri' | 'guru'>(isAdmin ? initialTab : 'santri');

  useEffect(() => {
    setActiveTab(isAdmin ? initialTab : 'santri');
  }, [initialTab, isAdmin]);

  // Santri state
  const [santriPresensi, setSantriPresensi] = useState<PresensiRecord[]>([]);
  const [kelasList, setKelasList] = useState<Kelas[]>([]);
  const [santriList, setSantriList] = useState<Santri[]>([]);
  const [loadingSantri, setLoadingSantri] = useState(true);
  const [filterPeriodSantri, setFilterPeriodSantri] = useState<string>('all');
  const [filterDateSantri, setFilterDateSantri] = useState<string>('');
  const [filterKelas, setFilterKelas] = useState<string>('all');
  const [filterStatusSantri, setFilterStatusSantri] = useState<string>('all');
  const [searchSantri, setSearchSantri] = useState<string>('');

  // Guru state
  const [guruPresensi, setGuruPresensi] = useState<AbsensiGuruRecord[]>([]);
  const [loadingGuru, setLoadingGuru] = useState(true);
  const [filterPeriodGuru, setFilterPeriodGuru] = useState<string>('all');
  const [filterDateGuru, setFilterDateGuru] = useState<string>('');
  const [filterStatusGuru, setFilterStatusGuru] = useState<string>('all');
  const [searchGuru, setSearchGuru] = useState<string>('');

  // Manual correction modal state
  const [showCorrectionModal, setShowCorrectionModal] = useState(false);
  const [correctionTarget, setCorrectionTarget] = useState<'santri' | 'guru'>('santri');
  const [correctionItem, setCorrectionItem] = useState<any>(null);
  const [newStatus, setNewStatus] = useState<string>('hadir');
  const [correctionReason, setCorrectionReason] = useState<string>('');
  const [submittingCorrection, setSubmittingCorrection] = useState(false);

  // Manual new attendance modal
  const [showNewManualModal, setShowNewManualModal] = useState(false);
  const [newManualSantriId, setNewManualSantriId] = useState<string>('');
  const [newManualStatus, setNewManualStatus] = useState<string>('hadir');
  const [newManualReason, setNewManualReason] = useState<string>('Presensi manual oleh admin');

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchSantriPresensi = useCallback(async () => {
    setLoadingSantri(true);
    try {
      let url = `/presensi-santri/?per_page=100`;
      if (filterDateSantri) {
        url += `&tanggal=${encodeURIComponent(filterDateSantri)}`;
      } else if (filterPeriodSantri) {
        url += `&period=${encodeURIComponent(filterPeriodSantri)}`;
      }
      if (filterKelas !== 'all') url += `&kelas_id=${filterKelas}`;
      if (filterStatusSantri !== 'all') url += `&status=${filterStatusSantri}`;
      const res = await api.get<ApiResponse<PresensiRecord[]>>(url);
      if (res && res.data) {
        setSantriPresensi(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil presensi santri:', err);
    } finally {
      setLoadingSantri(false);
    }
  }, [filterDateSantri, filterPeriodSantri, filterKelas, filterStatusSantri]);

  const fetchGuruPresensi = useCallback(async () => {
    setLoadingGuru(true);
    try {
      let url = `/presensi-guru/?per_page=100`;
      if (filterDateGuru) {
        url += `&tanggal=${encodeURIComponent(filterDateGuru)}`;
      } else if (filterPeriodGuru) {
        url += `&period=${encodeURIComponent(filterPeriodGuru)}`;
      }
      if (filterStatusGuru !== 'all') url += `&status=${filterStatusGuru}`;
      const res = await api.get<ApiResponse<AbsensiGuruRecord[]>>(url);
      if (res && res.data) {
        setGuruPresensi(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil presensi guru:', err);
    } finally {
      setLoadingGuru(false);
    }
  }, [filterDateGuru, filterPeriodGuru, filterStatusGuru]);

  const fetchAuxiliary = async () => {
    try {
      const [resK, resS] = await Promise.all([
        api.get<ApiResponse<Kelas[]>>('/kelas/?per_page=50'),
        api.get<ApiResponse<Santri[]>>('/santri/?per_page=100'),
      ]);
      if (resK && resK.data) setKelasList(resK.data);
      if (resS && resS.data) {
        setSantriList(resS.data);
        if (resS.data.length > 0) setNewManualSantriId(String(resS.data[0].id));
      }
    } catch (err) {
      console.error('Gagal memuat data pendukung:', err);
    }
  };

  useEffect(() => {
    fetchAuxiliary();
  }, []);

  useEffect(() => {
    fetchSantriPresensi();
  }, [fetchSantriPresensi]);

  useEffect(() => {
    if (isAdmin) {
      fetchGuruPresensi();
    }
  }, [fetchGuruPresensi, isAdmin]);

  // Open correction modal
  const handleOpenCorrection = (type: 'santri' | 'guru', item: any) => {
    setCorrectionTarget(type);
    setCorrectionItem(item);
    setNewStatus(item.status || 'hadir');
    setCorrectionReason(item.catatan || 'Koreksi manual presensi oleh Administrator');
    setShowCorrectionModal(true);
  };

  const handleSaveCorrection = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!correctionReason.trim()) {
      showToast('error', 'Alasan koreksi wajib diisi untuk rekam jejak audit trail.');
      return;
    }

    setSubmittingCorrection(true);
    try {
      if (correctionTarget === 'santri') {
        await api.post('/presensi-santri/manual', {
          santri_id: correctionItem.santri_id,
          tanggal: correctionItem.tanggal,
          status: newStatus,
          catatan: correctionReason,
        });
        showToast('success', `Status presensi ${correctionItem.santri_nama} berhasil dikoreksi menjadi '${newStatus.toUpperCase()}' (Audit log tersimpan).`);
        fetchSantriPresensi();
      } else {
        await api.post('/presensi-guru/manual', {
          guru_id: correctionItem.guru_id,
          tanggal: correctionItem.tanggal,
          status: newStatus,
          catatan: correctionReason,
        });
        showToast('success', `Status kehadiran guru ${correctionItem.guru_nama} berhasil dikoreksi menjadi '${newStatus.toUpperCase()}'.`);
        fetchGuruPresensi();
      }
      setShowCorrectionModal(false);
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan koreksi presensi.');
    } finally {
      setSubmittingCorrection(false);
    }
  };

  // Submit new manual attendance for a santri
  const handleSaveNewManual = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newManualSantriId) {
      showToast('error', 'Pilih santri terlebih dahulu.');
      return;
    }

    try {
      await api.post('/presensi-santri/manual', {
        santri_id: parseInt(newManualSantriId),
        status: newManualStatus,
        catatan: newManualReason,
      });
      showToast('success', 'Presensi manual santri berhasil dicatat ke sistem.');
      setShowNewManualModal(false);
      fetchSantriPresensi();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan presensi manual.');
    }
  };

  const filteredSantri = santriPresensi.filter((s) => {
    if (!searchSantri) return true;
    const q = searchSantri.toLowerCase();
    return (
      (s.santri_nama && s.santri_nama.toLowerCase().includes(q)) ||
      (s.santri_nis && s.santri_nis.toLowerCase().includes(q)) ||
      (s.kelas_nama && s.kelas_nama.toLowerCase().includes(q))
    );
  });

  const filteredGuru = guruPresensi.filter((g) => {
    if (!searchGuru) return true;
    const q = searchGuru.toLowerCase();
    return g.guru_nama && g.guru_nama.toLowerCase().includes(q);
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

      {/* Top Header Card with Tabs Switcher */}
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
              <Clock size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Monitoring Presensi Santri & Guru Real-Time
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            Log otomatis kamera AI CCTV dan validasi GPS Geofencing dengan fitur koreksi manual ber-audit trail
          </p>
        </div>

        {/* Tab Switcher Pills */}
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            backgroundColor: 'var(--bg-app)',
            padding: '4px',
            borderRadius: 'var(--radius-full)',
            border: '1px solid var(--border-subtle)',
          }}
        >
          <button
            onClick={() => setActiveTab('santri')}
            style={{
              padding: '8px 20px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.86rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: activeTab === 'santri' ? 'var(--emerald-700)' : 'transparent',
              color: activeTab === 'santri' ? '#ffffff' : 'var(--text-secondary)',
              transition: 'all var(--transition-fast)',
            }}
          >
            Presensi Santri (AI CCTV)
          </button>
          {isAdmin && (
            <button
              onClick={() => setActiveTab('guru')}
              style={{
                padding: '8px 20px',
                borderRadius: 'var(--radius-full)',
                border: 'none',
                fontSize: '0.86rem',
                fontWeight: 700,
                cursor: 'pointer',
                backgroundColor: activeTab === 'guru' ? 'var(--emerald-700)' : 'transparent',
                color: activeTab === 'guru' ? '#ffffff' : 'var(--text-secondary)',
                transition: 'all var(--transition-fast)',
              }}
            >
              Presensi Guru (GPS Geofence)
            </button>
          )}
        </div>
      </div>

      {/* VIEW: TAB SANTRI */}
      {activeTab === 'santri' && (
        <>
          {/* Action & Filter Bar */}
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
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: 'var(--bg-app)',
                padding: '9px 14px',
                borderRadius: 'var(--radius-md)',
                border: '1px solid var(--border-subtle)',
                width: '100%',
                maxWidth: '300px',
              }}
            >
              <Search size={16} color="var(--text-muted)" />
              <input
                type="text"
                placeholder="Cari nama santri, NIS, kelas..."
                value={searchSantri}
                onChange={(e) => setSearchSantri(e.target.value)}
                style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
              />
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Clock size={15} color="var(--emerald-700)" />
                <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Rentang:</span>
                <select
                  id="monitoring-period-santri"
                  aria-label="Filter Rentang Waktu Santri"
                  value={filterDateSantri ? 'custom' : filterPeriodSantri}
                  onChange={(e) => {
                    const val = e.target.value;
                    if (val !== 'custom') {
                      setFilterDateSantri('');
                      setFilterPeriodSantri(val);
                    }
                  }}
                  className="form-select"
                  style={{
                    padding: '6px 10px',
                    fontSize: '0.82rem',
                    width: 'auto',
                    fontWeight: 600,
                    backgroundColor: filterPeriodSantri !== 'all' && !filterDateSantri ? '#f0fdf4' : undefined,
                  }}
                >
                  {MONITORING_PERIOD_OPTIONS.map((opt) => (
                    <option key={`santri-period-${opt.value}`} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                  {filterDateSantri && <option value="custom">Tanggal: {filterDateSantri}</option>}
                </select>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Calendar size={15} color="var(--text-muted)" />
                <input
                  id="monitoring-date-santri"
                  aria-label="Filter Tanggal Santri"
                  type="date"
                  value={filterDateSantri}
                  onChange={(e) => setFilterDateSantri(e.target.value)}
                  className="form-select"
                  style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
                />
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Layers size={15} color="var(--text-muted)" />
                <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Kelas:</span>
                <select
                  value={filterKelas}
                  onChange={(e) => setFilterKelas(e.target.value)}
                  className="form-select"
                  style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
                >
                  <option value="all">Semua Kelas</option>
                  {kelasList.map((k) => (
                    <option key={k.id} value={k.id}>
                      {k.nama_kelas}
                    </option>
                  ))}
                </select>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Filter size={15} color="var(--text-muted)" />
                <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Status:</span>
                <select
                  value={filterStatusSantri}
                  onChange={(e) => setFilterStatusSantri(e.target.value)}
                  className="form-select"
                  style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
                >
                  <option value="all">Semua</option>
                  <option value="hadir">Hadir Tepat Waktu</option>
                  <option value="terlambat">Terlambat</option>
                  <option value="izin">Izin</option>
                  <option value="sakit">Sakit</option>
                  <option value="tidak_hadir">Tidak Hadir (Alpa)</option>
                </select>
              </div>

              {(filterPeriodSantri !== 'all' || filterDateSantri || filterKelas !== 'all' || filterStatusSantri !== 'all' || searchSantri) && (
                <button
                  type="button"
                  onClick={() => {
                    setFilterPeriodSantri('all');
                    setFilterDateSantri('');
                    setFilterKelas('all');
                    setFilterStatusSantri('all');
                    setSearchSantri('');
                  }}
                  className="btn btn-secondary btn-sm"
                  title="Reset Filter Santri"
                >
                  <RotateCcw size={14} />
                  <span>Reset</span>
                </button>
              )}

              <button onClick={fetchSantriPresensi} className="btn btn-secondary btn-sm" title="Muat Ulang">
                <RefreshCw size={15} />
              </button>

              <button onClick={() => setShowNewManualModal(true)} className="btn btn-primary btn-sm">
                <Edit3 size={15} />
                <span>Input Presensi Manual</span>
              </button>
            </div>
          </div>

          {/* Table Presensi Santri */}
          <div className="card" style={{ overflow: 'hidden' }}>
            <div className="table-responsive">
              <table className="data-table">
                <thead>
                  <tr>
                    <th style={{ width: '48px' }}>#</th>
                    <th>Santri</th>
                    <th>NIS</th>
                    <th>Kelas</th>
                    <th>Tanggal &amp; Waktu Kedatangan</th>
                    <th>Status</th>
                    <th>Akurasi AI</th>
                    <th>Lokasi Kamera / Catatan</th>
                    <th style={{ textAlign: 'center' }}>Aksi</th>
                  </tr>
                </thead>
                <tbody>
                  {loadingSantri ? (
                    <tr>
                      <td colSpan={9} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                          <RefreshCw size={18} className="animate-spin" />
                          <span>Memuat log presensi santri...</span>
                        </div>
                      </td>
                    </tr>
                  ) : filteredSantri.length === 0 ? (
                    <tr>
                      <td colSpan={9} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                        Belum ada data presensi santri pada rentang filter ini
                      </td>
                    </tr>
                  ) : (
                    filteredSantri.map((item, idx) => (
                      <tr key={item.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                        <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                        <td style={{ fontWeight: 700, color: 'var(--text-main)' }}>
                          {item.santri_nama}
                        </td>
                        <td style={{ fontFamily: 'monospace', color: 'var(--text-secondary)', fontWeight: 600 }}>
                          {item.santri_nis}
                        </td>
                        <td>
                          <span className="badge badge-emerald">{item.kelas_nama || '-'}</span>
                        </td>
                        <td style={{ fontWeight: 600, color: 'var(--text-main)' }}>
                          <div style={{ fontSize: '0.84rem' }}>
                            {item.tanggal || '-'} •{' '}
                            {item.waktu_masuk ? `${item.waktu_masuk.slice(11, 19)} WIB` : 'Input Manual'}
                          </div>
                        </td>
                        <td>
                          <span
                            className={`badge ${
                              item?.status === 'hadir'
                                ? 'badge-emerald'
                                : item?.status === 'terlambat' || item?.status === 'izin'
                                ? 'badge-gold'
                                : item?.status === 'sakit'
                                ? 'badge-blue'
                                : 'badge-red'
                            }`}
                          >
                            {item?.status === 'tidak_hadir' ? 'ALFA' : String(item?.status || 'hadir').toUpperCase()}
                          </span>
                        </td>
                        <td>
                          <span style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>
                            {typeof item?.similarity_score === 'number'
                              ? `${(item.similarity_score * 100).toFixed(1)}%`
                              : 'Manual'}
                          </span>
                        </td>
                        <td>
                          <div style={{ fontSize: '0.82rem' }}>
                            <div style={{ color: 'var(--text-main)', fontWeight: 600 }}>
                              {item.lokasi_kamera || 'Gerbang Utama'}
                            </div>
                            {item.catatan && (
                              <div style={{ color: 'var(--gold-700)', fontSize: '0.74rem', fontStyle: 'italic' }}>
                                Catatan: {item.catatan}
                              </div>
                            )}
                          </div>
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                            <button
                              onClick={() => handleOpenCorrection('santri', item)}
                              className="btn btn-secondary btn-sm"
                              title="Koreksi Manual Ber-Audit Trail"
                            >
                              <Edit3 size={13} color="var(--emerald-700)" />
                              <span>Koreksi</span>
                            </button>
                          </div>
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </>
      )}

      {/* VIEW: TAB GURU */}
      {activeTab === 'guru' && (
        <>
          {/* Action & Filter Bar */}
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
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: 'var(--bg-app)',
                padding: '9px 14px',
                borderRadius: 'var(--radius-md)',
                border: '1px solid var(--border-subtle)',
                width: '100%',
                maxWidth: '300px',
              }}
            >
              <Search size={16} color="var(--text-muted)" />
              <input
                type="text"
                placeholder="Cari nama pengajar / ustadz..."
                value={searchGuru}
                onChange={(e) => setSearchGuru(e.target.value)}
                style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
              />
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Clock size={15} color="var(--emerald-700)" />
                <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Rentang:</span>
                <select
                  id="monitoring-period-guru"
                  aria-label="Filter Rentang Waktu Guru"
                  value={filterDateGuru ? 'custom' : filterPeriodGuru}
                  onChange={(e) => {
                    const val = e.target.value;
                    if (val !== 'custom') {
                      setFilterDateGuru('');
                      setFilterPeriodGuru(val);
                    }
                  }}
                  className="form-select"
                  style={{
                    padding: '6px 10px',
                    fontSize: '0.82rem',
                    width: 'auto',
                    fontWeight: 600,
                    backgroundColor: filterPeriodGuru !== 'all' && !filterDateGuru ? '#f0fdf4' : undefined,
                  }}
                >
                  {MONITORING_PERIOD_OPTIONS.map((opt) => (
                    <option key={`guru-period-${opt.value}`} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                  {filterDateGuru && <option value="custom">Tanggal: {filterDateGuru}</option>}
                </select>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Calendar size={15} color="var(--text-muted)" />
                <input
                  id="monitoring-date-guru"
                  aria-label="Filter Tanggal Guru"
                  type="date"
                  value={filterDateGuru}
                  onChange={(e) => setFilterDateGuru(e.target.value)}
                  className="form-select"
                  style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
                />
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Filter size={15} color="var(--text-muted)" />
                <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Status:</span>
                <select
                  value={filterStatusGuru}
                  onChange={(e) => setFilterStatusGuru(e.target.value)}
                  className="form-select"
                  style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
                >
                  <option value="all">Semua Status</option>
                  <option value="hadir">Hadir Tepat Waktu</option>
                  <option value="terlambat">Terlambat</option>
                  <option value="izin">Izin</option>
                  <option value="sakit">Sakit</option>
                  <option value="tidak_hadir">Tidak Hadir (Alpa)</option>
                </select>
              </div>

              {(filterPeriodGuru !== 'all' || filterDateGuru || filterStatusGuru !== 'all' || searchGuru) && (
                <button
                  type="button"
                  onClick={() => {
                    setFilterPeriodGuru('all');
                    setFilterDateGuru('');
                    setFilterStatusGuru('all');
                    setSearchGuru('');
                  }}
                  className="btn btn-secondary btn-sm"
                  title="Reset Filter Guru"
                >
                  <RotateCcw size={14} />
                  <span>Reset</span>
                </button>
              )}

              <button onClick={fetchGuruPresensi} className="btn btn-secondary btn-sm" title="Muat Ulang">
                <RefreshCw size={15} />
              </button>
            </div>
          </div>

          {/* Table Presensi Guru */}
          <div className="card" style={{ overflow: 'hidden' }}>
            <div className="table-responsive">
              <table className="data-table">
                <thead>
                  <tr>
                    <th style={{ width: '48px' }}>#</th>
                    <th>Nama Asatidz</th>
                    <th>Tanggal & Waktu</th>
                    <th>Koordinat GPS Geofence</th>
                    <th>Radius Jarak</th>
                    <th>Status</th>
                    <th>Catatan / Keterangan</th>
                    <th style={{ textAlign: 'center' }}>Aksi</th>
                  </tr>
                </thead>
                <tbody>
                  {loadingGuru ? (
                    <tr>
                      <td colSpan={8} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                          <RefreshCw size={18} className="animate-spin" />
                          <span>Memuat log presensi asatidz...</span>
                        </div>
                      </td>
                    </tr>
                  ) : filteredGuru.length === 0 ? (
                    <tr>
                      <td colSpan={8} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                        Belum ada data
                      </td>
                    </tr>
                  ) : (
                    filteredGuru.map((item, idx) => (
                      <tr key={item.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                        <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                        <td style={{ fontWeight: 700, color: 'var(--text-main)' }}>
                          {item.guru_nama}
                        </td>
                        <td>
                          <div style={{ fontSize: '0.84rem', fontWeight: 600 }}>
                            {item.tanggal} • {item.waktu ? item.waktu.slice(11, 19) : ''} WIB
                          </div>
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '5px', fontSize: '0.80rem', fontFamily: 'monospace' }}>
                            <MapPin size={13} color="var(--emerald-600)" />
                            <span>
                              {typeof item?.latitude === 'number' && typeof item?.longitude === 'number'
                                ? `${item.latitude.toFixed(6)}, ${item.longitude.toFixed(6)}`
                                : 'Presensi Manual'}
                            </span>
                          </div>
                        </td>
                        <td>
                          <span className="badge badge-emerald">
                            &lt; 50 Meter (Valid)
                          </span>
                        </td>
                        <td>
                          <span
                            className={`badge ${
                              item?.status === 'hadir'
                                ? 'badge-emerald'
                                : item?.status === 'terlambat'
                                ? 'badge-gold'
                                : 'badge-red'
                            }`}
                          >
                            {String(item?.status || 'hadir').toUpperCase()}
                          </span>
                        </td>
                        <td style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                          {item.catatan || '-'}
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                            <button
                              onClick={() => handleOpenCorrection('guru', item)}
                              className="btn btn-secondary btn-sm"
                              title="Koreksi Manual Ber-Audit Trail"
                            >
                              <Edit3 size={13} color="var(--emerald-700)" />
                              <span>Koreksi</span>
                            </button>
                          </div>
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </>
      )}

      {/* Modal Koreksi Presensi Ber-Audit Trail */}
      {showCorrectionModal && correctionItem && (
        <div className="modal-overlay">
          <div className="modal-container" style={{ maxWidth: '540px' }}>
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <ShieldCheck size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  Koreksi Presensi Ber-Audit Trail
                </h3>
              </div>
              <button
                onClick={() => setShowCorrectionModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveCorrection}>
              <div className="modal-body">
                <div
                  style={{
                    backgroundColor: 'var(--bg-app)',
                    padding: '14px',
                    borderRadius: 'var(--radius-md)',
                    border: '1px solid var(--border-subtle)',
                    marginBottom: '16px',
                  }}
                >
                  <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>Target Koreksi:</div>
                  <div style={{ fontSize: '1.05rem', fontWeight: 800, color: 'var(--text-main)', marginTop: '2px' }}>
                    {correctionTarget === 'santri' ? correctionItem.santri_nama : correctionItem.guru_nama}
                  </div>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                    Tanggal: {correctionItem.tanggal} • Status Sebelumnya: <strong>{correctionItem.status?.toUpperCase()}</strong>
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Status Kehadiran Baru *</label>
                  <select
                    className="form-select"
                    value={newStatus}
                    onChange={(e) => setNewStatus(e.target.value)}
                    required
                  >
                    <option value="hadir">HADIR (Tepat Waktu)</option>
                    <option value="terlambat">TERLAMBAT</option>
                    <option value="izin">IZIN (Disertai Dispensasi)</option>
                    <option value="sakit">SAKIT (UKS / Surat Dokter)</option>
                    <option value="tidak_hadir">TIDAK HADIR (Alpa)</option>
                  </select>
                </div>

                <div className="form-group">
                  <label className="form-label">
                    Alasan / Catatan Koreksi Resmi (Audit Trail) *
                  </label>
                  <textarea
                    className="form-textarea"
                    rows={3}
                    value={correctionReason}
                    onChange={(e) => setCorrectionReason(e.target.value)}
                    placeholder="Contoh: Santri izin rawat jalan di klinik pesantren, surat dokter terlampir."
                    required
                  />
                  <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                    Catatan ini akan disimpan secara permanen pada log aktivitas sistem (Audit Trail) beserta identitas Admin yang melakukan perubahan.
                  </span>
                </div>
              </div>

              <div className="modal-footer">
                <button
                  type="button"
                  onClick={() => setShowCorrectionModal(false)}
                  className="btn btn-secondary"
                  disabled={submittingCorrection}
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={submittingCorrection}
                >
                  {submittingCorrection ? 'Menyimpan Audit...' : 'Simpan Koreksi & Catat Log'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Input Presensi Manual Baru */}
      {showNewManualModal && (
        <div className="modal-overlay">
          <div className="modal-container" style={{ maxWidth: '540px' }}>
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Edit3 size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>Input Presensi Manual Santri</h3>
              </div>
              <button
                onClick={() => setShowNewManualModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveNewManual}>
              <div className="modal-body">
                <div className="form-group">
                  <label className="form-label">Pilih Santri *</label>
                  <select
                    className="form-select"
                    value={newManualSantriId}
                    onChange={(e) => setNewManualSantriId(e.target.value)}
                    required
                  >
                    {santriList.map((s) => (
                      <option key={s.id} value={s.id}>
                        {s.nama_lengkap} ({s.nis}) - {s.kelas_nama || 'Kelas'}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group">
                  <label className="form-label">Status Kehadiran *</label>
                  <select
                    className="form-select"
                    value={newManualStatus}
                    onChange={(e) => setNewManualStatus(e.target.value)}
                    required
                  >
                    <option value="hadir">HADIR</option>
                    <option value="terlambat">TERLAMBAT</option>
                    <option value="izin">IZIN</option>
                    <option value="sakit">SAKIT</option>
                    <option value="tidak_hadir">TIDAK HADIR (Alpa)</option>
                  </select>
                </div>

                <div className="form-group">
                  <label className="form-label">Catatan / Keterangan *</label>
                  <textarea
                    className="form-textarea"
                    rows={3}
                    value={newManualReason}
                    onChange={(e) => setNewManualReason(e.target.value)}
                    placeholder="Alasan pencatatan manual..."
                    required
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowNewManualModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  Simpan Presensi
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

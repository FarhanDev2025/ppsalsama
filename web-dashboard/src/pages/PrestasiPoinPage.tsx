import React, { useState, useEffect, useMemo } from 'react';
import {
  GraduationCap,
  Award,
  BookOpen,
  Search,
  Plus,
  Edit2,
  Trash2,
  CheckCircle2,
  X,
  AlertTriangle,
  Loader,
  TrendingUp,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';
import type { ApiResponse } from '../types';

export interface NilaiItem {
  id: number;
  santri_id: number;
  santri_nama: string;
  santri_nis: string;
  kelas_id?: number;
  kelas_nama?: string;
  mapel_id?: number;
  mapel_nama?: string;
  guru_id?: number;
  guru_nama?: string;
  kategori_nilai: string;
  skor_nilai: number;
  keterangan?: string;
  tanggal: string;
  created_at?: string;
}

const KATEGORI_OPTIONS = [
  'Nilai Mingguan',
  'Nilai Bulanan',
  'Nilai Tahunan',
  'Nilai Ujian Semester 1',
  'Nilai Ujian Semester 2',
];

export const PrestasiPoinPage: React.FC = () => {
  const { user } = useAuth();
  const userRole = (user?.role || '').toLowerCase();
  const isAdmin = userRole === 'admin';
  const isGuru = userRole === 'guru' || userRole === 'dewan_guru';
  const isSantri = userRole === 'santri';
  const isWali = userRole === 'wali' || userRole === 'wali_santri';
  // Eksklusif Guru Pengampu (Admin bersifat Read-Only untuk nilai)
  const canInputNilai = isGuru;

  const [items, setItems] = useState<NilaiItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [filterKategori, setFilterKategori] = useState<string>('all');
  const [filterKelas, setFilterKelas] = useState<string>('all');

  // Dropdown options
  const [santriList, setSantriList] = useState<any[]>([]);
  const [kelasList, setKelasList] = useState<any[]>([]);
  const [mapelList, setMapelList] = useState<any[]>([]);
  const [guruList, setGuruList] = useState<any[]>([]);

  // Modal form states
  const [showModal, setShowModal] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [formData, setFormData] = useState({
    santri_id: '',
    kelas_id: '',
    mapel_id: '',
    guru_id: '',
    kategori_nilai: 'Nilai Mingguan',
    skor_nilai: '85',
    keterangan: '',
    tanggal: new Date().toISOString().split('T')[0],
  });

  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchNilai = async () => {
    setLoading(true);
    try {
      let url = '/nilai/';
      const params: string[] = [];
      if (filterKategori !== 'all') params.push(`kategori_nilai=${encodeURIComponent(filterKategori)}`);
      if (filterKelas !== 'all') params.push(`kelas_id=${filterKelas}`);
      if (params.length > 0) url += `?${params.join('&')}`;

      const res = await api.get<{ success: boolean; data: NilaiItem[] }>(url);
      setItems(res?.data || []);
    } catch (err: any) {
      console.error('Error fetching nilai:', err);
      setItems([]);
    } finally {
      setLoading(false);
    }
  };

  const fetchDropdowns = async () => {
    if (!canInputNilai) return;
    try {
      const [resSantri, resKelas, resMapel, resGuru] = await Promise.all([
        api.get<ApiResponse<any[]>>('/santri/?per_page=100').catch(() => ({ data: [] })),
        api.get<ApiResponse<any[]>>('/kelas/?per_page=100').catch(() => ({ data: [] })),
        api.get<ApiResponse<any[]>>('/mata-pelajaran/?per_page=100').catch(() => ({ data: [] })),
        api.get<ApiResponse<any[]>>('/guru/?per_page=100').catch(() => ({ data: [] })),
      ]);
      setSantriList(resSantri.data || []);
      setKelasList(resKelas.data || []);
      setMapelList(resMapel.data || []);
      setGuruList(resGuru.data || []);
    } catch (_) {}
  };

  useEffect(() => {
    fetchNilai();
  }, [filterKategori, filterKelas]);

  useEffect(() => {
    fetchDropdowns();
  }, []);

  const filteredItems = useMemo(() => {
    return items.filter((item) => {
      if (search) {
        const q = search.toLowerCase();
        const match =
          item.santri_nama.toLowerCase().includes(q) ||
          item.santri_nis.toLowerCase().includes(q) ||
          (item.mapel_nama && item.mapel_nama.toLowerCase().includes(q)) ||
          (item.guru_nama && item.guru_nama.toLowerCase().includes(q)) ||
          (item.kelas_nama && item.kelas_nama.toLowerCase().includes(q));
        if (!match) return false;
      }
      return true;
    });
  }, [items, search]);

  const stats = useMemo(() => {
    if (items.length === 0) return { avg: 0, total: 0, max: 0, min: 0 };
    const scores = items.map((i) => i.skor_nilai);
    const sum = scores.reduce((a, b) => a + b, 0);
    return {
      avg: Math.round((sum / scores.length) * 10) / 10,
      total: items.length,
      max: Math.max(...scores),
      min: Math.min(...scores),
    };
  }, [items]);

  const handleOpenAdd = () => {
    setIsEditing(false);
    setEditingId(null);
    setFormData({
      santri_id: santriList.length > 0 ? String(santriList[0].id) : '',
      kelas_id: kelasList.length > 0 ? String(kelasList[0].id) : '',
      mapel_id: mapelList.length > 0 ? String(mapelList[0].id) : '',
      guru_id: guruList.length > 0 ? String(guruList[0].id) : '',
      kategori_nilai: 'Nilai Mingguan',
      skor_nilai: '85',
      keterangan: '',
      tanggal: new Date().toISOString().split('T')[0],
    });
    setShowModal(true);
  };

  const handleOpenEdit = (item: NilaiItem) => {
    setIsEditing(true);
    setEditingId(item.id);
    setFormData({
      santri_id: String(item.santri_id),
      kelas_id: item.kelas_id ? String(item.kelas_id) : '',
      mapel_id: item.mapel_id ? String(item.mapel_id) : '',
      guru_id: item.guru_id ? String(item.guru_id) : '',
      kategori_nilai: item.kategori_nilai,
      skor_nilai: String(item.skor_nilai),
      keterangan: item.keterangan || '',
      tanggal: item.tanggal,
    });
    setShowModal(true);
  };

  const handleDelete = async (id: number) => {
    if (!window.confirm('Apakah Anda yakin ingin menghapus catatan nilai ini?')) return;
    try {
      await api.delete(`/nilai/${id}`);
      showToast('success', 'Catatan nilai berhasil dihapus.');
      fetchNilai();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus nilai.');
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.santri_id) {
      showToast('error', 'Silakan pilih santri terlebih dahulu.');
      return;
    }
    setSubmitting(true);
    try {
      const payload: any = {
        santri_id: parseInt(formData.santri_id),
        kategori_nilai: formData.kategori_nilai,
        skor_nilai: parseFloat(formData.skor_nilai) || 0,
        keterangan: formData.keterangan || null,
        tanggal: formData.tanggal,
      };
      if (formData.kelas_id) payload.kelas_id = parseInt(formData.kelas_id);
      if (formData.mapel_id) payload.mapel_id = parseInt(formData.mapel_id);
      if (formData.guru_id && isAdmin) payload.guru_id = parseInt(formData.guru_id);

      if (isEditing && editingId) {
        await api.put(`/nilai/${editingId}`, payload);
        showToast('success', 'Nilai akademik berhasil diperbarui.');
      } else {
        await api.post('/nilai/', payload);
        showToast('success', 'Nilai akademik berhasil dicatat.');
      }
      setShowModal(false);
      fetchNilai();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan nilai akademik.');
    } finally {
      setSubmitting(false);
    }
  };

  const getScoreBadge = (skor: number) => {
    if (skor >= 85) return { bg: '#d1fae5', color: '#065f46', border: '#a7f3d0', grade: 'A' };
    if (skor >= 75) return { bg: '#dbeafe', color: '#1e40af', border: '#bfdbfe', grade: 'B' };
    if (skor >= 65) return { bg: '#fef3c7', color: '#92400e', border: '#fde68a', grade: 'C' };
    return { bg: '#fee2e2', color: '#991b1b', border: '#fecaca', grade: 'D' };
  };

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
          {feedback.type === 'success' ? <CheckCircle2 size={18} /> : <AlertTriangle size={18} />}
          <span>{feedback.message}</span>
        </div>
      )}

      {/* Header Banner */}
      <div
        style={{
          background: 'linear-gradient(135deg, var(--emerald-800) 0%, var(--emerald-950) 100%)',
          borderRadius: 'var(--radius-xl)',
          padding: '28px 32px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '16px',
          boxShadow: 'var(--shadow-emerald)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: 'var(--radius-md)',
              background: 'linear-gradient(135deg, var(--gold-400) 0%, var(--gold-600) 100%)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-gold)',
            }}
          >
            <GraduationCap size={30} color="#064E3B" />
          </div>
          <div>
            <h1 style={{ fontSize: '1.5rem', fontWeight: 800, color: '#ffffff', margin: '0 0 4px 0' }}>
              {isSantri
                ? 'Rekapan Nilai & Ujian Santri'
                : isWali
                ? 'Rekapan Nilai & Ujian Ananda'
                : 'Nilai Akademik & Rekapan Ujian'}
            </h1>
            <p style={{ color: 'var(--emerald-300)', fontSize: '0.88rem', margin: 0 }}>
              {isSantri
                ? 'Pantau perolehan nilai Mingguan, Bulanan, Tahunan, dan Semester 1 & 2 Anda'
                : isWali
                ? 'Pantau perkembangan hasil belajar dan evaluasi ujian putra/putri Anda'
                : 'Pencatatan dan rekapan nilai santri (Mingguan, Bulanan, Tahunan, Semester 1 & 2)'}
            </p>
          </div>
        </div>

        {canInputNilai && (
          <button
            onClick={handleOpenAdd}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              background: 'linear-gradient(135deg, var(--gold-400), var(--gold-600))',
              color: '#064E3B',
              fontWeight: 800,
              fontSize: '0.88rem',
              border: 'none',
              borderRadius: 'var(--radius-md)',
              padding: '11px 22px',
              cursor: 'pointer',
              boxShadow: 'var(--shadow-gold)',
            }}
          >
            <Plus size={18} />
            <span>Input Nilai Santri</span>
          </button>
        )}

        {isAdmin && (
          <div
            style={{
              padding: '8px 16px',
              backgroundColor: 'rgba(255, 255, 255, 0.12)',
              border: '1px solid rgba(255, 255, 255, 0.25)',
              borderRadius: 'var(--radius-full)',
              color: '#ffffff',
              fontSize: '0.82rem',
              fontWeight: 700,
            }}
          >
            Mode Admin: Rekap Nilai Read-Only (Hak Input Khusus Guru Pengampu)
          </div>
        )}
      </div>

      {/* Stat Cards */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Rata-rata Nilai</span>
            <TrendingUp size={18} color="var(--emerald-600)" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
            {stats.avg}
          </div>
          <span style={{ fontSize: '0.74rem', color: stats.avg >= 75 ? '#059669' : '#d97706', fontWeight: 600 }}>
            {stats.avg >= 75 ? 'Predikat Baik' : stats.avg > 0 ? 'Perlu Ditingkatkan' : 'Belum ada data'}
          </span>
        </div>

        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Catatan Nilai</span>
            <BookOpen size={18} color="#3B82F6" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
            {stats.total}
          </div>
          <span style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>
            {stats.total > 0 ? 'Nilai terakumulasi' : 'Belum ada data'}
          </span>
        </div>

        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Nilai Tertinggi</span>
            <Award size={18} color="#D97706" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--emerald-700)' }}>
            {stats.max}
          </div>
          <span style={{ fontSize: '0.74rem', color: '#059669', fontWeight: 600 }}>Skor Maksimal</span>
        </div>

        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Nilai Terendah</span>
            <GraduationCap size={18} color="#8B5CF6" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: stats.min < 65 && stats.min > 0 ? '#DC2626' : 'var(--text-main)' }}>
            {stats.min}
          </div>
          <span style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>Skor Minimal</span>
        </div>
      </div>

      {/* Tabs Kategori Nilai */}
      <div style={{ display: 'flex', gap: '8px', overflowX: 'auto', paddingBottom: '4px' }}>
        <button
          onClick={() => setFilterKategori('all')}
          style={{
            padding: '8px 16px',
            borderRadius: '999px',
            fontSize: '0.82rem',
            fontWeight: 700,
            cursor: 'pointer',
            border: filterKategori === 'all' ? '1px solid var(--emerald-600)' : '1px solid var(--border)',
            background: filterKategori === 'all' ? 'var(--emerald-800)' : '#fff',
            color: filterKategori === 'all' ? '#fff' : 'var(--text-secondary)',
          }}
        >
          Semua Kategori ({items.length})
        </button>
        {KATEGORI_OPTIONS.map((kat) => {
          const count = items.filter((i) => i.kategori_nilai === kat).length;
          const isSelected = filterKategori === kat;
          return (
            <button
              key={kat}
              onClick={() => setFilterKategori(kat)}
              style={{
                padding: '8px 16px',
                borderRadius: '999px',
                fontSize: '0.82rem',
                fontWeight: 700,
                cursor: 'pointer',
                whiteSpace: 'nowrap',
                border: isSelected ? '1px solid var(--emerald-600)' : '1px solid var(--border)',
                background: isSelected ? 'var(--emerald-800)' : '#fff',
                color: isSelected ? '#fff' : 'var(--text-secondary)',
              }}
            >
              {kat} ({count})
            </button>
          );
        })}
      </div>

      {/* Search & Filter Bar */}
      <div
        className="card"
        style={{
          padding: '16px 20px',
          display: 'flex',
          alignItems: 'center',
          gap: '12px',
          flexWrap: 'wrap',
        }}
      >
        <div style={{ position: 'relative', flex: 1, minWidth: '220px' }}>
          <Search size={16} color="var(--text-muted)" style={{ position: 'absolute', left: '12px', top: '50%', transform: 'translateY(-50%)' }} />
          <input
            type="text"
            className="form-control"
            placeholder="Cari nama santri, NIS, mata pelajaran, atau guru..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            style={{ paddingLeft: '36px', fontSize: '0.85rem' }}
          />
        </div>

        {canInputNilai && kelasList.length > 0 && (
          <select
            className="form-select"
            value={filterKelas}
            onChange={(e) => setFilterKelas(e.target.value)}
            style={{ width: 'auto', minWidth: '160px', fontSize: '0.85rem' }}
          >
            <option value="all">Semua Kelas</option>
            {kelasList.map((k) => (
              <option key={k.id} value={k.id}>{k.nama_kelas}</option>
            ))}
          </select>
        )}

        <span style={{ fontSize: '0.82rem', color: 'var(--text-muted)', marginLeft: 'auto' }}>
          Menampilkan {filteredItems.length} catatan
        </span>
      </div>

      {/* Table Data Nilai */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ width: '50px' }}>No</th>
                <th>Santri</th>
                <th>Kelas</th>
                <th>Mata Pelajaran</th>
                <th>Guru Pengampu</th>
                <th>Kategori Nilai</th>
                <th style={{ textAlign: 'center' }}>Skor Nilai</th>
                <th>Tanggal / Periode</th>
                <th>Keterangan</th>
                {canInputNilai && <th style={{ textAlign: 'center' }}>Aksi</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={canInputNilai ? 10 : 9} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-muted)' }}>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <Loader size={18} style={{ animation: 'spin 0.8s linear infinite' }} />
                      <span>Memuat data nilai akademik...</span>
                    </div>
                  </td>
                </tr>
              ) : filteredItems.length === 0 ? (
                <tr>
                  <td colSpan={canInputNilai ? 10 : 9} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-muted)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                filteredItems.map((item, idx) => {
                  const badge = getScoreBadge(item.skor_nilai);
                  return (
                    <tr key={item.id}>
                      <td style={{ fontWeight: 600, color: 'var(--text-muted)' }}>{idx + 1}</td>
                      <td>
                        <div style={{ fontWeight: 700, color: 'var(--text-main)', fontSize: '0.90rem' }}>
                          {item.santri_nama}
                        </div>
                        <div style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>
                          NIS: {item.santri_nis}
                        </div>
                      </td>
                      <td>
                        <span style={{ fontWeight: 600, fontSize: '0.82rem', color: 'var(--emerald-800)' }}>
                          {item.kelas_nama || '-'}
                        </span>
                      </td>
                      <td>
                        <div style={{ fontWeight: 600, fontSize: '0.85rem' }}>{item.mapel_nama || '-'}</div>
                      </td>
                      <td>
                        <div style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>{item.guru_nama || '-'}</div>
                      </td>
                      <td>
                        <span
                          style={{
                            padding: '3px 10px',
                            borderRadius: '999px',
                            fontSize: '0.74rem',
                            fontWeight: 700,
                            backgroundColor: 'rgba(6, 78, 59, 0.08)',
                            color: 'var(--emerald-800)',
                            border: '1px solid rgba(6, 78, 59, 0.18)',
                            whiteSpace: 'nowrap',
                          }}
                        >
                          {item.kategori_nilai}
                        </span>
                      </td>
                      <td style={{ textAlign: 'center' }}>
                        <span
                          style={{
                            display: 'inline-block',
                            padding: '4px 12px',
                            borderRadius: '8px',
                            fontWeight: 800,
                            fontSize: '0.92rem',
                            backgroundColor: badge.bg,
                            color: badge.color,
                            border: `1px solid ${badge.border}`,
                          }}
                        >
                          {item.skor_nilai} <span style={{ fontSize: '0.72rem', opacity: 0.8 }}>({badge.grade})</span>
                        </span>
                      </td>
                      <td style={{ fontSize: '0.80rem', color: 'var(--text-secondary)' }}>
                        {item.tanggal}
                      </td>
                      <td style={{ fontSize: '0.80rem', color: 'var(--text-muted)', maxWidth: '200px' }}>
                        {item.keterangan || '-'}
                      </td>
                      {canInputNilai && (
                        <td style={{ textAlign: 'center' }}>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                            <button
                              onClick={() => handleOpenEdit(item)}
                              className="btn btn-sm"
                              style={{
                                padding: '4px 8px',
                                background: '#f1f5f9',
                                border: '1px solid #cbd5e1',
                                borderRadius: '6px',
                                color: '#475569',
                                cursor: 'pointer',
                              }}
                              title="Edit Nilai"
                            >
                              <Edit2 size={14} />
                            </button>
                            {isGuru && (
                              <button
                                onClick={() => handleDelete(item.id)}
                                className="btn btn-sm"
                                style={{
                                  padding: '4px 8px',
                                  background: '#fee2e2',
                                  border: '1px solid #fecaca',
                                  borderRadius: '6px',
                                  color: '#dc2626',
                                  cursor: 'pointer',
                                }}
                                title="Hapus Nilai"
                              >
                                <Trash2 size={14} />
                              </button>
                            )}
                          </div>
                        </td>
                      )}
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Modal Input / Edit Nilai */}
      {showModal && (
        <div className="modal-overlay" onClick={() => !submitting && setShowModal(false)}>
          <div
            className="modal-container"
            onClick={(e) => e.stopPropagation()}
            style={{ maxWidth: '540px', borderRadius: 'var(--radius-lg)' }}
          >
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <div
                  style={{
                    width: '36px',
                    height: '36px',
                    borderRadius: '8px',
                    background: 'linear-gradient(135deg, var(--gold-400), var(--gold-600))',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <GraduationCap size={20} color="#064E3B" />
                </div>
                <div>
                  <h3 style={{ margin: 0, fontSize: '1.15rem', fontWeight: 800 }}>
                    {isEditing ? 'Edit Nilai Akademik' : 'Input Nilai Akademik Santri'}
                  </h3>
                  <p style={{ margin: 0, fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                    Pilih kategori (Mingguan, Bulanan, Tahunan, Semester 1 & 2)
                  </p>
                </div>
              </div>
              <button
                className="btn-close"
                onClick={() => setShowModal(false)}
                disabled={submitting}
                style={{ background: 'none', border: 'none', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSubmit}>
              <div className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '14px', padding: '20px' }}>
                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                    Santri <span style={{ color: '#dc2626' }}>*</span>
                  </label>
                  <select
                    className="form-select"
                    value={formData.santri_id}
                    onChange={(e) => {
                      const sId = e.target.value;
                      const sObj = santriList.find((s) => String(s.id) === sId);
                      setFormData({
                        ...formData,
                        santri_id: sId,
                        kelas_id: sObj?.kelas_id ? String(sObj.kelas_id) : formData.kelas_id,
                      });
                    }}
                    required
                    style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                  >
                    <option value="">Pilih Santri...</option>
                    {santriList.map((s) => (
                      <option key={s.id} value={s.id}>
                        {s.nama_lengkap} (NIS: {s.nis}) {s.kelas_nama ? `— ${s.kelas_nama}` : ''}
                      </option>
                    ))}
                  </select>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Kelas / Rombel
                    </label>
                    <select
                      className="form-select"
                      value={formData.kelas_id}
                      onChange={(e) => setFormData({ ...formData, kelas_id: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    >
                      <option value="">Pilih Kelas...</option>
                      {kelasList.map((k) => (
                        <option key={k.id} value={k.id}>{k.nama_kelas}</option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Mata Pelajaran <span style={{ color: '#dc2626' }}>*</span>
                    </label>
                    <select
                      className="form-select"
                      value={formData.mapel_id}
                      onChange={(e) => setFormData({ ...formData, mapel_id: e.target.value })}
                      required
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    >
                      <option value="">Pilih Mata Pelajaran...</option>
                      {mapelList.map((m) => (
                        <option key={m.id} value={m.id}>{m.nama} ({m.kode})</option>
                      ))}
                    </select>
                  </div>
                </div>

                {isAdmin && (
                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Guru Pengampu
                    </label>
                    <select
                      className="form-select"
                      value={formData.guru_id}
                      onChange={(e) => setFormData({ ...formData, guru_id: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    >
                      <option value="">Pilih Guru Pengampu...</option>
                      {guruList.map((g) => (
                        <option key={g.id} value={g.id}>{g.nama_lengkap}</option>
                      ))}
                    </select>
                  </div>
                )}

                <div style={{ display: 'grid', gridTemplateColumns: '1.2fr 0.8fr', gap: '12px' }}>
                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Kategori Nilai <span style={{ color: '#dc2626' }}>*</span>
                    </label>
                    <select
                      className="form-select"
                      value={formData.kategori_nilai}
                      onChange={(e) => setFormData({ ...formData, kategori_nilai: e.target.value })}
                      required
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    >
                      {KATEGORI_OPTIONS.map((kat) => (
                        <option key={kat} value={kat}>{kat}</option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Skor Nilai (0-100) <span style={{ color: '#dc2626' }}>*</span>
                    </label>
                    <input
                      type="number"
                      step="0.1"
                      min="0"
                      max="100"
                      className="form-control"
                      value={formData.skor_nilai}
                      onChange={(e) => setFormData({ ...formData, skor_nilai: e.target.value })}
                      required
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    />
                  </div>
                </div>

                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                    Tanggal / Periode Penilaian <span style={{ color: '#dc2626' }}>*</span>
                  </label>
                  <input
                    type="date"
                    className="form-control"
                    value={formData.tanggal}
                    onChange={(e) => setFormData({ ...formData, tanggal: e.target.value })}
                    required
                    style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                  />
                </div>

                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                    Catatan / Keterangan Evaluasi
                  </label>
                  <textarea
                    className="form-control"
                    rows={2}
                    placeholder="Contoh: Sangat baik dalam pemahaman nahwu dan mufrodat."
                    value={formData.keterangan}
                    onChange={(e) => setFormData({ ...formData, keterangan: e.target.value })}
                    style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                  />
                </div>
              </div>

              <div className="modal-footer" style={{ padding: '16px 20px', borderTop: '1px solid var(--border-subtle)', display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  onClick={() => setShowModal(false)}
                  disabled={submitting}
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="btn btn-primary btn-sm"
                  disabled={submitting}
                  style={{
                    background: 'var(--emerald-800)',
                    color: '#fff',
                    fontWeight: 700,
                    display: 'flex',
                    alignItems: 'center',
                    gap: '6px',
                  }}
                >
                  {submitting ? <Loader size={16} style={{ animation: 'spin 0.8s linear infinite' }} /> : <Plus size={16} />}
                  <span>{submitting ? 'Menyimpan...' : (isEditing ? 'Simpan Perubahan' : 'Catat Nilai')}</span>
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

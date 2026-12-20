import React, { useState, useEffect, useCallback } from 'react';
import {
  Users,
  Plus,
  Search,
  Filter,
  Edit2,
  Trash2,
  ScanFace,
  CheckCircle2,
  XCircle,
  X,
  AlertTriangle,
  RefreshCw,
  UserCheck,
  Eye,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';
import type { Santri, Kelas, Jenjang, Wali, ApiResponse } from '../types';

export interface SantriPageProps {
  onNavigate?: (tab: string) => void;
}

export const SantriPage: React.FC<SantriPageProps> = ({ onNavigate }) => {
  const { user } = useAuth();
  const rawRole = (user?.role || (user as any)?.role_nama || '').toLowerCase();
  const isAdmin = rawRole === 'admin';
  const isGuru = rawRole === 'guru';
  const [santriList, setSantriList] = useState<Santri[]>([]);
  const [kelasList, setKelasList] = useState<Kelas[]>([]);
  const [jenjangList, setJenjangList] = useState<Jenjang[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterKelas, setFilterKelas] = useState<string>('all');
  const [filterGender, setFilterGender] = useState<string>('all');
  const [filterFace, setFilterFace] = useState<'not_registered' | 'registered' | 'all'>('not_registered');

  // Modal states
  const [showFormModal, setShowFormModal] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);

  // Form input states
  const [formData, setFormData] = useState<{
    nis: string;
    nama_lengkap: string;
    jenis_kelamin: string;
    tempat_lahir: string;
    tanggal_lahir: string;
    alamat: string;
    kelas_id: string;
    jenjang_id: string | number;
    password: string;
    confirm_password: string;
  }>({
    nis: '',
    nama_lengkap: '',
    jenis_kelamin: 'laki-laki',
    tempat_lahir: '',
    tanggal_lahir: '',
    alamat: '',
    kelas_id: '',
    jenjang_id: '',
    password: '',
    confirm_password: '',
  });

  // Detail & Wali states
  const [selectedSantri, setSelectedSantri] = useState<Santri | null>(null);
  const [santriWali, setSantriWali] = useState<Wali | null>(null);
  const [showDetailModal, setShowDetailModal] = useState(false);

  // Delete modal state
  const [deleteId, setDeleteId] = useState<number | null>(null);
  const [deleteName, setDeleteName] = useState<string>('');
  const [showDeleteModal, setShowDeleteModal] = useState(false);

  // Alert/Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchSantri = useCallback(async () => {
    setLoading(true);
    try {
      let url = `/santri/?per_page=100`;
      if (searchTerm) url += `&search=${encodeURIComponent(searchTerm)}`;
      if (filterKelas !== 'all') url += `&kelas_id=${filterKelas}`;
      if (filterGender !== 'all') url += `&jenis_kelamin=${filterGender}`;

      const res = await api.get<ApiResponse<Santri[]>>(url);
      if (res && res.data) {
        setSantriList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data santri:', err);
    } finally {
      setLoading(false);
    }
  }, [searchTerm, filterKelas, filterGender]);

  const fetchKelas = async () => {
    try {
      const res = await api.get<ApiResponse<Kelas[]>>('/kelas/?per_page=50');
      if (res && res.data) {
        setKelasList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil kelas:', err);
    }
  };

  const fetchJenjang = async () => {
    try {
      const res = await api.get<ApiResponse<Jenjang[]>>('/jenjang/?per_page=50');
      if (res && res.data) {
        setJenjangList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data jenjang:', err);
    }
  };

  useEffect(() => {
    fetchSantri();
    fetchKelas();
    fetchJenjang();
  }, [fetchSantri]);

  // SINKRONISASI KETAT: Auto-Refresh saat window browser mendapatkan fokus kembali (misal setelah registrasi di HP)
  useEffect(() => {
    const handleFocus = () => {
      fetchSantri();
    };
    const handleVisibility = () => {
      if (document.visibilityState === 'visible') {
        fetchSantri();
      }
    };
    window.addEventListener('focus', handleFocus);
    document.addEventListener('visibilitychange', handleVisibility);
    return () => {
      window.removeEventListener('focus', handleFocus);
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, [fetchSantri]);

  const handleOpenCreate = () => {
    setIsEditing(false);
    setEditingId(null);
    setFormData({
      nis: `NIS-${new Date().getFullYear()}-${String(santriList.length + 1).padStart(3, '0')}`,
      nama_lengkap: '',
      jenis_kelamin: 'laki-laki',
      tempat_lahir: 'Jakarta',
      tanggal_lahir: '2012-05-15',
      alamat: '',
      kelas_id: kelasList.length > 0 ? String(kelasList[0].id) : '',
      jenjang_id: jenjangList.length > 0 ? jenjangList[0].id : '',
      password: '',
      confirm_password: '',
    });
    setShowFormModal(true);
  };

  const handleOpenEdit = (s: Santri) => {
    setIsEditing(true);
    setEditingId(s.id);
    setFormData({
      nis: s.nis,
      nama_lengkap: s.nama_lengkap,
      jenis_kelamin: s.jenis_kelamin || 'laki-laki',
      tempat_lahir: s.tempat_lahir || '',
      tanggal_lahir: s.tanggal_lahir || '',
      alamat: s.alamat || '',
      kelas_id: s.kelas_id ? String(s.kelas_id) : '',
      jenjang_id: s.jenjang_id || (jenjangList.length > 0 ? jenjangList[0].id : ''),
      password: '',
      confirm_password: '',
    });
    setShowFormModal(true);
  };

  const handleSaveSantri = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.nama_lengkap || !formData.nis) {
      showToast('error', 'Harap isi NIS dan Nama Lengkap santri.');
      return;
    }

    if (!isEditing && !formData.password) {
      showToast('error', 'Kata sandi wajib diisi!');
      return;
    }

    if (formData.password && formData.password !== formData.confirm_password) {
      showToast('error', 'Konfirmasi kata sandi tidak cocok!');
      return;
    }

    if (!isEditing && formData.password !== formData.confirm_password) {
      showToast('error', 'Konfirmasi kata sandi tidak cocok!');
      return;
    }

    try {
      const payload: any = {
        nis: formData.nis,
        nama_lengkap: formData.nama_lengkap,
        jenis_kelamin: formData.jenis_kelamin,
        tempat_lahir: formData.tempat_lahir || undefined,
        tanggal_lahir: formData.tanggal_lahir || undefined,
        alamat: formData.alamat || undefined,
        kelas_id: formData.kelas_id ? parseInt(formData.kelas_id) : undefined,
        password: formData.password ? formData.password : undefined,
      };
      if (formData.jenjang_id) {
        payload.jenjang_id = Number(formData.jenjang_id);
      }

      if (isEditing && editingId) {
        await api.put(`/santri/${editingId}`, payload);
        showToast('success', `Data santri ${formData.nama_lengkap} berhasil diperbarui.`);
      } else {
        await api.post('/santri/', payload);
        showToast('success', `Santri ${formData.nama_lengkap} berhasil ditambahkan.`);
      }
      setShowFormModal(false);
      fetchSantri();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan data santri.');
    }
  };

  const handleOpenDetail = async (s: Santri) => {
    setSelectedSantri(s);
    setSantriWali(null);
    setShowDetailModal(true);
    try {
      const res = await api.get<ApiResponse<Wali[]>>(`/wali/?santri_id=${s.id}`);
      if (res && res.data && res.data.length > 0) {
        setSantriWali(res.data[0]);
      }
    } catch (err: any) {
      console.warn('Wali not found for santri', err);
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteId) return;
    try {
      await api.delete(`/santri/${deleteId}`);
      setSantriList((prev) => prev.filter((s) => s.id !== deleteId));
      showToast('success', `Data santri ${deleteName} berhasil dihapus.`);
      setShowDeleteModal(false);
      setDeleteId(null);
      await fetchSantri();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus data santri.');
    }
  };

  const handleDeleteFace = async (santri: Santri) => {
    if (!window.confirm(`Yakin ingin menghapus seluruh data biometrik wajah santri ${santri.nama_lengkap}?`)) {
      return;
    }
    try {
      await api.delete(`/face-enrollment/${santri.id}`);
      showToast('success', `Data biometrik ${santri.nama_lengkap} berhasil dihapus.`);
      await fetchSantri();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus data biometrik.');
    }
  };

  const totalSantri = santriList.length;
  const totalFaceReg = santriList.filter((s) => s.face_registered).length;
  const totalUnreg = santriList.filter((s) => !s.face_registered).length;
  const totalLaki = santriList.filter((s) => s.jenis_kelamin === 'laki-laki').length;
  const totalPerempuan = santriList.filter((s) => s.jenis_kelamin === 'perempuan').length;

  const displayedSantri = santriList.filter((s) => {
    if (filterFace === 'registered') return s.face_registered;
    if (filterFace === 'not_registered') return !s.face_registered;
    return true;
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

      {/* Top Header Card */}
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
              <Users size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {isGuru ? 'Data Santri Binaan' : (isAdmin ? 'Manajemen Data Santri' : 'Data Santri & Kelas')}
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            {isGuru
              ? 'Daftar seluruh santri binaan yang terdaftar pada jenjang pendidikan yang sama dengan penugasan Anda.'
              : (isAdmin
                ? 'Database terintegrasi santri pesantren, penetapan jenjang & kelas, status biometrik AI, dan relasi wali'
                : 'Daftar santri pesantren dan status kelas pembelajaran')}
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <button onClick={fetchSantri} className="btn btn-secondary" title="Muat Ulang Data">
            <RefreshCw size={16} />
            <span>Refresh</span>
          </button>
          {isAdmin && (
            <button onClick={handleOpenCreate} className="btn btn-primary">
              <Plus size={18} />
              <span>Tambah Santri Baru</span>
            </button>
          )}
        </div>
      </div>

      {/* KPI Stats Row */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--emerald-600)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Terdaftar</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', marginTop: '4px' }}>
            {totalSantri} Santri
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--gold-500)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Biometrik Wajah AI</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--gold-600)', marginTop: '4px' }}>
            {totalFaceReg} / {totalSantri} ({totalSantri ? Math.round((totalFaceReg / totalSantri) * 100) : 0}%)
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #3b82f6' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Santri Putra (L)</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: '#1d4ed8', marginTop: '4px' }}>
            {totalLaki}
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #ec4899' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Santri Putri (P)</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: '#be185d', marginTop: '4px' }}>
            {totalPerempuan}
          </div>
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
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', minWidth: '280px', flex: 1 }}>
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
              maxWidth: '380px',
            }}
          >
            <Search size={16} color="var(--text-muted)" />
            <input
              type="text"
              placeholder="Cari nama santri atau NIS..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
            />
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <Filter size={15} color="var(--text-muted)" />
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
            <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Gender:</span>
            <select
              value={filterGender}
              onChange={(e) => setFilterGender(e.target.value)}
              className="form-select"
              style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
            >
              <option value="all">Semua</option>
              <option value="laki-laki">Laki-laki (Putra)</option>
              <option value="perempuan">Perempuan (Putri)</option>
            </select>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Biometrik:</span>
            <select
              value={filterFace}
              onChange={(e) => setFilterFace(e.target.value as any)}
              className="form-select"
              style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
            >
              <option value="all">Semua</option>
              <option value="registered">Terdaftar AI</option>
              <option value="not_registered">Belum Terdaftar</option>
            </select>
          </div>
        </div>
      </div>

      {/* TAB STATUS REGISTRASI WAJAH: BELUM REGISTRASI vs SUDAH REGISTRASI */}
      <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
        <button
          type="button"
          onClick={() => setFilterFace('not_registered')}
          className={`btn ${filterFace === 'not_registered' ? 'btn-primary' : 'btn-secondary'}`}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            fontWeight: 700,
            padding: '10px 20px',
            fontSize: '0.88rem',
            backgroundColor: filterFace === 'not_registered' ? '#d97706' : undefined,
            color: filterFace === 'not_registered' ? '#ffffff' : undefined,
            borderColor: filterFace === 'not_registered' ? '#d97706' : undefined,
          }}
        >
          <AlertTriangle size={17} />
          <span>Belum Registrasi ({totalUnreg})</span>
        </button>

        <button
          type="button"
          onClick={() => setFilterFace('registered')}
          className={`btn ${filterFace === 'registered' ? 'btn-primary' : 'btn-secondary'}`}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            fontWeight: 700,
            padding: '10px 20px',
            fontSize: '0.88rem',
            backgroundColor: filterFace === 'registered' ? 'var(--emerald-700)' : undefined,
            color: filterFace === 'registered' ? '#ffffff' : undefined,
            borderColor: filterFace === 'registered' ? 'var(--emerald-700)' : undefined,
          }}
        >
          <CheckCircle2 size={17} />
          <span>Sudah Registrasi ({totalFaceReg})</span>
        </button>

        <button
          type="button"
          onClick={() => setFilterFace('all')}
          className={`btn ${filterFace === 'all' ? 'btn-primary' : 'btn-secondary'}`}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            fontWeight: 600,
            padding: '10px 18px',
            fontSize: '0.86rem',
          }}
        >
          <Users size={16} />
          <span>Semua Santri ({totalSantri})</span>
        </button>
      </div>

      {/* Table Section */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ width: '48px' }}>#</th>
                <th>Santri</th>
                <th>NIS</th>
                <th>Jenjang</th>
                <th>Kelas</th>
                <th>Gender</th>
                <th>Status Wajah AI</th>
                <th>Status Santri</th>
                <th style={{ textAlign: 'center' }}>Aksi</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={9} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <RefreshCw size={18} className="animate-spin" />
                      <span>Memuat data master santri...</span>
                    </div>
                  </td>
                </tr>
              ) : displayedSantri.length === 0 ? (
                <tr>
                  <td colSpan={9} style={{ textAlign: 'center', padding: '44px 20px', color: 'var(--text-secondary)' }}>
                    <UserCheck size={38} style={{ margin: '0 auto 10px', color: 'var(--text-muted)' }} />
                    <div style={{ fontWeight: 700, fontSize: '0.96rem', color: 'var(--text-main)' }}>
                      {filterFace === 'not_registered'
                        ? 'Alhamdulillah! Semua santri sudah memiliki data biometrik wajah terdaftar.'
                        : filterFace === 'registered'
                        ? 'Belum ada santri dengan data wajah terdaftar.'
                        : 'Belum ada data santri ditemukan.'}
                    </div>
                    <div style={{ fontSize: '0.80rem', marginTop: '4px' }}>
                      {filterFace === 'not_registered'
                        ? 'Buka tab "Sudah Registrasi" untuk melihat atau mendaftarkan ulang wajah santri.'
                        : filterFace === 'registered'
                        ? 'Buka tab "Belum Registrasi" untuk memulai pendaftaran biometrik wajah santri.'
                        : 'Coba ubah kata kunci pencarian atau filter kelas/gender.'}
                    </div>
                  </td>
                </tr>
              ) : (
                displayedSantri.map((s, idx) => (
                  <tr key={s.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                    <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <div
                          style={{
                            width: '36px',
                            height: '36px',
                            borderRadius: '50%',
                            backgroundColor: s.face_registered
                              ? 'var(--emerald-100)'
                              : s.jenis_kelamin === 'laki-laki'
                              ? '#fef3c7'
                              : '#fce7f3',
                            color: s.face_registered
                              ? 'var(--emerald-800)'
                              : s.jenis_kelamin === 'laki-laki'
                              ? '#d97706'
                              : '#be185d',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            fontWeight: 800,
                            fontSize: '0.85rem',
                          }}
                        >
                          {(String(s?.nama_lengkap || 'S').charAt(0).toUpperCase()) || 'S'}
                        </div>
                        <div>
                          <div style={{ fontWeight: 700, color: 'var(--text-main)' }}>{s.nama_lengkap}</div>
                          {s.alamat && (
                            <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                              {s.alamat.slice(0, 32)}...
                            </div>
                          )}
                        </div>
                      </div>
                    </td>
                    <td style={{ fontFamily: 'monospace', fontWeight: 600, color: 'var(--text-secondary)' }}>
                      {s.nis}
                    </td>
                    <td>
                      <span className="badge badge-gold" style={{ fontWeight: 700 }}>
                        {s.jenjang_nama || s.jenjang_kode || '-'}
                      </span>
                    </td>
                    <td>
                      <span className="badge badge-emerald">
                        {s.kelas_nama || 'Belum Ada'}
                      </span>
                    </td>
                    <td>
                      <span style={{ fontSize: '0.82rem', fontWeight: 600 }}>
                        {s.jenis_kelamin === 'laki-laki' ? 'Putra (L)' : 'Putri (P)'}
                      </span>
                    </td>
                    <td>
                      {s.face_registered ? (
                        <span className="badge badge-emerald" title="Embedding wajah 512-dimensi aktif">
                          <CheckCircle2 size={12} />
                          Terdaftar AI
                        </span>
                      ) : (
                        <span className="badge badge-gold" title="Santri belum melakukan enroll wajah">
                          <AlertTriangle size={12} />
                          Belum Terdaftar
                        </span>
                      )}
                    </td>
                    <td>
                      <span
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '6px',
                          fontSize: '0.80rem',
                          fontWeight: 700,
                          color: s.is_active ? 'var(--emerald-700)' : 'var(--text-muted)',
                        }}
                      >
                        <span
                          style={{
                            width: '8px',
                            height: '8px',
                            borderRadius: '50%',
                            backgroundColor: s.is_active ? 'var(--emerald-500)' : 'var(--text-muted)',
                          }}
                        />
                        {s.is_active ? 'Aktif' : 'Nonaktif'}
                      </span>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                        {/* Tombol Biometrik Wajah Cepat */}
                        {isAdmin && !s.face_registered && onNavigate && (
                          <button
                            type="button"
                            onClick={() => onNavigate('face_enrollment')}
                            className="btn btn-sm"
                            style={{
                              backgroundColor: 'var(--emerald-700)',
                              color: '#ffffff',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '4px',
                              fontSize: '0.76rem',
                              fontWeight: 700,
                              padding: '5px 9px',
                            }}
                            title="Buka Kamera e-KYC untuk mendaftarkan wajah santri ini"
                          >
                            <ScanFace size={13} />
                            <span>Daftarkan Wajah</span>
                          </button>
                        )}
                        {isAdmin && s.face_registered && (
                          <>
                            {onNavigate && (
                              <button
                                type="button"
                                onClick={() => onNavigate('face_enrollment')}
                                className="btn btn-sm"
                                style={{
                                  backgroundColor: '#2563eb',
                                  color: '#ffffff',
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px',
                                  fontSize: '0.74rem',
                                  fontWeight: 700,
                                  padding: '5px 8px',
                                }}
                                title="Registrasi Ulang Wajah"
                              >
                                <RefreshCw size={12} />
                                <span>Reg. Ulang</span>
                              </button>
                            )}
                            <button
                              type="button"
                              onClick={() => handleDeleteFace(s)}
                              className="btn btn-sm"
                              style={{
                                backgroundColor: '#dc2626',
                                color: '#ffffff',
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '3px',
                                fontSize: '0.74rem',
                                fontWeight: 700,
                                padding: '5px 7px',
                              }}
                              title="Hapus Biometrik Wajah"
                            >
                              <Trash2 size={13} />
                            </button>
                          </>
                        )}

                        <button
                          onClick={() => handleOpenDetail(s)}
                          className="btn btn-secondary btn-sm"
                          title="Lihat Detail & Relasi Wali"
                        >
                          <Eye size={14} />
                        </button>
                        {isAdmin && (
                          <>
                            <button
                              onClick={() => handleOpenEdit(s)}
                              className="btn btn-secondary btn-sm"
                              title="Edit Santri"
                            >
                              <Edit2 size={14} />
                            </button>
                            <button
                              onClick={() => {
                                setDeleteId(s.id);
                                setDeleteName(s.nama_lengkap);
                                setShowDeleteModal(true);
                              }}
                              className="btn btn-secondary btn-sm"
                              style={{ color: '#dc2626' }}
                              title="Hapus Santri"
                            >
                              <Trash2 size={14} />
                            </button>
                          </>
                        )}
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Modal Form: Create / Edit Santri */}
      {showFormModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Users size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditing ? 'Perbarui Data Santri' : 'Tambah Santri Baru'}
                </h3>
              </div>
              <button
                onClick={() => setShowFormModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveSantri}>
              <div className="modal-body">
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Nomor Induk Santri (NIS) *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.nis}
                      onChange={(e) => setFormData({ ...formData, nis: e.target.value })}
                      placeholder="Contoh: NIS-2026-001"
                      required
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Jenjang Pendidikan *</label>
                    <select
                      className="form-select"
                      value={formData.jenjang_id}
                      onChange={(e) => setFormData({ ...formData, jenjang_id: e.target.value })}
                    >
                      <option value="">-- Pilih Jenjang --</option>
                      {jenjangList.map((j) => (
                        <option key={j.id} value={j.id}>
                          [{j.kode}] {j.nama}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Kelas / Rombel *</label>
                    <select
                      className="form-select"
                      value={formData.kelas_id}
                      onChange={(e) => setFormData({ ...formData, kelas_id: e.target.value })}
                      required
                    >
                      <option value="">Pilih Rombel Kelas</option>
                      {kelasList.map((k) => (
                        <option key={k.id} value={k.id}>
                          {k.nama_kelas} {k.jenjang_kode ? `[${k.jenjang_kode}]` : ''}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Nama Lengkap Santri *</label>
                  <input
                    type="text"
                    className="form-input"
                    value={formData.nama_lengkap}
                    onChange={(e) => setFormData({ ...formData, nama_lengkap: e.target.value })}
                    placeholder="Nama lengkap santri sesuai akta/ijazah"
                    required
                  />
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Jenis Kelamin</label>
                    <select
                      className="form-select"
                      value={formData.jenis_kelamin}
                      onChange={(e) => setFormData({ ...formData, jenis_kelamin: e.target.value })}
                    >
                      <option value="laki-laki">Laki-laki (Putra)</option>
                      <option value="perempuan">Perempuan (Putri)</option>
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Tempat Lahir</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.tempat_lahir}
                      onChange={(e) => setFormData({ ...formData, tempat_lahir: e.target.value })}
                      placeholder="Kota/Kabupaten"
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Tanggal Lahir</label>
                    <input
                      type="date"
                      className="form-input"
                      value={formData.tanggal_lahir}
                      onChange={(e) => setFormData({ ...formData, tanggal_lahir: e.target.value })}
                    />
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Alamat Lengkap</label>
                  <textarea
                    className="form-textarea"
                    rows={3}
                    value={formData.alamat}
                    onChange={(e) => setFormData({ ...formData, alamat: e.target.value })}
                    placeholder="Alamat asal tempat tinggal santri / wali santri"
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">
                    {isEditing ? 'Kata Sandi Baru (Kosongkan jika tidak diubah)' : 'Kata Sandi Akun Santri *'}
                  </label>
                  <input
                    type="password"
                    className="form-input"
                    value={formData.password}
                    onChange={(e) => setFormData({ ...formData, password: e.target.value })}
                    placeholder={isEditing ? 'Masukkan kata sandi baru jika ingin mengubah' : 'Minimal 6 karakter untuk login akun santri'}
                    required={!isEditing}
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">
                    {isEditing ? 'Konfirmasi Kata Sandi Baru' : 'Konfirmasi Kata Sandi *'}
                  </label>
                  <input
                    type="password"
                    className="form-input"
                    value={formData.confirm_password}
                    onChange={(e) => setFormData({ ...formData, confirm_password: e.target.value })}
                    placeholder={isEditing ? 'Ulangi kata sandi baru jika diubah' : 'Ulangi kata sandi akun santri'}
                    required={!isEditing || Boolean(formData.password)}
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowFormModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEditing ? 'Simpan Perubahan' : 'Tambah Santri'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Detail & Relasi Wali */}
      {showDetailModal && selectedSantri && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <UserCheck size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>Profil Santri & Wali</h3>
              </div>
              <button
                onClick={() => setShowDetailModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <div className="modal-body">
              <div style={{ display: 'flex', alignItems: 'center', gap: '16px', marginBottom: '20px' }}>
                <div
                  style={{
                    width: '64px',
                    height: '64px',
                    borderRadius: '50%',
                    backgroundColor: 'var(--emerald-100)',
                    color: 'var(--emerald-800)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    fontSize: '1.5rem',
                    fontWeight: 800,
                  }}
                >
                  {selectedSantri.nama_lengkap.charAt(0)}
                </div>
                <div>
                  <h4 style={{ fontSize: '1.2rem', fontWeight: 800, color: 'var(--text-main)' }}>
                    {selectedSantri.nama_lengkap}
                  </h4>
                  <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
                    NIS: {selectedSantri.nis} • Kelas: {selectedSantri.kelas_nama || 'Belum Ditentukan'}
                  </div>
                  <div style={{ marginTop: '6px' }}>
                    {selectedSantri.face_registered ? (
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                        <span className="badge badge-emerald">
                          <CheckCircle2 size={12} /> Status: Wajah Terdaftar
                        </span>
                        {isAdmin && (
                          <button
                            type="button"
                            onClick={async () => {
                              if (!window.confirm(`Hapus data biometrik wajah untuk santri ${selectedSantri.nama_lengkap}?`)) return;
                              try {
                                await api.delete(`/face-enrollment/${selectedSantri.id}`);
                                showToast('success', `Data biometrik santri ${selectedSantri.nama_lengkap} berhasil dihapus.`);
                                setSelectedSantri({ ...selectedSantri, face_registered: false, foto: undefined });
                                await fetchSantri();
                              } catch (e: any) {
                                showToast('error', e.message || 'Gagal menghapus biometrik wajah');
                              }
                            }}
                            className="btn btn-secondary btn-sm"
                            style={{ color: '#dc2626', borderColor: '#fca5a5', fontSize: '0.74rem', padding: '2px 8px' }}
                            title="Hapus Biometrik Wajah Santri"
                          >
                            <Trash2 size={12} /> Hapus Biometrik
                          </button>
                        )}
                      </div>
                    ) : (
                      <span className="badge badge-gold">
                        <ScanFace size={12} /> Status: Belum Terdaftar
                      </span>
                    )}
                  </div>
                </div>
              </div>

              <div
                style={{
                  backgroundColor: 'var(--bg-app)',
                  padding: '16px',
                  borderRadius: 'var(--radius-md)',
                  marginBottom: '16px',
                  border: '1px solid var(--border-subtle)',
                }}
              >
                <h5 style={{ fontWeight: 800, color: 'var(--text-main)', marginBottom: '8px' }}>
                  Biodata Personal:
                </h5>
                <div style={{ fontSize: '0.85rem', display: 'grid', gridTemplateColumns: '120px 1fr', gap: '6px' }}>
                  <span style={{ color: 'var(--text-secondary)' }}>Jenis Kelamin:</span>
                  <span style={{ fontWeight: 600 }}>{selectedSantri.jenis_kelamin === 'laki-laki' ? 'Putra (L)' : 'Putri (P)'}</span>
                  <span style={{ color: 'var(--text-secondary)' }}>Tempat/Tgl Lahir:</span>
                  <span style={{ fontWeight: 600 }}>{selectedSantri.tempat_lahir || '-'}, {selectedSantri.tanggal_lahir || '-'}</span>
                  <span style={{ color: 'var(--text-secondary)' }}>Alamat:</span>
                  <span style={{ fontWeight: 600 }}>{selectedSantri.alamat || '-'}</span>
                </div>
              </div>

              <div
                style={{
                  backgroundColor: 'var(--gold-50)',
                  padding: '16px',
                  borderRadius: 'var(--radius-md)',
                  border: '1px solid var(--gold-200)',
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
                  <h5 style={{ fontWeight: 800, color: 'var(--gold-900)' }}>
                    Relasi Wali Santri Penanggung Jawab:
                  </h5>
                  {santriWali && <span className="badge badge-gold">{santriWali.hubungan}</span>}
                </div>

                {santriWali ? (
                  <div style={{ fontSize: '0.85rem', display: 'grid', gridTemplateColumns: '120px 1fr', gap: '6px' }}>
                    <span style={{ color: 'var(--text-secondary)' }}>Nama Wali:</span>
                    <span style={{ fontWeight: 700, color: 'var(--text-main)' }}>{santriWali.nama_lengkap}</span>
                    <span style={{ color: 'var(--text-secondary)' }}>No. Telepon/WA:</span>
                    <span style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>{santriWali.no_telepon || '-'}</span>
                    <span style={{ color: 'var(--text-secondary)' }}>Pekerjaan:</span>
                    <span>{santriWali.pekerjaan || '-'}</span>
                    <span style={{ color: 'var(--text-secondary)' }}>Alamat Wali:</span>
                    <span>{santriWali.alamat || '-'}</span>
                  </div>
                ) : (
                  <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
                    Santri ini belum memiliki relasi wali terdaftar. Anda dapat menambahkan relasi wali di tab <strong>Relasi Wali-Santri</strong>.
                  </div>
                )}
              </div>
            </div>

            <div className="modal-footer">
              <button type="button" onClick={() => setShowDetailModal(false)} className="btn btn-primary">
                Tutup
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Konfirmasi Hapus */}
      {showDeleteModal && (
        <div className="modal-overlay">
          <div className="modal-container" style={{ maxWidth: '440px' }}>
            <div className="modal-body" style={{ textAlign: 'center', padding: '32px 24px' }}>
              <div
                style={{
                  width: '56px',
                  height: '56px',
                  borderRadius: '50%',
                  backgroundColor: '#fee2e2',
                  color: '#dc2626',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  margin: '0 auto 16px',
                }}
              >
                <AlertTriangle size={28} />
              </div>
              <h4 style={{ fontSize: '1.20rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '8px' }}>
                Hapus Data Santri?
              </h4>
              <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', lineHeight: 1.5, marginBottom: '20px' }}>
                Anda yakin ingin menghapus <strong>{deleteName}</strong>? Data biometrik dan riwayat terkait santri ini tidak dapat dikembalikan.
              </p>
              <div style={{ display: 'flex', gap: '12px', justifyContent: 'center' }}>
                <button
                  type="button"
                  onClick={() => setShowDeleteModal(false)}
                  className="btn btn-secondary"
                  style={{ flex: 1 }}
                >
                  Batal
                </button>
                <button
                  type="button"
                  onClick={handleConfirmDelete}
                  className="btn btn-danger"
                  style={{ flex: 1 }}
                >
                  Ya, Hapus
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

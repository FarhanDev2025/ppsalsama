import React, { useState, useEffect, useCallback } from 'react';
import {
  GraduationCap,
  Plus,
  Search,
  Filter,
  Edit2,
  Trash2,
  CheckCircle2,
  XCircle,
  X,
  AlertTriangle,
  RefreshCw,
  Phone,
  BookOpen,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';
import type { Guru, Jenjang, ApiResponse } from '../types';

export const GuruPage: React.FC = () => {
  const { user } = useAuth();
  const isAdmin = (user?.role || (user as any)?.role_nama) === 'admin';
  const [guruList, setGuruList] = useState<Guru[]>([]);
  const [jenjangList, setJenjangList] = useState<Jenjang[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterBidang, setFilterBidang] = useState<string>('all');
  const [filterStatus, setFilterStatus] = useState<string>('all');

  // Modal states
  const [showFormModal, setShowFormModal] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);

  // Form input states
  const [formData, setFormData] = useState<{
    nip: string;
    nama_lengkap: string;
    password: string;
    confirm_password: string;
    jenis_kelamin: string;
    bidang_studi: string;
    jenjang_id: string | number;
    no_telepon: string;
    alamat: string;
    tempat_lahir: string;
    tanggal_lahir: string;
  }>({
    nip: '',
    nama_lengkap: '',
    password: '',
    confirm_password: '',
    jenis_kelamin: 'laki-laki',
    bidang_studi: '',
    jenjang_id: '',
    no_telepon: '',
    alamat: '',
    tempat_lahir: '',
    tanggal_lahir: '',
  });

  // Delete modal state
  const [deleteId, setDeleteId] = useState<number | null>(null);
  const [deleteName, setDeleteName] = useState<string>('');
  const [showDeleteModal, setShowDeleteModal] = useState(false);
  const [isDeleting, setIsDeleting] = useState(false);

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchGuru = useCallback(async () => {
    setLoading(true);
    try {
      let url = `/guru/?per_page=100`;
      if (searchTerm) url += `&search=${encodeURIComponent(searchTerm)}`;
      if (filterStatus !== 'all') url += `&is_active=${filterStatus === 'active'}`;

      const res = await api.get<ApiResponse<Guru[]>>(url);
      if (res && res.data) {
        let items = res.data;
        if (filterBidang !== 'all') {
          items = items.filter((g) => g.bidang_studi === filterBidang);
        }
        setGuruList(items);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data guru:', err);
    } finally {
      setLoading(false);
    }
  }, [searchTerm, filterStatus, filterBidang]);

  const fetchJenjang = useCallback(async () => {
    try {
      const res = await api.get<ApiResponse<Jenjang[]>>('/jenjang/?per_page=50');
      if (res && res.data) {
        setJenjangList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data jenjang:', err);
    }
  }, []);

  useEffect(() => {
    fetchGuru();
    fetchJenjang();
  }, [fetchGuru, fetchJenjang]);

  // Extract unique bidang studi
  const bidangOptions = Array.from(
    new Set(guruList.map((g) => g.bidang_studi).filter(Boolean))
  ) as string[];

  const handleOpenCreate = () => {
    setIsEditing(false);
    setEditingId(null);
    setFormData({
      nip: `NIP-2026-${String(guruList.length + 101).padStart(4, '0')}`,
      nama_lengkap: '',
      password: '',
      confirm_password: '',
      jenis_kelamin: 'laki-laki',
      bidang_studi: 'Tahfidz Al-Qur\'an',
      jenjang_id: jenjangList.length > 0 ? jenjangList[0].id : '',
      no_telepon: '08123456789',
      alamat: 'Asrama Pondok Pesantren',
      tempat_lahir: 'Surabaya',
      tanggal_lahir: '1988-08-12',
    });
    setShowFormModal(true);
  };

  const handleOpenEdit = (g: Guru) => {
    setIsEditing(true);
    setEditingId(g.id);
    setFormData({
      nip: g.nip || '',
      nama_lengkap: g.nama_lengkap,
      password: '',
      confirm_password: '',
      jenis_kelamin: g.jenis_kelamin || 'laki-laki',
      bidang_studi: g.bidang_studi || '',
      jenjang_id: g.jenjang_id || (jenjangList.length > 0 ? jenjangList[0].id : ''),
      no_telepon: g.no_telepon || '',
      alamat: g.alamat || '',
      tempat_lahir: g.tempat_lahir || '',
      tanggal_lahir: g.tanggal_lahir || '',
    });
    setShowFormModal(true);
  };

  const handleSaveGuru = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.nama_lengkap) {
      showToast('error', 'Harap isi nama lengkap pengajar / guru.');
      return;
    }

    if (!isEditing && !formData.password) {
      showToast('error', 'Kata sandi akun guru wajib diisi!');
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
        nip: formData.nip || undefined,
        nama_lengkap: formData.nama_lengkap,
        password: formData.password ? formData.password : undefined,
        jenis_kelamin: formData.jenis_kelamin,
        bidang_studi: formData.bidang_studi || undefined,
        no_telepon: formData.no_telepon || undefined,
        alamat: formData.alamat || undefined,
        tempat_lahir: formData.tempat_lahir || undefined,
        tanggal_lahir: formData.tanggal_lahir || undefined,
      };
      if (formData.jenjang_id) {
        payload.jenjang_id = Number(formData.jenjang_id);
      }

      if (isEditing && editingId) {
        await api.put(`/guru/${editingId}`, payload);
        showToast('success', `Data asatidz ${formData.nama_lengkap} berhasil diperbarui.`);
      } else {
        await api.post('/guru/', payload);
        showToast('success', `Pengajar ${formData.nama_lengkap} berhasil ditambahkan.`);
      }
      setShowFormModal(false);
      fetchGuru();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan data pengajar.');
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteId || isDeleting) return;
    try {
      setIsDeleting(true);
      await api.delete(`/guru/${deleteId}`);
      setGuruList((prev) => prev.filter((g) => g.id !== deleteId));
      showToast('success', `Data asatidz ${deleteName} berhasil dihapus.`);
      setShowDeleteModal(false);
      setDeleteId(null);
      await fetchGuru();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus data pengajar.');
    } finally {
      setIsDeleting(false);
    }
  };

  const totalGuru = guruList.length;
  const activeGuru = guruList.filter((g) => g.is_active).length;
  const totalUstadz = guruList.filter((g) => g.jenis_kelamin === 'laki-laki').length;
  const totalUstadzah = guruList.filter((g) => g.jenis_kelamin === 'perempuan').length;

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
                backgroundColor: 'var(--gold-100)',
                color: 'var(--gold-800)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <GraduationCap size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {isAdmin ? 'Manajemen Dewan Asatidz & Guru' : 'Daftar Dewan Guru & Mata Pelajaran'}
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            {isAdmin
              ? 'Data pendidik, bidang keilmuan pesantren, kualifikasi diniyah, dan kontak resmi'
              : 'Daftar pengajar pondok pesantren beserta mata pelajaran yang diampu'}
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <button onClick={fetchGuru} className="btn btn-secondary" title="Muat Ulang Data">
            <RefreshCw size={16} />
            <span>Refresh</span>
          </button>
          {isAdmin && (
            <button onClick={handleOpenCreate} className="btn btn-primary">
              <Plus size={18} />
              <span>Tambah Asatidz Baru</span>
            </button>
          )}
        </div>
      </div>

      {/* KPI Stats Row */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--emerald-600)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Asatidz</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', marginTop: '4px' }}>
            {totalGuru} Pendidik
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--gold-500)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Status Aktif</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--gold-600)', marginTop: '4px' }}>
            {activeGuru} / {totalGuru} Pengajar
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #10b981' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Ustadz (Laki-laki)</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: '#047857', marginTop: '4px' }}>
            {totalUstadz}
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #8b5cf6' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Ustadzah (Perempuan)</div>
          <div style={{ fontSize: '1.6rem', fontWeight: 800, color: '#6d28d9', marginTop: '4px' }}>
            {totalUstadzah}
          </div>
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
              placeholder="Cari nama pengajar, gelar, atau NIP..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
            />
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
          {bidangOptions.length > 0 && (
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
              <BookOpen size={15} color="var(--text-muted)" />
              <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Bidang:</span>
              <select
                value={filterBidang}
                onChange={(e) => setFilterBidang(e.target.value)}
                className="form-select"
                style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
              >
                <option value="all">Semua Bidang</option>
                {bidangOptions.map((b) => (
                  <option key={b} value={b}>
                    {b}
                  </option>
                ))}
              </select>
            </div>
          )}

          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <Filter size={15} color="var(--text-muted)" />
            <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Status:</span>
            <select
              value={filterStatus}
              onChange={(e) => setFilterStatus(e.target.value)}
              className="form-select"
              style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
            >
              <option value="all">Semua Status</option>
              <option value="active">Aktif Mengajar</option>
              <option value="inactive">Nonaktif</option>
            </select>
          </div>
        </div>
      </div>

      {/* Table Section */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ width: '48px' }}>#</th>
                <th>Nama Asatidz & Gelar</th>
                <th>NIP</th>
                <th>Jenjang Tugas</th>
                <th>Bidang Studi / Keilmuan</th>
                <th>Gender</th>
                <th>Kontak / WA</th>
                <th>Status</th>
                <th style={{ textAlign: 'center' }}>Aksi</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={9} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <RefreshCw size={18} className="animate-spin" />
                      <span>Memuat data dewan guru...</span>
                    </div>
                  </td>
                </tr>
              ) : guruList.length === 0 ? (
                <tr>
                  <td colSpan={9} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                guruList.map((g, idx) => (
                  <tr key={g.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                    <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <div
                          style={{
                            width: '36px',
                            height: '36px',
                            borderRadius: '50%',
                            backgroundColor: 'var(--gold-100)',
                            color: 'var(--gold-800)',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            fontWeight: 800,
                            fontSize: '0.85rem',
                          }}
                        >
                          {(String(g?.nama_lengkap || 'G').charAt(0).toUpperCase()) || 'G'}
                        </div>
                        <div>
                          <div style={{ fontWeight: 700, color: 'var(--text-main)' }}>{g.nama_lengkap}</div>
                          {g.alamat && (
                            <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                              {g.alamat.slice(0, 30)}...
                            </div>
                          )}
                        </div>
                      </div>
                    </td>
                    <td style={{ fontFamily: 'monospace', fontWeight: 600, color: 'var(--text-secondary)' }}>
                      {g.nip || '-'}
                    </td>
                    <td>
                      <span className="badge badge-gold" style={{ fontWeight: 700 }}>
                        {g.jenjang_nama || g.jenjang_kode || 'Belum Diatur'}
                      </span>
                    </td>
                    <td>
                      <span className="badge badge-emerald">
                        {g.bidang_studi || 'Umum / Diniyah'}
                      </span>
                    </td>
                    <td>
                      <span style={{ fontSize: '0.82rem', fontWeight: 600 }}>
                        {g.jenis_kelamin === 'laki-laki' ? 'Ustadz' : 'Ustadzah'}
                      </span>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.84rem', color: 'var(--text-main)' }}>
                        <Phone size={13} color="var(--emerald-600)" />
                        <span>{g.no_telepon || '-'}</span>
                      </div>
                    </td>
                    <td>
                      <span
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '6px',
                          fontSize: '0.80rem',
                          fontWeight: 700,
                          color: g.is_active ? 'var(--emerald-700)' : 'var(--text-muted)',
                        }}
                      >
                        <span
                          style={{
                            width: '8px',
                            height: '8px',
                            borderRadius: '50%',
                            backgroundColor: g.is_active ? 'var(--emerald-500)' : 'var(--text-muted)',
                          }}
                        />
                        {g.is_active ? 'Aktif' : 'Nonaktif'}
                      </span>
                    </td>
                    <td>
                      {isAdmin ? (
                        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                          <button
                            onClick={() => handleOpenEdit(g)}
                            className="btn btn-secondary btn-sm"
                            title="Edit Pengajar"
                          >
                            <Edit2 size={14} />
                          </button>
                          <button
                            onClick={() => {
                              setDeleteId(g.id);
                              setDeleteName(g.nama_lengkap);
                              setShowDeleteModal(true);
                            }}
                            className="btn btn-secondary btn-sm"
                            style={{ color: '#dc2626' }}
                            title="Hapus Pengajar"
                          >
                            <Trash2 size={14} />
                          </button>
                        </div>
                      ) : (
                        <div style={{ textAlign: 'center', color: 'var(--text-muted)', fontSize: '0.80rem' }}>
                          Read-Only
                        </div>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Modal Form: Create / Edit Guru */}
      {showFormModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <GraduationCap size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditing ? 'Perbarui Data Asatidz / Guru' : 'Tambah Asatidz / Guru Baru'}
                </h3>
              </div>
              <button
                onClick={() => setShowFormModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveGuru}>
              <div className="modal-body">
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Nomor Induk Pengajar (NIP)</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.nip}
                      onChange={(e) => setFormData({ ...formData, nip: e.target.value })}
                      placeholder="Contoh: NIP-2026-001"
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Jenis Kelamin</label>
                    <select
                      className="form-select"
                      value={formData.jenis_kelamin}
                      onChange={(e) => setFormData({ ...formData, jenis_kelamin: e.target.value })}
                    >
                      <option value="laki-laki">Laki-laki (Ustadz)</option>
                      <option value="perempuan">Perempuan (Ustadzah)</option>
                    </select>
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Nama Lengkap & Gelar *</label>
                  <input
                    type="text"
                    className="form-input"
                    value={formData.nama_lengkap}
                    onChange={(e) => setFormData({ ...formData, nama_lengkap: e.target.value })}
                    placeholder="Contoh: Ustadz Dr. H. M. Zainuri Lc., M.A."
                    required
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">Penugasan Jenjang Pendidikan * (SMK, MA, SMA, MTs, dll)</label>
                  <select
                    className="form-select"
                    value={formData.jenjang_id}
                    onChange={(e) => setFormData({ ...formData, jenjang_id: e.target.value })}
                  >
                    <option value="">-- Pilih Jenjang Penugasan Guru --</option>
                    {jenjangList.map((j) => (
                      <option key={j.id} value={j.id}>
                        [{j.kode}] {j.nama}
                      </option>
                    ))}
                  </select>
                  <span style={{ fontSize: '0.74rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                    * Menentukan cakupan data santri binaan yang dapat dibina oleh guru ini.
                  </span>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Bidang Studi / Keilmuan</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.bidang_studi}
                      onChange={(e) => setFormData({ ...formData, bidang_studi: e.target.value })}
                      placeholder="Contoh: Tahfidz, Fiqih, Nahwu Shorof"
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">No. Telepon / WhatsApp</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.no_telepon}
                      onChange={(e) => setFormData({ ...formData, no_telepon: e.target.value })}
                      placeholder="Contoh: 081234567890"
                    />
                  </div>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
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
                    rows={2}
                    value={formData.alamat}
                    onChange={(e) => setFormData({ ...formData, alamat: e.target.value })}
                    placeholder="Alamat tempat tinggal / kediaman asatidz"
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">
                    {isEditing ? 'Kata Sandi Baru (Kosongkan jika tidak ingin diubah)' : 'Kata Sandi Akun Guru *'}
                  </label>
                  <input
                    type="password"
                    className="form-input"
                    value={formData.password}
                    onChange={(e) => setFormData({ ...formData, password: e.target.value })}
                    placeholder={isEditing ? 'Masukkan kata sandi baru jika ingin mengubah' : 'Minimal 6 karakter untuk login guru'}
                    required={!isEditing}
                  />
                  <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                    {isEditing ? 'Biarkan kosong bila tidak ingin mengganti kata sandi.' : 'Kata sandi ini digunakan pengajar/guru untuk login akun.'}
                  </span>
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
                    placeholder={isEditing ? 'Ulangi kata sandi baru jika ingin mengubah' : 'Ulangi kata sandi akun guru'}
                    required={!isEditing || Boolean(formData.password)}
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowFormModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEditing ? 'Simpan Perubahan' : 'Tambah Asatidz'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Konfirmasi Hapus */}
      {showDeleteModal && (
        <div className="modal-overlay" onClick={() => !isDeleting && setShowDeleteModal(false)}>
          <div className="modal-container" style={{ maxWidth: '440px' }} onClick={(e) => e.stopPropagation()}>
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
                Hapus Data Pengajar?
              </h4>
              <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', lineHeight: 1.5, marginBottom: '20px' }}>
                Apakah Anda yakin ingin menghapus guru <strong>{deleteName}</strong>? Jadwal mengajar dan riwayat absensi terkait asatidz ini akan ikut terhapus.
              </p>
              <div style={{ display: 'flex', gap: '12px', justifyContent: 'center' }}>
                <button
                  type="button"
                  onClick={() => setShowDeleteModal(false)}
                  disabled={isDeleting}
                  className="btn btn-secondary"
                  style={{ flex: 1 }}
                >
                  Batal
                </button>
                <button
                  type="button"
                  onClick={handleConfirmDelete}
                  disabled={isDeleting}
                  className="btn btn-danger"
                  style={{ flex: 1 }}
                >
                  {isDeleting ? 'Menghapus...' : 'Ya, Hapus'}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

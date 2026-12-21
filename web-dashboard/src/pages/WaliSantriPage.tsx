import React, { useState, useEffect, useCallback } from 'react';
import {
  HeartHandshake,
  Plus,
  Search,
  Edit2,
  Trash2,
  CheckCircle2,
  XCircle,
  X,
  AlertTriangle,
  RefreshCw,
  Phone,
  User,
  Users,
} from 'lucide-react';
import { api } from '../services/api';
import type { Wali, Santri, ApiResponse } from '../types';

export const WaliSantriPage: React.FC = () => {
  const [waliList, setWaliList] = useState<Wali[]>([]);
  const [santriList, setSantriList] = useState<Santri[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');

  // Modal states
  const [showFormModal, setShowFormModal] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);

  // Form input states
  const [formData, setFormData] = useState({
    nama_lengkap: '',
    username: '',
    email: '',
    password: '',
    confirm_password: '',
    santri_id: '',
    hubungan: 'Ayah Kandung',
    jenis_kelamin: 'laki-laki',
    tempat_lahir: '',
    tanggal_lahir: '',
    no_telepon: '',
    pekerjaan: '',
    alamat: '',
  });

  // Delete modal state
  const [deleteId, setDeleteId] = useState<number | null>(null);
  const [deleteName, setDeleteName] = useState<string>('');
  const [showDeleteModal, setShowDeleteModal] = useState(false);

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchWali = useCallback(async () => {
    setLoading(true);
    try {
      let url = `/wali/?per_page=100`;
      if (searchTerm) url += `&search=${encodeURIComponent(searchTerm)}`;

      const res = await api.get<ApiResponse<Wali[]>>(url);
      if (res && res.data) {
        setWaliList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data wali:', err);
    } finally {
      setLoading(false);
    }
  }, [searchTerm]);

  const fetchSantriList = async () => {
    try {
      const res = await api.get<ApiResponse<Santri[]>>('/santri/?per_page=100');
      if (res && res.data) {
        setSantriList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil daftar santri:', err);
    }
  };

  useEffect(() => {
    fetchWali();
    fetchSantriList();
  }, [fetchWali]);

  const handleOpenCreate = () => {
    setIsEditing(false);
    setEditingId(null);
    setFormData({
      nama_lengkap: '',
      username: '',
      email: '',
      password: '',
      confirm_password: '',
      santri_id: santriList.length > 0 ? String(santriList[0].id) : '',
      hubungan: 'Ayah Kandung',
      jenis_kelamin: 'laki-laki',
      tempat_lahir: '',
      tanggal_lahir: '',
      no_telepon: '',
      pekerjaan: '',
      alamat: '',
    });
    setShowFormModal(true);
  };

  const handleOpenEdit = (w: Wali & { tempat_lahir?: string; tanggal_lahir?: string; jenis_kelamin?: string }) => {
    setIsEditing(true);
    setEditingId(w.id);
    setFormData({
      nama_lengkap: w.nama_lengkap,
      username: w.username || '',
      email: w.email || '',
      password: '',
      confirm_password: '',
      santri_id: String(w.santri_id),
      hubungan: w.hubungan || 'Ayah Kandung',
      jenis_kelamin: w.jenis_kelamin || 'laki-laki',
      tempat_lahir: w.tempat_lahir || '',
      tanggal_lahir: w.tanggal_lahir || '',
      no_telepon: w.no_telepon || '',
      pekerjaan: w.pekerjaan || '',
      alamat: w.alamat || '',
    });
    setShowFormModal(true);
  };

  const handleSaveWali = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.nama_lengkap || !formData.santri_id) {
      showToast('error', 'Harap isi nama lengkap wali dan pilih santri terkait.');
      return;
    }

    if (!isEditing && !formData.username.trim()) {
      showToast('error', 'Username akun wali santri wajib diisi sebagai ID login utama!');
      return;
    }

    if (formData.password && formData.password !== formData.confirm_password) {
      showToast('error', 'Konfirmasi kata sandi tidak cocok!');
      return;
    }

    try {
      const payload: Record<string, any> = {
        nama_lengkap: formData.nama_lengkap,
        santri_id: parseInt(formData.santri_id),
        hubungan: formData.hubungan,
        jenis_kelamin: formData.jenis_kelamin,
        tempat_lahir: formData.tempat_lahir || undefined,
        tanggal_lahir: formData.tanggal_lahir || undefined,
        no_telepon: formData.no_telepon || undefined,
        pekerjaan: formData.pekerjaan || undefined,
        alamat: formData.alamat || undefined,
      };

      if (formData.username.trim()) {
        payload.username = formData.username.trim();
      }

      if (formData.email.trim()) {
        payload.email = formData.email.trim();
      }

      if (formData.password.trim()) {
        payload.password = formData.password.trim();
      } else if (!isEditing) {
        payload.password = '12345678';
      }

      if (isEditing && editingId) {
        await api.put(`/wali/${editingId}`, payload);
        showToast('success', `Data wali ${formData.nama_lengkap} berhasil diperbarui.`);
      } else {
        await api.post('/wali/', payload);
        showToast('success', `Wali santri ${formData.nama_lengkap} berhasil ditambahkan.`);
      }
      setShowFormModal(false);
      fetchWali();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan data wali santri.');
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteId) return;
    try {
      await api.delete(`/wali/${deleteId}`);
      setWaliList((prev) => prev.filter((w) => w.id !== deleteId));
      showToast('success', `Relasi wali ${deleteName} berhasil dihapus.`);
      setShowDeleteModal(false);
      setDeleteId(null);
      await fetchWali();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus data wali.');
    }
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
              <HeartHandshake size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Manajemen Relasi Wali-Santri
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            Data orang tua/wali penanggung jawab santri untuk pengiriman notifikasi kehadiran instan
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <button onClick={fetchWali} className="btn btn-secondary" title="Muat Ulang Data">
            <RefreshCw size={16} />
            <span>Refresh</span>
          </button>
          <button onClick={handleOpenCreate} className="btn btn-primary">
            <Plus size={18} />
            <span>Tambah Relasi Wali</span>
          </button>
        </div>
      </div>

      {/* KPI Stats Row */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--emerald-600)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Relasi Wali</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: 'var(--text-main)' }}>{waliList.length}</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Orang Tua / Wali</span>
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--gold-500)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Santri Terhubung</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: 'var(--gold-600)' }}>{waliList.filter((w) => w.santri_id).length}</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Santri</span>
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #3b82f6' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Nomor WhatsApp Terdata</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: '#1d4ed8' }}>{waliList.filter((w) => w.no_telepon).length}</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Nomor</span>
          </div>
        </div>
      </div>

      {/* Search Bar */}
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
            maxWidth: '420px',
          }}
        >
          <Search size={16} color="var(--text-muted)" />
          <input
            type="text"
            placeholder="Cari nama wali, nama santri, no. telepon..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
          />
        </div>
      </div>

      {/* Table Section */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ width: '48px' }}>#</th>
                <th>Nama Wali</th>
                <th>Hubungan</th>
                <th>Santri Terkait</th>
                <th>No. Telepon / WhatsApp</th>
                <th>Pekerjaan</th>
                <th>Alamat</th>
                <th style={{ textAlign: 'center' }}>Aksi</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <RefreshCw size={18} className="animate-spin" />
                      <span>Memuat relasi wali-santri...</span>
                    </div>
                  </td>
                </tr>
              ) : waliList.length === 0 ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                waliList.map((w, idx) => (
                  <tr key={w.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                    <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <div
                          style={{
                            width: '36px',
                            height: '36px',
                            borderRadius: '50%',
                            backgroundColor: 'var(--emerald-100)',
                            color: 'var(--emerald-800)',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            fontWeight: 800,
                            fontSize: '0.85rem',
                          }}
                        >
                          <User size={16} />
                        </div>
                        <div>
                          <div style={{ fontWeight: 700, color: 'var(--text-main)' }}>{w.nama_lengkap}</div>
                          {w.username && (
                            <div style={{ fontSize: '0.75rem', color: 'var(--emerald-700)', fontWeight: 600 }}>
                              @{w.username} {w.email ? `• ${w.email}` : ''}
                            </div>
                          )}
                        </div>
                      </div>
                    </td>
                    <td>
                      <span className="badge badge-gold">{w.hubungan}</span>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <Users size={14} color="var(--emerald-700)" />
                        <span style={{ fontWeight: 700, color: 'var(--text-main)' }}>
                          {w.santri_nama || `Santri #${w.santri_id}`}
                        </span>
                      </div>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.84rem' }}>
                        <Phone size={13} color="var(--emerald-600)" />
                        <span style={{ fontWeight: 600 }}>{w.no_telepon || '-'}</span>
                      </div>
                    </td>
                    <td style={{ color: 'var(--text-secondary)', fontSize: '0.84rem' }}>
                      {w.pekerjaan || '-'}
                    </td>
                    <td style={{ color: 'var(--text-muted)', fontSize: '0.80rem' }}>
                      {w.alamat ? `${w.alamat.slice(0, 28)}...` : '-'}
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                        <button
                          onClick={() => handleOpenEdit(w)}
                          className="btn btn-secondary btn-sm"
                          title="Edit Relasi Wali"
                        >
                          <Edit2 size={14} />
                        </button>
                        <button
                          onClick={() => {
                            setDeleteId(w.id);
                            setDeleteName(w.nama_lengkap);
                            setShowDeleteModal(true);
                          }}
                          className="btn btn-secondary btn-sm"
                          style={{ color: '#dc2626' }}
                          title="Hapus Relasi"
                        >
                          <Trash2 size={14} />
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

      {/* Modal Form: Create / Edit Wali */}
      {showFormModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <HeartHandshake size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditing ? 'Perbarui Relasi Wali' : 'Tambah Relasi Wali Santri'}
                </h3>
              </div>
              <button
                onClick={() => setShowFormModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveWali}>
              <div className="modal-body">
                <div className="form-group">
                  <label className="form-label">Nama Lengkap Orang Tua / Wali *</label>
                  <input
                    type="text"
                    className="form-input"
                    value={formData.nama_lengkap}
                    onChange={(e) => setFormData({ ...formData, nama_lengkap: e.target.value })}
                    placeholder="Contoh: H. Agus Subagyo, S.E."
                    required
                  />
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Username Akun Login *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.username}
                      onChange={(e) => setFormData({ ...formData, username: e.target.value.toLowerCase().replace(/\s+/g, '') })}
                      placeholder="Contoh: agus_subagyo"
                      required={!isEditing}
                    />
                    <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                      ID login utama untuk masuk ke aplikasi Wali Santri.
                    </span>
                  </div>

                  <div className="form-group">
                    <label className="form-label">
                      Email (Gmail) <span style={{ color: 'var(--text-muted)', fontWeight: 400 }}>(Opsional)</span>
                    </label>
                    <input
                      type="email"
                      className="form-input"
                      value={formData.email}
                      onChange={(e) => setFormData({ ...formData, email: e.target.value })}
                      placeholder="Contoh: agus.subagyo@gmail.com"
                    />
                    <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                      Bisa dikosongkan jika wali belum memiliki email.
                    </span>
                  </div>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Santri Terkait (Anak) *</label>
                    <select
                      className="form-select"
                      value={formData.santri_id}
                      onChange={(e) => setFormData({ ...formData, santri_id: e.target.value })}
                      required
                    >
                      <option value="">Pilih Santri Terdaftar</option>
                      {santriList.map((s) => (
                        <option key={s.id} value={s.id}>
                          {s.nama_lengkap} ({s.nis})
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Hubungan Kekeluargaan</label>
                    <select
                      className="form-select"
                      value={formData.hubungan}
                      onChange={(e) => setFormData({ ...formData, hubungan: e.target.value })}
                    >
                      <option value="Ayah Kandung">Ayah Kandung</option>
                      <option value="Ibu Kandung">Ibu Kandung</option>
                      <option value="Kakek/Nenek">Kakek / Nenek</option>
                      <option value="Paman/Bibi">Paman / Bibi</option>
                      <option value="Wali Asuh">Wali Asuh</option>
                    </select>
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

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Jenis Kelamin</label>
                    <select
                      className="form-select"
                      value={formData.jenis_kelamin}
                      onChange={(e) => setFormData({ ...formData, jenis_kelamin: e.target.value })}
                    >
                      <option value="laki-laki">Laki-laki</option>
                      <option value="perempuan">Perempuan</option>
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">No. Telepon / WhatsApp Resmi</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.no_telepon}
                      onChange={(e) => setFormData({ ...formData, no_telepon: e.target.value })}
                      placeholder="08123456789 (Untuk notifikasi)"
                    />
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Pekerjaan</label>
                  <input
                    type="text"
                    className="form-input"
                    value={formData.pekerjaan}
                    onChange={(e) => setFormData({ ...formData, pekerjaan: e.target.value })}
                    placeholder="Contoh: Wiraswasta, PNS, Dosen"
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">Alamat Domisili</label>
                  <textarea
                    className="form-textarea"
                    rows={2}
                    value={formData.alamat}
                    onChange={(e) => setFormData({ ...formData, alamat: e.target.value })}
                    placeholder="Alamat domisili tempat tinggal orang tua / wali"
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">
                    {isEditing ? 'Kata Sandi Baru (Kosongkan jika tidak ingin diubah)' : 'Kata Sandi Akun Wali (Opsional)'}
                  </label>
                  <input
                    type="password"
                    className="form-input"
                    value={formData.password}
                    onChange={(e) => setFormData({ ...formData, password: e.target.value })}
                    placeholder={isEditing ? 'Masukkan kata sandi baru jika ingin mengubah' : 'Password default: 12345678'}
                  />
                  <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
                    {isEditing
                      ? 'Biarkan kosong bila tidak ingin mengganti kata sandi.'
                      : 'Password default untuk akun baru adalah 12345678'}
                  </span>
                </div>

                <div className="form-group">
                  <label className="form-label">
                    {isEditing ? 'Konfirmasi Kata Sandi Baru' : 'Konfirmasi Kata Sandi (Opsional)'}
                  </label>
                  <input
                    type="password"
                    className="form-input"
                    value={formData.confirm_password}
                    onChange={(e) => setFormData({ ...formData, confirm_password: e.target.value })}
                    placeholder={isEditing ? 'Ulangi kata sandi baru jika ingin mengubah' : 'Ulangi kata sandi jika mengisi kata sandi baru'}
                    required={Boolean(formData.password)}
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowFormModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEditing ? 'Simpan Perubahan' : 'Hubungkan Wali'}
                </button>
              </div>
            </form>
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
                Hapus Relasi Wali?
              </h4>
              <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', lineHeight: 1.5, marginBottom: '20px' }}>
                Anda yakin ingin menghapus data wali <strong>{deleteName}</strong>? Notifikasi presensi untuk santri terkait tidak akan terkirim ke kontak ini lagi.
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

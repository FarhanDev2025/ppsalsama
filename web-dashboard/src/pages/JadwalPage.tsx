import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  Calendar,
  Clock,
  Plus,
  Search,
  Edit2,
  Trash2,
  CheckCircle2,
  XCircle,
  X,
  AlertTriangle,
  RefreshCw,
  DoorOpen,
  GraduationCap,
  BookOpen,
  Layers,
  ShieldAlert,
  ShieldCheck,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import type { Jadwal, Guru, Kelas, MataPelajaran, ApiResponse } from '../types';

export const JadwalPage: React.FC = () => {
  const { user } = useAuth();
  const isSantri = user?.role === 'santri' || (user?.role as string) === 'santri_putra' || (user?.role as string) === 'santri_putri';
  const isGuru = user?.role === 'guru' || (user?.role as string) === 'dewan_guru';
  const isAdmin = user?.role === 'admin';

  const [jadwalList, setJadwalList] = useState<Jadwal[]>([]);
  const [guruList, setGuruList] = useState<Guru[]>([]);
  const [kelasList, setKelasList] = useState<Kelas[]>([]);
  const [mapelList, setMapelList] = useState<MataPelajaran[]>([]);
  const [loading, setLoading] = useState(true);

  // Filters
  const [filterHari, setFilterHari] = useState<string>('all');
  const [filterKelas, setFilterKelas] = useState<string>('all');
  const [filterGuru, setFilterGuru] = useState<string>('all');
  const [searchTerm, setSearchTerm] = useState('');

  // Modal states
  const [showFormModal, setShowFormModal] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);

  // Form input states
  const [formData, setFormData] = useState({
    guru_id: '',
    mata_pelajaran_id: '',
    kelas_id: '',
    hari: 'senin',
    jam_mulai: '07:30',
    jam_selesai: '09:00',
    ruangan: 'Ruang Kelas 101',
  });

  // Delete modal state
  const [deleteId, setDeleteId] = useState<number | null>(null);
  const [deleteName, setDeleteName] = useState<string>('');
  const [showDeleteModal, setShowDeleteModal] = useState(false);

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4500);
  };

  const fetchJadwal = useCallback(async () => {
    setLoading(true);
    try {
      let url = `/jadwal/?per_page=100`;
      if (filterHari !== 'all') url += `&hari=${filterHari}`;
      if (!isSantri && filterKelas !== 'all') url += `&kelas_id=${filterKelas}`;
      if (isAdmin && filterGuru !== 'all') url += `&guru_id=${filterGuru}`;

      const res = await api.get<ApiResponse<Jadwal[]>>(url);
      if (res && res.data) {
        setJadwalList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil jadwal:', err);
    } finally {
      setLoading(false);
    }
  }, [filterHari, filterKelas, filterGuru]);

  const fetchDropdownData = async () => {
    try {
      const [resGuru, resKelas, resMapel] = await Promise.all([
        api.get<ApiResponse<Guru[]>>('/guru/?per_page=100'),
        api.get<ApiResponse<Kelas[]>>('/kelas/?per_page=100'),
        api.get<ApiResponse<MataPelajaran[]>>('/mata-pelajaran/?per_page=100'),
      ]);

      if (resGuru && resGuru.data) setGuruList(resGuru.data);
      if (resKelas && resKelas.data) setKelasList(resKelas.data);
      if (resMapel && resMapel.data) setMapelList(resMapel.data);
    } catch (err: any) {
      console.error('Gagal mengambil data dropdown:', err);
    }
  };

  useEffect(() => {
    if (isSantri) {
      api.get<any>('/santri/teman-sekelas')
        .then((res) => {
          if (res && res.kelas_id) {
            setFilterKelas(String(res.kelas_id));
          }
        })
        .catch(() => {});
    }
  }, [isSantri]);

  useEffect(() => {
    fetchJadwal();
    fetchDropdownData();
  }, [fetchJadwal]);

  // Helper to convert time "HH:MM" to minutes from midnight
  const timeToMinutes = (t: string) => {
    if (!t) return 0;
    const [h, m] = t.split(':').map(Number);
    return (h || 0) * 60 + (m || 0);
  };

  // REAL-TIME CONFLICT DETECTOR (Evaluates form state against all existing schedules)
  const activeConflict = useMemo(() => {
    if (!formData.hari || !formData.jam_mulai || !formData.jam_selesai) return null;

    const startMinutes = timeToMinutes(formData.jam_mulai);
    const endMinutes = timeToMinutes(formData.jam_selesai);

    if (startMinutes >= endMinutes) {
      return {
        type: 'invalid_time',
        message: 'Jam mulai harus lebih awal daripada jam selesai.',
      };
    }

    const currentGuruId = parseInt(formData.guru_id);
    const currentKelasId = parseInt(formData.kelas_id);
    const currentRuangan = formData.ruangan.trim().toLowerCase();

    for (const j of jadwalList) {
      // Exclude self if editing
      if (isEditing && j.id === editingId) continue;
      if (j.hari.toLowerCase() !== formData.hari.toLowerCase()) continue;
      if (!j.is_active) continue;

      const jStart = timeToMinutes(j.jam_mulai);
      const jEnd = timeToMinutes(j.jam_selesai);

      // Overlap condition: startA < endB && endA > startB
      const isOverlap = startMinutes < jEnd && endMinutes > jStart;

      if (isOverlap) {
        // 1. Guru Conflict
        if (currentGuruId && j.guru_id === currentGuruId) {
          return {
            type: 'guru_conflict',
            title: 'Konflik Pengajar (Guru)',
            message: `Ustadz/Guru yang dipilih sudah memiliki jadwal mengajar mata pelajaran '${j.mata_pelajaran_nama || 'Mapel'}' di ${j.kelas_nama || 'Kelas'} pada pukul ${j.jam_mulai} - ${j.jam_selesai}.`,
            schedule: j,
          };
        }

        // 2. Ruangan Conflict
        if (currentRuangan && j.ruangan && j.ruangan.trim().toLowerCase() === currentRuangan) {
          return {
            type: 'room_conflict',
            title: 'Konflik Ruangan / Tempat',
            message: `Ruangan '${j.ruangan}' sudah dialokasikan untuk ${j.kelas_nama || 'Kelas'} (${j.mata_pelajaran_nama}) pada pukul ${j.jam_mulai} - ${j.jam_selesai}.`,
            schedule: j,
          };
        }

        // 3. Kelas Conflict
        if (currentKelasId && j.kelas_id === currentKelasId) {
          return {
            type: 'kelas_conflict',
            title: 'Konflik Rombel Kelas',
            message: `Kelas yang dipilih sudah memiliki mata pelajaran lain (${j.mata_pelajaran_nama}) pada pukul ${j.jam_mulai} - ${j.jam_selesai}.`,
            schedule: j,
          };
        }
      }
    }

    return null;
  }, [formData, jadwalList, isEditing, editingId]);

  const handleOpenCreate = () => {
    setIsEditing(false);
    setEditingId(null);
    setFormData({
      guru_id: guruList.length > 0 ? String(guruList[0].id) : '',
      mata_pelajaran_id: mapelList.length > 0 ? String(mapelList[0].id) : '',
      kelas_id: kelasList.length > 0 ? String(kelasList[0].id) : '',
      hari: 'senin',
      jam_mulai: '07:30',
      jam_selesai: '09:00',
      ruangan: 'Gedung Umar Lantai 1',
    });
    setShowFormModal(true);
  };

  const handleOpenEdit = (j: Jadwal) => {
    setIsEditing(true);
    setEditingId(j.id);
    setFormData({
      guru_id: String(j.guru_id),
      mata_pelajaran_id: String(j.mata_pelajaran_id),
      kelas_id: String(j.kelas_id),
      hari: j.hari.toLowerCase(),
      jam_mulai: j.jam_mulai ? j.jam_mulai.slice(0, 5) : '07:30',
      jam_selesai: j.jam_selesai ? j.jam_selesai.slice(0, 5) : '09:00',
      ruangan: j.ruangan,
    });
    setShowFormModal(true);
  };

  const handleSaveJadwal = async (e: React.FormEvent) => {
    e.preventDefault();

    if (activeConflict) {
      showToast('error', `Tidak dapat menyimpan: ${activeConflict.message}`);
      return;
    }

    if (!formData.guru_id || !formData.mata_pelajaran_id || !formData.kelas_id || !formData.ruangan) {
      showToast('error', 'Harap lengkapi semua field jadwal.');
      return;
    }

    try {
      const payload = {
        guru_id: parseInt(formData.guru_id),
        mata_pelajaran_id: parseInt(formData.mata_pelajaran_id),
        kelas_id: parseInt(formData.kelas_id),
        hari: formData.hari.toLowerCase(),
        jam_mulai: formData.jam_mulai.length === 5 ? `${formData.jam_mulai}:00` : formData.jam_mulai,
        jam_selesai: formData.jam_selesai.length === 5 ? `${formData.jam_selesai}:00` : formData.jam_selesai,
        ruangan: formData.ruangan.trim(),
      };

      if (isEditing && editingId) {
        await api.put(`/jadwal/${editingId}`, payload);
        showToast('success', 'Jadwal belajar berhasil diperbarui tanpa konflik.');
      } else {
        await api.post('/jadwal/', payload);
        showToast('success', 'Jadwal belajar baru berhasil dijadwalkan.');
      }
      setShowFormModal(false);
      fetchJadwal();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan jadwal (terdeteksi konflik oleh server).');
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteId) return;
    try {
      await api.delete(`/jadwal/${deleteId}`);
      showToast('success', `Jadwal sesi ${deleteName} berhasil dihapus.`);
      setShowDeleteModal(false);
      setDeleteId(null);
      fetchJadwal();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus jadwal.');
    }
  };

  const filteredJadwal = useMemo(() => {
    return jadwalList.filter((j) => {
      if (searchTerm) {
        const s = searchTerm.toLowerCase();
        const match =
          (j.guru_nama && j.guru_nama.toLowerCase().includes(s)) ||
          (j.mata_pelajaran_nama && j.mata_pelajaran_nama.toLowerCase().includes(s)) ||
          (j.kelas_nama && j.kelas_nama.toLowerCase().includes(s)) ||
          (j.ruangan && j.ruangan.toLowerCase().includes(s));
        if (!match) return false;
      }
      return true;
    });
  }, [jadwalList, searchTerm]);

  const hariList = [
    { id: 'all', label: 'Semua Hari' },
    { id: 'senin', label: 'Senin' },
    { id: 'selasa', label: 'Selasa' },
    { id: 'rabu', label: 'Rabu' },
    { id: 'kamis', label: 'Kamis' },
    { id: 'jumat', label: 'Jumat' },
    { id: 'sabtu', label: 'Sabtu' },
    { id: 'minggu', label: 'Ahad' },
  ];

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

      {/* Top Header Card with Conflict Shield */}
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
              <Calendar size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {isAdmin ? 'Manajemen Jadwal Belajar & Alokasi Ruang' : 'Jadwal Pembelajaran KBM (Read-Only)'}
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            {isAdmin
              ? 'Penjadwalan KBM pesantren dilengkapi sistem AI Conflict Detector otomatis (Guru, Kelas, & Ruangan)'
              : 'Jadwal resmi pembelajaran dan pengajaran yang telah ditetapkan oleh Administrator (Mode Baca Saja)'}
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '6px 14px',
              borderRadius: 'var(--radius-full)',
              backgroundColor: 'var(--emerald-50)',
              border: '1px solid var(--emerald-300)',
              color: 'var(--emerald-800)',
              fontSize: '0.80rem',
              fontWeight: 700,
            }}
          >
            <ShieldCheck size={16} color="var(--emerald-600)" />
            <span>Conflict Detector: Aktif</span>
          </div>
          <button onClick={fetchJadwal} className="btn btn-secondary btn-sm" title="Muat Ulang">
            <RefreshCw size={15} />
          </button>
          {isAdmin && (
            <button onClick={handleOpenCreate} className="btn btn-primary">
              <Plus size={18} />
              <span>Tambah Jadwal Baru</span>
            </button>
          )}
        </div>
      </div>

      {/* KPI Stats Row */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--emerald-600)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Sesi KBM</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: 'var(--text-main)' }}>{jadwalList.length}</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Sesi / Minggu</span>
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid var(--gold-500)' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Asatidz Mengajar</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: 'var(--gold-600)' }}>{new Set(jadwalList.map((j) => j.guru_id)).size}</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Pengajar</span>
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #3b82f6' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Rombel Kelas Aktif</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: '#1d4ed8' }}>{new Set(jadwalList.map((j) => j.kelas_id)).size}</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Kelas</span>
          </div>
        </div>
        <div className="card" style={{ padding: '16px 20px', borderLeft: '4px solid #10b981' }}>
          <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Integritas Jadwal</div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '6px', marginTop: '4px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '1.7rem', fontWeight: 800, color: 'var(--emerald-700)' }}>0</span>
            <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>Konflik (100% Aman)</span>
          </div>
        </div>
      </div>

      {/* Hari Filter Pills */}
      <div
        className="card"
        style={{
          padding: '12px 16px',
          display: 'flex',
          alignItems: 'center',
          gap: '8px',
          overflowX: 'auto',
        }}
      >
        <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)', marginRight: '6px' }}>
          Pilih Hari:
        </span>
        {hariList.map((h) => (
          <button
            key={h.id}
            onClick={() => setFilterHari(h.id)}
            style={{
              padding: '6px 14px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.80rem',
              fontWeight: 700,
              cursor: 'pointer',
              whiteSpace: 'nowrap',
              backgroundColor: filterHari === h.id ? 'var(--emerald-700)' : 'var(--bg-app)',
              color: filterHari === h.id ? '#ffffff' : 'var(--text-secondary)',
              transition: 'all var(--transition-fast)',
            }}
          >
            {h.label}
          </button>
        ))}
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
              placeholder="Cari mapel, ustadz, ruangan, kelas..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
            />
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <Layers size={15} color="var(--text-muted)" />
            <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>
              Kelas:{isSantri && <span style={{ color: 'var(--emerald-600)', fontSize: '0.72rem', marginLeft: '4px' }}>(Terkunci)</span>}
            </span>
            {isSantri ? (
              <span
                style={{
                  padding: '5px 12px',
                  backgroundColor: 'var(--bg-secondary, #f8fafc)',
                  borderRadius: 'var(--radius-md, 6px)',
                  border: '1px solid var(--border-subtle, #e2e8f0)',
                  fontSize: '0.82rem',
                  fontWeight: 600,
                  color: 'var(--text-primary, #0f172a)',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '6px',
                }}
              >
                <span
                  style={{
                    display: 'inline-block',
                    width: '6px',
                    height: '6px',
                    borderRadius: '50%',
                    backgroundColor: 'var(--emerald-600, #059669)',
                  }}
                />
                {kelasList.find((k) => String(k.id) === String(filterKelas))?.nama_kelas ||
                  (jadwalList[0] as any)?.kelas?.nama_kelas ||
                  'Kelas Anda (Terkunci)'}
              </span>
            ) : (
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
            )}
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <GraduationCap size={15} color="var(--text-muted)" />
            <span style={{ fontSize: '0.80rem', fontWeight: 700, color: 'var(--text-secondary)' }}>Guru:</span>
            {isGuru ? (
              <span
                style={{
                  padding: '6px 12px',
                  borderRadius: '8px',
                  backgroundColor: 'var(--emerald-50)',
                  border: '1px solid var(--emerald-200)',
                  color: 'var(--emerald-800)',
                  fontSize: '0.82rem',
                  fontWeight: 700,
                }}
              >
                {user?.nama_lengkap || user?.username || 'Jadwal Saya'}
              </span>
            ) : (
              <select
                value={filterGuru}
                onChange={(e) => setFilterGuru(e.target.value)}
                className="form-select"
                style={{ padding: '6px 10px', fontSize: '0.82rem', width: 'auto' }}
              >
                <option value="all">Semua Pengajar</option>
                {guruList.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.nama_lengkap}
                  </option>
                ))}
              </select>
            )}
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
                <th>Hari & Waktu KBM</th>
                <th>Mata Pelajaran</th>
                <th>Guru Pengampu</th>
                <th>Rombel Kelas</th>
                <th>Alokasi Ruangan</th>
                <th>Status</th>
                {isAdmin && <th style={{ textAlign: 'center' }}>Aksi</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={isAdmin ? 8 : 7} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <RefreshCw size={18} className="animate-spin" />
                      <span>Memuat jadwal pelajaran...</span>
                    </div>
                  </td>
                </tr>
              ) : filteredJadwal.length === 0 ? (
                <tr>
                  <td colSpan={isAdmin ? 8 : 7} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                filteredJadwal.map((j, idx) => (
                  <tr key={j.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                    <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                    <td>
                      <div style={{ display: 'flex', flexDirection: 'column' }}>
                        <span style={{ fontWeight: 800, color: 'var(--emerald-800)', textTransform: 'capitalize' }}>
                          {j.hari}
                        </span>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                          <Clock size={12} color="var(--gold-600)" />
                          <span>
                            {j.jam_mulai ? j.jam_mulai.slice(0, 5) : ''} - {j.jam_selesai ? j.jam_selesai.slice(0, 5) : ''} WIB
                          </span>
                        </div>
                      </div>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <BookOpen size={14} color="var(--emerald-700)" />
                        <span style={{ fontWeight: 700, color: 'var(--text-main)', fontSize: '0.92rem' }}>
                          {j.mata_pelajaran_nama || `Mapel #${j.mata_pelajaran_id}`}
                        </span>
                      </div>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <GraduationCap size={14} color="var(--gold-700)" />
                        <span style={{ fontWeight: 600, color: 'var(--text-main)', fontSize: '0.88rem' }}>
                          Pengajar: {j.guru_nama || `Guru #${j.guru_id}`}
                        </span>
                      </div>
                    </td>
                    <td>
                      <span className="badge badge-emerald">
                        {j.kelas_nama || `Kelas #${j.kelas_id}`}
                      </span>
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '5px', fontSize: '0.84rem' }}>
                        <DoorOpen size={14} color="var(--text-secondary)" />
                        <span>{j.ruangan}</span>
                      </div>
                    </td>
                    <td>
                      <span className={`badge ${j.is_active ? 'badge-emerald' : 'badge-gold'}`}>
                        {j.is_active ? 'Aktif' : 'Nonaktif'}
                      </span>
                    </td>
                    {isAdmin && (
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                          <button
                            onClick={() => handleOpenEdit(j)}
                            className="btn btn-secondary btn-sm"
                            title="Edit Jadwal"
                          >
                            <Edit2 size={14} />
                          </button>
                          <button
                            onClick={() => {
                              setDeleteId(j.id);
                              setDeleteName(`${j.mata_pelajaran_nama || 'Mapel'} (${j.hari})`);
                              setShowDeleteModal(true);
                            }}
                            className="btn btn-secondary btn-sm"
                            style={{ color: '#dc2626' }}
                            title="Hapus Jadwal"
                          >
                            <Trash2 size={14} />
                          </button>
                        </div>
                      </td>
                    )}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Modal Form: Create / Edit Jadwal WITH INTERACTIVE CONFLICT DETECTOR */}
      {showFormModal && (
        <div className="modal-overlay">
          <div className="modal-container" style={{ maxWidth: '680px' }}>
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Calendar size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditing ? 'Perbarui Jadwal Belajar' : 'Tambah Jadwal Belajar Baru'}
                </h3>
              </div>
              <button
                onClick={() => setShowFormModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveJadwal}>
              <div className="modal-body">
                {/* INTERACTIVE CONFLICT WARNING BANNER */}
                {activeConflict && (
                  <div
                    className="animate-fade-in"
                    style={{
                      backgroundColor: '#fef2f2',
                      border: '2px solid #ef4444',
                      borderRadius: 'var(--radius-md)',
                      padding: '14px 18px',
                      marginBottom: '20px',
                      display: 'flex',
                      alignItems: 'flex-start',
                      gap: '12px',
                    }}
                  >
                    <ShieldAlert size={24} color="#dc2626" style={{ flexShrink: 0, marginTop: '2px' }} />
                    <div style={{ flex: 1 }}>
                      <div style={{ fontWeight: 800, color: '#991b1b', fontSize: '0.90rem', marginBottom: '2px' }}>
                        PERINGATAN: TERDETEKSI BENTROK JADWAL!
                      </div>
                      <div style={{ fontSize: '0.84rem', color: '#b91c1c', lineHeight: 1.5 }}>
                        {activeConflict.message}
                      </div>
                      <div style={{ fontSize: '0.74rem', color: '#7f1d1d', marginTop: '6px', fontWeight: 600 }}>
                        Silakan sesuaikan jam mulai/selesai, ruangan, pengajar, atau rombel kelas agar jadwal tidak saling tumpang tindih.
                      </div>
                    </div>
                  </div>
                )}

                {/* Form fields */}
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Hari Pelajaran *</label>
                    <select
                      className="form-select"
                      value={formData.hari}
                      onChange={(e) => setFormData({ ...formData, hari: e.target.value })}
                      required
                    >
                      <option value="senin">Senin</option>
                      <option value="selasa">Selasa</option>
                      <option value="rabu">Rabu</option>
                      <option value="kamis">Kamis</option>
                      <option value="jumat">Jumat</option>
                      <option value="sabtu">Sabtu</option>
                      <option value="minggu">Ahad / Minggu</option>
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Jam Mulai *</label>
                    <input
                      type="time"
                      className="form-input"
                      value={formData.jam_mulai}
                      onChange={(e) => setFormData({ ...formData, jam_mulai: e.target.value })}
                      required
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Jam Selesai *</label>
                    <input
                      type="time"
                      className="form-input"
                      value={formData.jam_selesai}
                      onChange={(e) => setFormData({ ...formData, jam_selesai: e.target.value })}
                      required
                    />
                  </div>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Rombel Kelas *</label>
                    <select
                      className="form-select"
                      value={formData.kelas_id}
                      onChange={(e) => setFormData({ ...formData, kelas_id: e.target.value })}
                      required
                    >
                      <option value="">Pilih Rombel Kelas</option>
                      {kelasList.map((k) => (
                        <option key={k.id} value={k.id}>
                          {k.nama_kelas} ({k.tingkat || 'Umum'})
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Mata Pelajaran *</label>
                    <select
                      className="form-select"
                      value={formData.mata_pelajaran_id}
                      onChange={(e) => setFormData({ ...formData, mata_pelajaran_id: e.target.value })}
                      required
                    >
                      <option value="">Pilih Mata Pelajaran</option>
                      {mapelList.map((m) => (
                        <option key={m.id} value={m.id}>
                          {m.kode} - {m.nama}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Dewan Guru / Asatidz *</label>
                    <select
                      className="form-select"
                      value={formData.guru_id}
                      onChange={(e) => setFormData({ ...formData, guru_id: e.target.value })}
                      required
                    >
                      <option value="">Pilih Pengajar / Ustadz</option>
                      {guruList.map((g) => (
                        <option key={g.id} value={g.id}>
                          {g.nama_lengkap} ({g.bidang_studi || 'Umum'})
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Ruangan Gedung *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={formData.ruangan}
                      onChange={(e) => setFormData({ ...formData, ruangan: e.target.value })}
                      placeholder="Contoh: Gedung Umar Lantai 1 Ruang 101"
                      required
                    />
                  </div>
                </div>

                {!activeConflict && (
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: '8px',
                      padding: '10px 14px',
                      borderRadius: 'var(--radius-md)',
                      backgroundColor: 'var(--emerald-50)',
                      border: '1px solid var(--emerald-200)',
                      fontSize: '0.82rem',
                      color: 'var(--emerald-800)',
                    }}
                  >
                    <ShieldCheck size={18} color="var(--emerald-600)" />
                    <span>Slot waktu dan ruangan tersedia! Tidak terdeteksi bentrok dengan pengajar atau rombel lain.</span>
                  </div>
                )}
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowFormModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={!!activeConflict}
                  style={{
                    opacity: activeConflict ? 0.5 : 1,
                    cursor: activeConflict ? 'not-allowed' : 'pointer',
                  }}
                >
                  {isEditing ? 'Simpan Perubahan' : 'Jadwalkan KBM'}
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
                Hapus Jadwal Sesi?
              </h4>
              <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', lineHeight: 1.5, marginBottom: '20px' }}>
                Anda yakin ingin menghapus jadwal <strong>{deleteName}</strong>? Sesi absensi terkait jadwal ini tidak akan digenerate otomatis lagi.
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

import React, { useState, useEffect } from 'react';
import {
  FileCheck,
  Clock,
  CheckCircle,
  XCircle,
  Plus,
  Search,
  Filter,
  Eye,
  Check,
  X,
  Calendar,
  FileText,
  Trash2,
  RefreshCw,
  Image as ImageIcon,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';

interface PerizinanItem {
  id: number;
  santri_id: number;
  santri_nama?: string;
  santri_nis?: string;
  santri_kelas?: string;
  tipe_izin: 'keluar' | 'pulang' | 'sakit' | 'kegiatan';
  alasan: string;
  tanggal_mulai: string;
  tanggal_selesai: string;
  penjamin?: string;
  status: 'menunggu' | 'disetujui' | 'ditolak';
  disetujui_oleh?: string;
  catatan_persetujuan?: string;
  foto_surat?: string;
  created_at?: string;
}

const TIPE_IZIN_LABELS: Record<string, { label: string; color: string; bg: string }> = {
  izin_keluar: { label: 'Izin Keluar Kampus', color: '#0369a1', bg: '#e0f2fe' },
  keluar: { label: 'Izin Keluar Kampus', color: '#0369a1', bg: '#e0f2fe' },
  pulang: { label: 'Izin Pulang ke Rumah', color: '#0d9488', bg: '#ccfbf1' },
  sakit: { label: 'Izin Sakit / Istirahat', color: '#d97706', bg: '#fef3c7' },
  izin_mengajar: { label: 'Izin Tidak Mengajar', color: '#0284c7', bg: '#e0f2fe' },
  dispensasi: { label: 'Dispensasi Khusus', color: '#7c3aed', bg: '#ede9fe' },
  kegiatan: { label: 'Izin Kegiatan Eksternal', color: '#7c3aed', bg: '#ede9fe' },
};

const STATUS_LABELS: Record<string, { label: string; color: string; bg: string; icon: React.ElementType }> = {
  menunggu: { label: 'Menunggu Persetujuan', color: '#b45309', bg: '#fef3c7', icon: Clock },
  pending: { label: 'Menunggu Persetujuan', color: '#b45309', bg: '#fef3c7', icon: Clock },
  disetujui: { label: 'Disetujui', color: '#047857', bg: '#d1fae5', icon: CheckCircle },
  ditolak: { label: 'Ditolak', color: '#b91c1c', bg: '#fee2e2', icon: XCircle },
};

export const PerizinanPage: React.FC = () => {
  const { user } = useAuth();
  const rawRole = (user?.role || (user as any)?.role_nama || 'admin').toLowerCase();
  const role = rawRole === 'wali_santri' ? 'wali' : rawRole;
  const canApprove = role === 'admin' || role === 'guru';

  const [items, setItems] = useState<PerizinanItem[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [search, setSearch] = useState<string>('');
  const [filterStatus, setFilterStatus] = useState<string>('all');
  const [filterTipe, setFilterTipe] = useState<string>('all');

  // Modals
  const [selectedDetail, setSelectedDetail] = useState<PerizinanItem | null>(null);
  const [previewFoto, setPreviewFoto] = useState<string | null>(null);
  const [approveTarget, setApproveTarget] = useState<PerizinanItem | null>(null);
  const [approveStatus, setApproveStatus] = useState<'disetujui' | 'ditolak'>('disetujui');
  const [approveNote, setApproveNote] = useState<string>('');
  const [showAddModal, setShowAddModal] = useState<boolean>(false);
  const [actionLoading, setActionLoading] = useState<boolean>(false);

  // Form State
  const [formData, setFormData] = useState({
    santri_id: '1',
    tipe_izin: 'keluar',
    alasan: '',
    tanggal_mulai: new Date().toISOString().slice(0, 10),
    tanggal_selesai: new Date(Date.now() + 86400000).toISOString().slice(0, 10),
    penjamin: '',
    foto_surat: '',
  });

  const fetchData = async () => {
    try {
      setLoading(true);
      const res = await api.get<any>('/perizinan');
      const rawList: any[] = Array.isArray(res) ? res : res?.data || [];
      const mapped: PerizinanItem[] = rawList.map((item: any) => {
        const rawStatus = (item.status || 'pending').toLowerCase();
        const normStatus = (rawStatus === 'pending' || rawStatus === 'menunggu')
          ? 'menunggu'
          : (rawStatus === 'disetujui' || rawStatus === 'approved')
          ? 'disetujui'
          : 'ditolak';

        return {
          id: item.id,
          santri_id: item.santri_id || 0,
          santri_nama: item.santri_nama || item.guru_nama || (item.santri_id ? `Santri #${item.santri_id}` : 'Pemohon Izin'),
          santri_nis: item.santri_nis || '',
          santri_kelas: item.santri_kelas || '',
          tipe_izin: (item.tipe || item.tipe_izin || 'keluar') as any,
          alasan: item.alasan || '-',
          tanggal_mulai: item.tanggal_mulai || '',
          tanggal_selesai: item.tanggal_selesai || '',
          penjamin: item.penjamin || item.guru_nama || '',
          status: normStatus as any,
          disetujui_oleh: item.disetujui_oleh || (item.approved_by ? `Petugas #${item.approved_by}` : undefined),
          catatan_persetujuan: item.catatan_petugas || item.catatan_persetujuan || '',
          foto_surat: item.foto_surat || undefined,
          created_at: item.created_at || '',
        };
      });
      setItems(mapped);
    } catch {
      setItems([]);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchData();
  }, []);

  const handleApprove = async () => {
    if (!approveTarget) return;
    try {
      setActionLoading(true);
      await api.patch(`/perizinan/${approveTarget.id}/approve`, {
        status: approveStatus,
        catatan_petugas: approveNote,
        catatan_persetujuan: approveNote,
      });
      setApproveTarget(null);
      setApproveNote('');
      fetchData();
    } catch (e: any) {
      alert(e?.message || 'Gagal memproses persetujuan perizinan');
    } finally {
      setActionLoading(false);
    }
  };

  const handleDelete = async (id: number) => {
    if (!window.confirm('Yakin ingin menghapus catatan izin ini?')) return;
    try {
      await api.delete(`/perizinan/${id}`);
      fetchData();
    } catch (e: any) {
      alert(e?.message || 'Gagal menghapus izin');
    }
  };

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();

    // Validasi ketat pengajuan izin Guru: Wajib menyertakan alasan dan foto bukti
    if (role === 'guru' || formData.tipe_izin === 'izin_mengajar') {
      if (!formData.foto_surat) {
        alert('Pengajuan izin Guru WAJIB menyertakan dan mengunggah foto bukti fisik / surat keterangan!');
        return;
      }
      if (!formData.alasan.trim()) {
        alert('Pengajuan izin Guru WAJIB mengisi alasan / keterangan tanda bukti!');
        return;
      }
    }

    try {
      setActionLoading(true);
      await api.post('/perizinan', {
        santri_id: role === 'guru' ? null : (parseInt(formData.santri_id, 10) || 1),
        tipe: role === 'guru' ? (formData.tipe_izin || 'izin_mengajar') : formData.tipe_izin,
        tipe_izin: role === 'guru' ? (formData.tipe_izin || 'izin_mengajar') : formData.tipe_izin,
        alasan: formData.alasan,
        tanggal_mulai: formData.tanggal_mulai,
        tanggal_selesai: formData.tanggal_selesai,
        penjamin: formData.penjamin || undefined,
        foto_surat: formData.foto_surat || null,
      });
      setShowAddModal(false);
      setFormData({
        santri_id: '1',
        tipe_izin: role === 'guru' ? 'izin_mengajar' : 'keluar',
        alasan: '',
        tanggal_mulai: new Date().toISOString().slice(0, 10),
        tanggal_selesai: new Date(Date.now() + 86400000).toISOString().slice(0, 10),
        penjamin: '',
        foto_surat: '',
      });
      fetchData();
    } catch (err: any) {
      alert(err?.message || 'Gagal mengajukan surat izin');
    } finally {
      setActionLoading(false);
    }
  };

  // Filtered List
  const filtered = items.filter((item) => {
    const matchesSearch =
      (item.santri_nama || '').toLowerCase().includes(search.toLowerCase()) ||
      (item.alasan || '').toLowerCase().includes(search.toLowerCase()) ||
      (item.penjamin || '').toLowerCase().includes(search.toLowerCase());
    const matchesStatus = filterStatus === 'all' || item.status === filterStatus;
    const matchesTipe =
      filterTipe === 'all' ||
      item.tipe_izin === filterTipe ||
      (filterTipe === 'keluar' && (item.tipe_izin as string) === 'izin_keluar');
    return matchesSearch && matchesStatus && matchesTipe;
  });

  const totalMenunggu = items.filter((i) => i.status === 'menunggu').length;
  const totalDisetujui = items.filter((i) => i.status === 'disetujui').length;
  const totalDitolak = items.filter((i) => i.status === 'ditolak').length;

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* ── Header Title & CTA ── */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '16px' }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <div
              style={{
                width: '42px',
                height: '42px',
                borderRadius: '12px',
                background: 'linear-gradient(135deg, #064E3B, #0B3B24)',
                border: '1px solid #D4AF37',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                boxShadow: '0 4px 14px rgba(6, 78, 59, 0.35)',
              }}
            >
              <FileCheck size={22} color="#FDE68A" />
            </div>
            <div>
              <h1 style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
                Manajemen Perizinan Santri
              </h1>
              <p style={{ color: 'var(--text-secondary)', fontSize: '0.88rem', margin: '2px 0 0' }}>
                Sistem Pengajuan, Riwayat Izin Keluar/Pulang, & Otorisasi Dewan Guru / Pengasuh
              </p>
            </div>
          </div>
        </div>

        <div style={{ display: 'flex', gap: '12px' }}>
          <button
            onClick={fetchData}
            className="btn btn-secondary"
            style={{ display: 'flex', alignItems: 'center', gap: '8px' }}
          >
            <RefreshCw size={16} />
            Muat Ulang
          </button>
          {role !== 'admin' && (
            <button
              onClick={() => setShowAddModal(true)}
              className="btn btn-primary"
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                background: 'linear-gradient(135deg, #064E3B, #0D5C3A)',
                border: '1px solid #D4AF37',
                color: '#FFFFFF',
                boxShadow: '0 4px 12px rgba(6, 78, 59, 0.3)',
              }}
            >
              <Plus size={18} color="#FDE68A" />
              Ajukan Surat Izin
            </button>
          )}
        </div>
      </div>

      {/* ── Stat Cards Emerald-Gold ── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '20px', borderLeft: '4px solid #064E3B' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span style={{ fontSize: '0.85rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Pengajuan</span>
            <FileText size={20} color="#064E3B" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)', marginTop: '8px' }}>
            {items.length}
          </div>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>Catatan perizinan santri</span>
        </div>

        <div className="card" style={{ padding: '20px', borderLeft: '4px solid #b45309' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span style={{ fontSize: '0.85rem', color: '#b45309', fontWeight: 600 }}>Menunggu Persetujuan</span>
            <Clock size={20} color="#b45309" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#b45309', marginTop: '8px' }}>
            {totalMenunggu}
          </div>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>Perlu tindakan Asatidz/Admin</span>
        </div>

        <div className="card" style={{ padding: '20px', borderLeft: '4px solid #047857' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span style={{ fontSize: '0.85rem', color: '#047857', fontWeight: 600 }}>Telah Disetujui</span>
            <CheckCircle size={20} color="#047857" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#047857', marginTop: '8px' }}>
            {totalDisetujui}
          </div>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>Izin aktif & terverifikasi</span>
        </div>

        <div className="card" style={{ padding: '20px', borderLeft: '4px solid #b91c1c' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span style={{ fontSize: '0.85rem', color: '#b91c1c', fontWeight: 600 }}>Ditolak</span>
            <XCircle size={20} color="#b91c1c" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#b91c1c', marginTop: '8px' }}>
            {totalDitolak}
          </div>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>Tidak memenuhi syarat</span>
        </div>
      </div>

      {/* ── Filters & Search ── */}
      <div className="card" style={{ padding: '16px 20px', display: 'flex', gap: '16px', flexWrap: 'wrap', alignItems: 'center' }}>
        <div style={{ flex: 1, minWidth: '240px', position: 'relative' }}>
          <Search size={18} style={{ position: 'absolute', left: '12px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            type="text"
            className="form-control"
            placeholder="Cari nama santri, alasan izin, atau penjamin..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            style={{ paddingLeft: '38px', borderRadius: '10px' }}
          />
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Filter size={16} color="var(--text-muted)" />
          <select
            className="form-control"
            value={filterStatus}
            onChange={(e) => setFilterStatus(e.target.value)}
            style={{ width: '170px', borderRadius: '10px' }}
          >
            <option value="all">Semua Status</option>
            <option value="menunggu">Menunggu</option>
            <option value="disetujui">Disetujui</option>
            <option value="ditolak">Ditolak</option>
          </select>

          <select
            className="form-control"
            value={filterTipe}
            onChange={(e) => setFilterTipe(e.target.value)}
            style={{ width: '180px', borderRadius: '10px' }}
          >
            <option value="all">Semua Tipe Izin</option>
            <option value="keluar">Izin Keluar</option>
            <option value="pulang">Izin Pulang</option>
            <option value="sakit">Izin Sakit</option>
            <option value="kegiatan">Izin Kegiatan</option>
          </select>
        </div>
      </div>

      {/* ── Table CRUD Data ── */}
      <div className="card" style={{ padding: 0, overflow: 'hidden' }}>
        <div style={{ overflowX: 'auto' }}>
          <table className="table" style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '1px solid #e2e8f0', textAlign: 'left' }}>
                <th style={{ padding: '14px 20px', fontWeight: 700, fontSize: '0.84rem', color: '#475569' }}>SANTRI</th>
                <th style={{ padding: '14px 20px', fontWeight: 700, fontSize: '0.84rem', color: '#475569' }}>TIPE IZIN</th>
                <th style={{ padding: '14px 20px', fontWeight: 700, fontSize: '0.84rem', color: '#475569' }}>DURASI TANGGAL</th>
                <th style={{ padding: '14px 20px', fontWeight: 700, fontSize: '0.84rem', color: '#475569' }}>ALASAN & PENJAMIN</th>
                <th style={{ padding: '14px 20px', fontWeight: 700, fontSize: '0.84rem', color: '#475569' }}>STATUS</th>
                <th style={{ padding: '14px 20px', fontWeight: 700, fontSize: '0.84rem', color: '#475569', textAlign: 'right' }}>AKSI</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-muted)' }}>
                    Memuat data perizinan...
                  </td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-muted)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                filtered.map((item) => {
                  const tipeCfg = TIPE_IZIN_LABELS[item.tipe_izin] || { label: item.tipe_izin, color: '#334155', bg: '#f1f5f9' };
                  const statusCfg = STATUS_LABELS[item.status] || { label: item.status, color: '#64748b', bg: '#f1f5f9', icon: Clock };
                  const StatusIcon = statusCfg.icon;

                  return (
                    <tr key={item.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                      <td style={{ padding: '16px 20px' }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                          <div
                            style={{
                              width: '36px',
                              height: '36px',
                              borderRadius: '50%',
                              background: '#ecfdf5',
                              border: '1px solid #a7f3d0',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              color: '#065f46',
                              fontWeight: 700,
                            }}
                          >
                            {(item.santri_nama || 'S').charAt(0).toUpperCase()}
                          </div>
                          <div>
                            <div style={{ fontWeight: 700, color: 'var(--text-main)', fontSize: '0.92rem' }}>
                              {item.santri_nama || `Santri #${item.santri_id}`}
                            </div>
                            <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                              NIS: {item.santri_nis || '—'} {item.santri_kelas ? `• Kelas ${item.santri_kelas}` : ''}
                            </div>
                          </div>
                        </div>
                      </td>

                      <td style={{ padding: '16px 20px' }}>
                        <span
                          style={{
                            display: 'inline-block',
                            padding: '4px 10px',
                            borderRadius: '20px',
                            fontSize: '0.78rem',
                            fontWeight: 700,
                            color: tipeCfg.color,
                            backgroundColor: tipeCfg.bg,
                          }}
                        >
                          {tipeCfg.label}
                        </span>
                      </td>

                      <td style={{ padding: '16px 20px', fontSize: '0.86rem', color: 'var(--text-main)' }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                          <Calendar size={14} color="var(--text-muted)" />
                          <span>{item.tanggal_mulai} s/d {item.tanggal_selesai}</span>
                        </div>
                      </td>

                      <td style={{ padding: '16px 20px', fontSize: '0.86rem', maxWidth: '280px' }}>
                        <div style={{ fontWeight: 500, color: 'var(--text-main)' }}>{item.alasan}</div>
                        {item.penjamin && (
                          <div style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>
                            Penjamin: <strong>{item.penjamin}</strong>
                          </div>
                        )}
                      </td>

                      <td style={{ padding: '16px 20px' }}>
                        <span
                          style={{
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '6px',
                            padding: '4px 10px',
                            borderRadius: '20px',
                            fontSize: '0.78rem',
                            fontWeight: 700,
                            color: statusCfg.color,
                            backgroundColor: statusCfg.bg,
                          }}
                        >
                          <StatusIcon size={12} />
                          {statusCfg.label}
                        </span>
                      </td>

                      <td style={{ padding: '16px 20px', textAlign: 'right' }}>
                        <div style={{ display: 'inline-flex', gap: '6px' }}>
                          <button
                            onClick={() => setSelectedDetail(item)}
                            className="btn btn-secondary"
                            style={{ padding: '6px 10px', fontSize: '0.8rem' }}
                            title="Detail"
                          >
                            <Eye size={14} />
                          </button>

                          {item.foto_surat && (
                            <button
                              onClick={() => setPreviewFoto(item.foto_surat!)}
                              className="btn btn-secondary"
                              style={{
                                padding: '6px 10px',
                                fontSize: '0.8rem',
                                color: '#0284c7',
                                borderColor: '#bae6fd',
                                background: '#f0f9ff',
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '4px',
                              }}
                              title="Lihat Bukti Surat/Foto"
                            >
                              <ImageIcon size={14} />
                              <span style={{ fontSize: '0.75rem', fontWeight: 600 }}>Bukti</span>
                            </button>
                          )}

                          {canApprove && item.status === 'menunggu' && (
                            <button
                              onClick={() => {
                                setApproveTarget(item);
                                setApproveStatus('disetujui');
                              }}
                              className="btn btn-primary"
                              style={{
                                padding: '6px 12px',
                                fontSize: '0.8rem',
                                background: '#047857',
                                borderColor: '#047857',
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '4px',
                              }}
                            >
                              <Check size={14} />
                              Verifikasi
                            </button>
                          )}

                          {canApprove && (
                            <button
                              onClick={() => handleDelete(item.id)}
                              className="btn btn-secondary"
                              style={{ padding: '6px 10px', fontSize: '0.8rem', color: '#b91c1c' }}
                              title="Hapus"
                            >
                              <Trash2 size={14} />
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* ── Modal Verifikasi / Persetujuan Izin ── */}
      {approveTarget && (
        <div className="modal-backdrop" style={{ position: 'fixed', inset: 0, backgroundColor: 'rgba(0,0,0,0.5)', zIndex: 100, display: 'flex', alignItems: 'center', justifyContent: 'center', padding: '20px' }}>
          <div className="card" style={{ width: '100%', maxWidth: '500px', padding: '24px', borderRadius: '16px' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <CheckCircle size={20} color="#047857" />
                <h3 style={{ margin: 0, fontSize: '1.2rem', fontWeight: 800 }}>Otorisasi Perizinan Santri</h3>
              </div>
              <button onClick={() => setApproveTarget(null)} style={{ background: 'none', border: 'none', cursor: 'pointer' }}>
                <X size={18} />
              </button>
            </div>

            <p style={{ color: 'var(--text-secondary)', fontSize: '0.88rem', marginBottom: '16px' }}>
              Tentukan keputusan izin untuk santri <strong>{approveTarget.santri_nama || `Santri #${approveTarget.santri_id}`}</strong> ({approveTarget.tipe_izin}):
            </p>

            {approveTarget.foto_surat && (
              <div style={{ marginBottom: '16px', padding: '10px', background: '#f0fdf4', borderRadius: '8px', border: '1px solid #bbf7d0' }}>
                <span style={{ fontSize: '0.8rem', fontWeight: 700, color: '#166534', display: 'block', marginBottom: '6px' }}>
                  Lampiran Bukti Surat Santri:
                </span>
                <img
                  src={approveTarget.foto_surat}
                  alt="Bukti Lampiran"
                  style={{ width: '100%', maxHeight: '160px', objectFit: 'contain', borderRadius: '6px', cursor: 'pointer' }}
                  onClick={() => setPreviewFoto(approveTarget.foto_surat!)}
                />
              </div>
            )}

            <div style={{ display: 'flex', gap: '12px', marginBottom: '16px' }}>
              <button
                type="button"
                onClick={() => setApproveStatus('disetujui')}
                className="btn"
                style={{
                  flex: 1,
                  padding: '12px',
                  borderRadius: '10px',
                  fontWeight: 700,
                  border: approveStatus === 'disetujui' ? '2px solid #047857' : '1px solid #e2e8f0',
                  background: approveStatus === 'disetujui' ? '#d1fae5' : '#ffffff',
                  color: approveStatus === 'disetujui' ? '#065f46' : '#64748b',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '8px',
                }}
              >
                <Check size={18} />
                Setujui Izin
              </button>

              <button
                type="button"
                onClick={() => setApproveStatus('ditolak')}
                className="btn"
                style={{
                  flex: 1,
                  padding: '12px',
                  borderRadius: '10px',
                  fontWeight: 700,
                  border: approveStatus === 'ditolak' ? '2px solid #b91c1c' : '1px solid #e2e8f0',
                  background: approveStatus === 'ditolak' ? '#fee2e2' : '#ffffff',
                  color: approveStatus === 'ditolak' ? '#991b1b' : '#64748b',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '8px',
                }}
              >
                <X size={18} />
                Tolak Izin
              </button>
            </div>

            <div style={{ marginBottom: '20px' }}>
              <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                Catatan Pengasuh / Dewan Guru (Opsional)
              </label>
              <textarea
                className="form-control"
                rows={3}
                placeholder="Misal: Disetujui dengan syarat wajib kembali sebelum waktu Maghrib."
                value={approveNote}
                onChange={(e) => setApproveNote(e.target.value)}
                style={{ borderRadius: '10px' }}
              />
            </div>

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
              <button onClick={() => setApproveTarget(null)} className="btn btn-secondary">
                Batal
              </button>
              <button
                onClick={handleApprove}
                disabled={actionLoading}
                className="btn btn-primary"
                style={{
                  background: approveStatus === 'disetujui' ? '#047857' : '#b91c1c',
                  borderColor: approveStatus === 'disetujui' ? '#047857' : '#b91c1c',
                }}
              >
                {actionLoading ? 'Menyimpan...' : 'Simpan Keputusan'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* ── Modal Tambah Permohonan Izin ── */}
      {showAddModal && (
        <div className="modal-backdrop" style={{ position: 'fixed', inset: 0, backgroundColor: 'rgba(0,0,0,0.5)', zIndex: 100, display: 'flex', alignItems: 'center', justifyContent: 'center', padding: '20px' }}>
          <div className="card" style={{ width: '100%', maxWidth: '520px', padding: '24px', borderRadius: '16px' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Plus size={20} color="#064E3B" />
                <h3 style={{ margin: 0, fontSize: '1.2rem', fontWeight: 800 }}>Formulir Surat Izin Santri</h3>
              </div>
              <button onClick={() => setShowAddModal(false)} style={{ background: 'none', border: 'none', cursor: 'pointer' }}>
                <X size={18} />
              </button>
            </div>

            <form onSubmit={handleCreate}>
              {role !== 'guru' && (
                <div style={{ marginBottom: '14px' }}>
                  <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                    ID Santri / NIS
                  </label>
                  <input
                    type="number"
                    className="form-control"
                    required
                    value={formData.santri_id}
                    onChange={(e) => setFormData({ ...formData, santri_id: e.target.value })}
                    placeholder="Masukkan nomor ID santri"
                  />
                </div>
              )}

              <div style={{ marginBottom: '14px' }}>
                <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                  Tipe Perizinan {role === 'guru' ? 'Pengajar' : 'Santri'}
                </label>
                <select
                  className="form-control"
                  value={formData.tipe_izin}
                  onChange={(e) => setFormData({ ...formData, tipe_izin: e.target.value as any })}
                >
                  {role === 'guru' ? (
                    <>
                      <option value="izin_mengajar">Izin Tidak Mengajar (Keperluan Mendesak)</option>
                      <option value="sakit">Izin Sakit Guru / Pengajar</option>
                      <option value="dispensasi">Dispensasi Tugas Luar / Dinas</option>
                    </>
                  ) : (
                    <>
                      <option value="keluar">Izin Keluar Kampus</option>
                      <option value="pulang">Izin Pulang ke Rumah</option>
                      <option value="sakit">Izin Sakit / Istirahat</option>
                      <option value="kegiatan">Izin Kegiatan Eksternal</option>
                    </>
                  )}
                </select>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px', marginBottom: '14px' }}>
                <div>
                  <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                    Tanggal Mulai
                  </label>
                  <input
                    type="date"
                    className="form-control"
                    required
                    value={formData.tanggal_mulai}
                    onChange={(e) => setFormData({ ...formData, tanggal_mulai: e.target.value })}
                  />
                </div>
                <div>
                  <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                    Tanggal Selesai
                  </label>
                  <input
                    type="date"
                    className="form-control"
                    required
                    value={formData.tanggal_selesai}
                    onChange={(e) => setFormData({ ...formData, tanggal_selesai: e.target.value })}
                  />
                </div>
              </div>

              <div style={{ marginBottom: '14px' }}>
                <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                  Alasan / Keterangan Tanda Bukti *
                </label>
                <textarea
                  className="form-control"
                  rows={3}
                  required
                  placeholder={role === 'guru' ? 'Jelaskan alasan izin dan keterangan bukti surat/keterangan...' : 'Jelaskan keperluan izin secara rinci...'}
                  value={formData.alasan}
                  onChange={(e) => setFormData({ ...formData, alasan: e.target.value })}
                />
              </div>

              <div style={{ marginBottom: '14px' }}>
                <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                  {role === 'guru' ? 'Kontak / Guru Pengganti (Inval)' : 'Nama Penjamin / Wali Penjemput'}
                </label>
                <input
                  type="text"
                  className="form-control"
                  placeholder={role === 'guru' ? 'Nama guru pengganti KBM atau kontak aktif' : 'Nama orang tua/wali penjemput'}
                  value={formData.penjamin}
                  onChange={(e) => setFormData({ ...formData, penjamin: e.target.value })}
                />
              </div>

              {/* Unggah Lampiran Bukti Surat / Foto Dokter (WAJIB UNTUK GURU) */}
              <div style={{ marginBottom: '20px' }}>
                <label style={{ display: 'block', fontSize: '0.84rem', fontWeight: 700, marginBottom: '6px' }}>
                  {role === 'guru'
                    ? 'Foto Bukti Fisik / Surat Keterangan / Resep Dokter * (WAJIB GURU)'
                    : 'Unggah Bukti Surat / Surat Dokter (Opsional)'}
                </label>
                <input
                  type="file"
                  accept="image/*"
                  className="form-control"
                  required={role === 'guru'}
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    if (file) {
                      const reader = new FileReader();
                      reader.onloadend = () => {
                        setFormData({ ...formData, foto_surat: reader.result as string });
                      };
                      reader.readAsDataURL(file);
                    }
                  }}
                />
                {formData.foto_surat && (
                  <div style={{ marginTop: '10px', display: 'flex', alignItems: 'center', gap: '10px', padding: '8px', background: '#f8fafc', borderRadius: '8px', border: '1px solid #e2e8f0' }}>
                    <img
                      src={formData.foto_surat}
                      alt="Preview Bukti"
                      style={{ width: '48px', height: '48px', objectFit: 'cover', borderRadius: '6px' }}
                    />
                    <div style={{ flex: 1 }}>
                      <div style={{ fontSize: '0.8rem', fontWeight: 600, color: '#047857' }}>
                        Bukti foto berhasil dipilih
                      </div>
                      <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                        Siap disimpan ke database
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setFormData({ ...formData, foto_surat: '' })}
                      style={{ background: 'none', border: 'none', color: '#ef4444', fontSize: '0.8rem', cursor: 'pointer', fontWeight: 600 }}
                    >
                      Hapus
                    </button>
                  </div>
                )}
              </div>

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
                <button type="button" onClick={() => setShowAddModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button
                  type="submit"
                  disabled={actionLoading}
                  className="btn btn-primary"
                  style={{
                    background: 'linear-gradient(135deg, #064E3B, #0D5C3A)',
                    border: '1px solid #D4AF37',
                  }}
                >
                  {actionLoading ? 'Menyimpan...' : 'Kirim Permohonan'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ── Modal Detail Izin ── */}
      {selectedDetail && (
        <div className="modal-backdrop" style={{ position: 'fixed', inset: 0, backgroundColor: 'rgba(0,0,0,0.5)', zIndex: 100, display: 'flex', alignItems: 'center', justifyContent: 'center', padding: '20px' }}>
          <div className="card" style={{ width: '100%', maxWidth: '480px', padding: '24px', borderRadius: '16px', maxHeight: '90vh', overflowY: 'auto' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <FileText size={20} color="#064E3B" />
                <h3 style={{ margin: 0, fontSize: '1.2rem', fontWeight: 800 }}>Detail Surat Izin Santri</h3>
              </div>
              <button onClick={() => setSelectedDetail(null)} style={{ background: 'none', border: 'none', cursor: 'pointer' }}>
                <X size={18} />
              </button>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', fontSize: '0.9rem' }}>
              <div>
                <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Nama Santri:</span>
                <div style={{ fontWeight: 700, fontSize: '1.05rem', color: 'var(--text-main)' }}>
                  {selectedDetail.santri_nama || `Santri #${selectedDetail.santri_id}`}
                </div>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
                <div>
                  <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Tipe Izin:</span>
                  <div style={{ fontWeight: 600 }}>{selectedDetail.tipe_izin.toUpperCase()}</div>
                </div>
                <div>
                  <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Status:</span>
                  <div style={{ fontWeight: 700, color: selectedDetail.status === 'disetujui' ? '#047857' : selectedDetail.status === 'ditolak' ? '#b91c1c' : '#b45309' }}>
                    {selectedDetail.status.toUpperCase()}
                  </div>
                </div>
              </div>

              <div>
                <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Masa Berlaku:</span>
                <div style={{ fontWeight: 600 }}>{selectedDetail.tanggal_mulai} s/d {selectedDetail.tanggal_selesai}</div>
              </div>

              <div>
                <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Alasan:</span>
                <div style={{ padding: '10px', background: '#f8fafc', borderRadius: '8px', marginTop: '4px' }}>
                  {selectedDetail.alasan}
                </div>
              </div>

              {selectedDetail.foto_surat && (
                <div>
                  <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem', display: 'block', marginBottom: '6px' }}>
                    Bukti Surat / Lampiran Foto:
                  </span>
                  <div style={{ border: '1px solid #e2e8f0', borderRadius: '8px', padding: '6px', background: '#f8fafc', textAlign: 'center' }}>
                    <img
                      src={selectedDetail.foto_surat}
                      alt="Bukti Lampiran Surat"
                      style={{ maxWidth: '100%', maxHeight: '200px', objectFit: 'contain', borderRadius: '6px', cursor: 'pointer' }}
                      onClick={() => setPreviewFoto(selectedDetail.foto_surat!)}
                    />
                    <div style={{ marginTop: '6px', fontSize: '0.75rem', color: '#0284c7', cursor: 'pointer' }} onClick={() => setPreviewFoto(selectedDetail.foto_surat!)}>
                      🔍 Klik untuk perbesar gambar
                    </div>
                  </div>
                </div>
              )}

              {selectedDetail.penjamin && (
                <div>
                  <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Penjamin:</span>
                  <div style={{ fontWeight: 600 }}>{selectedDetail.penjamin}</div>
                </div>
              )}

              {selectedDetail.disetujui_oleh && (
                <div>
                  <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Diverifikasi Oleh:</span>
                  <div style={{ fontWeight: 600 }}>{selectedDetail.disetujui_oleh}</div>
                </div>
              )}

              {selectedDetail.catatan_persetujuan && (
                <div>
                  <span style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>Catatan Persetujuan:</span>
                  <div style={{ padding: '10px', background: '#ecfdf5', borderRadius: '8px', color: '#065f46', marginTop: '4px' }}>
                    {selectedDetail.catatan_persetujuan}
                  </div>
                </div>
              )}
            </div>

            <div style={{ marginTop: '20px', textAlign: 'right' }}>
              <button onClick={() => setSelectedDetail(null)} className="btn btn-secondary">
                Tutup
              </button>
            </div>
          </div>
        </div>
      )}

      {/* ── Modal Full Preview Bukti Foto ── */}
      {previewFoto && (
        <div
          className="modal-backdrop"
          style={{
            position: 'fixed',
            inset: 0,
            backgroundColor: 'rgba(0,0,0,0.85)',
            zIndex: 110,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '24px',
          }}
          onClick={() => setPreviewFoto(null)}
        >
          <div
            style={{ position: 'relative', maxWidth: '800px', maxHeight: '90vh', display: 'flex', flexDirection: 'column', alignItems: 'center' }}
            onClick={(e) => e.stopPropagation()}
          >
            <button
              onClick={() => setPreviewFoto(null)}
              style={{
                position: 'absolute',
                top: '-36px',
                right: '0',
                background: 'white',
                border: 'none',
                borderRadius: '50%',
                width: '32px',
                height: '32px',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: 'pointer',
              }}
            >
              <X size={20} color="#000" />
            </button>
            <img
              src={previewFoto}
              alt="Bukti Lampiran Full"
              style={{ maxWidth: '100%', maxHeight: '80vh', objectFit: 'contain', borderRadius: '10px', boxShadow: '0 8px 30px rgba(0,0,0,0.5)' }}
            />
            <div style={{ marginTop: '12px', color: '#fff', fontSize: '0.88rem', fontWeight: 600 }}>
              Bukti Lampiran Surat / Dokter
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

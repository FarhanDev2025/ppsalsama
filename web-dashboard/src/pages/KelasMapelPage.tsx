import React, { useState, useEffect, useCallback } from 'react';
import {
  BookOpen,
  Layers,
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
} from 'lucide-react';
import { api } from '../services/api';
import type { Kelas, MataPelajaran, Jenjang, ApiResponse } from '../types';

export const KelasMapelPage: React.FC = () => {
  const [activeSubTab, setActiveSubTab] = useState<'kelas' | 'jenjang' | 'mapel'>('kelas');

  // Jenjang state
  const [jenjangList, setJenjangList] = useState<Jenjang[]>([]);
  const [loadingJenjang, setLoadingJenjang] = useState(true);
  const [searchJenjang, setSearchJenjang] = useState('');
  const [showJenjangModal, setShowJenjangModal] = useState(false);
  const [isEditingJenjang, setIsEditingJenjang] = useState(false);
  const [editingJenjangId, setEditingJenjangId] = useState<number | null>(null);
  const [jenjangFormData, setJenjangFormData] = useState({
    kode: '',
    nama: '',
    urutan: 1,
    keterangan: '',
  });

  // Kelas state
  const [kelasList, setKelasList] = useState<Kelas[]>([]);
  const [loadingKelas, setLoadingKelas] = useState(true);
  const [searchKelas, setSearchKelas] = useState('');

  // Mapel state
  const [mapelList, setMapelList] = useState<MataPelajaran[]>([]);
  const [loadingMapel, setLoadingMapel] = useState(true);
  const [searchMapel, setSearchMapel] = useState('');

  // Modals for Kelas
  const [showKelasModal, setShowKelasModal] = useState(false);
  const [isEditingKelas, setIsEditingKelas] = useState(false);
  const [editingKelasId, setEditingKelasId] = useState<number | null>(null);
  const [kelasFormData, setKelasFormData] = useState<{
    nama_kelas: string;
    jenjang_id: string | number;
    tingkat: string;
    kapasitas: number;
    ruangan: string;
  }>({
    nama_kelas: '',
    jenjang_id: '',
    tingkat: 'VII',
    kapasitas: 30,
    ruangan: 'Gedung A Ruang 101',
  });

  // Modals for Mapel
  const [showMapelModal, setShowMapelModal] = useState(false);
  const [isEditingMapel, setIsEditingMapel] = useState(false);
  const [editingMapelId, setEditingMapelId] = useState<number | null>(null);
  const [mapelFormData, setMapelFormData] = useState({
    kode: '',
    nama: '',
    deskripsi: '',
  });

  // Delete modal state
  const [deleteType, setDeleteType] = useState<'kelas' | 'jenjang' | 'mapel'>('kelas');
  const [deleteId, setDeleteId] = useState<number | null>(null);
  const [deleteName, setDeleteName] = useState<string>('');
  const [showDeleteModal, setShowDeleteModal] = useState(false);

  // Toast feedback
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const fetchJenjang = useCallback(async () => {
    setLoadingJenjang(true);
    try {
      let url = `/jenjang/?per_page=50`;
      if (searchJenjang) url += `&search=${encodeURIComponent(searchJenjang)}`;
      const res = await api.get<ApiResponse<Jenjang[]>>(url);
      if (res && res.data) {
        setJenjangList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data jenjang:', err);
    } finally {
      setLoadingJenjang(false);
    }
  }, [searchJenjang]);

  const fetchKelas = useCallback(async () => {
    setLoadingKelas(true);
    try {
      let url = `/kelas/?per_page=50`;
      if (searchKelas) url += `&search=${encodeURIComponent(searchKelas)}`;
      const res = await api.get<ApiResponse<Kelas[]>>(url);
      if (res && res.data) {
        setKelasList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data kelas:', err);
    } finally {
      setLoadingKelas(false);
    }
  }, [searchKelas]);

  const fetchMapel = useCallback(async () => {
    setLoadingMapel(true);
    try {
      let url = `/mata-pelajaran/?per_page=50`;
      if (searchMapel) url += `&search=${encodeURIComponent(searchMapel)}`;
      const res = await api.get<ApiResponse<MataPelajaran[]>>(url);
      if (res && res.data) {
        setMapelList(res.data);
      }
    } catch (err: any) {
      console.error('Gagal mengambil data mapel:', err);
    } finally {
      setLoadingMapel(false);
    }
  }, [searchMapel]);

  useEffect(() => {
    fetchJenjang();
    fetchKelas();
    fetchMapel();
  }, [fetchJenjang, fetchKelas, fetchMapel]);

  // Handlers for Jenjang
  const handleOpenCreateJenjang = () => {
    setIsEditingJenjang(false);
    setEditingJenjangId(null);
    setJenjangFormData({
      kode: '',
      nama: '',
      urutan: jenjangList.length + 1,
      keterangan: '',
    });
    setShowJenjangModal(true);
  };

  const handleOpenEditJenjang = (j: Jenjang) => {
    setIsEditingJenjang(true);
    setEditingJenjangId(j.id);
    setJenjangFormData({
      kode: j.kode,
      nama: j.nama,
      urutan: j.urutan || 1,
      keterangan: j.keterangan || '',
    });
    setShowJenjangModal(true);
  };

  const handleSaveJenjang = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!jenjangFormData.kode || !jenjangFormData.nama) {
      showToast('error', 'Harap isi kode dan nama jenjang pendidikan.');
      return;
    }

    try {
      const payload = {
        kode: jenjangFormData.kode.toUpperCase().trim(),
        nama: jenjangFormData.nama.trim(),
        urutan: Number(jenjangFormData.urutan) || 1,
        keterangan: jenjangFormData.keterangan || undefined,
      };

      if (isEditingJenjang && editingJenjangId) {
        await api.put(`/jenjang/${editingJenjangId}`, payload);
        showToast('success', `Jenjang ${jenjangFormData.nama} berhasil diperbarui.`);
      } else {
        await api.post('/jenjang/', payload);
        showToast('success', `Jenjang ${jenjangFormData.nama} berhasil ditambahkan.`);
      }
      setShowJenjangModal(false);
      fetchJenjang();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan data jenjang.');
    }
  };

  // Handlers for Kelas
  const handleOpenCreateKelas = () => {
    setIsEditingKelas(false);
    setEditingKelasId(null);
    setKelasFormData({
      nama_kelas: '',
      jenjang_id: jenjangList.length > 0 ? jenjangList[0].id : '',
      tingkat: 'VII',
      kapasitas: 32,
      ruangan: 'Gedung Umar Lantai 1',
    });
    setShowKelasModal(true);
  };

  const handleOpenEditKelas = (k: Kelas) => {
    setIsEditingKelas(true);
    setEditingKelasId(k.id);
    setKelasFormData({
      nama_kelas: k.nama_kelas,
      jenjang_id: k.jenjang_id || (jenjangList.length > 0 ? jenjangList[0].id : ''),
      tingkat: k.tingkat || 'VII',
      kapasitas: k.kapasitas || 30,
      ruangan: k.ruangan || '',
    });
    setShowKelasModal(true);
  };

  const handleSaveKelas = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!kelasFormData.nama_kelas) {
      showToast('error', 'Harap isi nama kelas / rombel.');
      return;
    }

    try {
      const payload: any = {
        nama_kelas: kelasFormData.nama_kelas,
        tingkat: kelasFormData.tingkat,
        kapasitas: kelasFormData.kapasitas,
        ruangan: kelasFormData.ruangan || undefined,
      };
      if (kelasFormData.jenjang_id) {
        payload.jenjang_id = Number(kelasFormData.jenjang_id);
      }

      if (isEditingKelas && editingKelasId) {
        await api.put(`/kelas/${editingKelasId}`, payload);
        showToast('success', `Rombel ${kelasFormData.nama_kelas} berhasil diperbarui.`);
      } else {
        await api.post('/kelas/', payload);
        showToast('success', `Rombel ${kelasFormData.nama_kelas} berhasil ditambahkan.`);
      }
      setShowKelasModal(false);
      fetchKelas();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan data kelas.');
    }
  };

  // Handlers for Mapel
  const handleOpenCreateMapel = () => {
    setIsEditingMapel(false);
    setEditingMapelId(null);
    setMapelFormData({
      kode: `MP-${String(mapelList.length + 101).slice(1)}`,
      nama: '',
      deskripsi: 'Kurikulum Diniyah Pesantren',
    });
    setShowMapelModal(true);
  };

  const handleOpenEditMapel = (m: MataPelajaran) => {
    setIsEditingMapel(true);
    setEditingMapelId(m.id);
    setMapelFormData({
      kode: m.kode,
      nama: m.nama,
      deskripsi: m.deskripsi || '',
    });
    setShowMapelModal(true);
  };

  const handleSaveMapel = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!mapelFormData.kode || !mapelFormData.nama) {
      showToast('error', 'Harap isi kode dan nama mata pelajaran.');
      return;
    }

    try {
      const payload = {
        kode: mapelFormData.kode,
        nama: mapelFormData.nama,
        deskripsi: mapelFormData.deskripsi || undefined,
      };

      if (isEditingMapel && editingMapelId) {
        await api.put(`/mata-pelajaran/${editingMapelId}`, payload);
        showToast('success', `Mata pelajaran ${mapelFormData.nama} berhasil diperbarui.`);
      } else {
        await api.post('/mata-pelajaran/', payload);
        showToast('success', `Mata pelajaran ${mapelFormData.nama} berhasil ditambahkan.`);
      }
      setShowMapelModal(false);
      fetchMapel();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyimpan data mata pelajaran.');
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteId) return;
    try {
      if (deleteType === 'kelas') {
        await api.delete(`/kelas/${deleteId}`);
        showToast('success', `Kelas ${deleteName} berhasil dihapus.`);
        fetchKelas();
      } else if (deleteType === 'jenjang') {
        await api.delete(`/jenjang/${deleteId}`);
        showToast('success', `Jenjang ${deleteName} berhasil dihapus.`);
        fetchJenjang();
      } else {
        await api.delete(`/mata-pelajaran/${deleteId}`);
        showToast('success', `Mata pelajaran ${deleteName} berhasil dihapus.`);
        fetchMapel();
      }
      setShowDeleteModal(false);
      setDeleteId(null);
    } catch (err: any) {
      showToast('error', err.message || `Gagal menghapus data ${deleteType}.`);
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

      {/* Top Header Card with Sub-Tab Switcher */}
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
              <BookOpen size={20} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Struktur Kelas & Kurikulum Pembelajaran
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            Pengelolaan rombel kelas, alokasi kapasitas ruangan, dan daftar mata pelajaran diniyah/formal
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
            onClick={() => setActiveSubTab('kelas')}
            style={{
              padding: '8px 20px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.86rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: activeSubTab === 'kelas' ? 'var(--emerald-700)' : 'transparent',
              color: activeSubTab === 'kelas' ? '#ffffff' : 'var(--text-secondary)',
              transition: 'all var(--transition-fast)',
            }}
          >
            Rombel Kelas ({kelasList.length})
          </button>
          <button
            onClick={() => setActiveSubTab('jenjang')}
            style={{
              padding: '8px 20px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.86rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: activeSubTab === 'jenjang' ? 'var(--emerald-700)' : 'transparent',
              color: activeSubTab === 'jenjang' ? '#ffffff' : 'var(--text-secondary)',
              transition: 'all var(--transition-fast)',
            }}
          >
            Jenjang / Tingkatan ({jenjangList.length})
          </button>
          <button
            onClick={() => setActiveSubTab('mapel')}
            style={{
              padding: '8px 20px',
              borderRadius: 'var(--radius-full)',
              border: 'none',
              fontSize: '0.86rem',
              fontWeight: 700,
              cursor: 'pointer',
              backgroundColor: activeSubTab === 'mapel' ? 'var(--emerald-700)' : 'transparent',
              color: activeSubTab === 'mapel' ? '#ffffff' : 'var(--text-secondary)',
              transition: 'all var(--transition-fast)',
            }}
          >
            Mata Pelajaran ({mapelList.length})
          </button>
        </div>
      </div>

      {/* VIEW: TAB ROMBEL KELAS */}
      {activeSubTab === 'kelas' && (
        <>
          {/* Action & Search */}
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
                maxWidth: '360px',
              }}
            >
              <Search size={16} color="var(--text-muted)" />
              <input
                type="text"
                placeholder="Cari nama rombel kelas..."
                value={searchKelas}
                onChange={(e) => setSearchKelas(e.target.value)}
                style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
              />
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <button onClick={fetchKelas} className="btn btn-secondary btn-sm" title="Muat Ulang">
                <RefreshCw size={15} />
              </button>
              <button onClick={handleOpenCreateKelas} className="btn btn-primary">
                <Plus size={18} />
                <span>Tambah Rombel Kelas</span>
              </button>
            </div>
          </div>

          {/* Table Kelas */}
          <div className="card" style={{ overflow: 'hidden' }}>
            <div className="table-responsive">
              <table className="data-table">
                <thead>
                  <tr>
                    <th style={{ width: '48px' }}>#</th>
                    <th>Nama Rombel Kelas</th>
                    <th>Jenjang Pendidikan</th>
                    <th>Tingkat</th>
                    <th>Kapasitas Santri</th>
                    <th>Alokasi Ruangan</th>
                    <th>Santri Terdaftar</th>
                    <th>Status</th>
                    <th style={{ textAlign: 'center' }}>Aksi</th>
                  </tr>
                </thead>
                <tbody>
                  {loadingKelas ? (
                    <tr>
                      <td colSpan={9} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                          <RefreshCw size={18} className="animate-spin" />
                          <span>Memuat rombel kelas...</span>
                        </div>
                      </td>
                    </tr>
                  ) : kelasList.length === 0 ? (
                    <tr>
                      <td colSpan={9} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                        Belum ada data rombel kelas
                      </td>
                    </tr>
                  ) : (
                    kelasList.map((k, idx) => (
                      <tr key={k.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                        <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                        <td style={{ fontWeight: 800, color: 'var(--text-main)', fontSize: '0.94rem' }}>
                          {k.nama_kelas}
                        </td>
                        <td>
                          <span className="badge badge-gold" style={{ fontWeight: 700 }}>
                            {k.jenjang_nama || k.jenjang_kode || 'Belum Diatur'}
                          </span>
                        </td>
                        <td>
                          <span className="badge badge-emerald">{k.tingkat || 'Umum'}</span>
                        </td>
                        <td style={{ fontWeight: 600, color: 'var(--text-secondary)' }}>
                          {k.kapasitas || 30} Kursi
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.84rem' }}>
                            <DoorOpen size={14} color="var(--gold-600)" />
                            <span>{k.ruangan || 'Belum Ditentukan'}</span>
                          </div>
                        </td>
                        <td style={{ fontWeight: 700, color: 'var(--emerald-800)' }}>
                          {k.jumlah_santri || 0} Santri
                        </td>
                        <td>
                          <span className={`badge ${k.is_active ? 'badge-emerald' : 'badge-gold'}`}>
                            {k.is_active ? 'Aktif' : 'Nonaktif'}
                          </span>
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                            <button
                              onClick={() => handleOpenEditKelas(k)}
                              className="btn btn-secondary btn-sm"
                              title="Edit Kelas"
                            >
                              <Edit2 size={14} />
                            </button>
                            <button
                              onClick={() => {
                                setDeleteType('kelas');
                                setDeleteId(k.id);
                                setDeleteName(k.nama_kelas);
                                setShowDeleteModal(true);
                              }}
                              className="btn btn-secondary btn-sm"
                              style={{ color: '#dc2626' }}
                              title="Hapus Kelas"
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
        </>
      )}

      {/* VIEW: TAB JENJANG PENDIDIKAN */}
      {activeSubTab === 'jenjang' && (
        <>
          {/* Action & Search */}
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
                maxWidth: '360px',
              }}
            >
              <Search size={16} color="var(--text-muted)" />
              <input
                type="text"
                placeholder="Cari kode atau nama jenjang..."
                value={searchJenjang}
                onChange={(e) => setSearchJenjang(e.target.value)}
                style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
              />
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <button onClick={fetchJenjang} className="btn btn-secondary btn-sm" title="Muat Ulang">
                <RefreshCw size={15} />
              </button>
              <button onClick={handleOpenCreateJenjang} className="btn btn-primary">
                <Plus size={18} />
                <span>Tambah Jenjang Pendidikan</span>
              </button>
            </div>
          </div>

          {/* Table Jenjang */}
          <div className="card" style={{ overflow: 'hidden' }}>
            <div className="table-responsive">
              <table className="data-table">
                <thead>
                  <tr>
                    <th style={{ width: '48px' }}>#</th>
                    <th>Kode Jenjang</th>
                    <th>Nama Jenjang Pendidikan</th>
                    <th>Urutan</th>
                    <th>Rombel Terkait</th>
                    <th>Santri Terdaftar</th>
                    <th>Dewan Guru</th>
                    <th>Keterangan</th>
                    <th>Status</th>
                    <th style={{ textAlign: 'center' }}>Aksi</th>
                  </tr>
                </thead>
                <tbody>
                  {loadingJenjang ? (
                    <tr>
                      <td colSpan={10} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                          <RefreshCw size={18} className="animate-spin" />
                          <span>Memuat jenjang pendidikan...</span>
                        </div>
                      </td>
                    </tr>
                  ) : jenjangList.length === 0 ? (
                    <tr>
                      <td colSpan={10} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                        Belum ada data jenjang pendidikan. Silakan tambahkan (contoh: SMK, MA, MTs).
                      </td>
                    </tr>
                  ) : (
                    jenjangList.map((j, idx) => (
                      <tr key={j.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                        <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                        <td>
                          <span
                            className="badge badge-gold"
                            style={{ fontWeight: 800, fontSize: '0.84rem', letterSpacing: '0.5px' }}
                          >
                            {j.kode}
                          </span>
                        </td>
                        <td style={{ fontWeight: 800, color: 'var(--text-main)', fontSize: '0.94rem' }}>
                          {j.nama}
                        </td>
                        <td style={{ fontWeight: 600, color: 'var(--text-secondary)' }}>
                          Ke-{j.urutan || idx + 1}
                        </td>
                        <td style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>
                          {j.jumlah_kelas ?? '-'} Kelas
                        </td>
                        <td style={{ fontWeight: 700, color: 'var(--emerald-800)' }}>
                          {j.jumlah_santri ?? '-'} Santri
                        </td>
                        <td style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>
                          {j.jumlah_guru ?? '-'} Guru
                        </td>
                        <td style={{ color: 'var(--text-secondary)', fontSize: '0.84rem' }}>
                          {j.keterangan || '-'}
                        </td>
                        <td>
                          <span className={`badge ${j.is_active ? 'badge-emerald' : 'badge-gold'}`}>
                            {j.is_active ? 'Aktif' : 'Nonaktif'}
                          </span>
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                            <button
                              onClick={() => handleOpenEditJenjang(j)}
                              className="btn btn-secondary btn-sm"
                              title="Edit Jenjang"
                            >
                              <Edit2 size={14} />
                            </button>
                            <button
                              onClick={() => {
                                setDeleteType('jenjang');
                                setDeleteId(j.id);
                                setDeleteName(j.nama);
                                setShowDeleteModal(true);
                              }}
                              className="btn btn-secondary btn-sm"
                              style={{ color: '#dc2626' }}
                              title="Hapus Jenjang"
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
        </>
      )}

      {/* VIEW: TAB MATA PELAJARAN */}
      {activeSubTab === 'mapel' && (
        <>
          {/* Action & Search */}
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
                maxWidth: '360px',
              }}
            >
              <Search size={16} color="var(--text-muted)" />
              <input
                type="text"
                placeholder="Cari kode atau nama mapel..."
                value={searchMapel}
                onChange={(e) => setSearchMapel(e.target.value)}
                style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
              />
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <button onClick={fetchMapel} className="btn btn-secondary btn-sm" title="Muat Ulang">
                <RefreshCw size={15} />
              </button>
              <button onClick={handleOpenCreateMapel} className="btn btn-primary">
                <Plus size={18} />
                <span>Tambah Mata Pelajaran</span>
              </button>
            </div>
          </div>

          {/* Table Mapel */}
          <div className="card" style={{ overflow: 'hidden' }}>
            <div className="table-responsive">
              <table className="data-table">
                <thead>
                  <tr>
                    <th style={{ width: '48px' }}>#</th>
                    <th>Kode Mapel</th>
                    <th>Nama Mata Pelajaran</th>
                    <th>Deskripsi / Silabus</th>
                    <th>Status</th>
                    <th style={{ textAlign: 'center' }}>Aksi</th>
                  </tr>
                </thead>
                <tbody>
                  {loadingMapel ? (
                    <tr>
                      <td colSpan={6} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                          <RefreshCw size={18} className="animate-spin" />
                          <span>Memuat mata pelajaran...</span>
                        </div>
                      </td>
                    </tr>
                  ) : mapelList.length === 0 ? (
                    <tr>
                      <td colSpan={6} style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
                        Belum ada data
                      </td>
                    </tr>
                  ) : (
                    mapelList.map((m, idx) => (
                      <tr key={m.id} style={{ backgroundColor: idx % 2 === 0 ? '#ffffff' : 'var(--bg-app)' }}>
                        <td style={{ color: 'var(--text-muted)', fontWeight: 600 }}>{idx + 1}</td>
                        <td>
                          <span
                            style={{
                              fontFamily: 'monospace',
                              fontWeight: 800,
                              backgroundColor: 'var(--emerald-50)',
                              color: 'var(--emerald-800)',
                              padding: '4px 8px',
                              borderRadius: '4px',
                              border: '1px solid var(--emerald-200)',
                            }}
                          >
                            {m.kode}
                          </span>
                        </td>
                        <td style={{ fontWeight: 700, color: 'var(--text-main)', fontSize: '0.94rem' }}>
                          {m.nama}
                        </td>
                        <td style={{ color: 'var(--text-secondary)', fontSize: '0.84rem' }}>
                          {m.deskripsi || '-'}
                        </td>
                        <td>
                          <span className={`badge ${m.is_active ? 'badge-emerald' : 'badge-gold'}`}>
                            {m.is_active ? 'Aktif' : 'Nonaktif'}
                          </span>
                        </td>
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}>
                            <button
                              onClick={() => handleOpenEditMapel(m)}
                              className="btn btn-secondary btn-sm"
                              title="Edit Mapel"
                            >
                              <Edit2 size={14} />
                            </button>
                            <button
                              onClick={() => {
                                setDeleteType('mapel');
                                setDeleteId(m.id);
                                setDeleteName(m.nama);
                                setShowDeleteModal(true);
                              }}
                              className="btn btn-secondary btn-sm"
                              style={{ color: '#dc2626' }}
                              title="Hapus Mapel"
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
        </>
      )}

      {/* Modal Form: Kelas */}
      {showKelasModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Layers size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditingKelas ? 'Perbarui Rombel Kelas' : 'Tambah Rombel Kelas Baru'}
                </h3>
              </div>
              <button
                onClick={() => setShowKelasModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveKelas}>
              <div className="modal-body">
                <div className="form-group">
                  <label className="form-label">Nama Rombel Kelas *</label>
                  <input
                    type="text"
                    className="form-input"
                    value={kelasFormData.nama_kelas}
                    onChange={(e) => setKelasFormData({ ...kelasFormData, nama_kelas: e.target.value })}
                    placeholder="Contoh: VII-A, VIII Tahfidz, X IPA"
                    required
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">Jenjang Pendidikan * (SMK, MA, SMA, MTs, dll)</label>
                  <select
                    className="form-select"
                    value={kelasFormData.jenjang_id}
                    onChange={(e) => setKelasFormData({ ...kelasFormData, jenjang_id: e.target.value })}
                  >
                    <option value="">-- Pilih Jenjang Pendidikan --</option>
                    {jenjangList.map((j) => (
                      <option key={j.id} value={j.id}>
                        [{j.kode}] {j.nama}
                      </option>
                    ))}
                  </select>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Tingkat Pendidikan</label>
                    <select
                      className="form-select"
                      value={kelasFormData.tingkat}
                      onChange={(e) => setKelasFormData({ ...kelasFormData, tingkat: e.target.value })}
                    >
                      <option value="VII">Kelas VII (Tsanawiyah)</option>
                      <option value="VIII">Kelas VIII (Tsanawiyah)</option>
                      <option value="IX">Kelas IX (Tsanawiyah)</option>
                      <option value="X">Kelas X (Aliyah)</option>
                      <option value="XI">Kelas XI (Aliyah)</option>
                      <option value="XII">Kelas XII (Aliyah)</option>
                      <option value="Tahfidz">Program Khusus Tahfidz</option>
                      <option value="I'dad">I'dad Lughowi</option>
                    </select>
                  </div>

                  <div className="form-group">
                    <label className="form-label">Kapasitas Kursi Santri</label>
                    <input
                      type="number"
                      min={1}
                      max={60}
                      className="form-input"
                      value={kelasFormData.kapasitas}
                      onChange={(e) => setKelasFormData({ ...kelasFormData, kapasitas: parseInt(e.target.value) || 30 })}
                    />
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Alokasi Ruangan Gedung</label>
                  <input
                    type="text"
                    className="form-input"
                    value={kelasFormData.ruangan}
                    onChange={(e) => setKelasFormData({ ...kelasFormData, ruangan: e.target.value })}
                    placeholder="Contoh: Gedung Umar Lantai 1 Ruang 101"
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowKelasModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEditingKelas ? 'Simpan Perubahan' : 'Tambah Rombel'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Form: Jenjang Pendidikan */}
      {showJenjangModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <GraduationCap size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditingJenjang ? 'Perbarui Jenjang Pendidikan' : 'Tambah Jenjang Pendidikan Baru'}
                </h3>
              </div>
              <button
                onClick={() => setShowJenjangModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveJenjang}>
              <div className="modal-body">
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 2fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Kode Jenjang *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={jenjangFormData.kode}
                      onChange={(e) => setJenjangFormData({ ...jenjangFormData, kode: e.target.value.toUpperCase() })}
                      placeholder="Contoh: SMK, MA, MTs"
                      required
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Nama Lengkap Jenjang *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={jenjangFormData.nama}
                      onChange={(e) => setJenjangFormData({ ...jenjangFormData, nama: e.target.value })}
                      placeholder="Contoh: Sekolah Menengah Kejuruan (SMK)"
                      required
                    />
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Urutan Tingkatan (Hierarki)</label>
                  <input
                    type="number"
                    min={1}
                    className="form-input"
                    value={jenjangFormData.urutan}
                    onChange={(e) => setJenjangFormData({ ...jenjangFormData, urutan: parseInt(e.target.value) || 1 })}
                    placeholder="1, 2, 3..."
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">Keterangan / Catatan</label>
                  <textarea
                    className="form-textarea"
                    rows={3}
                    value={jenjangFormData.keterangan}
                    onChange={(e) => setJenjangFormData({ ...jenjangFormData, keterangan: e.target.value })}
                    placeholder="Keterangan kurikulum atau fokus kejuruan/keagamaan"
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowJenjangModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEditingJenjang ? 'Simpan Perubahan' : 'Tambah Jenjang'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Form: Mapel */}
      {showMapelModal && (
        <div className="modal-overlay">
          <div className="modal-container">
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <BookOpen size={20} color="var(--gold-400)" />
                <h3 style={{ fontSize: '1.15rem', fontWeight: 800 }}>
                  {isEditingMapel ? 'Perbarui Mata Pelajaran' : 'Tambah Mata Pelajaran Baru'}
                </h3>
              </div>
              <button
                onClick={() => setShowMapelModal(false)}
                style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveMapel}>
              <div className="modal-body">
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 2fr', gap: '16px' }}>
                  <div className="form-group">
                    <label className="form-label">Kode Mapel *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={mapelFormData.kode}
                      onChange={(e) => setMapelFormData({ ...mapelFormData, kode: e.target.value })}
                      placeholder="TFZ-01"
                      required
                    />
                  </div>

                  <div className="form-group">
                    <label className="form-label">Nama Mata Pelajaran *</label>
                    <input
                      type="text"
                      className="form-input"
                      value={mapelFormData.nama}
                      onChange={(e) => setMapelFormData({ ...mapelFormData, nama: e.target.value })}
                      placeholder="Contoh: Tahfidz Al-Qur'an & Tajwid"
                      required
                    />
                  </div>
                </div>

                <div className="form-group">
                  <label className="form-label">Deskripsi / Silabus Pembelajaran</label>
                  <textarea
                    className="form-textarea"
                    rows={3}
                    value={mapelFormData.deskripsi}
                    onChange={(e) => setMapelFormData({ ...mapelFormData, deskripsi: e.target.value })}
                    placeholder="Materi pokok, kitab rujukan (misal: Matan Al-Jazariyyah, Fathul Qorib), dll."
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button type="button" onClick={() => setShowMapelModal(false)} className="btn btn-secondary">
                  Batal
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEditingMapel ? 'Simpan Perubahan' : 'Tambah Mapel'}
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
                Hapus {deleteType === 'kelas' ? 'Rombel Kelas' : 'Mata Pelajaran'}?
              </h4>
              <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', lineHeight: 1.5, marginBottom: '20px' }}>
                Anda yakin ingin menghapus <strong>{deleteName}</strong>? Jadwal dan santri terkait entitas ini akan terpengaruh.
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

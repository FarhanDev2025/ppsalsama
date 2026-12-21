import React, { useState, useEffect, useMemo, useCallback } from 'react';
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
  FileDown,
  FileText,
  RefreshCw,
  Filter,
  RotateCcw,
  ArrowUpDown,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';
import type { ApiResponse } from '../types';

export interface NilaiItem {
  id: number;
  santri_id: number;
  santri_nama: string;
  nama_siswa?: string;
  santri_nis: string;
  kelas_id?: number;
  kelas_nama?: string;
  mapel_id?: number;
  mata_pelajaran_id?: number;
  mapel_nama?: string;
  mata_pelajaran_nama?: string;
  mata_pelajaran?: string;
  guru_id?: number;
  guru_nama?: string;
  nama_guru?: string;
  kategori_nilai: string;
  semester?: string;
  semester_key?: string;
  tahun_ajaran?: string;
  skor_nilai: number;
  nilai_angka?: number;
  nilai_huruf?: string;
  nilai_display?: string;
  keterangan?: string;
  tanggal: string;
  created_at?: string;
}

interface AcademicGradesSummary {
  total: number;
  total_catatan: number;
  total_santri: number;
  rata_rata: number;
  tertinggi: number;
  terendah: number;
  predikat_a?: number;
  predikat_b?: number;
  predikat_c?: number;
  predikat_d?: number;
}

interface AcademicGradesMetadata {
  kelas: string;
  kelas_nama: string;
  semester: string;
  semester_label: string;
  tahun_ajaran: string;
  tahun_ajaran_label: string;
  mata_pelajaran: string;
  mata_pelajaran_nama: string;
  kategori_nilai: string;
  kategori_label: string;
  tanggal_cetak: string;
}

interface AcademicGradesApiResponse {
  success: boolean;
  metadata?: AcademicGradesMetadata;
  summary?: AcademicGradesSummary;
  columns?: string[];
  data: NilaiItem[];
  filters?: {
    kelas_options?: Array<{ id: number; nama_kelas: string }>;
    mata_pelajaran_options?: Array<{ id: number; kode?: string; nama: string }>;
    semester_options?: Array<{ value: string; label: string }>;
    tahun_ajaran_options?: string[];
  };
}

type SortKey = 'santri_nama' | 'kelas_nama' | 'guru_nama' | 'mapel_nama' | 'semester' | 'tahun_ajaran' | 'skor_nilai' | 'tanggal';

const KATEGORI_OPTIONS = [
  'Nilai Mingguan',
  'Nilai Bulanan',
  'Nilai Tahunan',
  'Nilai Ujian Semester 1',
  'Nilai Ujian Semester 2',
];

const getDefaultSemesterAndAcademicYear = (isoDate?: string) => {
  const d = isoDate ? new Date(`${isoDate}T00:00:00`) : new Date();
  const validDate = Number.isNaN(d.getTime()) ? new Date() : d;
  const m = validDate.getMonth() + 1;
  const y = validDate.getFullYear();
  if (m >= 7) {
    return { semester: 'Ganjil', tahun_ajaran: `${y}/${y + 1}` };
  }
  return { semester: 'Genap', tahun_ajaran: `${y - 1}/${y}` };
};

export const PrestasiPoinPage: React.FC = () => {
  const { user } = useAuth();
  const userRole = (user?.role || '').toLowerCase();
  const isAdmin = userRole === 'admin';
  const isGuru = userRole === 'guru' || userRole === 'dewan_guru';
  const isSantri = userRole === 'santri' || userRole === 'santri_putra' || userRole === 'santri_putri';
  const isWali = userRole === 'wali' || userRole === 'wali_santri';
  // Eksklusif Guru Pengampu (Admin bersifat Read-Only untuk nilai)
  const canInputNilai = isGuru;

  const [items, setItems] = useState<NilaiItem[]>([]);
  const [reportMeta, setReportMeta] = useState<AcademicGradesMetadata | null>(null);
  const [serverSummary, setServerSummary] = useState<AcademicGradesSummary | null>(null);
  const [loading, setLoading] = useState(true);
  const [exporting, setExporting] = useState(false);

  // Filter Parameter Laporan
  const [search, setSearch] = useState('');
  const [filterKategori, setFilterKategori] = useState<string>('all');
  const [filterKelas, setFilterKelas] = useState<string>('all');
  const [filterSemester, setFilterSemester] = useState<string>('all');
  const [filterTahunAjaran, setFilterTahunAjaran] = useState<string>('all');
  const [filterMapel, setFilterMapel] = useState<string>('all');
  const [filterGuru, setFilterGuru] = useState<string>('all');

  // Table Sorting
  const [sortKey, setSortKey] = useState<SortKey>('tanggal');
  const [sortDir, setSortDir] = useState<'asc' | 'desc'>('desc');

  // Dropdown options
  const [santriList, setSantriList] = useState<any[]>([]);
  const [kelasList, setKelasList] = useState<any[]>([]);
  const [mapelList, setMapelList] = useState<any[]>([]);
  const [guruList, setGuruList] = useState<any[]>([]);
  const [tahunAjaranOptions, setTahunAjaranOptions] = useState<string[]>(() => {
    const nowY = new Date().getFullYear();
    return [
      `${nowY + 1}/${nowY + 2}`,
      `${nowY}/${nowY + 1}`,
      `${nowY - 1}/${nowY}`,
      `${nowY - 2}/${nowY - 1}`,
    ];
  });

  // Modal form states
  const [showModal, setShowModal] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [formData, setFormData] = useState(() => {
    const todayStr = new Date().toISOString().split('T')[0];
    const defaults = getDefaultSemesterAndAcademicYear(todayStr);
    return {
      santri_id: '',
      kelas_id: '',
      mapel_id: '',
      guru_id: '',
      kategori_nilai: 'Nilai Mingguan',
      semester: defaults.semester,
      tahun_ajaran: defaults.tahun_ajaran,
      skor_nilai: '85',
      keterangan: '',
      tanggal: todayStr,
    };
  });

  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const buildFilterQueryString = useCallback(
    (extra?: Record<string, string>) => {
      const params = new URLSearchParams();
      if (filterKelas !== 'all') params.set('kelas', filterKelas);
      if (filterSemester !== 'all') params.set('semester', filterSemester);
      if (filterTahunAjaran !== 'all') params.set('tahun_ajaran', filterTahunAjaran);
      if (filterMapel !== 'all') params.set('mata_pelajaran', filterMapel);
      if (filterGuru !== 'all') params.set('guru_id', filterGuru);
      if (filterKategori !== 'all') params.set('kategori_nilai', filterKategori);
      if (extra) {
        Object.entries(extra).forEach(([k, v]) => params.set(k, v));
      }
      return params.toString();
    },
    [filterKelas, filterSemester, filterTahunAjaran, filterMapel, filterGuru, filterKategori]
  );

  const fetchNilai = useCallback(async () => {
    setLoading(true);
    try {
      const qs = buildFilterQueryString();
      const url = qs ? `/academic/grades?${qs}` : '/academic/grades';
      const res = await api.get<AcademicGradesApiResponse>(url);
      setItems(res?.data || []);
      setReportMeta(res?.metadata || null);
      setServerSummary(res?.summary || null);

      if (res?.filters?.kelas_options && res.filters.kelas_options.length > 0) {
        setKelasList((prev) => (prev.length > 0 ? prev : res.filters!.kelas_options!));
      }
      if (res?.filters?.mata_pelajaran_options && res.filters.mata_pelajaran_options.length > 0) {
        setMapelList((prev) => (prev.length > 0 ? prev : res.filters!.mata_pelajaran_options!));
      }
      if (res?.filters?.tahun_ajaran_options && res.filters.tahun_ajaran_options.length > 0) {
        setTahunAjaranOptions(res.filters.tahun_ajaran_options);
      }
    } catch (err: any) {
      console.error('Error fetching academic grades:', err);
      setItems([]);
      showToast('error', err?.message || 'Gagal memuat laporan nilai akademik.');
    } finally {
      setLoading(false);
    }
  }, [buildFilterQueryString]);

  const fetchDropdowns = useCallback(async () => {
    try {
      const [resKelas, resMapel, resSantri, resGuru] = await Promise.all([
        api.get<ApiResponse<any[]>>('/kelas/?per_page=100').catch(() => ({ data: [] })),
        api.get<ApiResponse<any[]>>('/mata-pelajaran/?per_page=100').catch(() => ({ data: [] })),
        canInputNilai
          ? api.get<ApiResponse<any[]>>('/santri/?per_page=200').catch(() => ({ data: [] }))
          : Promise.resolve({ data: [] }),
        api.get<ApiResponse<any[]>>('/guru/?per_page=100').catch(() => ({ data: [] })),
      ]);
      if (resKelas?.data?.length) setKelasList(resKelas.data);
      if (resMapel?.data?.length) setMapelList(resMapel.data);
      if (resGuru?.data?.length) setGuruList(resGuru.data);
      if (canInputNilai) {
        setSantriList(resSantri?.data || []);
      }
    } catch {
      // Abaikan error minor; dropdown juga terisi dari /academic/grades
    }
  }, [canInputNilai]);

  useEffect(() => {
    fetchNilai();
  }, [fetchNilai]);

  useEffect(() => {
    fetchDropdowns();
  }, [fetchDropdowns]);

  const handleResetFilters = () => {
    if (!isSantri && !isWali) {
      setFilterKelas('all');
    }
    setFilterSemester('all');
    setFilterTahunAjaran('all');
    setFilterMapel('all');
    setFilterGuru('all');
    setFilterKategori('all');
    setSearch('');
  };

  const handleSort = (key: SortKey) => {
    if (sortKey === key) {
      setSortDir((prev) => (prev === 'asc' ? 'desc' : 'asc'));
    } else {
      setSortKey(key);
      setSortDir(key === 'skor_nilai' || key === 'tanggal' ? 'desc' : 'asc');
    }
  };

  const filteredAndSortedItems = useMemo(() => {
    const q = search.trim().toLowerCase();
    const filtered = items.filter((item) => {
      if (!q) return true;
      const santriName = (item.nama_siswa || item.santri_nama || '').toLowerCase();
      const nis = (item.santri_nis || '').toLowerCase();
      const mapelName = (item.mata_pelajaran || item.mapel_nama || item.mata_pelajaran_nama || '').toLowerCase();
      const guruName = (item.nama_guru || item.guru_nama || '').toLowerCase();
      const kelasName = (item.kelas_nama || '').toLowerCase();
      const sem = (item.semester || '').toLowerCase();
      const ay = (item.tahun_ajaran || '').toLowerCase();
      if (isWali) {
        return (
          mapelName.includes(q) ||
          guruName.includes(q) ||
          sem.includes(q) ||
          ay.includes(q)
        );
      }
      return (
        santriName.includes(q) ||
        nis.includes(q) ||
        mapelName.includes(q) ||
        guruName.includes(q) ||
        kelasName.includes(q) ||
        sem.includes(q) ||
        ay.includes(q)
      );
    });

    const sorted = [...filtered].sort((a, b) => {
      if (sortKey === 'skor_nilai') {
        return sortDir === 'asc' ? a.skor_nilai - b.skor_nilai : b.skor_nilai - a.skor_nilai;
      }
      const getVal = (it: NilaiItem): string => {
        switch (sortKey) {
          case 'santri_nama':
            return it.nama_siswa || it.santri_nama || '';
          case 'kelas_nama':
            return it.kelas_nama || '';
          case 'guru_nama':
            return it.nama_guru || it.guru_nama || '';
          case 'mapel_nama':
            return it.mata_pelajaran || it.mapel_nama || '';
          case 'semester':
            return it.semester || '';
          case 'tahun_ajaran':
            return it.tahun_ajaran || '';
          case 'tanggal':
          default:
            return it.tanggal || '';
        }
      };
      const cmp = getVal(a).localeCompare(getVal(b), 'id', { sensitivity: 'base' });
      return sortDir === 'asc' ? cmp : -cmp;
    });

    return sorted;
  }, [items, search, sortKey, sortDir]);

  const stats = useMemo(() => {
    if (search.trim()) {
      const list = filteredAndSortedItems;
      if (list.length === 0) return { avg: 0, total: 0, max: 0, min: 0 };
      const scores = list.map((i) => i.skor_nilai);
      const sum = scores.reduce((a, b) => a + b, 0);
      return {
        avg: Math.round((sum / scores.length) * 10) / 10,
        total: list.length,
        max: Math.max(...scores),
        min: Math.min(...scores),
      };
    }
    if (serverSummary) {
      return {
        avg: serverSummary.rata_rata ?? 0,
        total: serverSummary.total_catatan ?? serverSummary.total ?? items.length,
        max: serverSummary.tertinggi ?? 0,
        min: serverSummary.terendah ?? 0,
      };
    }
    if (items.length === 0) return { avg: 0, total: 0, max: 0, min: 0 };
    const scores = items.map((i) => i.skor_nilai);
    const sum = scores.reduce((a, b) => a + b, 0);
    return {
      avg: Math.round((sum / scores.length) * 10) / 10,
      total: items.length,
      max: Math.max(...scores),
      min: Math.min(...scores),
    };
  }, [items, filteredAndSortedItems, search, serverSummary]);

  const handleBackendExport = async (format: 'pdf' | 'csv') => {
    try {
      setExporting(true);
      const extra: Record<string, string> = { format };
      if (search.trim()) extra.search = search.trim();
      const qs = buildFilterQueryString(extra);
      const { blob, filename } = await api.downloadBlob(`/academic/grades/export?${qs}`);

      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      const fallbackName = `Rekap_Nilai_Akademik_${filterSemester.toUpperCase()}_${new Date().toISOString().split('T')[0]}.${format}`;
      link.setAttribute('download', filename || fallbackName);
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      URL.revokeObjectURL(url);

      showToast('success', `Laporan Nilai Akademik berhasil diekspor ke format ${format.toUpperCase()}.`);
    } catch (err: any) {
      showToast('error', err?.message || `Gagal mengekspor laporan ${format.toUpperCase()}.`);
    } finally {
      setExporting(false);
    }
  };

  const handleOpenAdd = () => {
    setIsEditing(false);
    setEditingId(null);
    const todayStr = new Date().toISOString().split('T')[0];
    const defaults = getDefaultSemesterAndAcademicYear(todayStr);
    const defaultSantri = santriList[0];
    setFormData({
      santri_id: defaultSantri ? String(defaultSantri.id) : '',
      kelas_id: defaultSantri?.kelas_id
        ? String(defaultSantri.kelas_id)
        : kelasList.length > 0
          ? String(kelasList[0].id)
          : '',
      mapel_id: mapelList.length > 0 ? String(mapelList[0].id) : '',
      guru_id: guruList.length > 0 ? String(guruList[0].id) : '',
      kategori_nilai: filterKategori !== 'all' ? filterKategori : 'Nilai Mingguan',
      semester: defaults.semester,
      tahun_ajaran: defaults.tahun_ajaran,
      skor_nilai: '85',
      keterangan: '',
      tanggal: todayStr,
    });
    setShowModal(true);
  };

  const handleOpenEdit = (item: NilaiItem) => {
    setIsEditing(true);
    setEditingId(item.id);
    const defaults = getDefaultSemesterAndAcademicYear(item.tanggal);
    setFormData({
      santri_id: String(item.santri_id),
      kelas_id: item.kelas_id ? String(item.kelas_id) : '',
      mapel_id: item.mapel_id ? String(item.mapel_id) : item.mata_pelajaran_id ? String(item.mata_pelajaran_id) : '',
      guru_id: item.guru_id ? String(item.guru_id) : '',
      kategori_nilai: item.kategori_nilai,
      semester: item.semester || defaults.semester,
      tahun_ajaran: item.tahun_ajaran || defaults.tahun_ajaran,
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
        santri_id: parseInt(formData.santri_id, 10),
        kategori_nilai: formData.kategori_nilai,
        semester: formData.semester,
        tahun_ajaran: formData.tahun_ajaran,
        skor_nilai: parseFloat(formData.skor_nilai) || 0,
        keterangan: formData.keterangan || null,
        tanggal: formData.tanggal,
      };
      if (formData.kelas_id) payload.kelas_id = parseInt(formData.kelas_id, 10);
      if (formData.mapel_id) payload.mapel_id = parseInt(formData.mapel_id, 10);
      if (formData.guru_id && isAdmin) payload.guru_id = parseInt(formData.guru_id, 10);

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

  const hasActiveFilters =
    filterKelas !== 'all' ||
    filterSemester !== 'all' ||
    filterTahunAjaran !== 'all' ||
    filterMapel !== 'all' ||
    filterGuru !== 'all' ||
    filterKategori !== 'all' ||
    search.trim() !== '';

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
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
          padding: '26px 30px',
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
              flexShrink: 0,
            }}
          >
            <GraduationCap size={30} color="#064E3B" />
          </div>
          <div>
            <h1 style={{ fontSize: '1.5rem', fontWeight: 800, color: '#ffffff', margin: '0 0 4px 0' }}>
              {isSantri
                ? 'Rekap & Laporan Nilai Santri'
                : isWali
                  ? 'Rekap & Laporan Nilai Ananda'
                  : 'Nilai Akademik & Rekapan Ujian'}
            </h1>
            <p style={{ color: 'var(--emerald-300)', fontSize: '0.88rem', margin: 0 }}>
              {isSantri
                ? 'Pantau dan ekspor laporan nilai Mingguan, Bulanan, Tahunan, serta Ujian Semester Anda'
                : isWali
                  ? 'Pantau perkembangan hasil belajar dan cetak laporan ujian putra/putri Anda'
                  : 'Pencatatan nilai terpadu dengan Parameter Laporan & ekspor PDF/CSV'}
            </p>
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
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
              Mode Admin: Read-Only & Laporan Resmi (Input Khusus Guru Pengampu)
            </div>
          )}
        </div>
      </div>

      {/* Stat Cards */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Rata-rata Nilai</span>
            <TrendingUp size={18} color="var(--emerald-600)" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.avg}</div>
          <span style={{ fontSize: '0.74rem', color: stats.avg >= 75 ? '#059669' : '#d97706', fontWeight: 600 }}>
            {stats.avg >= 75 ? 'Predikat Baik' : stats.avg > 0 ? 'Perlu Ditingkatkan' : 'Belum ada data'}
          </span>
        </div>

        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Total Catatan Nilai</span>
            <BookOpen size={18} color="#3B82F6" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.total}</div>
          <span style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>
            {stats.total > 0 ? `${serverSummary?.total_santri ?? stats.total} catatan terfilter` : 'Belum ada data'}
          </span>
        </div>

        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Nilai Tertinggi</span>
            <Award size={18} color="#D97706" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--emerald-700)' }}>{stats.max}</div>
          <span style={{ fontSize: '0.74rem', color: '#059669', fontWeight: 600 }}>Skor Maksimal</span>
        </div>

        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Nilai Terendah</span>
            <GraduationCap size={18} color="#8B5CF6" />
          </div>
          <div
            style={{
              fontSize: '1.8rem',
              fontWeight: 800,
              color: stats.min < 65 && stats.min > 0 ? '#DC2626' : 'var(--text-main)',
            }}
          >
            {stats.min}
          </div>
          <span style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>Skor Minimal</span>
        </div>
      </div>

      {/* Parameter Laporan & Ekspor Card (diselaraskan dengan Rekap & Laporan Global) */}
      <div
        className="card"
        style={{
          padding: '20px 24px',
          display: 'flex',
          flexDirection: 'column',
          gap: '16px',
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <span
              style={{
                width: '36px',
                height: '36px',
                borderRadius: '10px',
                background: 'rgba(6, 78, 59, 0.09)',
                color: 'var(--emerald-800)',
                display: 'inline-flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Filter size={18} />
            </span>
            <div>
              <h2 style={{ margin: 0, fontSize: '1.05rem', fontWeight: 800, color: 'var(--text-main)' }}>
                Parameter Laporan
              </h2>
              <p style={{ margin: 0, fontSize: '0.8rem', color: 'var(--text-secondary)' }}>
                Filter data nilai berdasarkan Kelas, Semester, Tahun Ajaran, & Mata Pelajaran sebelum ekspor PDF/CSV
              </p>
            </div>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
            {hasActiveFilters && (
              <button
                type="button"
                onClick={handleResetFilters}
                className="btn btn-secondary btn-sm"
                style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
              >
                <RotateCcw size={14} />
                <span>Reset</span>
              </button>
            )}
            <button
              type="button"
              onClick={fetchNilai}
              disabled={loading}
              className="btn btn-secondary btn-sm"
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              <RefreshCw size={14} className={loading ? 'animate-spin' : ''} />
              <span>Segarkan</span>
            </button>
            <button
              type="button"
              data-testid="grades-export-pdf-btn"
              onClick={() => handleBackendExport('pdf')}
              disabled={exporting || loading}
              className="btn btn-primary btn-sm"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
                backgroundColor: '#b91c1c',
                borderColor: '#b91c1c',
                color: '#ffffff',
                fontWeight: 700,
              }}
            >
              <FileDown size={15} />
              <span>Ekspor PDF</span>
            </button>
            <button
              type="button"
              data-testid="grades-export-csv-btn"
              onClick={() => handleBackendExport('csv')}
              disabled={exporting || loading}
              className="btn btn-secondary btn-sm"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
                borderColor: 'var(--emerald-600)',
                color: 'var(--emerald-800)',
                fontWeight: 700,
              }}
            >
              <FileText size={15} />
              <span>Ekspor CSV</span>
            </button>
          </div>
        </div>

        {/* 4 Parameter Dropdowns */}
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(185px, 1fr))',
            gap: '12px',
          }}
        >
          {isWali ? (
            <div>
              <label style={{ display: 'block', fontSize: '0.78rem', fontWeight: 700, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                Kelas Ananda
              </label>
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '8px',
                  padding: '8px 12px',
                  backgroundColor: 'var(--bg-secondary, #f8fafc)',
                  borderRadius: 'var(--radius-md, 8px)',
                  border: '1px solid var(--border-subtle, #e2e8f0)',
                  fontSize: '0.86rem',
                  fontWeight: 600,
                  color: 'var(--text-primary, #0f172a)',
                  minHeight: '38px',
                }}
              >
                <span
                  style={{
                    display: 'inline-block',
                    width: '8px',
                    height: '8px',
                    borderRadius: '50%',
                    backgroundColor: 'var(--emerald-600, #059669)',
                  }}
                />
                <span>
                  {reportMeta?.kelas_nama && reportMeta.kelas_nama !== 'Semua Kelas'
                    ? reportMeta.kelas_nama
                    : items[0]?.kelas_nama || (kelasList.length === 1 ? kelasList[0].nama_kelas : 'Kelas Ananda')}
                </span>
              </div>
            </div>
          ) : (
            <div>
              <label style={{ display: 'block', fontSize: '0.78rem', fontWeight: 700, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                Kelas / Rombel {isSantri && <span style={{ color: 'var(--emerald-600)', fontSize: '0.72rem' }}>(Terkunci)</span>}
              </label>
              {isSantri ? (
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: '8px',
                    padding: '8px 12px',
                    backgroundColor: 'var(--bg-secondary, #f8fafc)',
                    borderRadius: 'var(--radius-md, 8px)',
                    border: '1px solid var(--border-subtle, #e2e8f0)',
                    fontSize: '0.86rem',
                    fontWeight: 600,
                    color: 'var(--text-primary, #0f172a)',
                    minHeight: '38px',
                  }}
                >
                  <span
                    style={{
                      display: 'inline-block',
                      width: '8px',
                      height: '8px',
                      borderRadius: '50%',
                      backgroundColor: 'var(--emerald-600, #059669)',
                    }}
                  />
                  <span>
                    {reportMeta?.kelas_nama && reportMeta.kelas_nama !== 'Semua Kelas'
                      ? reportMeta.kelas_nama
                      : items[0]?.kelas_nama || (kelasList.length === 1 ? kelasList[0].nama_kelas : 'Kelas Anda (Terkunci)')}
                  </span>
                </div>
              ) : (
                <select
                  data-testid="grades-filter-kelas"
                  className="form-select"
                  value={filterKelas}
                  onChange={(e) => setFilterKelas(e.target.value)}
                  style={{ width: '100%', fontSize: '0.86rem' }}
                >
                  <option value="all">Semua Kelas</option>
                  {kelasList.map((k) => (
                    <option key={k.id} value={String(k.id)}>
                      {k.nama_kelas}
                    </option>
                  ))}
                </select>
              )}
            </div>
          )}

          <div>
            <label style={{ display: 'block', fontSize: '0.78rem', fontWeight: 700, color: 'var(--text-secondary)', marginBottom: '6px' }}>
              Nama Guru
            </label>
            <select
              data-testid="grades-filter-guru"
              className="form-select"
              value={filterGuru}
              onChange={(e) => setFilterGuru(e.target.value)}
              style={{ width: '100%', fontSize: '0.86rem' }}
            >
              <option value="all">Semua Guru</option>
              {guruList.map((g) => (
                <option key={g.id} value={String(g.id)}>
                  {g.nama_lengkap || g.nama || `Guru #${g.id}`}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label style={{ display: 'block', fontSize: '0.78rem', fontWeight: 700, color: 'var(--text-secondary)', marginBottom: '6px' }}>
              Mata Pelajaran
            </label>
            <select
              data-testid="grades-filter-mapel"
              className="form-select"
              value={filterMapel}
              onChange={(e) => setFilterMapel(e.target.value)}
              style={{ width: '100%', fontSize: '0.86rem' }}
            >
              <option value="all">Semua Mata Pelajaran</option>
              {mapelList.map((m) => (
                <option key={m.id} value={String(m.id)}>
                  {m.nama || m.nama_pelajaran} {m.kode ? `(${m.kode})` : ''}
                </option>
              ))}
            </select>
          </div>

          {isWali && (
            <div>
              <label style={{ display: 'block', fontSize: '0.78rem', fontWeight: 700, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                Jenis Ujian
              </label>
              <select
                data-testid="grades-filter-jenis-ujian"
                className="form-select"
                value={filterKategori}
                onChange={(e) => setFilterKategori(e.target.value)}
                style={{ width: '100%', fontSize: '0.86rem' }}
              >
                <option value="all">Semua Jenis Ujian</option>
                {KATEGORI_OPTIONS.map((kat) => (
                  <option key={kat} value={kat}>
                    {kat}
                  </option>
                ))}
              </select>
            </div>
          )}
        </div>

        {/* Active Scope Info Pill */}
        {reportMeta && (
          <div
            data-testid="grades-scope-summary"
            style={{
              display: 'flex',
              flexWrap: 'wrap',
              gap: '14px',
              fontSize: '0.8rem',
              color: 'var(--emerald-900)',
              backgroundColor: 'rgba(13, 92, 58, 0.06)',
              border: '1px solid rgba(13, 92, 58, 0.14)',
              borderRadius: '10px',
              padding: '9px 14px',
            }}
          >
            {!isWali ? (
              <>
                <span>
                  <strong>Kelas:</strong> {reportMeta.kelas_nama}
                </span>
                <span>•</span>
              </>
            ) : (
              reportMeta.kelas_nama && reportMeta.kelas_nama !== 'Semua Kelas' ? (
                <>
                  <span>
                    <strong>Kelas:</strong> {reportMeta.kelas_nama}
                  </span>
                  <span>•</span>
                </>
              ) : null
            )}
            <span>
              <strong>Semester:</strong> {reportMeta.semester_label}
            </span>
            <span>•</span>
            <span>
              <strong>Tahun Ajaran:</strong> {reportMeta.tahun_ajaran_label}
            </span>
            <span>•</span>
            <span>
              <strong>Mata Pelajaran:</strong> {reportMeta.mata_pelajaran_nama}
            </span>
          </div>
        )}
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
            whiteSpace: 'nowrap',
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
              {kat} {filterKategori === 'all' ? `(${count})` : isSelected ? `(${items.length})` : ''}
            </button>
          );
        })}
      </div>

      {/* Search Bar / Banner Pribadi Santri */}
      {isSantri ? (
        <div
          className="card"
          style={{
            padding: '14px 20px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: '12px',
            flexWrap: 'wrap',
            backgroundColor: 'rgba(6, 78, 59, 0.04)',
            border: '1px solid rgba(6, 78, 59, 0.16)',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <Award size={22} color="var(--emerald-800)" />
            <div>
              <div style={{ fontSize: '0.92rem', fontWeight: 800, color: 'var(--emerald-950)' }}>
                Rekapan Nilai Akademik Pribadi Santri: {user?.nama_lengkap || user?.username || 'Santri'}
              </div>
              <div style={{ fontSize: '0.76rem', color: 'var(--emerald-700)', marginTop: '2px' }}>
                Halaman ini otomatis menampilkan seluruh pencatatan nilai akademik & ujian milik Anda pribadi.
              </div>
            </div>
          </div>
          <span style={{ fontSize: '0.82rem', color: 'var(--emerald-800)', fontWeight: 700 }}>
            {filteredAndSortedItems.length} Catatan Nilai
          </span>
        </div>
      ) : (
        <div
          className="card"
          style={{
            padding: '14px 20px',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            flexWrap: 'wrap',
          }}
        >
          <div style={{ position: 'relative', flex: 1, minWidth: '240px' }}>
            <Search
              size={16}
              color="var(--text-muted)"
              style={{ position: 'absolute', left: '12px', top: '50%', transform: 'translateY(-50%)' }}
            />
            <input
              type="text"
              className="form-control"
              placeholder={isWali ? "Cari mapel atau guru..." : "Cari nama siswa (santri), NIS, nama guru, atau mata pelajaran..."}
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ paddingLeft: '36px', fontSize: '0.85rem' }}
            />
          </div>

          <span style={{ fontSize: '0.82rem', color: 'var(--text-muted)', fontWeight: 600 }}>
            Menampilkan {filteredAndSortedItems.length} catatan nilai
          </span>
        </div>
      )}

      {/* Table Data Nilai (Interactive Sortable Columns + Synced Export Columns) */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ width: '48px' }}>No</th>
                <th onClick={() => handleSort('santri_nama')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Nama Siswa <ArrowUpDown size={13} />
                  </span>
                </th>
                <th onClick={() => handleSort('kelas_nama')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Kelas <ArrowUpDown size={13} />
                  </span>
                </th>
                <th onClick={() => handleSort('guru_nama')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Nama Guru <ArrowUpDown size={13} />
                  </span>
                </th>
                <th onClick={() => handleSort('mapel_nama')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Mata Pelajaran <ArrowUpDown size={13} />
                  </span>
                </th>
                <th>Kategori</th>
                <th onClick={() => handleSort('semester')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Semester <ArrowUpDown size={13} />
                  </span>
                </th>
                <th onClick={() => handleSort('tahun_ajaran')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Tahun Ajaran <ArrowUpDown size={13} />
                  </span>
                </th>
                <th
                  onClick={() => handleSort('skor_nilai')}
                  style={{ textAlign: 'center', cursor: 'pointer', whiteSpace: 'nowrap' }}
                >
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Nilai <ArrowUpDown size={13} />
                  </span>
                </th>
                <th onClick={() => handleSort('tanggal')} style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    Tanggal <ArrowUpDown size={13} />
                  </span>
                </th>
                <th>Keterangan</th>
                {canInputNilai && <th style={{ textAlign: 'center' }}>Aksi</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td
                    colSpan={canInputNilai ? 12 : 11}
                    style={{ textAlign: 'center', padding: '40px', color: 'var(--text-muted)' }}
                  >
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <Loader size={18} style={{ animation: 'spin 0.8s linear infinite' }} />
                      <span>Memuat rekap laporan nilai akademik...</span>
                    </div>
                  </td>
                </tr>
              ) : filteredAndSortedItems.length === 0 ? (
                <tr>
                  <td
                    colSpan={canInputNilai ? 12 : 11}
                    style={{ textAlign: 'center', padding: '40px', color: 'var(--text-muted)' }}
                  >
                    Belum ada data nilai pada parameter filter yang dipilih.
                  </td>
                </tr>
              ) : (
                filteredAndSortedItems.map((item, idx) => {
                  const badge = getScoreBadge(item.skor_nilai);
                  const namaSiswa = item.nama_siswa || item.santri_nama || '-';
                  const namaGuru = item.nama_guru || item.guru_nama || '-';
                  const namaMapel = item.mata_pelajaran || item.mapel_nama || item.mata_pelajaran_nama || '-';
                  const huruf = item.nilai_huruf || badge.grade;
                  return (
                    <tr key={item.id}>
                      <td style={{ fontWeight: 600, color: 'var(--text-muted)' }}>{idx + 1}</td>
                      <td>
                        <div style={{ fontWeight: 700, color: 'var(--text-main)', fontSize: '0.90rem' }}>
                          {namaSiswa}
                        </div>
                        <div style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>
                          NIS: {item.santri_nis || '-'}
                        </div>
                      </td>
                      <td>
                        <span style={{ fontWeight: 600, fontSize: '0.82rem', color: 'var(--emerald-800)' }}>
                          {item.kelas_nama || '-'}
                        </span>
                      </td>
                      <td>
                        <div style={{ fontSize: '0.84rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                          {namaGuru}
                        </div>
                      </td>
                      <td>
                        <div style={{ fontWeight: 600, fontSize: '0.85rem' }}>{namaMapel}</div>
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
                      <td style={{ fontSize: '0.82rem', fontWeight: 600, color: 'var(--text-main)' }}>
                        {item.semester || '-'}
                      </td>
                      <td style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', whiteSpace: 'nowrap' }}>
                        {item.tahun_ajaran || '-'}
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
                            whiteSpace: 'nowrap',
                          }}
                        >
                          {item.skor_nilai} <span style={{ fontSize: '0.72rem', opacity: 0.85 }}>({huruf})</span>
                        </span>
                      </td>
                      <td style={{ fontSize: '0.80rem', color: 'var(--text-secondary)', whiteSpace: 'nowrap' }}>
                        {item.tanggal || '-'}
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

      {/* Modal Input / Edit Nilai (Khusus Guru Pengampu) */}
      {showModal && (
        <div className="modal-overlay" onClick={() => !submitting && setShowModal(false)}>
          <div
            className="modal-container"
            onClick={(e) => e.stopPropagation()}
            style={{ maxWidth: '560px', borderRadius: 'var(--radius-lg)' }}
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
                    Lengkapi kategori, semester, tahun ajaran, dan nilai ujian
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
                        <option key={k.id} value={k.id}>
                          {k.nama_kelas}
                        </option>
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
                        <option key={m.id} value={m.id}>
                          {m.nama || m.nama_pelajaran} {m.kode ? `(${m.kode})` : ''}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Semester
                    </label>
                    <select
                      className="form-select"
                      value={formData.semester}
                      onChange={(e) => setFormData({ ...formData, semester: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    >
                      <option value="Ganjil">Semester Ganjil</option>
                      <option value="Genap">Semester Genap</option>
                    </select>
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px' }}>
                      Tahun Ajaran
                    </label>
                    <select
                      className="form-select"
                      value={formData.tahun_ajaran}
                      onChange={(e) => setFormData({ ...formData, tahun_ajaran: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px' }}
                    >
                      {tahunAjaranOptions.map((ay) => (
                        <option key={ay} value={ay}>
                          {ay}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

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
                        <option key={kat} value={kat}>
                          {kat}
                        </option>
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
                    onChange={(e) => {
                      const nextDate = e.target.value;
                      const auto = getDefaultSemesterAndAcademicYear(nextDate);
                      setFormData({
                        ...formData,
                        tanggal: nextDate,
                        semester: auto.semester,
                        tahun_ajaran: auto.tahun_ajaran,
                      });
                    }}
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

              <div
                className="modal-footer"
                style={{
                  padding: '16px 20px',
                  borderTop: '1px solid var(--border-subtle)',
                  display: 'flex',
                  justifyContent: 'flex-end',
                  gap: '10px',
                }}
              >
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
                  <span>{submitting ? 'Menyimpan...' : isEditing ? 'Simpan Perubahan' : 'Catat Nilai'}</span>
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

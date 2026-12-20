import React, { useEffect, useState } from 'react';
import {
  X,
  Calendar,
  BookOpen,
  Search,
  CheckCircle2,
  FileText,
  AlertTriangle,
  HeartPulse,
  Clock,
  MapPin,
} from 'lucide-react';
import { api } from '../../services/api';

export type AttendanceCategory = 'hadir' | 'izin' | 'alfa' | 'sakit';
export type AttendancePeriod = 'daily' | 'weekly' | 'monthly' | 'yearly';

interface AttendanceDetailRecord {
  id: number;
  santri_id: number;
  santri_nama: string;
  santri_nis: string;
  kelas_nama: string;
  status: string;
  status_label: string;
  kategori: string;
  tanggal: string;
  tanggal_formatted: string;
  hari: string;
  bulan: string;
  bulan_angka: number;
  tahun: number;
  semester: string;
  semester_nama: string;
  tahun_ajaran: string;
  waktu_masuk?: string | null;
  waktu_keluar?: string | null;
  lokasi_kamera?: string | null;
  catatan?: string | null;
}

interface AttendanceDetailsResponse {
  success: boolean;
  category: string;
  category_label: string;
  period: string;
  period_label: string;
  start_date: string;
  end_date: string;
  bulan: string;
  tahun: number;
  semester: string;
  total: number;
  unique_santri: number;
  data: AttendanceDetailRecord[];
}

interface AttendanceDetailsModalProps {
  category: AttendanceCategory | null;
  period: AttendancePeriod;
  selectedDate?: string;
  selectedMonth?: string;
  selectedYear?: string;
  selectedSemester?: string;
  onClose: () => void;
}

const CATEGORY_META: Record<
  AttendanceCategory,
  {
    label: string;
    subtitle: string;
    color: string;
    bgSoft: string;
    borderSoft: string;
    headerGradient: string;
  }
> = {
  hadir: {
    label: 'Hadir',
    subtitle: 'Rincian santri berstatus Hadir / Terlambat sesuai periode aktif',
    color: '#16a34a',
    bgSoft: '#f0fdf4',
    borderSoft: '#bbf7d0',
    headerGradient: 'linear-gradient(135deg, #065f46 0%, #022c22 100%)',
  },
  izin: {
    label: 'Izin',
    subtitle: 'Rincian santri berstatus Izin sesuai periode aktif',
    color: '#d97706',
    bgSoft: '#fffbeb',
    borderSoft: '#fde68a',
    headerGradient: 'linear-gradient(135deg, #92400e 0%, #451a03 100%)',
  },
  alfa: {
    label: 'Alfa',
    subtitle: 'Rincian santri berstatus Alfa / Tanpa Keterangan sesuai periode aktif',
    color: '#dc2626',
    bgSoft: '#fef2f2',
    borderSoft: '#fecaca',
    headerGradient: 'linear-gradient(135deg, #991b1b 0%, #450a0a 100%)',
  },
  sakit: {
    label: 'Sakit',
    subtitle: 'Rincian santri berstatus Sakit sesuai periode aktif',
    color: '#2563eb',
    bgSoft: '#eff6ff',
    borderSoft: '#bfdbfe',
    headerGradient: 'linear-gradient(135deg, #1e40af 0%, #172554 100%)',
  },
};

const PERIOD_LABEL: Record<AttendancePeriod, string> = {
  daily: 'Harian',
  weekly: 'Mingguan',
  monthly: 'Bulanan',
  yearly: 'Tahunan',
};

export const AttendanceDetailsModal: React.FC<AttendanceDetailsModalProps> = ({
  category,
  period,
  selectedDate = '',
  selectedMonth = '',
  selectedYear = '',
  selectedSemester = '',
  onClose,
}) => {
  const [loading, setLoading] = useState(Boolean(category));
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [searchTerm, setSearchTerm] = useState('');
  const [details, setDetails] = useState<AttendanceDetailsResponse | null>(null);

  useEffect(() => {
    if (!category) return;
    let active = true;

    const loadDetails = async () => {
      try {
        const params = new URLSearchParams({
          category,
          period,
        });
        if (selectedDate) params.set('date', selectedDate);
        if (selectedMonth) params.set('month', selectedMonth);
        if (selectedYear) params.set('year', selectedYear);
        if (selectedSemester) params.set('semester', selectedSemester);

        const res = await api.get<AttendanceDetailsResponse>(
          `/dashboard/attendance-details?${params.toString()}`
        );
        if (!active) return;
        setErrorMsg(null);
        setDetails(res);
      } catch (err: any) {
        if (!active) return;
        setDetails(null);
        setErrorMsg(err?.message || 'Gagal memuat rincian absensi dari server');
      } finally {
        if (active) setLoading(false);
      }
    };

    loadDetails();

    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', handleKeyDown);

    return () => {
      active = false;
      window.removeEventListener('keydown', handleKeyDown);
    };
  }, [category, period, selectedDate, selectedMonth, selectedYear, selectedSemester, onClose]);

  if (!category) return null;

  const meta = CATEGORY_META[category] ?? CATEGORY_META.hadir;
  const periodLabel = details?.period_label || PERIOD_LABEL[period] || 'Bulanan';
  const records = Array.isArray(details?.data) ? details.data : [];

  const filteredRecords = records.filter((item) => {
    if (!item || typeof item !== 'object') return false;
    const q = searchTerm.trim().toLowerCase();
    if (!q) return true;
    return (
      String(item?.santri_nama || '').toLowerCase().includes(q) ||
      String(item?.santri_nis || '').toLowerCase().includes(q) ||
      String(item?.kelas_nama || '').toLowerCase().includes(q) ||
      String(item?.tanggal_formatted || '').toLowerCase().includes(q) ||
      String(item?.bulan || '').toLowerCase().includes(q) ||
      String(item?.tahun ?? '').includes(q) ||
      String(item?.semester || '').toLowerCase().includes(q)
    );
  });

  const renderCategoryIcon = () => {
    switch (category) {
      case 'hadir':
        return <CheckCircle2 size={22} />;
      case 'izin':
        return <FileText size={22} />;
      case 'alfa':
        return <AlertTriangle size={22} />;
      case 'sakit':
      default:
        return <HeartPulse size={22} />;
    }
  };

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        backgroundColor: 'rgba(15, 23, 42, 0.65)',
        backdropFilter: 'blur(6px)',
        zIndex: 9999,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '20px',
      }}
      onClick={onClose}
    >
      <div
        style={{
          width: '100%',
          maxWidth: '980px',
          maxHeight: '90vh',
          backgroundColor: '#ffffff',
          borderRadius: 'var(--radius-xl, 18px)',
          boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
          border: '1px solid var(--border-subtle, #e2e8f0)',
          display: 'flex',
          flexDirection: 'column',
          overflow: 'hidden',
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div
          style={{
            padding: '20px 24px',
            background: meta.headerGradient,
            color: '#ffffff',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: '16px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
            <div
              style={{
                width: '44px',
                height: '44px',
                borderRadius: '12px',
                backgroundColor: 'rgba(255, 255, 255, 0.16)',
                border: '1px solid rgba(255, 255, 255, 0.28)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                flexShrink: 0,
              }}
            >
              {renderCategoryIcon()}
            </div>
            <div>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                <h3 style={{ margin: 0, fontSize: '1.15rem', fontWeight: 800 }}>
                  Rincian Absensi: {meta.label} ({periodLabel})
                </h3>
                <span
                  style={{
                    fontSize: '0.72rem',
                    fontWeight: 700,
                    padding: '3px 10px',
                    borderRadius: '9999px',
                    backgroundColor: 'rgba(255,255,255,0.2)',
                  }}
                >
                  {details?.total ?? 0} Data
                </span>
              </div>
              <p style={{ margin: '2px 0 0 0', fontSize: '0.80rem', color: 'rgba(255, 255, 255, 0.82)' }}>
                {meta.subtitle}
              </p>
            </div>
          </div>

          <button
            onClick={onClose}
            aria-label="Tutup modal rincian"
            style={{
              background: 'rgba(255, 255, 255, 0.16)',
              border: 'none',
              color: '#ffffff',
              width: '36px',
              height: '36px',
              borderRadius: '50%',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: 'pointer',
              flexShrink: 0,
            }}
          >
            <X size={20} />
          </button>
        </div>

        {/* Period & Academic Metadata Bar (Tanggal, Bulan, Tahun, Semester) */}
        <div
          style={{
            padding: '14px 24px',
            backgroundColor: '#f8fafc',
            borderBottom: '1px solid var(--border-subtle, #e2e8f0)',
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(150px, 1fr))',
            gap: '12px',
          }}
        >
          <div style={{ backgroundColor: '#ffffff', padding: '10px 12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
            <div style={{ fontSize: '0.70rem', fontWeight: 700, color: '#64748b', textTransform: 'uppercase' }}>
              Rentang Tanggal
            </div>
            <div style={{ fontSize: '0.84rem', fontWeight: 800, color: '#0f172a', marginTop: '2px', display: 'flex', alignItems: 'center', gap: '5px' }}>
              <Calendar size={14} color={meta.color} />
              <span>
                {loading
                  ? 'Memuat...'
                  : details?.start_date
                  ? details.start_date === details.end_date
                    ? details.start_date
                    : `${details.start_date} s/d ${details.end_date || details.start_date}`
                  : '-'}
              </span>
            </div>
          </div>

          <div style={{ backgroundColor: '#ffffff', padding: '10px 12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
            <div style={{ fontSize: '0.70rem', fontWeight: 700, color: '#64748b', textTransform: 'uppercase' }}>
              Bulan
            </div>
            <div style={{ fontSize: '0.84rem', fontWeight: 800, color: '#0f172a', marginTop: '2px' }}>
              {loading ? 'Memuat...' : details?.bulan || '-'}
            </div>
          </div>

          <div style={{ backgroundColor: '#ffffff', padding: '10px 12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
            <div style={{ fontSize: '0.70rem', fontWeight: 700, color: '#64748b', textTransform: 'uppercase' }}>
              Tahun
            </div>
            <div style={{ fontSize: '0.84rem', fontWeight: 800, color: '#0f172a', marginTop: '2px' }}>
              {loading ? 'Memuat...' : details?.tahun ?? '-'}
            </div>
          </div>

          <div style={{ backgroundColor: '#ffffff', padding: '10px 12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
            <div style={{ fontSize: '0.70rem', fontWeight: 700, color: '#64748b', textTransform: 'uppercase' }}>
              Semester
            </div>
            <div style={{ fontSize: '0.84rem', fontWeight: 800, color: '#065f46', marginTop: '2px', display: 'flex', alignItems: 'center', gap: '5px' }}>
              <BookOpen size={14} color="#059669" />
              <span>{loading ? 'Memuat...' : details?.semester || '-'}</span>
            </div>
          </div>
        </div>

        {/* Search & Count Toolbar */}
        <div
          style={{
            padding: '12px 24px',
            borderBottom: '1px solid #e2e8f0',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flex: 1, minWidth: '220px' }}>
            <Search size={16} color="#64748b" />
            <input
              type="text"
              placeholder="Cari nama santri, NIS, kelas, tanggal, bulan, atau semester..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{
                border: '1px solid #cbd5e1',
                borderRadius: '8px',
                padding: '7px 12px',
                fontSize: '0.84rem',
                width: '100%',
                maxWidth: '380px',
                outline: 'none',
              }}
            />
          </div>

          <div style={{ fontSize: '0.80rem', fontWeight: 700, color: '#475569' }}>
            Menampilkan {filteredRecords.length} dari {details?.total ?? 0} catatan ({details?.unique_santri ?? 0} santri)
          </div>
        </div>

        {/* Body Content */}
        <div style={{ padding: '20px 24px', overflowY: 'auto', flex: 1 }}>
          {loading ? (
            <div style={{ padding: '48px 16px', textAlign: 'center', color: '#64748b' }}>
              <div style={{ fontWeight: 700, fontSize: '0.94rem' }}>Memuat rincian absensi...</div>
            </div>
          ) : errorMsg ? (
            <div
              style={{
                padding: '24px',
                borderRadius: '12px',
                backgroundColor: '#fef2f2',
                border: '1px solid #fecaca',
                color: '#991b1b',
                textAlign: 'center',
                fontWeight: 600,
              }}
            >
              {errorMsg}
            </div>
          ) : filteredRecords.length === 0 ? (
            <div style={{ padding: '48px 16px', textAlign: 'center', color: '#64748b' }}>
              <div style={{ fontSize: '2rem', marginBottom: '8px' }}>📋</div>
              <div style={{ fontWeight: 800, fontSize: '0.98rem', color: '#0f172a', marginBottom: '4px' }}>
                Belum Ada Data {meta.label} Pada Periode {periodLabel}
              </div>
              <div style={{ fontSize: '0.82rem' }}>
                Periode aktif: {details?.start_date} s/d {details?.end_date} • {details?.bulan} {details?.tahun} • {details?.semester}
              </div>
            </div>
          ) : (
            <div className="table-responsive">
              <table className="table">
                <thead>
                  <tr>
                    <th>No</th>
                    <th>Santri</th>
                    <th>Kelas</th>
                    <th>Tanggal</th>
                    <th>Bulan</th>
                    <th>Tahun</th>
                    <th>Semester</th>
                    <th>Status & Waktu</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredRecords.map((item, idx) => (
                    <tr key={`${item?.id ?? idx}-${idx}`}>
                      <td style={{ fontWeight: 700, color: '#64748b' }}>{idx + 1}</td>
                      <td>
                        <div style={{ fontWeight: 700, color: '#0f172a' }}>{item?.santri_nama || `Santri #${item?.santri_id ?? '-'}`}</div>
                        <div style={{ fontSize: '0.75rem', color: '#64748b' }}>NIS: {item?.santri_nis || '-'}</div>
                      </td>
                      <td>
                        <span style={{ fontWeight: 600, color: '#065f46' }}>{item?.kelas_nama || '-'}</span>
                      </td>
                      <td>
                        <div style={{ fontWeight: 700, color: '#0f172a' }}>{item?.hari || '-'}, {item?.tanggal_formatted || item?.tanggal || '-'}</div>
                        <div style={{ fontSize: '0.72rem', color: '#64748b', fontFamily: 'monospace' }}>{item?.tanggal || '-'}</div>
                      </td>
                      <td style={{ fontWeight: 600 }}>{item?.bulan || '-'}</td>
                      <td style={{ fontWeight: 700 }}>{item?.tahun ?? '-'}</td>
                      <td>
                        <span
                          style={{
                            display: 'inline-block',
                            padding: '3px 9px',
                            borderRadius: '9999px',
                            fontSize: '0.74rem',
                            fontWeight: 700,
                            backgroundColor: item?.semester_nama === 'Ganjil' ? '#ecfdf5' : '#eff6ff',
                            color: item?.semester_nama === 'Ganjil' ? '#047857' : '#1d4ed8',
                            border: `1px solid ${item?.semester_nama === 'Ganjil' ? '#a7f3d0' : '#bfdbfe'}`,
                          }}
                        >
                          {item?.semester || '-'}
                        </span>
                      </td>
                      <td>
                        <span
                          style={{
                            display: 'inline-block',
                            padding: '3px 9px',
                            borderRadius: '6px',
                            fontSize: '0.74rem',
                            fontWeight: 700,
                            backgroundColor: meta.bgSoft,
                            color: meta.color,
                            border: `1px solid ${meta.borderSoft}`,
                          }}
                        >
                          {item?.status_label || item?.status || '-'}
                        </span>
                        {(item?.waktu_masuk || item?.lokasi_kamera || item?.catatan) && (
                          <div style={{ fontSize: '0.73rem', color: '#64748b', marginTop: '4px', display: 'flex', flexDirection: 'column', gap: '2px' }}>
                            {item?.waktu_masuk && (
                              <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                                <Clock size={12} /> {item.waktu_masuk} WIB
                              </span>
                            )}
                            {item?.lokasi_kamera && (
                              <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                                <MapPin size={12} /> {item.lokasi_kamera}
                              </span>
                            )}
                            {item?.catatan && <span>{item.catatan}</span>}
                          </div>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Footer */}
        <div
          style={{
            padding: '14px 24px',
            backgroundColor: '#f8fafc',
            borderTop: '1px solid #e2e8f0',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
          }}
        >
          <span style={{ fontSize: '0.78rem', color: '#64748b' }}>
            Data sinkron real-time PostgreSQL • Kategori: {meta.label} • Filter: {periodLabel}
          </span>
          <button
            onClick={onClose}
            style={{
              padding: '8px 20px',
              borderRadius: '8px',
              border: '1px solid #cbd5e1',
              backgroundColor: '#ffffff',
              color: '#0f172a',
              fontWeight: 700,
              fontSize: '0.84rem',
              cursor: 'pointer',
            }}
          >
            Tutup
          </button>
        </div>
      </div>
    </div>
  );
};

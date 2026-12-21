import React, { useState, useEffect, useCallback } from 'react';
import {
  BarChart3,
  Calendar,
  Users,
  GraduationCap,
  Sparkles,
  CheckCircle2,
  Clock,
  AlertTriangle,
  FileSpreadsheet,
  FileText,
  FileDown,
  RefreshCw,
  Search,
} from 'lucide-react';
import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';
import type { Kelas, ApiResponse } from '../types';

type ReportPeriod = 'harian' | 'mingguan' | 'bulanan' | 'semester' | 'custom';

interface ReportMetadata {
  period: string;
  period_label: string;
  start_date: string;
  end_date: string;
  hari: string;
  bulan: string;
  tahun: number;
  semester: string;
  semester_key: string;
  tahun_ajaran: string;
  role: 'santri' | 'guru';
  kelas_id?: number | null;
  kelas_nama: string;
  tanggal_cetak: string;
}

interface ReportSummaryStats {
  total_records: number;
  total_presensi: number;
  total_unik: number;
  hadir: number;
  hadir_tepat: number;
  terlambat: number;
  izin: number;
  sakit: number;
  alfa: number;
  tidak_hadir: number;
  persentase_kehadiran: number;
  avg_ai_confidence: number;
}

interface ReportSummaryApiResponse {
  success: boolean;
  metadata: ReportMetadata;
  summary: ReportSummaryStats;
  columns: string[];
  rows: Array<Array<string | number>>;
  preview_rows: Array<Record<string, string | number>>;
}

const MONTH_OPTIONS = [
  { value: 1, label: 'Januari' },
  { value: 2, label: 'Februari' },
  { value: 3, label: 'Maret' },
  { value: 4, label: 'April' },
  { value: 5, label: 'Mei' },
  { value: 6, label: 'Juni' },
  { value: 7, label: 'Juli' },
  { value: 8, label: 'Agustus' },
  { value: 9, label: 'September' },
  { value: 10, label: 'Oktober' },
  { value: 11, label: 'November' },
  { value: 12, label: 'Desember' },
];

const formatLocalIsoDate = (d: Date): string => {
  const year = d.getFullYear();
  const month = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
};

const EMPTY_SUMMARY: ReportSummaryStats = {
  total_records: 0,
  total_presensi: 0,
  total_unik: 0,
  hadir: 0,
  hadir_tepat: 0,
  terlambat: 0,
  izin: 0,
  sakit: 0,
  alfa: 0,
  tidak_hadir: 0,
  persentase_kehadiran: 0,
  avg_ai_confidence: 0,
};

export const LaporanStatistikPage: React.FC = () => {
  const { user } = useAuth();
  const rawRole = String(user?.role || (user as any)?.role_nama || '').toLowerCase();
  const isWali = rawRole === 'wali' || rawRole === 'wali_santri';

  const [period, setPeriod] = useState<ReportPeriod>('harian');
  const [selectedDate, setSelectedDate] = useState<string>(() => formatLocalIsoDate(new Date()));
  const [selectedMonth, setSelectedMonth] = useState<number>(() => new Date().getMonth() + 1);
  const [selectedYear, setSelectedYear] = useState<number>(() => new Date().getFullYear());
  const [selectedSemesterType, setSelectedSemesterType] = useState<'ganjil' | 'genap'>(() =>
    new Date().getMonth() + 1 >= 7 ? 'ganjil' : 'genap'
  );
  const [startDate, setStartDate] = useState<string>(() => {
    const d = new Date();
    d.setDate(d.getDate() - 7);
    return formatLocalIsoDate(d);
  });
  const [endDate, setEndDate] = useState<string>(() => formatLocalIsoDate(new Date()));

  const [kelasList, setKelasList] = useState<Kelas[]>([]);
  const [selectedKelas, setSelectedKelas] = useState<string>('all');
  const [activeCategory, setActiveCategory] = useState<'santri' | 'guru'>('santri');
  const [searchKeyword, setSearchKeyword] = useState<string>('');

  const [activeReport, setActiveReport] = useState<ReportSummaryApiResponse | null>(null);
  const [santriSummary, setSantriSummary] = useState<ReportSummaryStats>(EMPTY_SUMMARY);
  const [guruSummary, setGuruSummary] = useState<ReportSummaryStats>(EMPTY_SUMMARY);

  const [loading, setLoading] = useState<boolean>(true);
  const [exporting, setExporting] = useState<boolean>(false);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  const [baseYear] = useState<number>(() => new Date().getFullYear());
  const yearOptions = React.useMemo(
    () => Array.from({ length: 7 }, (_, i) => baseYear - 3 + i),
    [baseYear]
  );

  const buildQueryString = useCallback(
    (roleOverride?: 'santri' | 'guru', extra?: Record<string, string>) => {
      const targetRole = isWali ? 'santri' : (roleOverride || activeCategory);
      const params = new URLSearchParams();
      params.set('period', period);
      params.set('role', targetRole);

      if (period === 'harian' || period === 'mingguan') {
        params.set('date', selectedDate);
      } else if (period === 'bulanan') {
        params.set('month', String(selectedMonth));
        params.set('year', String(selectedYear));
      } else if (period === 'semester') {
        params.set('semester_type', selectedSemesterType);
        params.set('year', String(selectedYear));
      } else if (period === 'custom') {
        params.set('tanggal_mulai', startDate);
        params.set('tanggal_selesai', endDate);
      }

      if (!isWali && targetRole === 'santri' && selectedKelas !== 'all') {
        params.set('kelas_id', selectedKelas);
      }
      if (searchKeyword.trim() && !roleOverride) {
        params.set('search', searchKeyword.trim());
      }
      if (extra) {
        Object.entries(extra).forEach(([k, v]) => params.set(k, v));
      }
      return params.toString();
    },
    [
      isWali,
      activeCategory,
      period,
      selectedDate,
      selectedMonth,
      selectedYear,
      selectedSemesterType,
      startDate,
      endDate,
      selectedKelas,
      searchKeyword,
    ]
  );

  // Fetch initial classes
  useEffect(() => {
    if (!isWali) {
      api
        .get<ApiResponse<Kelas[]>>('/kelas/?per_page=50')
        .then((res) => {
          if (res && res.data) setKelasList(res.data);
        })
        .catch((err) => console.error('Gagal mengambil kelas:', err));
    }
  }, [isWali]);

  // Fetch synchronized report summary & preview rows from backend
  const fetchData = useCallback(async () => {
    setLoading(true);
    try {
      if (isWali) {
        const activeQs = buildQueryString('santri');
        const activeRes = await api.get<ReportSummaryApiResponse>(`/reports/summary?${activeQs}`);
        setActiveReport(activeRes);
        setSantriSummary(activeRes?.summary || EMPTY_SUMMARY);
        setGuruSummary(EMPTY_SUMMARY);
      } else {
        const activeQs = buildQueryString(undefined);
        const otherRole: 'santri' | 'guru' = activeCategory === 'santri' ? 'guru' : 'santri';
        const otherQs = buildQueryString(otherRole);

        const [activeRes, otherRes] = await Promise.all([
          api.get<ReportSummaryApiResponse>(`/reports/summary?${activeQs}`),
          api.get<ReportSummaryApiResponse>(`/reports/summary?${otherQs}`).catch(() => null),
        ]);

        setActiveReport(activeRes);
        if (activeCategory === 'santri') {
          setSantriSummary(activeRes?.summary || EMPTY_SUMMARY);
          if (otherRes?.summary) setGuruSummary(otherRes.summary);
        } else {
          setGuruSummary(activeRes?.summary || EMPTY_SUMMARY);
          if (otherRes?.summary) setSantriSummary(otherRes.summary);
        }
      }
    } catch (err: any) {
      console.error('Error fetching laporan data:', err);
      showToast('error', err?.message || 'Gagal memuat data rekapitulasi laporan');
    } finally {
      setLoading(false);
    }
  }, [buildQueryString, activeCategory, isWali]);

  useEffect(() => {
    fetchData();
  }, [fetchData]);

  // Backend-synchronized Export (CSV / PDF)
  const handleBackendExport = async (format: 'csv' | 'pdf') => {
    try {
      setExporting(true);
      const qs = buildQueryString(undefined, { format });
      const { blob, filename } = await api.downloadBlob(`/reports/export?${qs}`);

      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      const fallbackName = `Rekap_Presensi_${activeCategory.toUpperCase()}_${period.toUpperCase()}_${
        activeReport?.metadata?.start_date || selectedDate
      }.${format}`;
      link.setAttribute('download', filename || fallbackName);
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      URL.revokeObjectURL(url);

      showToast(
        'success',
        `Laporan ${period.toUpperCase()} (${activeCategory.toUpperCase()}) berhasil diekspor ke ${format.toUpperCase()}.`
      );
    } catch (err: any) {
      showToast('error', `Gagal mengekspor ${format.toUpperCase()}: ${err?.message || 'Kesalahan server'}`);
    } finally {
      setExporting(false);
    }
  };

  // Client-Side Print-Ready Excel (.xls) aligned with active columns & rows
  const handleExportExcel = () => {
    try {
      setExporting(true);
      const meta = activeReport?.metadata;
      const cols = activeReport?.columns || [];
      const rowData = activeReport?.rows || [];
      const sum = activeReport?.summary || EMPTY_SUMMARY;

      const kelasNamaStr = meta?.kelas_nama || 'Semua Kelas';
      const periodeDetail = meta ? `${meta.start_date} s/d ${meta.end_date}` : `${startDate} s/d ${endDate}`;
      const cetakTime = meta?.tanggal_cetak || new Date().toLocaleString('id-ID') + ' WIB';

      let tableHtml = `<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">
      <head>
        <meta http-equiv="content-type" content="application/vnd.ms-excel; charset=UTF-8">
        <style>
          body { font-family: Calibri, Arial, sans-serif; padding: 20px; }
          .header-box { margin-bottom: 20px; }
          .title { font-size: 16pt; font-weight: bold; color: #064E3B; }
          .meta { font-size: 11pt; color: #333333; margin-top: 4px; }
          table { border-collapse: collapse; width: 100%; margin-top: 15px; }
          th { background-color: #064E3B; color: #ffffff; padding: 10px 8px; border: 1px solid #042f24; font-size: 10pt; text-align: left; }
          td { padding: 8px; border: 1px solid #cbd5e1; font-size: 10pt; }
          .summary-card { margin-top: 25px; border-collapse: collapse; width: 350px; }
          .summary-card th { background-color: #065F46; color: white; padding: 8px; font-size: 10pt; }
          .summary-card td { padding: 6px 10px; border: 1px solid #cbd5e1; font-size: 10pt; }
        </style>
      </head>
      <body>
        <div class="header-box">
          <div class="title">REKAPITULASI PRESENSI ${activeCategory.toUpperCase()} (${(meta?.period_label || period).toUpperCase()})</div>
          <div class="meta"><b>PERIODE / TANGGAL:</b> ${periodeDetail}</div>
          <div class="meta"><b>BULAN / TAHUN / SEMESTER:</b> ${meta?.bulan || '-'} / ${meta?.tahun || '-'} / ${meta?.semester || '-'}</div>
          <div class="meta"><b>KELAS / ROMBEL:</b> ${kelasNamaStr}</div>
          <div class="meta"><b>TANGGAL CETAK:</b> ${cetakTime}</div>
        </div>
        <table>
          <thead>
            <tr>${cols.map((c) => `<th>${c}</th>`).join('')}</tr>
          </thead>
          <tbody>
            ${rowData
              .map(
                (r) =>
                  `<tr>${r
                    .map((cell) => `<td>${cell === null || cell === undefined ? '-' : String(cell)}</td>`)
                    .join('')}</tr>`
              )
              .join('')}
          </tbody>
        </table>
        <br/>
        <table class="summary-card">
          <thead><tr><th colspan="2">RINGKASAN TOTAL KEHADIRAN</th></tr></thead>
          <tbody>
            <tr><td>Total Hadir / Masuk</td><td><b>${sum.hadir}</b></td></tr>
            <tr><td>Total Izin</td><td><b>${sum.izin}</b></td></tr>
            <tr><td>Total Sakit</td><td><b>${sum.sakit}</b></td></tr>
            <tr><td>Total Alfa</td><td><b>${sum.alfa}</b></td></tr>
            <tr style="background:#f1f5f9;"><td><b>Total Akumulasi Log</b></td><td><b>${sum.total_records}</b></td></tr>
          </tbody>
        </table>
      </body></html>`;

      const blob = new Blob([tableHtml], { type: 'application/vnd.ms-excel;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.setAttribute('href', url);
      link.setAttribute(
        'download',
        `Laporan_Siap_Cetak_${activeCategory.toUpperCase()}_${period.toUpperCase()}_${meta?.start_date || selectedDate}.xls`
      );
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      URL.revokeObjectURL(url);

      showToast('success', `Dokumen siap cetak Excel (${activeCategory.toUpperCase()}) berhasil diunduh.`);
    } catch (err: any) {
      showToast('error', `Gagal mengekspor Excel: ${err.message}`);
    } finally {
      setExporting(false);
    }
  };

  const columns = activeReport?.columns || [];
  const rows = activeReport?.rows || [];
  const activeSummary = activeReport?.summary || EMPTY_SUMMARY;
  const activeMeta = activeReport?.metadata;

  const renderStatusBadge = (val: string) => {
    const upper = val.toUpperCase();
    const cls =
      upper === 'HADIR'
        ? 'badge-emerald'
        : upper === 'TERLAMBAT'
        ? 'badge-gold'
        : upper === 'ALFA' || upper === 'TIDAK_HADIR'
        ? 'badge-danger'
        : 'badge-secondary';
    return <span className={`badge ${cls}`}>{upper}</span>;
  };

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* Toast Feedback */}
      {feedback && (
        <div
          style={{
            position: 'fixed',
            top: '24px',
            right: '24px',
            zIndex: 9999,
            padding: '14px 20px',
            borderRadius: '12px',
            backgroundColor: feedback.type === 'success' ? 'var(--emerald-800)' : 'var(--danger-color)',
            color: '#fff',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            boxShadow: '0 10px 25px rgba(0,0,0,0.2)',
            animation: 'slideDown 0.3s ease',
          }}
        >
          {feedback.type === 'success' ? <CheckCircle2 size={20} /> : <AlertTriangle size={20} />}
          <span style={{ fontSize: '0.92rem', fontWeight: 600 }}>{feedback.message}</span>
        </div>
      )}

      {/* Header Bar */}
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'flex-start',
          flexWrap: 'wrap',
          gap: '16px',
        }}
      >
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
            <span
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                justifyContent: 'center',
                width: '36px',
                height: '36px',
                borderRadius: '10px',
                background: 'rgba(13, 92, 58, 0.1)',
                color: 'var(--emerald-700)',
              }}
            >
              <BarChart3 size={20} />
            </span>
            <h1 style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
              Rekapitulasi & Laporan Statistik
            </h1>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', margin: 0 }}>
            Filter Harian, Mingguan, Bulanan, hingga Semester dengan ekspor PDF & CSV tersinkronisasi backend.
          </p>
        </div>

        {/* Export Buttons */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
          <button
            onClick={fetchData}
            disabled={loading}
            className="btn btn-secondary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
            title="Muat ulang data"
          >
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
            Segarkan
          </button>

          <button
            data-testid="export-pdf-btn"
            onClick={() => handleBackendExport('pdf')}
            disabled={exporting || loading}
            className="btn btn-primary"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              backgroundColor: '#b91c1c',
              borderColor: '#b91c1c',
            }}
          >
            <FileDown size={16} />
            Ekspor PDF
          </button>

          <button
            data-testid="export-csv-btn"
            onClick={() => handleBackendExport('csv')}
            disabled={exporting || loading}
            className="btn btn-secondary"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              borderColor: 'var(--emerald-600)',
              color: 'var(--emerald-800)',
            }}
          >
            <FileText size={16} />
            Ekspor CSV
          </button>

          <button
            data-testid="export-excel-btn"
            onClick={handleExportExcel}
            disabled={exporting || loading}
            className="btn btn-primary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
          >
            <FileSpreadsheet size={16} />
            Ekspor Excel (.xls)
          </button>
        </div>
      </div>

      {/* KPI Statistic Cards */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))',
          gap: '16px',
        }}
      >
        {/* Santri Attendance Rate */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(13, 92, 58, 0.1)',
              color: 'var(--emerald-600)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Users size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Kehadiran Santri
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {santriSummary.persentase_kehadiran}%
              </span>
              <span style={{ fontSize: '0.82rem', color: 'var(--emerald-700)', fontWeight: 600 }}>
                {santriSummary.hadir} / {santriSummary.total_records}
              </span>
            </div>
            <div style={{ width: '100%', height: '6px', background: '#e2e8f0', borderRadius: '4px', marginTop: '8px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${santriSummary.persentase_kehadiran}%`,
                  height: '100%',
                  background: 'var(--emerald-600)',
                  borderRadius: '4px',
                }}
              />
            </div>
          </div>
        </div>

        {/* Guru Attendance Rate */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(217, 119, 6, 0.1)',
              color: 'var(--gold-600)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <GraduationCap size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Kehadiran Asatidz
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {guruSummary.persentase_kehadiran}%
              </span>
              <span style={{ fontSize: '0.82rem', color: 'var(--gold-700)', fontWeight: 600 }}>
                {guruSummary.hadir} / {guruSummary.total_records} tercatat
              </span>
            </div>
            <div style={{ width: '100%', height: '6px', background: '#e2e8f0', borderRadius: '4px', marginTop: '8px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${guruSummary.persentase_kehadiran}%`,
                  height: '100%',
                  background: 'var(--gold-500)',
                  borderRadius: '4px',
                }}
              />
            </div>
          </div>
        </div>

        {/* ArcFace AI Accuracy */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(59, 130, 246, 0.1)',
              color: '#2563eb',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Sparkles size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Akurasi Biometrik ArcFace
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {santriSummary.total_records === 0 || santriSummary.avg_ai_confidence === 0
                  ? '0%'
                  : `${santriSummary.avg_ai_confidence}%`}
              </span>
              <span
                className={`badge ${
                  santriSummary.total_records > 0 && santriSummary.avg_ai_confidence > 0
                    ? 'badge-emerald'
                    : 'badge-slate'
                }`}
                style={{ fontSize: '0.72rem' }}
              >
                {santriSummary.total_records > 0 && santriSummary.avg_ai_confidence > 0 ? 'Cosine High' : 'N/A'}
              </span>
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
              {santriSummary.total_records > 0 && santriSummary.avg_ai_confidence > 0
                ? 'Threshold matching >= 0.60'
                : 'Belum ada transaksi absensi terdata'}
            </span>
          </div>
        </div>

        {/* Total Events Recorded */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(16, 185, 129, 0.1)',
              color: 'var(--emerald-700)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Clock size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Total Log Terfilter
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {activeSummary.total_records}
              </span>
              <span style={{ fontSize: '0.82rem', color: 'var(--text-muted)' }}>
                Log ({activeSummary.total_unik} {activeCategory === 'santri' ? 'Santri' : 'Guru'})
              </span>
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
              {activeMeta
                ? `${activeMeta.period_label} • ${activeMeta.semester}`
                : 'Presensi otomatis CCTV & Mobile'}
            </span>
          </div>
        </div>
      </div>

      {/* Filter and Period Selector Bar */}
      <div
        className="card"
        style={{
          padding: '18px 24px',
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
          {/* Period Mode Buttons: Harian, Mingguan, Bulanan, Semester, Custom */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '0.85rem', fontWeight: 700, color: 'var(--text-secondary)', marginRight: '6px' }}>
              Periode Laporan:
            </span>
            {(
              [
                { key: 'harian', label: 'Harian' },
                { key: 'mingguan', label: 'Mingguan' },
                { key: 'bulanan', label: 'Bulanan' },
                { key: 'semester', label: 'Semester' },
                { key: 'custom', label: 'Rentang Kustom' },
              ] as const
            ).map((opt) => (
              <button
                key={opt.key}
                data-testid={`report-period-${opt.key}`}
                onClick={() => setPeriod(opt.key)}
                className={`btn btn-sm ${period === opt.key ? 'btn-primary' : 'btn-secondary'}`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          {/* Dynamic Filter Parameter Controls per Period */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
            {(period === 'harian' || period === 'mingguan') && (
              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Calendar size={15} style={{ color: 'var(--text-secondary)' }} />
                <span style={{ fontSize: '0.8rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                  {period === 'harian' ? 'Tanggal:' : 'Pekan Tanggal:'}
                </span>
                <input
                  data-testid="report-date-input"
                  type="date"
                  value={selectedDate}
                  onChange={(e) => setSelectedDate(e.target.value)}
                  className="form-control"
                  style={{ padding: '6px 10px', fontSize: '0.88rem' }}
                />
              </div>
            )}

            {period === 'bulanan' && (
              <>
                <select
                  data-testid="report-month-select"
                  value={selectedMonth}
                  onChange={(e) => setSelectedMonth(Number(e.target.value))}
                  className="form-control"
                  style={{ padding: '6px 10px', fontSize: '0.88rem', minWidth: '140px' }}
                >
                  {MONTH_OPTIONS.map((m) => (
                    <option key={m.value} value={m.value}>
                      {m.label}
                    </option>
                  ))}
                </select>
                <select
                  data-testid="report-year-select"
                  value={selectedYear}
                  onChange={(e) => setSelectedYear(Number(e.target.value))}
                  className="form-control"
                  style={{ padding: '6px 10px', fontSize: '0.88rem', minWidth: '100px' }}
                >
                  {yearOptions.map((y) => (
                    <option key={y} value={y}>
                      {y}
                    </option>
                  ))}
                </select>
              </>
            )}

            {period === 'semester' && (
              <>
                <select
                  data-testid="report-semester-select"
                  value={selectedSemesterType}
                  onChange={(e) => setSelectedSemesterType(e.target.value as 'ganjil' | 'genap')}
                  className="form-control"
                  style={{ padding: '6px 10px', fontSize: '0.88rem', minWidth: '160px' }}
                >
                  <option value="ganjil">Semester Ganjil (Jul-Des)</option>
                  <option value="genap">Semester Genap (Jan-Jun)</option>
                </select>
                <select
                  data-testid="report-year-select"
                  value={selectedYear}
                  onChange={(e) => setSelectedYear(Number(e.target.value))}
                  className="form-control"
                  style={{ padding: '6px 10px', fontSize: '0.88rem', minWidth: '100px' }}
                >
                  {yearOptions.map((y) => (
                    <option key={y} value={y}>
                      Tahun {y}
                    </option>
                  ))}
                </select>
              </>
            )}

            {period === 'custom' && (
              <>
                <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                  <Calendar size={15} style={{ color: 'var(--text-secondary)' }} />
                  <input
                    data-testid="report-start-date-input"
                    type="date"
                    value={startDate}
                    onChange={(e) => setStartDate(e.target.value)}
                    className="form-control"
                    style={{ padding: '6px 10px', fontSize: '0.88rem' }}
                  />
                </div>
                <span style={{ color: 'var(--text-muted)', fontSize: '0.85rem' }}>s/d</span>
                <input
                  data-testid="report-end-date-input"
                  type="date"
                  value={endDate}
                  onChange={(e) => setEndDate(e.target.value)}
                  className="form-control"
                  style={{ padding: '6px 10px', fontSize: '0.88rem' }}
                />
              </>
            )}
          </div>
        </div>

        {/* Active Scope Info Pill */}
        {activeMeta && (
          <div
            data-testid="report-scope-summary"
            style={{
              display: 'flex',
              flexWrap: 'wrap',
              gap: '12px',
              fontSize: '0.8rem',
              color: 'var(--emerald-900)',
              backgroundColor: 'rgba(13, 92, 58, 0.06)',
              border: '1px solid rgba(13, 92, 58, 0.14)',
              borderRadius: '10px',
              padding: '8px 14px',
              fontWeight: 600,
            }}
          >
            <span>Periode: {activeMeta.period_label}</span>
            <span>• Rentang: {activeMeta.start_date} s/d {activeMeta.end_date}</span>
            {activeMeta.hari !== '-' && <span>• Hari: {activeMeta.hari}</span>}
            <span>• Bulan: {activeMeta.bulan}</span>
            <span>• {activeMeta.semester}</span>
          </div>
        )}

        {/* Secondary Filter: Kelas, Search & Entity Selector */}
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
            borderTop: '1px solid rgba(0,0,0,0.06)',
            paddingTop: '14px',
          }}
        >
          {/* Category Tabs: Santri vs Guru (Khusus Non-Wali) */}
          {!isWali ? (
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <button
                data-testid="report-role-santri"
                onClick={() => setActiveCategory('santri')}
                className={`btn btn-sm ${activeCategory === 'santri' ? 'btn-primary' : 'btn-secondary'}`}
                style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
              >
                <Users size={14} />
                Presensi Santri ({santriSummary.total_records})
              </button>
              <button
                data-testid="report-role-guru"
                onClick={() => setActiveCategory('guru')}
                className={`btn btn-sm ${activeCategory === 'guru' ? 'btn-primary' : 'btn-secondary'}`}
                style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
              >
                <GraduationCap size={14} />
                Presensi Asatidz ({guruSummary.total_records})
              </button>
            </div>
          ) : (
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <span
                className="badge badge-emerald"
                style={{ display: 'inline-flex', alignItems: 'center', gap: '6px', padding: '6px 14px', fontSize: '0.85rem' }}
              >
                <Users size={14} />
                Rekapan Presensi Ananda
              </span>
            </div>
          )}

          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flex: 1, justifyContent: 'flex-end', minWidth: '280px' }}>
            {/* Kelas filter (only for Santri non-Wali) */}
            {!isWali && activeCategory === 'santri' && (
              <select
                data-testid="report-kelas-select"
                value={selectedKelas}
                onChange={(e) => setSelectedKelas(e.target.value)}
                className="form-control"
                style={{ maxWidth: '200px', padding: '6px 10px', fontSize: '0.88rem' }}
              >
                <option value="all">Semua Rombel Kelas</option>
                {kelasList.map((k) => (
                  <option key={k.id} value={k.id}>
                    {k.nama_kelas}
                  </option>
                ))}
              </select>
            )}

            {/* Search Box */}
            <div style={{ position: 'relative', width: '220px' }}>
              <Search
                size={16}
                style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }}
              />
              <input
                type="text"
                placeholder={activeCategory === 'santri' ? 'Cari santri / guru / NIS...' : 'Cari nama guru / NIP...'}
                value={searchKeyword}
                onChange={(e) => setSearchKeyword(e.target.value)}
                className="form-control"
                style={{ paddingLeft: '32px', paddingRight: '10px', paddingBlock: '6px', fontSize: '0.88rem' }}
              />
            </div>
          </div>
        </div>
      </div>

      {/* Attendance Distribution Mini Badges */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(140px, 1fr))',
          gap: '12px',
        }}
      >
        <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid var(--emerald-600)' }}>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>HADIR TEPAT</span>
          <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--emerald-800)' }}>
            {activeSummary.hadir_tepat}
          </div>
        </div>
        <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid var(--gold-500)' }}>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>TERLAMBAT</span>
          <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--gold-700)' }}>
            {activeSummary.terlambat}
          </div>
        </div>
        <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid #3b82f6' }}>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>IZIN RESMI</span>
          <div style={{ fontSize: '1.4rem', fontWeight: 800, color: '#1d4ed8' }}>
            {activeSummary.izin}
          </div>
        </div>
        <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid #8b5cf6' }}>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>SAKIT</span>
          <div style={{ fontSize: '1.4rem', fontWeight: 800, color: '#6d28d9' }}>
            {activeSummary.sakit}
          </div>
        </div>
        <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid var(--danger-color)' }}>
          <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>TIDAK HADIR / ALFA</span>
          <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--danger-color)' }}>
            {activeSummary.alfa}
          </div>
        </div>
      </div>

      {/* Main Dynamic Table Preview (exact sync with CSV & PDF export columns) */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div
          style={{
            padding: '16px 20px',
            borderBottom: '1px solid rgba(0,0,0,0.06)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '8px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <h3 style={{ margin: 0, fontSize: '1.05rem', fontWeight: 700, color: 'var(--text-main)' }}>
              {activeCategory === 'santri'
                ? `Tabel Rincian Presensi Santri (${activeMeta?.period_label || period})`
                : `Tabel Rincian Presensi Asatidz (${activeMeta?.period_label || period})`}
            </h3>
            <span className="badge badge-emerald">{rows.length} Baris</span>
          </div>

          <span style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
            Kolom tabel & isi ekspor PDF/CSV tersinkronisasi ({activeMeta?.start_date || selectedDate} s/d{' '}
            {activeMeta?.end_date || selectedDate})
          </span>
        </div>

        <div style={{ overflowX: 'auto' }}>
          <table data-testid="report-preview-table" className="table" style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead>
              <tr style={{ background: 'rgba(0,0,0,0.02)' }}>
                {columns.map((col) => (
                  <th
                    key={col}
                    style={{
                      padding: '12px 14px',
                      fontSize: '0.78rem',
                      fontWeight: 700,
                      textTransform: 'uppercase',
                      textAlign: ['No', 'Status', 'Hadir', 'Izin', 'Sakit', 'Alfa', '% Hadir'].includes(col)
                        ? 'center'
                        : 'left',
                      whiteSpace: 'nowrap',
                    }}
                  >
                    {col}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={Math.max(1, columns.length)} style={{ textAlign: 'center', padding: '36px' }}>
                    <div className="spinner" style={{ margin: '0 auto 12px' }} />
                    <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>
                      Memuat rekapitulasi presensi...
                    </p>
                  </td>
                </tr>
              ) : rows.length === 0 ? (
                <tr>
                  <td colSpan={Math.max(1, columns.length)} style={{ textAlign: 'center', padding: '48px 20px' }}>
                    <AlertTriangle size={32} style={{ color: 'var(--gold-500)', margin: '0 auto 10px' }} />
                    <p style={{ fontWeight: 600, color: 'var(--text-main)', margin: '0 0 4px' }}>
                      Belum ada data
                    </p>
                    <p style={{ color: 'var(--text-secondary)', fontSize: '0.85rem', margin: 0 }}>
                      Coba ubah filter periode, tanggal/bulan/semester, atau rombel kelas di atas.
                    </p>
                  </td>
                </tr>
              ) : (
                rows.map((row, rIdx) => (
                  <tr key={rIdx} style={{ borderBottom: '1px solid rgba(0,0,0,0.04)' }}>
                    {row.map((cell, cIdx) => {
                      const colName = columns[cIdx] || '';
                      const valStr = cell === null || cell === undefined ? '-' : String(cell);
                      const isCentered = ['No', 'Status', 'Hadir', 'Izin', 'Sakit', 'Alfa', '% Hadir', 'Total Log', 'Total Sesi'].includes(colName);
                      const isBoldCol = colName.startsWith('Nama') || colName === '% Hadir';

                      return (
                        <td
                          key={cIdx}
                          style={{
                            padding: '11px 14px',
                            fontSize: '0.84rem',
                            textAlign: isCentered ? 'center' : 'left',
                            fontWeight: isBoldCol ? 700 : 500,
                            color: colName === 'Nama Guru' ? 'var(--emerald-800)' : 'var(--text-main)',
                            whiteSpace: colName === 'Keterangan' ? 'normal' : 'nowrap',
                          }}
                        >
                          {colName === 'Status' ? renderStatusBadge(valStr) : valStr}
                        </td>
                      );
                    })}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};

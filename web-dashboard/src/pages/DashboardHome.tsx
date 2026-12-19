import React, { useState, useEffect, useMemo } from 'react';
import {
  Users,
  GraduationCap,
  Video,
  CheckCircle2,
  ArrowUpRight,
  ScanFace,
  Sparkles,
  Activity,
  Clock,
  Calendar,
  FileCheck,
  HeartPulse,
  AlertTriangle,
  FileText,
  RotateCcw,
  RefreshCw,
  Power,
  Loader2,
} from 'lucide-react';
import { api, getApiBaseUrl } from '../services/api';
import { useAuth } from '../context/AuthContext';
import { DrillDownStatsModal } from '../components/dashboard/DrillDownStatsModal';
import type { DrillDownType } from '../components/dashboard/DrillDownStatsModal';
import { AttendanceDetailsModal } from '../components/dashboard/AttendanceDetailsModal';
import type { AttendanceCategory, AttendancePeriod } from '../components/dashboard/AttendanceDetailsModal';
import { formatFullHeaderDate } from '../utils/hijriDate';

const PERIOD_OPTIONS: { value: AttendancePeriod; label: string }[] = [
  { value: 'daily', label: 'Harian' },
  { value: 'weekly', label: 'Mingguan' },
  { value: 'monthly', label: 'Bulanan' },
  { value: 'yearly', label: 'Tahunan' },
];

const MONTH_OPTIONS: { value: string; label: string }[] = [
  { value: '', label: 'Semua Bulan' },
  { value: '1', label: 'Januari' },
  { value: '2', label: 'Februari' },
  { value: '3', label: 'Maret' },
  { value: '4', label: 'April' },
  { value: '5', label: 'Mei' },
  { value: '6', label: 'Juni' },
  { value: '7', label: 'Juli' },
  { value: '8', label: 'Agustus' },
  { value: '9', label: 'September' },
  { value: '10', label: 'Oktober' },
  { value: '11', label: 'November' },
  { value: '12', label: 'Desember' },
];

const SEMESTER_OPTIONS: { value: string; label: string }[] = [
  { value: '', label: 'Semua Semester' },
  { value: 'ganjil', label: 'Semester Ganjil' },
  { value: 'genap', label: 'Semester Genap' },
];

const toSafeNumber = (value: unknown, fallback = 0): number => {
  if (value === null || value === undefined || value === '') return fallback;
  const num = Number(value);
  return Number.isFinite(num) ? num : fallback;
};

const extractArrayPayload = (res: unknown): any[] => {
  if (Array.isArray(res)) return res;
  if (res && typeof res === 'object') {
    const obj = res as Record<string, unknown>;
    if (Array.isArray(obj.data)) return obj.data;
    if (Array.isArray(obj.items)) return obj.items;
  }
  return [];
};

const formatAttendanceTime = (rawTime?: unknown, rawTanggal?: unknown): string => {
  const timeStr = typeof rawTime === 'string' ? rawTime.trim() : '';
  if (timeStr) {
    // Handle ISO datetime like 2026-11-10T07:15:30 or 2026-11-10T07:15:30+07:00
    if (timeStr.includes('T')) {
      const parsed = new Date(timeStr);
      if (!Number.isNaN(parsed.getTime())) {
        return `${parsed.toLocaleTimeString('id-ID', {
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
        })} WIB`;
      }
      const afterT = timeStr.split('T')[1]?.slice(0, 8);
      if (afterT) return `${afterT} WIB`;
    }
    return timeStr.toUpperCase().includes('WIB') ? timeStr : `${timeStr} WIB`;
  }
  const tglStr = typeof rawTanggal === 'string' ? rawTanggal.trim() : '';
  return tglStr || '-';
};

const getRecentStatusStyle = (rawStatus?: unknown) => {
  const status = String(rawStatus || 'hadir').trim().toLowerCase();
  switch (status) {
    case 'hadir':
      return { badgeClass: 'badge-emerald', label: 'Tepat Waktu' };
    case 'terlambat':
      return { badgeClass: 'badge-gold', label: 'Terlambat' };
    case 'izin':
      return { badgeClass: 'badge-gold', label: 'Izin' };
    case 'sakit':
      return { badgeClass: 'badge-blue', label: 'Sakit' };
    case 'tidak_hadir':
    case 'alfa':
    case 'alpa':
      return { badgeClass: 'badge-red', label: 'Alfa' };
    default:
      return { badgeClass: 'badge-gold', label: status ? status.toUpperCase() : '-' };
  }
};

export const DashboardHome: React.FC<{ onNavigate: (tab: string) => void }> = ({ onNavigate }) => {
  const { user } = useAuth();
  const isAdmin = String(user?.role || (user as any)?.role_nama || '').toLowerCase() === 'admin';
  const [activeDrillDown, setActiveDrillDown] = useState<DrillDownType | null>(null);
  const [activeAttendanceCategory, setActiveAttendanceCategory] = useState<AttendanceCategory | null>(null);
  const [period, setPeriod] = useState<AttendancePeriod>('monthly');
  const [selectedDate, setSelectedDate] = useState<string>('');
  const [selectedMonth, setSelectedMonth] = useState<string>('');
  const [selectedYear, setSelectedYear] = useState<string>('');
  const [selectedSemester, setSelectedSemester] = useState<string>('');
  const [baseYears] = useState<number[]>(() => {
    const cur = new Date().getFullYear();
    return [cur + 1, cur, cur - 1, cur - 2, cur - 3, cur - 4];
  });
  const [isInitialStatsLoading, setIsInitialStatsLoading] = useState<boolean>(true);
  const [isLoadingRecap, setIsLoadingRecap] = useState<boolean>(true);
  const [isLoadingRecent, setIsLoadingRecent] = useState<boolean>(true);
  const [timeStr, setTimeStr] = useState<string>('');
  const [dateStr, setDateStr] = useState<string>('');

  const yearOptions = useMemo(() => {
    const set = new Set<number>(baseYears);
    const parsed = Number(selectedYear);
    if (selectedYear && Number.isFinite(parsed) && parsed >= 1990 && parsed <= 2100) {
      set.add(parsed);
    }
    return Array.from(set).sort((a, b) => b - a);
  }, [baseYears, selectedYear]);

  const hasCustomTimeFilters = Boolean(
    selectedDate || selectedMonth || selectedYear || selectedSemester
  );

  const handleSelectPeriod = (nextPeriod: AttendancePeriod) => {
    setIsLoadingRecap(true);
    setPeriod(nextPeriod);
    if (nextPeriod === 'daily' || nextPeriod === 'weekly') {
      if (!selectedDate) {
        setSelectedMonth('');
        setSelectedYear('');
        setSelectedSemester('');
      } else {
        setSelectedMonth('');
        setSelectedSemester('');
      }
    } else if (nextPeriod === 'monthly') {
      setSelectedDate('');
      if (!selectedMonth) {
        setSelectedYear('');
        setSelectedSemester('');
      }
    } else if (nextPeriod === 'yearly') {
      setSelectedDate('');
      setSelectedMonth('');
    }
  };

  const handleDateChange = (nextDate: string) => {
    setIsLoadingRecap(true);
    setSelectedDate(nextDate);
    if (nextDate) {
      const parts = nextDate.split('-');
      if (parts.length === 3) {
        const yNum = Number(parts[0]);
        const mNum = Number(parts[1]);
        if (Number.isFinite(yNum) && Number.isFinite(mNum)) {
          setSelectedYear(String(yNum));
          setSelectedMonth(String(mNum));
          setSelectedSemester(mNum >= 7 ? 'ganjil' : 'genap');
        }
      }
      setPeriod('daily');
    } else {
      setPeriod(selectedMonth ? 'monthly' : selectedYear || selectedSemester ? 'yearly' : 'monthly');
    }
  };

  const handleMonthChange = (nextMonth: string) => {
    setIsLoadingRecap(true);
    setSelectedDate('');
    setSelectedMonth(nextMonth);
    if (nextMonth) {
      const mNum = Number(nextMonth);
      setSelectedSemester(mNum >= 7 ? 'ganjil' : 'genap');
      if (!selectedYear) {
        setSelectedYear(String(new Date().getFullYear()));
      }
      setPeriod('monthly');
    } else {
      setPeriod(selectedYear || selectedSemester ? 'yearly' : 'monthly');
    }
  };

  const handleYearChange = (nextYear: string) => {
    setIsLoadingRecap(true);
    setSelectedDate('');
    setSelectedYear(nextYear);
    if (nextYear && !selectedMonth) {
      setPeriod('yearly');
    } else if (!nextYear && !selectedMonth && !selectedSemester) {
      setPeriod('monthly');
    }
  };

  const handleSemesterChange = (nextSemester: string) => {
    setIsLoadingRecap(true);
    setSelectedDate('');
    setSelectedSemester(nextSemester);
    if (nextSemester) {
      let monthStillValid = Boolean(selectedMonth);
      if (selectedMonth) {
        const mNum = Number(selectedMonth);
        if ((nextSemester === 'ganjil' && mNum < 7) || (nextSemester === 'genap' && mNum > 6)) {
          setSelectedMonth('');
          monthStillValid = false;
        }
      }
      if (!selectedYear) {
        setSelectedYear(String(new Date().getFullYear()));
      }
      if (!monthStillValid) {
        setPeriod('yearly');
      }
    } else if (!selectedMonth && !selectedYear) {
      setPeriod('monthly');
    }
  };

  const handleResetFilters = () => {
    setIsLoadingRecap(true);
    setSelectedDate('');
    setSelectedMonth('');
    setSelectedYear('');
    setSelectedSemester('');
    setPeriod('monthly');
  };

  useEffect(() => {
    const updateTime = () => {
      const now = new Date();
      setTimeStr(
        now.toLocaleTimeString('id-ID', {
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
        })
      );
      setDateStr(formatFullHeaderDate(now));
    };

    updateTime();
    const interval = setInterval(updateTime, 1000);
    return () => clearInterval(interval);
  }, []);

  const [stats, setStats] = useState({
    total_santri: 0,
    total_guru: 0,
    total_kelas: 0,
    total_kamera: 0,
    santri_hadir_hari_ini: 0,
    santri_tidak_hadir_hari_ini: 0,
    guru_hadir_hari_ini: 0,
    guru_tidak_hadir_hari_ini: 0,
    kamera_aktif: 0,
    izin_pending: 0,
    akun_menunggu_verifikasi: 0,
    persen_hadir: 0,
    persen_izin: 0,
    persen_alfa: 0,
    persen_sakit: 0,
    rekap_hadir: 0,
    rekap_izin: 0,
    rekap_alfa: 0,
    rekap_sakit: 0,
    rekap_total: 0,
    unique_hadir: 0,
    unique_izin: 0,
    unique_alfa: 0,
    unique_sakit: 0,
    period_label: 'Bulanan',
    period_start: '',
    period_end: '',
    semester: '',
  });

  const [recentAttendances, setRecentAttendances] = useState<any[]>([]);
  const [recentRole, setRecentRole] = useState<'santri' | 'guru'>('santri');
  const [recentDateLabel, setRecentDateLabel] = useState<string>(() =>
    new Date().toISOString().slice(0, 10)
  );
  const [previewKamera, setPreviewKamera] = useState<{
    id: number;
    nama: string;
    lokasi: string;
    online: boolean;
    fps?: number | null;
  } | null>(null);
  const [previewStreamError, setPreviewStreamError] = useState<boolean>(false);
  const [previewStreamKey, setPreviewStreamKey] = useState<number>(() => Date.now());
  const [cvLabReachable, setCvLabReachable] = useState<boolean>(false);
  const [cvLabRunning, setCvLabRunning] = useState<boolean>(false);
  const [cvLabMode, setCvLabMode] = useState<'lab_active' | 'monitoring'>('lab_active');
  const [scheduleStatus, setScheduleStatus] = useState<{
    strict_schedule_attendance: boolean;
    active_schedules_count: number;
    active_schedules: Array<{
      jadwal_id: number;
      kelas_nama: string;
      guru_nama: string;
      mata_pelajaran_nama: string;
      jam_mulai: string;
      jam_selesai: string;
    }>;
  } | null>(null);
  const [cvControlBusy, setCvControlBusy] = useState<boolean>(false);
  const [cvControlNotice, setCvControlNotice] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const fetchCameraLiveStatus = async (isActiveCheck: () => boolean) => {
    try {
      const liveRes = await api.get<any>('/kamera/live-status');
      if (!isActiveCheck() || !liveRes) return;

      const cams = Array.isArray(liveRes.cameras) ? liveRes.cameras : [];
      const activeCam = cams.find((c: any) => c.online) || cams[0] || null;
      setPreviewKamera(activeCam);
      if (liveRes.schedule_status && typeof liveRes.schedule_status === 'object') {
        setScheduleStatus(liveRes.schedule_status);
      }
      if (liveRes.cv_lab && typeof liveRes.cv_lab === 'object') {
        setCvLabReachable(Boolean(liveRes.cv_lab.reachable));
        setCvLabRunning(Boolean(liveRes.cv_lab.running));
        if (liveRes.cv_lab.mode === 'monitoring' || liveRes.cv_lab.mode === 'lab_active') {
          setCvLabMode(liveRes.cv_lab.mode);
        }
      }
      if (activeCam?.online) {
        setPreviewStreamError(false);
      }
      setStats((prev) => ({
        ...prev,
        total_kamera: toSafeNumber(liveRes.total_kamera, prev.total_kamera),
        kamera_aktif: toSafeNumber(liveRes.kamera_aktif, prev.kamera_aktif),
      }));
    } catch {
      // Fallback aman ke nilai dari /dashboard/stats
    }
  };

  const handleDashboardToggleCamera = async () => {
    if (!isAdmin || cvControlBusy) return;
    setCvControlBusy(true);
    setCvControlNotice(null);
    try {
      if (cvLabRunning || stats.kamera_aktif > 0) {
        const res = await api.post<any>('/kamera/cv-lab/stop', {});
        setCvLabReachable(true);
        setCvLabRunning(false);
        setPreviewStreamError(false);
        setStats((prev) => ({ ...prev, kamera_aktif: 0 }));
        setCvControlNotice({ type: 'success', message: res?.message || 'Kamera dimatikan.' });
      } else {
        const res = await api.post<any>('/kamera/cv-lab/start', {});
        setCvLabReachable(true);
        setCvLabRunning(Boolean(res?.running ?? true));
        if (res?.mode === 'monitoring' || res?.mode === 'lab_active') {
          setCvLabMode(res.mode);
        }
        setPreviewStreamError(false);
        setPreviewStreamKey(Date.now());
        setStats((prev) => ({ ...prev, kamera_aktif: 1 }));
        setCvControlNotice({ type: 'success', message: res?.message || 'Kamera dinyalakan.' });
      }
      await fetchCameraLiveStatus(() => true);
    } catch (err: any) {
      setCvControlNotice({ type: 'error', message: err?.message || 'Gagal mengontrol kamera CV Lab.' });
    } finally {
      setCvControlBusy(false);
    }
  };

  const handleDashboardSwitchMode = async (nextMode: 'lab_active' | 'monitoring') => {
    if (!isAdmin || cvControlBusy || cvLabMode === nextMode) return;
    setCvControlBusy(true);
    setCvControlNotice(null);
    try {
      const res = await api.post<any>('/kamera/cv-lab/mode', { mode: nextMode });
      const resolvedMode = res?.mode === 'monitoring' ? 'monitoring' : 'lab_active';
      setCvLabMode(resolvedMode);
      setCvControlNotice({
        type: 'success',
        message: res?.message || `Mode diubah ke ${resolvedMode === 'lab_active' ? 'Lab Aktif' : 'Monitoring'}.`,
      });
    } catch (err: any) {
      setCvControlNotice({ type: 'error', message: err?.message || 'Gagal mengubah mode kamera.' });
    } finally {
      setCvControlBusy(false);
    }
  };

  useEffect(() => {
    // Memanggil endpoint statistik utama /dashboard/stats?... dengan fallback /dashboard/summary
    let active = true;
    const fetchStats = async () => {
      const params = new URLSearchParams({ period });
      if (selectedDate) params.set('date', selectedDate);
      if (selectedMonth) params.set('month', selectedMonth);
      if (selectedYear) params.set('year', selectedYear);
      if (selectedSemester) params.set('semester', selectedSemester);
      const queryString = params.toString();

      try {
        let data: any = null;
        try {
          data = await api.get(`/dashboard/stats?${queryString}`);
        } catch {
          data = await api.get(`/dashboard/summary?${queryString}`);
        }
        if (data && typeof data === 'object' && active) {
          const rSummary = data?.rekap_absensi && typeof data.rekap_absensi === 'object' ? data.rekap_absensi : {};
          setStats({
            total_santri: toSafeNumber(data?.total_santri, 0),
            total_guru: toSafeNumber(data?.total_guru, 0),
            total_kelas: toSafeNumber(data?.total_kelas, 0),
            total_kamera: toSafeNumber(data?.total_kamera, 0),
            santri_hadir_hari_ini: toSafeNumber(data?.santri_hadir_hari_ini ?? data?.santri_hadir, 0),
            santri_tidak_hadir_hari_ini: toSafeNumber(data?.santri_tidak_hadir_hari_ini, 0),
            guru_hadir_hari_ini: toSafeNumber(data?.guru_hadir_hari_ini ?? data?.guru_hadir, 0),
            guru_tidak_hadir_hari_ini: toSafeNumber(data?.guru_tidak_hadir_hari_ini, 0),
            kamera_aktif: toSafeNumber(data?.kamera_aktif, 0),
            izin_pending: toSafeNumber(data?.izin_pending, 0),
            akun_menunggu_verifikasi: toSafeNumber(data?.akun_menunggu_verifikasi, 0),
            persen_hadir: toSafeNumber(rSummary?.hadir?.percentage ?? data?.persen_hadir, 0),
            persen_izin: toSafeNumber(rSummary?.izin?.percentage ?? data?.persen_izin, 0),
            persen_alfa: toSafeNumber(rSummary?.alfa?.percentage ?? data?.persen_alfa, 0),
            persen_sakit: toSafeNumber(rSummary?.sakit?.percentage ?? data?.persen_sakit, 0),
            rekap_hadir: toSafeNumber(rSummary?.hadir?.count ?? data?.rekap_hadir, 0),
            rekap_izin: toSafeNumber(rSummary?.izin?.count ?? data?.rekap_izin, 0),
            rekap_alfa: toSafeNumber(rSummary?.alfa?.count ?? data?.rekap_alfa, 0),
            rekap_sakit: toSafeNumber(rSummary?.sakit?.count ?? data?.rekap_sakit, 0),
            rekap_total: toSafeNumber(data?.rekap_total ?? rSummary?.total, 0),
            unique_hadir: toSafeNumber(rSummary?.hadir?.unique_santri ?? data?.rekap_hadir, 0),
            unique_izin: toSafeNumber(rSummary?.izin?.unique_santri ?? data?.rekap_izin, 0),
            unique_alfa: toSafeNumber(rSummary?.alfa?.unique_santri ?? data?.rekap_alfa, 0),
            unique_sakit: toSafeNumber(rSummary?.sakit?.unique_santri ?? data?.rekap_sakit, 0),
            period_label: String(
              data?.period_label ||
                rSummary?.period_label ||
                PERIOD_OPTIONS.find((p) => p.value === period)?.label ||
                'Bulanan'
            ),
            period_start: String(data?.period_start || rSummary?.start_date || ''),
            period_end: String(data?.period_end || rSummary?.end_date || ''),
            semester: String(data?.semester || rSummary?.semester || ''),
          });
        }
      } catch (err) {
        console.error('Gagal mengambil data statistik dashboard:', err);
      } finally {
        if (active) {
          setIsLoadingRecap(false);
          setIsInitialStatsLoading(false);
        }
      }
    };

    fetchStats();
    fetchCameraLiveStatus(() => active);
    const camInterval = setInterval(() => {
      fetchCameraLiveStatus(() => active);
    }, 10000);
    return () => {
      active = false;
      clearInterval(camInterval);
    };
  }, [period, selectedDate, selectedMonth, selectedYear, selectedSemester]);

  const handleSelectRecentRole = (nextRole: 'santri' | 'guru') => {
    if (nextRole !== recentRole) {
      setIsLoadingRecent(true);
      setRecentRole(nextRole);
    }
  };

  useEffect(() => {
    let active = true;
    api
      .get<any>(`/dashboard/recent-activities?role=${recentRole}&limit=8`)
      .then((res) => {
        if (!active) return;
        const list = extractArrayPayload(res);
        setRecentAttendances(list.filter((item) => item && typeof item === 'object').slice(0, 8));
        if (res && typeof res.date === 'string' && res.date.trim()) {
          setRecentDateLabel(res.date.trim());
        }
      })
      .catch(() => {
        if (active) setRecentAttendances([]);
      })
      .finally(() => {
        if (active) setIsLoadingRecent(false);
      });
    return () => {
      active = false;
    };
  }, [recentRole]);

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* ── Top Bar: Jam, Tanggal, Tahun & Status CCTV 1 Aktif ── */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '16px',
          backgroundColor: 'var(--bg-card)',
          padding: '12px 20px',
          borderRadius: 'var(--radius-lg)',
          border: '1px solid var(--border-subtle)',
          boxShadow: 'var(--shadow-sm)',
        }}
      >
        {/* Left: CCTV Status & Telemetry Badge (Live Synced with Backend 8000 / CV Lab 8765) */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flexWrap: 'wrap' }}>
          <button
            type="button"
            onClick={() => onNavigate('cctv_live')}
            title="Buka Halaman CCTV Live"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              padding: '6px 14px',
              borderRadius: 'var(--radius-full)',
              backgroundColor: stats.kamera_aktif > 0 ? '#f0fdf4' : '#fffbeb',
              border: stats.kamera_aktif > 0 ? '1px solid #bbf7d0' : '1px solid #fde68a',
              fontSize: '0.80rem',
              fontWeight: 700,
              color: stats.kamera_aktif > 0 ? '#166534' : '#92400e',
              cursor: 'pointer',
            }}
          >
            <span
              style={{
                width: '8px',
                height: '8px',
                borderRadius: '50%',
                backgroundColor: stats.kamera_aktif > 0 ? '#22c55e' : '#f59e0b',
                boxShadow: stats.kamera_aktif > 0 ? '0 0 8px #22c55e' : '0 0 6px #f59e0b',
                display: 'inline-block',
              }}
            />
            <Video size={15} />
            <span>
              {stats.kamera_aktif > 0
                ? `CCTV ${stats.kamera_aktif} Aktif`
                : `Kamera Standby (0 / ${stats.total_kamera})`}
            </span>
          </button>

          <div
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
              fontSize: '0.80rem',
              color: 'var(--text-secondary)',
              fontWeight: 600,
            }}
          >
            <Activity size={15} color="var(--emerald-600)" />
            <span>AI Face Recognition & Telemetri Real-Time</span>
          </div>
        </div>

        {/* Right: Live Clock & Full Date (Masehi & Hijriah) */}
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
            backgroundColor: 'var(--emerald-50)',
            padding: '6px 14px',
            borderRadius: 'var(--radius-md)',
            border: '1px solid var(--emerald-200)',
          }}
        >
          <Clock size={18} color="var(--emerald-700)" />
          <div style={{ display: 'flex', flexDirection: 'column', textAlign: 'right' }}>
            <span style={{ fontSize: '0.88rem', fontWeight: 800, color: 'var(--emerald-800)', letterSpacing: '0.02em' }}>
              {timeStr} WIB
            </span>
            <span style={{ fontSize: '0.70rem', fontWeight: 600, color: 'var(--emerald-600)' }}>
              {dateStr}
            </span>
          </div>
        </div>
      </div>

      {/* Welcome Hero Banner with Islamic Aesthetic */}
      <div
        style={{
          borderRadius: 'var(--radius-xl)',
          background: 'linear-gradient(135deg, var(--emerald-800) 0%, var(--emerald-950) 100%)',
          color: '#ffffff',
          padding: '36px 32px',
          position: 'relative',
          overflow: 'hidden',
          boxShadow: 'var(--shadow-lg)',
          border: '1px solid rgba(245, 158, 11, 0.25)',
        }}
      >
        {/* Subtle Decorative Pattern */}
        <div
          style={{
            position: 'absolute',
            top: 0,
            right: 0,
            width: '400px',
            height: '100%',
            backgroundImage: 'radial-gradient(circle at 70% 30%, rgba(245, 158, 11, 0.20) 0%, transparent 60%)',
            pointerEvents: 'none',
          }}
        />

        <div style={{ maxWidth: '750px', position: 'relative', zIndex: 2 }}>
          <div
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
              backgroundColor: 'rgba(245, 158, 11, 0.15)',
              border: '1px solid rgba(245, 158, 11, 0.40)',
              color: 'var(--gold-300)',
              padding: '4px 12px',
              borderRadius: 'var(--radius-full)',
              fontSize: '0.78rem',
              fontWeight: 700,
              textTransform: 'uppercase',
              letterSpacing: '0.05em',
              marginBottom: '14px',
            }}
          >
            <Sparkles size={14} color="var(--gold-400)" />
            <span>ABSENSI PPSALSAMA — AI CCTV ATTENDANCE ONLINE</span>
          </div>

          <h2 className="font-brand" style={{ fontSize: '1.95rem', fontWeight: 800, letterSpacing: '0.04em', marginBottom: '8px' }}>
            Ahlan wa Sahlan, Administrator Pondok
          </h2>
          <p style={{ color: 'rgba(255, 255, 255, 0.85)', fontSize: '0.96rem', lineHeight: 1.6, marginBottom: '22px' }}>
            Pemantauan presensi santri otomatis berbasis <strong>YOLOv8n-face + Deep SORT (Spatial-Temporal) + ArcFace</strong> beroperasi melalui layanan kamera terintegrasi CV Lab &amp; Backend FastAPI.
          </p>

          <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flexWrap: 'wrap' }}>
            <button
              onClick={() => onNavigate('cctv_live')}
              className="btn btn-gold"
              style={{ padding: '10px 20px' }}
            >
              <Video size={18} />
              <span>Buka CCTV Live Stream</span>
            </button>

            <button
              onClick={() => onNavigate('face_enrollment')}
              style={{
                backgroundColor: 'rgba(255, 255, 255, 0.12)',
                color: '#ffffff',
                border: '1px solid rgba(255, 255, 255, 0.25)',
                padding: '10px 20px',
                borderRadius: 'var(--radius-md)',
                fontSize: '0.90rem',
                fontWeight: 600,
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                cursor: 'pointer',
              }}
            >
              <ScanFace size={18} color="var(--gold-300)" />
              <span>Registrasi Wajah Santri</span>
            </button>
          </div>
        </div>
      </div>

      {/* ── Banner Notifikasi Approval Akun Baru (Jika Ada Pendaftar dari Mobile/Web) ── */}
      {stats.akun_menunggu_verifikasi > 0 && (
        <div
          style={{
            background: 'linear-gradient(135deg, #fffbeb 0%, #fef3c7 100%)',
            border: '1.5px solid #fde68a',
            borderRadius: 'var(--radius-md)',
            padding: '16px 22px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: '16px',
            boxShadow: '0 4px 16px rgba(217, 119, 6, 0.08)',
            flexWrap: 'wrap',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
            <div
              style={{
                width: '40px',
                height: '40px',
                borderRadius: '50%',
                background: '#f59e0b',
                color: '#ffffff',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                flexShrink: 0,
              }}
            >
              <Activity size={22} />
            </div>
            <div>
              <div style={{ fontWeight: 800, fontSize: '0.98rem', color: '#92400e' }}>
                Antrean Approval Akun: {stats.akun_menunggu_verifikasi} Pengguna Baru Menunggu Verifikasi
              </div>
              <div style={{ fontSize: '0.82rem', color: '#78350f', marginTop: '2px' }}>
                Pengguna baru yang mendaftar lewat aplikasi Mobile/Web (seperti Moh. Farhan) memerlukan persetujuan Admin agar dapat aktif dan login.
              </div>
            </div>
          </div>

          <button
            onClick={() => onNavigate('approval_akun')}
            className="btn btn-primary"
            style={{
              backgroundColor: 'var(--gold-600)',
              color: '#ffffff',
              whiteSpace: 'nowrap',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              padding: '10px 18px',
              fontWeight: 700,
            }}
          >
            <span>Buka Antrean Approval</span>
            <ArrowUpRight size={16} />
          </button>
        </div>
      )}

      {/* KPI Stat Cards Grid (Interactive Drill-Down) */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))',
          gap: '20px',
        }}
      >
        {isInitialStatsLoading ? (
          [0, 1, 2, 3].map((idx) => (
            <div
              key={`kpi-skeleton-${idx}`}
              className="card"
              aria-busy="true"
              style={{
                padding: '22px',
                border: '1px solid var(--border-subtle)',
                display: 'flex',
                flexDirection: 'column',
                gap: '14px',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                <div className="skeleton-box" style={{ height: '14px', width: '52%' }} />
                <div className="skeleton-box" style={{ height: '42px', width: '42px', borderRadius: 'var(--radius-md)' }} />
              </div>
              <div className="skeleton-box" style={{ height: '32px', width: '74%' }} />
              <div className="skeleton-box" style={{ height: '12px', width: '88%' }} />
            </div>
          ))
        ) : (
          <>
            {/* Card 1: Presensi Santri (Santri Hadir Hari Ini vs Total Santri Terdaftar) */}
            <div
              className="card"
              style={{
                padding: '22px',
                cursor: 'pointer',
                transition: 'all 0.2s ease',
                border: '1px solid var(--border-subtle)',
                position: 'relative',
              }}
              onClick={() => setActiveDrillDown('santri_hadir')}
              onMouseEnter={(e) => (e.currentTarget.style.borderColor = 'var(--emerald-600)')}
              onMouseLeave={(e) => (e.currentTarget.style.borderColor = 'var(--border-subtle)')}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '14px' }}>
                <span style={{ fontSize: '0.84rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                  Santri Hadir Hari Ini
                </span>
                <div style={{ width: '42px', height: '42px', borderRadius: 'var(--radius-md)', backgroundColor: 'var(--emerald-50)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <Users size={22} color="var(--emerald-700)" />
                </div>
              </div>
              <div style={{ fontSize: '1.9rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '6px' }}>
                {stats.santri_hadir_hari_ini} <span style={{ fontSize: '0.95rem', fontWeight: 500, color: 'var(--text-muted)' }}>/ {stats.total_santri} Santri Terdaftar</span>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px', fontSize: '0.78rem', color: stats.santri_hadir_hari_ini > 0 ? 'var(--emerald-600)' : 'var(--text-secondary)', fontWeight: 600 }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: '6px', flex: 1, minWidth: '180px' }}>
                  <CheckCircle2 size={14} color={stats.santri_hadir_hari_ini > 0 ? 'var(--emerald-600)' : 'var(--text-muted)'} style={{ flexShrink: 0 }} />
                  <span style={{ lineHeight: 1.4 }}>
                    {stats.total_santri > 0
                      ? `${Math.round((stats.santri_hadir_hari_ini / stats.total_santri) * 100)}% Hadir (${stats.santri_hadir_hari_ini} Hadir, ${Math.max(0, stats.total_santri - stats.santri_hadir_hari_ini)} Belum Absen)`
                      : '0% Hadir (Belum ada santri terdaftar)'}
                  </span>
                </div>
                <span style={{ color: 'var(--text-secondary)', fontSize: '0.74rem', whiteSpace: 'nowrap' }}>Rincian &rarr;</span>
              </div>
            </div>

            {/* Card 2: Guru Hadir Hari Ini */}
            <div
              className="card"
              style={{
                padding: '22px',
                cursor: 'pointer',
                transition: 'all 0.2s ease',
                border: '1px solid var(--border-subtle)',
              }}
              onClick={() => setActiveDrillDown('guru_hadir')}
              onMouseEnter={(e) => (e.currentTarget.style.borderColor = '#2563eb')}
              onMouseLeave={(e) => (e.currentTarget.style.borderColor = 'var(--border-subtle)')}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '14px' }}>
                <span style={{ fontSize: '0.84rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                  Dewan Guru Hadir
                </span>
                <div style={{ width: '42px', height: '42px', borderRadius: 'var(--radius-md)', backgroundColor: '#eff6ff', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <GraduationCap size={22} color="#2563eb" />
                </div>
              </div>
              <div style={{ fontSize: '1.9rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '6px' }}>
                {stats.guru_hadir_hari_ini} <span style={{ fontSize: '0.95rem', fontWeight: 500, color: 'var(--text-muted)' }}>/ {stats.total_guru} Asatidz Terdaftar</span>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px', fontSize: '0.78rem', color: '#2563eb', fontWeight: 600 }}>
                <span style={{ flex: 1, minWidth: '180px', lineHeight: 1.4 }}>Presensi Foto + GPS ({stats.guru_hadir_hari_ini} Hadir dari {stats.total_guru} Guru)</span>
                <span style={{ color: 'var(--text-secondary)', fontSize: '0.74rem', whiteSpace: 'nowrap' }}>Rincian &rarr;</span>
              </div>
            </div>

            {/* Card 3: Kamera AI Online */}
            <div
              className="card"
              style={{
                padding: '22px',
                cursor: 'pointer',
                transition: 'all 0.2s ease',
                border: '1px solid var(--border-subtle)',
              }}
              onClick={() => setActiveDrillDown('kamera_online')}
              onMouseEnter={(e) => (e.currentTarget.style.borderColor = '#16a34a')}
              onMouseLeave={(e) => (e.currentTarget.style.borderColor = 'var(--border-subtle)')}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '14px' }}>
                <span style={{ fontSize: '0.84rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                  Kamera AI Online
                </span>
                <div style={{ width: '42px', height: '42px', borderRadius: 'var(--radius-md)', backgroundColor: '#f0fdf4', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <Video size={22} color="#16a34a" />
                </div>
              </div>
              <div style={{ fontSize: '1.9rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '6px' }}>
                {stats.kamera_aktif} / {stats.total_kamera} <span style={{ fontSize: '0.95rem', fontWeight: 500, color: 'var(--emerald-600)' }}>Online</span>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px', fontSize: '0.78rem', color: stats.kamera_aktif > 0 ? 'var(--emerald-700)' : '#92400e', fontWeight: 600 }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                  <Activity size={14} color={stats.kamera_aktif > 0 ? '#16a34a' : '#d97706'} />
                  <span>
                    {stats.kamera_aktif > 0
                      ? `${previewKamera?.nama || 'Proxy Backend 8000 / CV Lab 8765'}${previewKamera?.fps ? ` (${previewKamera.fps} FPS)` : ''}`
                      : 'Kamera belum aktif / offline'}
                  </span>
                </div>
                <span style={{ color: 'var(--text-secondary)', fontSize: '0.74rem', whiteSpace: 'nowrap' }}>Status &rarr;</span>
              </div>
            </div>

            {/* Card 4: Antrean Perizinan & Persetujuan */}
            <div
              className="card"
              style={{
                padding: '22px',
                cursor: 'pointer',
                transition: 'all 0.2s ease',
                border: '1px solid var(--border-subtle)',
                background: 'linear-gradient(135deg, #ffffff 0%, var(--emerald-50) 100%)',
              }}
              onClick={() => setActiveDrillDown('rekap_izin')}
              onMouseEnter={(e) => (e.currentTarget.style.borderColor = 'var(--gold-500)')}
              onMouseLeave={(e) => (e.currentTarget.style.borderColor = 'var(--border-subtle)')}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '14px' }}>
                <span style={{ fontSize: '0.84rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                  Perizinan Pending
                </span>
                <div style={{ width: '42px', height: '42px', borderRadius: 'var(--radius-md)', backgroundColor: '#fef3c7', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <FileCheck size={22} color="#d97706" />
                </div>
              </div>
              <div style={{ fontSize: '1.9rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '6px' }}>
                {stats.izin_pending} <span style={{ fontSize: '0.95rem', fontWeight: 500, color: '#b45309' }}>Surat Izin</span>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px', fontSize: '0.78rem', color: 'var(--emerald-700)', fontWeight: 700 }}>
                <span>Verifikasi &amp; Setujui Izin</span>
                <span style={{ color: 'var(--text-secondary)', fontSize: '0.74rem', whiteSpace: 'nowrap' }}>Buka &rarr;</span>
              </div>
            </div>
          </>
        )}
      </div>

      {/* ── Widget Rekap Absensi Global Dinamis & Interaktif (4 Kategori + Filter Periode) ── */}
      <div
        className="card"
        style={{
          padding: '24px',
          background: 'linear-gradient(135deg, #ffffff 0%, #f8fafc 100%)',
          border: '1px solid var(--border-subtle)',
        }}
      >
        <div
          style={{
            display: 'flex',
            flexDirection: 'column',
            gap: '14px',
            marginBottom: '20px',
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
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
              <h3 style={{ fontSize: '1.15rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
                Rekap Absensi Global ({stats.period_label})
              </h3>
              <span
                style={{
                  fontSize: '0.74rem',
                  fontWeight: 700,
                  padding: '3px 10px',
                  borderRadius: '9999px',
                  backgroundColor: 'var(--emerald-50)',
                  color: 'var(--emerald-700)',
                  border: '1px solid var(--emerald-200)',
                }}
              >
                {isInitialStatsLoading
                  ? 'Memuat...'
                  : `${stats.rekap_total} Catatan • ${
                      period === 'daily' && !selectedDate ? 'Hari Ini' : stats.period_label
                    }`}
              </span>
              {isLoadingRecap && (
                <span style={{ fontSize: '0.74rem', fontWeight: 600, color: 'var(--gold-600)' }}>
                  Memperbarui data...
                </span>
              )}
            </div>

            {/* Filter Periode: Tab Switcher (Harian, Mingguan, Bulanan, Tahunan) */}
            <div
              role="tablist"
              aria-label="Filter Periode Rekap Absensi"
              style={{
                display: 'inline-flex',
                backgroundColor: '#f1f5f9',
                padding: '4px',
                borderRadius: '12px',
                border: '1px solid #e2e8f0',
                gap: '4px',
                flexWrap: 'wrap',
              }}
            >
              {PERIOD_OPTIONS.map((opt) => {
                const isActive = period === opt.value;
                return (
                  <button
                    key={opt.value}
                    type="button"
                    role="tab"
                    aria-selected={isActive}
                    onClick={() => handleSelectPeriod(opt.value)}
                    style={{
                      padding: '7px 14px',
                      borderRadius: '8px',
                      border: 'none',
                      fontSize: '0.80rem',
                      fontWeight: 700,
                      cursor: 'pointer',
                      transition: 'all 0.15s ease',
                      backgroundColor: isActive ? 'var(--emerald-700)' : 'transparent',
                      color: isActive ? '#ffffff' : 'var(--text-secondary)',
                      boxShadow: isActive ? '0 2px 6px rgba(6, 78, 59, 0.25)' : 'none',
                    }}
                  >
                    {opt.label}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Interactive Toolbar Kontrol Parameter Waktu: Tanggal, Bulan, Tahun & Semester */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              flexWrap: 'wrap',
              gap: '10px',
              padding: '10px 14px',
              borderRadius: '12px',
              backgroundColor: '#f8fafc',
              border: '1px solid #e2e8f0',
            }}
          >
            <div style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}>
              <Calendar size={14} color="var(--emerald-600)" />
              <label
                htmlFor="rekap-filter-date"
                style={{ fontSize: '0.75rem', fontWeight: 700, color: '#475569' }}
              >
                Tanggal:
              </label>
              <input
                id="rekap-filter-date"
                type="date"
                aria-label="Filter Tanggal Spesifik"
                value={selectedDate}
                onChange={(e) => handleDateChange(e.target.value)}
                style={{
                  border: `1px solid ${selectedDate ? 'var(--emerald-600)' : '#cbd5e1'}`,
                  borderRadius: '8px',
                  padding: '5px 9px',
                  fontSize: '0.78rem',
                  fontWeight: 600,
                  color: '#0f172a',
                  backgroundColor: selectedDate ? 'var(--emerald-50)' : '#ffffff',
                  outline: 'none',
                  cursor: 'pointer',
                }}
              />
            </div>

            <div style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}>
              <label
                htmlFor="rekap-filter-month"
                style={{ fontSize: '0.75rem', fontWeight: 700, color: '#475569' }}
              >
                Bulan:
              </label>
              <select
                id="rekap-filter-month"
                aria-label="Filter Bulan Rekap"
                value={selectedMonth}
                onChange={(e) => handleMonthChange(e.target.value)}
                style={{
                  border: `1px solid ${selectedMonth ? 'var(--emerald-600)' : '#cbd5e1'}`,
                  borderRadius: '8px',
                  padding: '5px 10px',
                  fontSize: '0.78rem',
                  fontWeight: 600,
                  color: '#0f172a',
                  backgroundColor: selectedMonth ? 'var(--emerald-50)' : '#ffffff',
                  outline: 'none',
                  cursor: 'pointer',
                }}
              >
                {MONTH_OPTIONS.map((opt) => (
                  <option key={`month-${opt.value || 'all'}`} value={opt.value}>
                    {opt.label}
                  </option>
                ))}
              </select>
            </div>

            <div style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}>
              <label
                htmlFor="rekap-filter-year"
                style={{ fontSize: '0.75rem', fontWeight: 700, color: '#475569' }}
              >
                Tahun:
              </label>
              <select
                id="rekap-filter-year"
                aria-label="Filter Tahun Rekap"
                value={selectedYear}
                onChange={(e) => handleYearChange(e.target.value)}
                style={{
                  border: `1px solid ${selectedYear ? 'var(--emerald-600)' : '#cbd5e1'}`,
                  borderRadius: '8px',
                  padding: '5px 10px',
                  fontSize: '0.78rem',
                  fontWeight: 600,
                  color: '#0f172a',
                  backgroundColor: selectedYear ? 'var(--emerald-50)' : '#ffffff',
                  outline: 'none',
                  cursor: 'pointer',
                }}
              >
                <option value="">Tahun Berjalan</option>
                {yearOptions.map((y) => (
                  <option key={`year-${y}`} value={String(y)}>
                    {y}
                  </option>
                ))}
              </select>
            </div>

            <div style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}>
              <label
                htmlFor="rekap-filter-semester"
                style={{ fontSize: '0.75rem', fontWeight: 700, color: '#475569' }}
              >
                Semester:
              </label>
              <select
                id="rekap-filter-semester"
                aria-label="Filter Semester Rekap"
                value={selectedSemester}
                onChange={(e) => handleSemesterChange(e.target.value)}
                style={{
                  border: `1px solid ${selectedSemester ? 'var(--emerald-600)' : '#cbd5e1'}`,
                  borderRadius: '8px',
                  padding: '5px 10px',
                  fontSize: '0.78rem',
                  fontWeight: 600,
                  color: '#0f172a',
                  backgroundColor: selectedSemester ? 'var(--emerald-50)' : '#ffffff',
                  outline: 'none',
                  cursor: 'pointer',
                }}
              >
                {SEMESTER_OPTIONS.map((opt) => (
                  <option key={`sem-${opt.value || 'all'}`} value={opt.value}>
                    {opt.label}
                  </option>
                ))}
              </select>
            </div>

            {hasCustomTimeFilters && (
              <button
                type="button"
                onClick={handleResetFilters}
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '5px',
                  padding: '5px 10px',
                  borderRadius: '8px',
                  border: '1px solid #fecaca',
                  backgroundColor: '#fef2f2',
                  color: '#b91c1c',
                  fontSize: '0.76rem',
                  fontWeight: 700,
                  cursor: 'pointer',
                }}
              >
                <RotateCcw size={13} />
                <span>Reset</span>
              </button>
            )}

            <span
              style={{
                marginLeft: 'auto',
                fontSize: '0.75rem',
                color: '#64748b',
                fontWeight: 600,
              }}
            >
              {stats.period_start
                ? stats.period_start === stats.period_end
                  ? `Aktif: ${stats.period_start}`
                  : `Rentang: ${stats.period_start} s/d ${stats.period_end}`
                : 'Periode aktif'}
              {stats.semester ? ` • ${stats.semester}` : ''}
            </span>
          </div>
        </div>

        {/* 4 Circular Progress Indicators (Hadir, Izin, Alfa, Sakit) */}
        {isInitialStatsLoading ? (
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))',
              gap: '16px',
            }}
          >
            {[0, 1, 2, 3].map((idx) => (
              <div
                key={`recap-skeleton-${idx}`}
                aria-busy="true"
                style={{
                  padding: '18px',
                  borderRadius: '16px',
                  backgroundColor: '#ffffff',
                  border: '1.5px solid #e2e8f0',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '16px',
                }}
              >
                <div className="skeleton-box" style={{ width: '68px', height: '68px', borderRadius: '50%', flexShrink: 0 }} />
                <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: '8px' }}>
                  <div className="skeleton-box" style={{ height: '14px', width: '50%' }} />
                  <div className="skeleton-box" style={{ height: '18px', width: '75%' }} />
                  <div className="skeleton-box" style={{ height: '12px', width: '65%' }} />
                </div>
              </div>
            ))}
          </div>
        ) : (
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))',
              gap: '16px',
              opacity: isLoadingRecap ? 0.65 : 1,
              transition: 'opacity 0.2s ease',
            }}
          >
            {(
              [
                {
                  key: 'hadir' as AttendanceCategory,
                  label: 'HADIR',
                  subtitle: 'Tepat Waktu / Terlambat',
                  pct: stats.persen_hadir,
                  count: stats.rekap_hadir,
                  unique: stats.unique_hadir,
                  color: '#16a34a',
                  bgSoft: '#f0fdf4',
                  borderSoft: '#bbf7d0',
                  icon: <CheckCircle2 size={16} color="#16a34a" />,
                },
                {
                  key: 'izin' as AttendanceCategory,
                  label: 'IZIN',
                  subtitle: 'Izin Resmi Santri',
                  pct: stats.persen_izin,
                  count: stats.rekap_izin,
                  unique: stats.unique_izin,
                  color: '#d97706',
                  bgSoft: '#fffbeb',
                  borderSoft: '#fde68a',
                  icon: <FileText size={16} color="#d97706" />,
                },
                {
                  key: 'alfa' as AttendanceCategory,
                  label: 'ALFA',
                  subtitle: 'Tanpa Keterangan',
                  pct: stats.persen_alfa,
                  count: stats.rekap_alfa,
                  unique: stats.unique_alfa,
                  color: '#dc2626',
                  bgSoft: '#fef2f2',
                  borderSoft: '#fecaca',
                  icon: <AlertTriangle size={16} color="#dc2626" />,
                },
                {
                  key: 'sakit' as AttendanceCategory,
                  label: 'SAKIT',
                  subtitle: 'Keterangan Sakit / UKS',
                  pct: stats.persen_sakit,
                  count: stats.rekap_sakit,
                  unique: stats.unique_sakit,
                  color: '#2563eb',
                  bgSoft: '#eff6ff',
                  borderSoft: '#bfdbfe',
                  icon: <HeartPulse size={16} color="#2563eb" />,
                },
              ]
            ).map((item) => {
              const clampedPct = Math.max(0, Math.min(100, toSafeNumber(item.pct, 0)));
              const safeCount = toSafeNumber(item.count, 0);
              const safeUnique = toSafeNumber(item.unique, 0);
              const countDisplay =
                period === 'daily'
                  ? `${safeCount} Santri`
                  : `${safeCount} Data (${safeUnique} Santri)`;

              return (
                <div
                  key={item.key}
                  role="button"
                  tabIndex={0}
                  onClick={() => setActiveAttendanceCategory(item.key)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      setActiveAttendanceCategory(item.key);
                    }
                  }}
                  style={{
                    padding: '18px',
                    borderRadius: '16px',
                    backgroundColor: '#ffffff',
                    border: `1.5px solid ${item.borderSoft}`,
                    cursor: 'pointer',
                    transition: 'transform 0.18s ease, box-shadow 0.18s ease',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '16px',
                    boxShadow: '0 2px 10px rgba(15, 23, 42, 0.04)',
                  }}
                  onMouseEnter={(e) => {
                    e.currentTarget.style.transform = 'translateY(-2px)';
                    e.currentTarget.style.boxShadow = '0 8px 20px rgba(15, 23, 42, 0.08)';
                  }}
                  onMouseLeave={(e) => {
                    e.currentTarget.style.transform = 'translateY(0)';
                    e.currentTarget.style.boxShadow = '0 2px 10px rgba(15, 23, 42, 0.04)';
                  }}
                >
                  {/* SVG Circular Progress Indicator */}
                  <div style={{ position: 'relative', width: '68px', height: '68px', flexShrink: 0 }}>
                    <svg width="68" height="68" viewBox="0 0 36 36">
                      <path
                        d="M18 2.0845 a 15.9155 15.9155 0 0 1 0 31.831 a 15.9155 15.9155 0 0 1 0 -31.831"
                        fill="none"
                        stroke="#e2e8f0"
                        strokeWidth="3.6"
                      />
                      <path
                        d="M18 2.0845 a 15.9155 15.9155 0 0 1 0 31.831 a 15.9155 15.9155 0 0 1 0 -31.831"
                        fill="none"
                        stroke={item.color}
                        strokeWidth="3.6"
                        strokeDasharray={`${clampedPct}, 100`}
                        strokeLinecap="round"
                        style={{ transition: 'stroke-dasharray 0.55s cubic-bezier(0.22, 1, 0.36, 1)' }}
                      />
                    </svg>
                    <div
                      style={{
                        position: 'absolute',
                        inset: 0,
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        fontSize: '0.78rem',
                        fontWeight: 800,
                        color: item.color,
                      }}
                    >
                      {clampedPct}%
                    </div>
                  </div>

                  {/* Label, Student Count & Action Hint */}
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '6px', marginBottom: '4px' }}>
                      {item.icon}
                      <span style={{ fontSize: '0.84rem', fontWeight: 800, color: item.color, letterSpacing: '0.03em' }}>
                        {item.label}
                      </span>
                    </div>
                    <div style={{ fontSize: '1.02rem', fontWeight: 800, color: 'var(--text-main)' }}>
                      {countDisplay}
                    </div>
                    <div style={{ fontSize: '0.72rem', color: 'var(--text-secondary)', marginTop: '2px' }}>
                      {item.subtitle}
                    </div>
                    <div
                      style={{
                        marginTop: '6px',
                        fontSize: '0.72rem',
                        fontWeight: 700,
                        color: item.color,
                      }}
                    >
                      Lihat Rincian &rarr;
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Main Content Grid: Live Feed & Recent Records */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(360px, 1fr))', gap: '24px' }}>
        {/* Left: Recent Attendance Feed (Today Only, Santri / Guru Toggle) */}
        <div className="card" style={{ padding: '24px' }}>
          <div
            style={{
              display: 'flex',
              alignItems: 'flex-start',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '12px',
              marginBottom: '16px',
            }}
          >
            <div>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                <h3 style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--text-main)' }}>
                  Aktivitas Presensi Terkini
                </h3>
                <span
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '4px',
                    padding: '3px 9px',
                    borderRadius: '999px',
                    backgroundColor: '#f0fdf4',
                    border: '1px solid #bbf7d0',
                    color: '#166534',
                    fontSize: '0.72rem',
                    fontWeight: 700,
                  }}
                >
                  <Clock size={12} />
                  <span>Hari Ini • {recentDateLabel}</span>
                </span>
              </div>
              <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)', marginTop: '4px' }}>
                {recentRole === 'santri'
                  ? 'Pencatatan kehadiran santri hari ini via AI CCTV kamera & koreksi manual'
                  : 'Pencatatan kehadiran asatidz/guru hari ini via GPS Geofence & koreksi manual'}
              </p>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
              <div
                role="group"
                aria-label="Filter Peran Aktivitas Presensi Terkini"
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  backgroundColor: '#f1f5f9',
                  padding: '3px',
                  borderRadius: '999px',
                  border: '1px solid #e2e8f0',
                }}
              >
                <button
                  id="recent-role-santri"
                  type="button"
                  aria-pressed={recentRole === 'santri'}
                  onClick={() => handleSelectRecentRole('santri')}
                  style={{
                    padding: '5px 14px',
                    borderRadius: '999px',
                    border: 'none',
                    fontSize: '0.78rem',
                    fontWeight: 700,
                    cursor: 'pointer',
                    backgroundColor: recentRole === 'santri' ? 'var(--emerald-700)' : 'transparent',
                    color: recentRole === 'santri' ? '#ffffff' : '#475569',
                    transition: 'all var(--transition-fast)',
                  }}
                >
                  Santri
                </button>
                <button
                  id="recent-role-guru"
                  type="button"
                  aria-pressed={recentRole === 'guru'}
                  onClick={() => handleSelectRecentRole('guru')}
                  style={{
                    padding: '5px 14px',
                    borderRadius: '999px',
                    border: 'none',
                    fontSize: '0.78rem',
                    fontWeight: 700,
                    cursor: 'pointer',
                    backgroundColor: recentRole === 'guru' ? 'var(--emerald-700)' : 'transparent',
                    color: recentRole === 'guru' ? '#ffffff' : '#475569',
                    transition: 'all var(--transition-fast)',
                  }}
                >
                  Guru
                </button>
              </div>

              <button
                id="btn-lihat-rekap-recent"
                type="button"
                onClick={() =>
                  onNavigate(recentRole === 'guru' ? 'presensi_santri:guru' : 'presensi_santri:santri')
                }
                style={{
                  background: 'none',
                  border: 'none',
                  color: 'var(--emerald-700)',
                  fontSize: '0.84rem',
                  fontWeight: 700,
                  display: 'flex',
                  alignItems: 'center',
                  gap: '4px',
                  cursor: 'pointer',
                }}
              >
                <span>Lihat Rekap</span>
                <ArrowUpRight size={16} />
              </button>
            </div>
          </div>

          {/* Table of Records, Loading Skeleton, or Empty State */}
          {isLoadingRecent ? (
            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }} aria-busy="true">
              {[0, 1, 2].map((idx) => (
                <div
                  key={`recent-skeleton-${idx}`}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    padding: '12px 16px',
                    borderRadius: 'var(--radius-md)',
                    backgroundColor: 'var(--bg-app)',
                    border: '1px solid var(--border-subtle)',
                    gap: '12px',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flex: 1 }}>
                    <div className="skeleton-box" style={{ width: '40px', height: '40px', borderRadius: '50%', flexShrink: 0 }} />
                    <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: '6px' }}>
                      <div className="skeleton-box" style={{ height: '14px', width: '48%' }} />
                      <div className="skeleton-box" style={{ height: '12px', width: '68%' }} />
                    </div>
                  </div>
                  <div className="skeleton-box" style={{ height: '24px', width: '78px' }} />
                </div>
              ))}
            </div>
          ) : recentAttendances.length === 0 ? (
            <div
              style={{
                padding: '36px 16px',
                textAlign: 'center',
                backgroundColor: 'var(--bg-app)',
                borderRadius: 'var(--radius-md)',
                border: '1px dashed var(--border-subtle)',
              }}
            >
              <div style={{ fontSize: '1.8rem', marginBottom: '8px' }}>📋</div>
              <div style={{ fontWeight: 700, fontSize: '0.94rem', color: 'var(--text-main)', marginBottom: '4px' }}>
                {recentRole === 'guru'
                  ? 'Belum Ada Presensi Guru Tercatat Hari Ini'
                  : 'Belum Ada Presensi Santri Tercatat Hari Ini'}
              </div>
              <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                {recentRole === 'guru'
                  ? `Belum ada catatan kehadiran guru untuk tanggal ${recentDateLabel}.`
                  : `Sistem presensi AI siap memindai. Belum ada catatan absensi santri untuk tanggal ${recentDateLabel}.`}
              </div>
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              {recentAttendances.map((rec, idx) => {
                const isGuruItem = (rec?.role || recentRole) === 'guru';
                const fallbackLabel = isGuruItem
                  ? rec?.guru_id
                    ? `Guru #${rec.guru_id}`
                    : 'Dewan Guru'
                  : rec?.santri_id
                  ? `Santri #${rec.santri_id}`
                  : 'Santri';
                const nama =
                  String(rec?.nama || rec?.santri_nama || rec?.guru_nama || fallbackLabel).trim() ||
                  fallbackLabel;
                const initial = nama.charAt(0).toUpperCase();
                const subtitle = isGuruItem
                  ? rec?.sub_info ||
                    `${rec?.nip || '-'} • ${rec?.bidang_studi || 'Dewan Guru'} • ${
                      rec?.lokasi_kamera || rec?.metode || 'GPS Geofence'
                    }`
                  : rec?.sub_info ||
                    `${rec?.santri_nis || rec?.nis || '-'} • Kelas ${
                      rec?.kelas_nama || rec?.kelas || '-'
                    } • ${rec?.lokasi_kamera || rec?.lokasi || 'Kamera / Manual'}`;
                const waktu = formatAttendanceTime(rec?.waktu ?? rec?.waktu_masuk, rec?.tanggal);
                const rawSim = rec?.similarity_score ?? rec?.similarity ?? rec?.confidence_score;
                const hasSim =
                  rawSim !== null &&
                  rawSim !== undefined &&
                  rawSim !== '' &&
                  Number.isFinite(Number(rawSim));
                const simPct = hasSim ? (Number(rawSim) * 100).toFixed(1) : null;
                const metodeLabel = simPct
                  ? `Sim: ${simPct}%`
                  : rec?.metode || (isGuruItem ? 'GPS Geofence' : 'Input Manual');
                const statusStyle = getRecentStatusStyle(rec?.status);

                return (
                  <div
                    key={`${recentRole}-${rec?.id ?? idx}`}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      padding: '12px 16px',
                      borderRadius: 'var(--radius-md)',
                      backgroundColor: 'var(--bg-app)',
                      border: '1px solid var(--border-subtle)',
                      transition: 'background var(--transition-fast)',
                      gap: '12px',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: '12px', minWidth: 0 }}>
                      <div
                        style={{
                          width: '40px',
                          height: '40px',
                          borderRadius: '50%',
                          background: isGuruItem
                            ? 'linear-gradient(135deg, #2563eb 0%, #1d4ed8 100%)'
                            : 'linear-gradient(135deg, var(--emerald-500) 0%, var(--emerald-700) 100%)',
                          color: '#ffffff',
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          fontWeight: 700,
                          fontSize: '0.88rem',
                          flexShrink: 0,
                        }}
                      >
                        {initial}
                      </div>
                      <div style={{ minWidth: 0 }}>
                        <div style={{ fontSize: '0.90rem', fontWeight: 700, color: 'var(--text-main)' }}>
                          {nama}
                        </div>
                        <div
                          style={{
                            fontSize: '0.75rem',
                            color: 'var(--text-secondary)',
                            whiteSpace: 'nowrap',
                            overflow: 'hidden',
                            textOverflow: 'ellipsis',
                          }}
                        >
                          {subtitle}
                        </div>
                      </div>
                    </div>

                    <div style={{ display: 'flex', alignItems: 'center', gap: '14px', textAlign: 'right', flexShrink: 0 }}>
                      <div>
                        <div style={{ fontSize: '0.82rem', fontWeight: 700, color: 'var(--text-main)' }}>
                          {waktu}
                        </div>
                        <div
                          style={{
                            fontSize: '0.72rem',
                            color: simPct
                              ? 'var(--emerald-600)'
                              : metodeLabel === 'GPS Geofence'
                              ? '#2563eb'
                              : 'var(--text-muted)',
                            fontWeight: 600,
                          }}
                        >
                          {metodeLabel}
                        </div>
                      </div>

                      <span className={`badge ${statusStyle.badgeClass}`}>
                        {statusStyle.label}
                      </span>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>

        {/* Right: Camera Telemetry & Hardware Widget */}
        <div className="card" style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '18px' }}>
          <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: '12px', flexWrap: 'wrap' }}>
            <div>
              <h3 style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--text-main)' }}>
                Status IP Camera &amp; AI Engine
              </h3>
              <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)' }}>
                Preview stream melalui proxy Backend (8000) &amp; telemetri lokal
              </p>
            </div>
            <button
              type="button"
              onClick={() => onNavigate('cctv_live')}
              className="btn btn-sm btn-outline"
              style={{ display: 'inline-flex', alignItems: 'center', gap: '5px', whiteSpace: 'nowrap' }}
            >
              <span>Buka CCTV Live</span>
              <ArrowUpRight size={14} />
            </button>
          </div>

          {/* Single Unified Camera Preview Container */}
          <div
            style={{
              height: '220px',
              borderRadius: 'var(--radius-md)',
              backgroundColor: '#0f172a',
              position: 'relative',
              overflow: 'hidden',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              border: stats.kamera_aktif > 0
                ? '1.5px solid rgba(16, 185, 129, 0.45)'
                : '1px solid rgba(255, 255, 255, 0.12)',
            }}
          >
            {stats.kamera_aktif > 0 && previewKamera ? (
              previewStreamError ? (
                <div style={{ textAlign: 'center', color: '#ffffff', padding: '16px' }}>
                  <Video size={28} color="#fbbf24" style={{ margin: '0 auto 8px' }} />
                  <div style={{ fontSize: '0.86rem', fontWeight: 700 }}>
                    {previewKamera.nama} Aktif (Preview Sedang Menghubungkan)
                  </div>
                  <div style={{ display: 'flex', justifyContent: 'center', gap: '8px', marginTop: '10px', flexWrap: 'wrap' }}>
                    <button
                      type="button"
                      onClick={() => {
                        setPreviewStreamError(false);
                        setPreviewStreamKey(Date.now());
                      }}
                      className="btn btn-sm btn-gold"
                      style={{ display: 'inline-flex', alignItems: 'center', gap: '5px' }}
                    >
                      <RefreshCw size={13} /> Muat Ulang Preview
                    </button>
                    <button
                      type="button"
                      onClick={() => onNavigate('cctv_live')}
                      className="btn btn-sm btn-secondary"
                    >
                      Buka CCTV Live
                    </button>
                  </div>
                </div>
              ) : (
                <>
                  <img
                    key={previewStreamKey}
                    src={`${getApiBaseUrl()}/kamera/${previewKamera.id}/live-feed?skip_frames=2&conf=0.5&t=${previewStreamKey}`}
                    alt={previewKamera.nama}
                    style={{ width: '100%', height: '100%', objectFit: 'contain', display: 'block' }}
                    onLoad={() => setPreviewStreamError(false)}
                    onError={() => setPreviewStreamError(true)}
                  />
                  <div
                    style={{
                      position: 'absolute',
                      top: '10px',
                      left: '10px',
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px',
                      backgroundColor: 'rgba(2, 6, 23, 0.72)',
                      padding: '4px 10px',
                      borderRadius: 'var(--radius-full)',
                      border: '1px solid rgba(255, 255, 255, 0.16)',
                    }}
                  >
                    <span style={{ width: '7px', height: '7px', borderRadius: '50%', backgroundColor: '#22c55e' }} />
                    <span style={{ fontSize: '0.70rem', fontWeight: 700, color: '#ffffff' }}>
                      LIVE • {previewKamera.nama}
                    </span>
                  </div>
                </>
              )
            ) : (
              <div style={{ textAlign: 'center', color: 'rgba(255, 255, 255, 0.80)', padding: '16px' }}>
                <Video size={28} color="#f87171" style={{ margin: '0 auto 6px', opacity: 0.85 }} />
                <div style={{ fontSize: '0.86rem', fontWeight: 700, color: '#ffffff' }}>
                  Kamera Belum Aktif / Menunggu Mulai Kamera
                </div>
                <div style={{ fontSize: '0.72rem', color: 'rgba(255, 255, 255, 0.58)', marginTop: '4px', marginBottom: '12px' }}>
                  Nyalakan kamera pada CV Lab (port 8765) atau halaman CCTV Live.
                </div>
                <button
                  type="button"
                  onClick={() => onNavigate('cctv_live')}
                  className="btn btn-sm btn-gold"
                >
                  Buka CCTV Live &rarr;
                </button>
              </div>
            )}
          </div>

          {/* Telemetry Metrics */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '10px', fontSize: '0.84rem' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', paddingBottom: '8px', borderBottom: '1px solid var(--border-subtle)' }}>
              <span style={{ color: 'var(--text-secondary)' }}>Status Koneksi Kamera:</span>
              <span style={{ fontWeight: 700, color: stats.kamera_aktif > 0 ? '#15803d' : '#b45309' }}>
                {stats.kamera_aktif > 0 ? `Online / Aktif (${stats.kamera_aktif} Kamera)` : 'Offline / Menunggu Kamera'}
              </span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', paddingBottom: '8px', borderBottom: '1px solid var(--border-subtle)' }}>
              <span style={{ color: 'var(--text-secondary)' }}>Strategi Komputasi:</span>
              <span style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>Skip-Frame CPU (1:2)</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', paddingBottom: '8px', borderBottom: '1px solid var(--border-subtle)' }}>
              <span style={{ color: 'var(--text-secondary)' }}>Total Kamera Terkonfigurasi:</span>
              <span style={{ fontWeight: 700, color: 'var(--text-main)', fontFamily: 'monospace' }}>
                {stats.total_kamera} Kamera
              </span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between' }}>
              <span style={{ color: 'var(--text-secondary)' }}>Model Biometrik:</span>
              <span style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>YOLOv8n + Deep SORT + ArcFace</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <span style={{ color: 'var(--text-secondary)' }}>Mode CV Lab:</span>
              <span className={`badge ${cvLabMode === 'lab_active' ? 'badge-emerald' : 'badge-gold'}`} style={{ fontSize: '0.72rem' }}>
                {cvLabMode === 'lab_active' ? 'LAB AKTIF' : 'MONITORING'}
              </span>
            </div>
          </div>

          {scheduleStatus?.strict_schedule_attendance && (
            <div
              style={{
                padding: '10px 12px',
                borderRadius: 'var(--radius-md)',
                fontSize: '0.76rem',
                backgroundColor:
                  scheduleStatus.active_schedules_count > 0 ? '#f0fdf4' : '#fffbeb',
                border:
                  scheduleStatus.active_schedules_count > 0
                    ? '1px solid #bbf7d0'
                    : '1px solid #fde68a',
                color:
                  scheduleStatus.active_schedules_count > 0 ? '#166534' : '#92400e',
                display: 'flex',
                flexDirection: 'column',
                gap: '6px',
              }}
            >
              <div style={{ fontWeight: 700, display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '8px' }}>
                <span>
                  {scheduleStatus.active_schedules_count > 0
                    ? `Jadwal Pembelajaran Aktif: ${scheduleStatus.active_schedules_count} Sesi (WIB)`
                    : 'Belum Ada Jadwal Pembelajaran Aktif Saat Ini'}
                </span>
                {scheduleStatus.active_schedules_count === 0 && (
                  <button
                    type="button"
                    onClick={() => onNavigate('jadwal')}
                    style={{
                      background: 'none',
                      border: 'none',
                      padding: 0,
                      color: '#b45309',
                      fontWeight: 800,
                      fontSize: '0.74rem',
                      textDecoration: 'underline',
                      cursor: 'pointer',
                      whiteSpace: 'nowrap',
                    }}
                  >
                    Atur Jadwal &rarr;
                  </button>
                )}
              </div>
              <div style={{ lineHeight: 1.45 }}>
                {scheduleStatus.active_schedules_count > 0
                  ? scheduleStatus.active_schedules
                      .slice(0, 2)
                      .map(
                        (s) =>
                          `${s.kelas_nama}: ${s.mata_pelajaran_nama} (${s.guru_nama}, ${s.jam_mulai}-${s.jam_selesai})`
                      )
                      .join(' • ')
                  : 'Deteksi wajah tetap berjalan di kamera, namun pencatatan presensi ditahan sampai ada kelas, guru, mapel, dan jadwal aktif.'}
              </div>
            </div>
          )}

          {/* Admin Quick Controls: Start/Stop & Mode */}
          {isAdmin && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: '8px', paddingTop: '6px', borderTop: '1px solid var(--border-subtle)' }}>
              <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                <button
                  type="button"
                  onClick={handleDashboardToggleCamera}
                  disabled={cvControlBusy}
                  className={`btn btn-sm ${cvLabRunning || stats.kamera_aktif > 0 ? 'btn-danger' : 'btn-primary'}`}
                  style={{ flex: 1, minWidth: '140px', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}
                >
                  {cvControlBusy ? <Loader2 size={14} className="animate-spin" /> : <Power size={14} />}
                  <span>{cvLabRunning || stats.kamera_aktif > 0 ? 'Matikan Kamera' : 'Nyalakan Kamera'}</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleDashboardSwitchMode(cvLabMode === 'lab_active' ? 'monitoring' : 'lab_active')}
                  disabled={cvControlBusy || !cvLabReachable}
                  className="btn btn-sm btn-secondary"
                  style={{
                    flex: 1,
                    minWidth: '150px',
                    opacity: !cvLabReachable ? 0.6 : 1,
                    cursor: !cvLabReachable ? 'not-allowed' : 'pointer',
                  }}
                >
                  {cvLabMode === 'lab_active' ? 'Mode Monitoring' : 'Mode Lab Aktif'}
                </button>
              </div>
              {cvControlNotice && (
                <div
                  style={{
                    padding: '8px 10px',
                    borderRadius: '8px',
                    fontSize: '0.76rem',
                    fontWeight: 600,
                    backgroundColor: cvControlNotice.type === 'success' ? '#f0fdf4' : '#fef2f2',
                    color: cvControlNotice.type === 'success' ? '#166534' : '#991b1b',
                    border: cvControlNotice.type === 'success' ? '1px solid #bbf7d0' : '1px solid #fecaca',
                  }}
                >
                  {cvControlNotice.message}
                </div>
              )}
            </div>
          )}
        </div>
      </div>

      {/* Interactive Drill-Down Stats Modal */}
      {activeDrillDown && (
        <DrillDownStatsModal
          key={activeDrillDown}
          type={activeDrillDown}
          onClose={() => setActiveDrillDown(null)}
          onNavigate={onNavigate}
        />
      )}

      {/* Interactive Rekap Absensi Global Category Details Modal */}
      {activeAttendanceCategory && (
        <AttendanceDetailsModal
          key={`${activeAttendanceCategory}-${period}-${selectedDate}-${selectedMonth}-${selectedYear}-${selectedSemester}`}
          category={activeAttendanceCategory}
          period={period}
          selectedDate={selectedDate}
          selectedMonth={selectedMonth}
          selectedYear={selectedYear}
          selectedSemester={selectedSemester}
          onClose={() => setActiveAttendanceCategory(null)}
        />
      )}
    </div>
  );
};

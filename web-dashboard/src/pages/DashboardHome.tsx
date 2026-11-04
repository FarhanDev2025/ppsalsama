import React, { useState, useEffect } from 'react';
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
} from 'lucide-react';
import { api } from '../services/api';
import { DrillDownStatsModal } from '../components/dashboard/DrillDownStatsModal';
import type { DrillDownType } from '../components/dashboard/DrillDownStatsModal';
import { formatFullHeaderDate } from '../utils/hijriDate';


export const DashboardHome: React.FC<{ onNavigate: (tab: string) => void }> = ({ onNavigate }) => {
  const [activeDrillDown, setActiveDrillDown] = useState<DrillDownType | null>(null);
  const [timeStr, setTimeStr] = useState<string>('');
  const [dateStr, setDateStr] = useState<string>('');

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
  });

  const [recentAttendances, setRecentAttendances] = useState<any[]>([]);

  useEffect(() => {
    // Memanggil endpoint statistik utama /dashboard/stats dengan fallback /dashboard/summary
    const fetchStats = async () => {
      try {
        let data: any = null;
        try {
          data = await api.get('/dashboard/stats');
        } catch {
          data = await api.get('/dashboard/summary');
        }
        if (data) {
          setStats({
            total_santri: Number(data.total_santri ?? 0),
            total_guru: Number(data.total_guru ?? 0),
            total_kelas: Number(data.total_kelas ?? 0),
            total_kamera: Number(data.total_kamera ?? 0),
            santri_hadir_hari_ini: Number(data.santri_hadir_hari_ini ?? data.santri_hadir ?? 0),
            santri_tidak_hadir_hari_ini: Number(data.santri_tidak_hadir_hari_ini ?? 0),
            guru_hadir_hari_ini: Number(data.guru_hadir_hari_ini ?? data.guru_hadir ?? 0),
            guru_tidak_hadir_hari_ini: Number(data.guru_tidak_hadir_hari_ini ?? 0),
            kamera_aktif: Number(data.kamera_aktif ?? 0),
            izin_pending: Number(data.izin_pending ?? 0),
            akun_menunggu_verifikasi: Number(data.akun_menunggu_verifikasi ?? 0),
            persen_hadir: Number(data.persen_hadir ?? 0),
            persen_izin: Number(data.persen_izin ?? 0),
            persen_alfa: Number(data.persen_alfa ?? 0),
          });
        }
      } catch (err) {
        console.error('Gagal mengambil data statistik dashboard:', err);
      }
    };

    fetchStats();

    api.get<any[]>('/presensi-santri/riwayat')
      .then((data) => {
        if (Array.isArray(data)) {
          setRecentAttendances(data.slice(0, 5));
        } else {
          setRecentAttendances([]);
        }
      })
      .catch(() => {
        setRecentAttendances([]);
      });
  }, []);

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
        {/* Left: CCTV Status & Telemetry Badge */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flexWrap: 'wrap' }}>
          <div
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              padding: '6px 14px',
              borderRadius: 'var(--radius-full)',
              backgroundColor: '#f0fdf4',
              border: '1px solid #bbf7d0',
              fontSize: '0.80rem',
              fontWeight: 700,
              color: '#166534',
            }}
          >
            <span
              style={{
                width: '8px',
                height: '8px',
                borderRadius: '50%',
                backgroundColor: '#22c55e',
                boxShadow: '0 0 8px #22c55e',
                display: 'inline-block',
              }}
            />
            <Video size={15} />
            <span>CCTV 1 Aktif</span>
          </div>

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
            Pemantauan presensi santri otomatis berbasis <strong>YOLOv8 + Deep SORT + ArcFace</strong> beroperasi aktif pada IP Camera DroidCam (Infinix Note 50 Pro) dengan optimasi CPU Skip-Frame.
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
                  ? `${Math.round((stats.santri_hadir_hari_ini / stats.total_santri) * 100)}% Hadir (${stats.santri_hadir_hari_ini} Hadir, ${stats.total_santri - stats.santri_hadir_hari_ini} Belum Absen)`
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
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px', fontSize: '0.78rem', color: 'var(--emerald-700)', fontWeight: 600 }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
              <Activity size={14} color="#16a34a" />
              <span>Infinix Note 50 Pro (15 FPS)</span>
            </div>
            <span style={{ color: 'var(--text-secondary)', fontSize: '0.74rem', whiteSpace: 'nowrap' }}>Status &rarr;</span>
          </div>
        </div>

        {/* Card 4: Lingkaran Rekap Absensi Global Bulan Ini & Badge Izin Pending */}
        <div
          className="card"
          style={{
            padding: '20px 22px',
            cursor: 'pointer',
            transition: 'all 0.2s ease',
            border: '1px solid var(--border-subtle)',
            background: 'linear-gradient(135deg, #ffffff 0%, var(--emerald-50) 100%)',
          }}
          onClick={() => setActiveDrillDown('rekap_izin')}
          onMouseEnter={(e) => (e.currentTarget.style.borderColor = 'var(--gold-500)')}
          onMouseLeave={(e) => (e.currentTarget.style.borderColor = 'var(--border-subtle)')}
        >
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '10px' }}>
            <span style={{ fontSize: '0.84rem', fontWeight: 700, color: 'var(--text-secondary)' }}>
              Rekap Bulan Ini
            </span>
            <span
              style={{
                backgroundColor: '#fef3c7',
                color: '#b45309',
                fontSize: '0.72rem',
                fontWeight: 800,
                padding: '2px 8px',
                borderRadius: '9999px',
                border: '1px solid #fde68a',
              }}
            >
              {stats.izin_pending} Izin Pending
            </span>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '14px', marginBottom: '8px' }}>
            {/* Circular Ring Progress Indicator */}
            {(() => {
              const total = stats.total_santri || 0;
              const hadirPct = stats.persen_hadir ?? (total > 0 ? Math.round((stats.santri_hadir_hari_ini / total) * 100) : 0);
              const izinPct = stats.persen_izin ?? 0;
              const alfaPct = stats.persen_alfa ?? 0;
              return (
                <>
                  <div style={{ position: 'relative', width: '56px', height: '56px', flexShrink: 0 }}>
                    <svg width="56" height="56" viewBox="0 0 36 36">
                      <path
                        d="M18 2.0845 a 15.9155 15.9155 0 0 1 0 31.831 a 15.9155 15.9155 0 0 1 0 -31.831"
                        fill="none"
                        stroke="#e2e8f0"
                        strokeWidth="3.6"
                      />
                      <path
                        d="M18 2.0845 a 15.9155 15.9155 0 0 1 0 31.831 a 15.9155 15.9155 0 0 1 0 -31.831"
                        fill="none"
                        stroke="var(--emerald-600)"
                        strokeWidth="3.6"
                        strokeDasharray={`${hadirPct}, 100`}
                        strokeLinecap="round"
                      />
                    </svg>
                    <div
                      style={{
                        position: 'absolute',
                        inset: 0,
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        fontSize: '0.72rem',
                        fontWeight: 800,
                        color: 'var(--emerald-800)',
                      }}
                    >
                      {hadirPct}%
                    </div>
                  </div>

                  <div>
                    <div style={{ fontSize: '0.90rem', fontWeight: 800, color: 'var(--text-main)' }}>
                      {hadirPct}% Kehadiran
                    </div>
                    <div style={{ fontSize: '0.74rem', color: 'var(--text-secondary)' }}>
                      <span style={{ color: 'var(--emerald-700)', fontWeight: 700 }}>Hadir ({hadirPct}%)</span> •{' '}
                      <span style={{ color: 'var(--gold-600)', fontWeight: 700 }}>Izin ({izinPct}%)</span> •{' '}
                      <span style={{ color: '#dc2626', fontWeight: 700 }}>Alfa ({alfaPct}%)</span>
                    </div>
                  </div>
                </>
              );
            })()}
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', fontSize: '0.76rem', color: 'var(--emerald-700)', fontWeight: 700, paddingTop: '4px', borderTop: '1px solid rgba(0,0,0,0.05)' }}>
            <span>Verifikasi & Setujui Izin</span>
            <span style={{ fontSize: '0.74rem' }}>Buka &rarr;</span>
          </div>
        </div>
      </div>

      {/* Main Content Grid: Live Feed & Recent Records */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(360px, 1fr))', gap: '24px' }}>
        {/* Left: Recent AI Attendance Feed */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '20px' }}>
            <div>
              <h3 style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--text-main)' }}>
                Aktivitas Presensi Santri Terkini
              </h3>
              <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)' }}>
                Pencatatan real-time otomatis via AI CCTV kamera gerbang
              </p>
            </div>
            <button
              onClick={() => onNavigate('presensi_santri')}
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

          {/* Table of Records or Empty State */}
          {recentAttendances.length === 0 ? (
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
                Belum Ada Presensi Tercatat Hari Ini
              </div>
              <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                Sistem presensi AI siap memindai. Belum ada catatan absensi (0 santri terdeteksi).
              </div>
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              {recentAttendances.map((rec) => (
                <div
                  key={rec.id}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    padding: '12px 16px',
                    borderRadius: 'var(--radius-md)',
                    backgroundColor: 'var(--bg-app)',
                    border: '1px solid var(--border-subtle)',
                    transition: 'background var(--transition-fast)',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                    <div
                      style={{
                        width: '40px',
                        height: '40px',
                        borderRadius: '50%',
                        background: 'linear-gradient(135deg, var(--emerald-500) 0%, var(--emerald-700) 100%)',
                        color: '#ffffff',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        fontWeight: 700,
                        fontSize: '0.88rem',
                      }}
                    >
                      {rec.nama.charAt(0)}
                    </div>
                    <div>
                      <div style={{ fontSize: '0.90rem', fontWeight: 700, color: 'var(--text-main)' }}>
                        {rec.nama}
                      </div>
                      <div style={{ fontSize: '0.75rem', color: 'var(--text-secondary)' }}>
                        {rec.nis} • Kelas {rec.kelas} • {rec.lokasi}
                      </div>
                    </div>
                  </div>

                  <div style={{ display: 'flex', alignItems: 'center', gap: '14px', textAlign: 'right' }}>
                    <div>
                      <div style={{ fontSize: '0.82rem', fontWeight: 700, color: 'var(--text-main)' }}>
                        {rec.waktu}
                      </div>
                      <div style={{ fontSize: '0.72rem', color: 'var(--emerald-600)', fontWeight: 600 }}>
                        Sim: {(rec.similarity * 100).toFixed(1)}%
                      </div>
                    </div>

                    <span
                      className={`badge ${rec.status === 'hadir' ? 'badge-emerald' : 'badge-gold'}`}
                    >
                      {rec.status === 'hadir' ? 'Tepat Waktu' : 'Terlambat'}
                    </span>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Right: Camera Telemetry & Hardware Widget */}
        <div className="card" style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '20px' }}>
          <div>
            <h3 style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Status IP Camera & AI Engine
            </h3>
            <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)' }}>
              Telemetri perangkat kamera CCTV dan inferensi lokal
            </p>
          </div>

          {/* Camera Frame Preview */}
          <div
            style={{
              height: '190px',
              borderRadius: 'var(--radius-md)',
              backgroundColor: '#0f172a',
              backgroundImage: 'radial-gradient(circle at 50% 50%, #1e293b 0%, #0f172a 100%)',
              position: 'relative',
              overflow: 'hidden',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              border: '1px solid rgba(255, 255, 255, 0.10)',
            }}
          >
            {stats.kamera_aktif > 0 ? (
              <>
                {/* Camera Overlay HUD */}
                <div style={{ position: 'absolute', top: '10px', left: '12px', display: 'flex', alignItems: 'center', gap: '6px' }}>
                  <span style={{ width: '8px', height: '8px', borderRadius: '50%', backgroundColor: '#22c55e', animation: 'pulseGlow 2s infinite' }} />
                  <span style={{ fontSize: '0.72rem', fontWeight: 700, color: '#ffffff', letterSpacing: '0.04em' }}>LIVE • CCTV AKTIF</span>
                </div>
                <div style={{ position: 'absolute', top: '10px', right: '12px', fontSize: '0.70rem', color: '#10b981', fontWeight: 700 }}>
                  Inferensi CPU Aktif
                </div>

                <div style={{ textAlign: 'center', color: '#ffffff', padding: '16px' }}>
                  <Video size={32} color="var(--emerald-400)" style={{ margin: '0 auto 6px' }} />
                  <div style={{ fontSize: '0.82rem', fontWeight: 700 }}>AI Inference Engine Terhubung</div>
                  <div style={{ fontSize: '0.72rem', color: 'rgba(255,255,255,0.6)' }}>
                    {stats.kamera_aktif} Kamera CCTV Aktif Terhubung
                  </div>
                </div>

                <div style={{ position: 'absolute', bottom: '10px', left: '12px', fontSize: '0.68rem', color: 'rgba(255, 255, 255, 0.70)' }}>
                  Model: YOLOv8n + Deep SORT + ArcFace
                </div>
              </>
            ) : (
              <div style={{ textAlign: 'center', color: 'rgba(255, 255, 255, 0.75)', padding: '16px' }}>
                <Video size={28} color="#f87171" style={{ margin: '0 auto 6px', opacity: 0.8 }} />
                <div style={{ fontSize: '0.86rem', fontWeight: 700, color: '#ffffff' }}>
                  Menunggu koneksi kamera CCTV...
                </div>
                <div style={{ fontSize: '0.72rem', color: 'rgba(255, 255, 255, 0.5)', marginTop: '2px' }}>
                  Belum ada feed kamera yang aktif
                </div>
              </div>
            )}
          </div>

          {/* Telemetry Metrics */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '10px', fontSize: '0.84rem' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', paddingBottom: '8px', borderBottom: '1px solid var(--border-subtle)' }}>
              <span style={{ color: 'var(--text-secondary)' }}>Status Koneksi Kamera:</span>
              <span style={{ fontWeight: 700, color: stats.kamera_aktif > 0 ? 'var(--emerald-700)' : 'var(--gold-600)' }}>
                {stats.kamera_aktif > 0 ? `${stats.kamera_aktif} Kamera Online` : 'Menunggu Kamera'}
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
              <span style={{ fontWeight: 700, color: 'var(--emerald-700)' }}>ArcFace 512-d L2</span>
            </div>
          </div>
        </div>
      </div>

      {/* Interactive Drill-Down Stats Modal */}
      <DrillDownStatsModal
        type={activeDrillDown}
        onClose={() => setActiveDrillDown(null)}
        onNavigate={onNavigate}
      />
    </div>
  );
};

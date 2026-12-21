import React, { useState, useEffect } from 'react';
import {
  Calendar,
  Clock,
  BookOpen,
  CheckCircle2,
  AlertCircle,
  FileText,
  Users,
  ArrowRight,
  Sparkles,
  Camera,
  GraduationCap,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import { formatFullHeaderDate } from '../utils/hijriDate';
import { PresensiMandiriGuruModal } from '../components/presensi/PresensiMandiriGuruModal';

export const GuruDashboardHome: React.FC<{ onNavigate: (tab: string) => void }> = ({ onNavigate }) => {
  const { user } = useAuth();
  const [showAbsenModal, setShowAbsenModal] = useState(false);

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


  const [todayClasses, setTodayClasses] = useState<any[]>([]);
  const [recentStudentAlerts, setRecentStudentAlerts] = useState<any[]>([]);
  const [stats, setStats] = useState({
    jadwalCount: 0,
    hadirCount: 0,
    totalSantri: 0,
    izinCount: 0,
    persenHadir: 0,
  });

  useEffect(() => {
    // Ambil jadwal guru murni dari backend PostgreSQL
    api.get<any>('/jadwal/')
      .then((res) => {
        const raw = res?.data || res?.items || (Array.isArray(res) ? res : []);
        setTodayClasses(Array.isArray(raw) ? raw : []);
      })
      .catch(() => setTodayClasses([]));

    // Ambil perizinan santri binaan
    api.get<any>('/perizinan/?status=pending')
      .then((res) => {
        const raw = res?.data || res?.items || (Array.isArray(res) ? res : []);
        setRecentStudentAlerts(Array.isArray(raw) ? raw : []);
      })
      .catch(() => setRecentStudentAlerts([]));

    // Ambil statistik kehadiran real-time
    api.get<any>('/dashboard/stats')
      .then((data) => {
        if (data) {
          setStats({
            jadwalCount: Number(data.total_kelas ?? 0),
            hadirCount: Number(data.santri_hadir_hari_ini ?? data.santri_hadir ?? 0),
            totalSantri: Number(data.total_santri ?? 0),
            izinCount: Number(data.izin_pending ?? 0),
            persenHadir: Number(data.persen_hadir ?? 0),
          });
        }
      })
      .catch(() => {});
  }, []);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }} className="animate-fade-in">
      {/* Modal Presensi Mandiri Guru */}
      <PresensiMandiriGuruModal
        isOpen={showAbsenModal}
        onClose={() => setShowAbsenModal(false)}
        onSuccess={() => window.location.reload()}
      />

      {/* ── Top Bar: Jam Digital Bawaan & Status Dewan Guru ── */}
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
        {/* Left: Status Guru Badge */}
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
            <GraduationCap size={15} />
            <span>Asatidz Aktif</span>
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
            <BookOpen size={15} color="var(--emerald-600)" />
            <span>KBM & Presensi Akademik Real-Time</span>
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

      {/* ── Tombol Presensi Mandiri Cepat Guru ── */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          background: 'linear-gradient(135deg, #064E3B, #065F46)',
          borderRadius: '16px',
          padding: '16px 20px',
          border: '1px solid rgba(245,158,11,0.3)',
          cursor: 'pointer',
          boxShadow: '0 4px 14px rgba(6,78,59,0.2)',
        }}
        onClick={() => setShowAbsenModal(true)}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div style={{
            background: 'rgba(255,255,255,0.12)',
            borderRadius: '10px',
            padding: '10px',
            border: '1px solid rgba(245,158,11,0.3)',
          }}>
            <Camera size={24} color="#FDE68A" />
          </div>
          <div>
            <div style={{ color: '#fff', fontWeight: 700, fontSize: '0.95rem' }}>
              Presensi Mandiri Cepat Guru (GPS + Selfie)
            </div>
            <div style={{ color: 'rgba(255,255,255,0.78)', fontSize: '0.78rem', marginTop: '2px' }}>
              Validasi Geofencing (Radius 250m — Opsional / Dalam Pengembangan) • Kamera Web • Tersimpan ke PostgreSQL
            </div>
          </div>
        </div>
        <div style={{
          background: '#D4AF37',
          color: '#064E3B',
          borderRadius: '8px',
          padding: '7px 14px',
          fontWeight: 700,
          fontSize: '0.8rem',
          whiteSpace: 'nowrap',
        }}>
          Absen Sekarang
        </div>
      </div>

      {/* ── Welcome Banner ── */}

      <div
        className="card"
        style={{
          background: 'linear-gradient(135deg, var(--emerald-900) 0%, var(--emerald-950) 100%)',
          border: '1px solid rgba(245, 158, 11, 0.3)',
          padding: '28px 32px',
          color: '#ffffff',
          position: 'relative',
          overflow: 'hidden',
        }}
      >
        <div style={{ position: 'relative', zIndex: 2, maxWidth: '750px' }}>
          <div
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
              backgroundColor: 'rgba(245, 158, 11, 0.18)',
              border: '1px solid rgba(245, 158, 11, 0.35)',
              borderRadius: '999px',
              padding: '4px 12px',
              marginBottom: '12px',
              fontSize: '0.78rem',
              fontWeight: 700,
              color: 'var(--gold-400)',
            }}
          >
            <Sparkles size={14} />
            Portal Akademik & Presensi Asatidz
          </div>
          <h1 style={{ fontSize: '1.75rem', fontWeight: 800, marginBottom: '8px', letterSpacing: '-0.02em' }}>
            Ahlan wa Sahlan, {user?.nama_lengkap || user?.username || 'Ustadz Pengampu'}
          </h1>
          <p style={{ color: 'rgba(255, 255, 255, 0.82)', fontSize: '0.95rem', lineHeight: 1.6 }}>
            Selamat datang di Dashboard Dewan Guru. Kelola jadwal mengajar, monitoring presensi santri di kelas, serta input jurnal pembelajaran harian dengan mudah dan terintegrasi AI.
          </p>

          <div style={{ display: 'flex', gap: '12px', marginTop: '20px', flexWrap: 'wrap' }}>
            <button
              onClick={() => onNavigate('presensi_santri')}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                background: 'linear-gradient(135deg, #f59e0b 0%, #d97706 100%)',
                color: '#ffffff',
                fontWeight: 700,
                fontSize: '0.88rem',
                padding: '10px 18px',
                borderRadius: '10px',
                border: '1px solid rgba(255, 255, 255, 0.35)',
                boxShadow: '0 4px 12px rgba(245, 158, 11, 0.35)',
                cursor: 'pointer',
              }}
            >
              <Clock size={16} />
              Input Presensi Kelas
            </button>
            <button
              onClick={() => onNavigate('jadwal')}
              className="btn btn-secondary"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: 'rgba(255, 255, 255, 0.12)',
                color: '#ffffff',
                border: '1px solid rgba(255, 255, 255, 0.25)',
              }}
            >
              <Calendar size={16} />
              Jadwal Mengajar Lengkap
            </button>
          </div>
        </div>
      </div>

      {/* ── Metric Summary Cards ── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(13, 148, 136, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--emerald-600)',
            }}
          >
            <Calendar size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Jadwal Hari Ini</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>{todayClasses.length} Kelas</div>
            <div style={{ fontSize: '0.72rem', color: 'var(--emerald-600)', fontWeight: 600 }}>
              {todayClasses.length > 0 ? `${todayClasses.length} tatap muka aktif` : 'Tidak ada jadwal aktif'}
            </div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(16, 185, 129, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#10B981',
            }}
          >
            <CheckCircle2 size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Kehadiran Santri</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.persenHadir}%</div>
            <div style={{ fontSize: '0.72rem', color: '#10B981', fontWeight: 600 }}>
              {stats.hadirCount} dari {stats.totalSantri} santri hadir
            </div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(239, 68, 68, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#EF4444',
            }}
          >
            <AlertCircle size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Izin / Sakit</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.izinCount} Santri</div>
            <div style={{ fontSize: '0.72rem', color: stats.izinCount > 0 ? '#EF4444' : 'var(--text-secondary)', fontWeight: 600 }}>
              {stats.izinCount > 0 ? 'Menunggu verifikasi' : 'Tidak ada izin pending'}
            </div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(245, 158, 11, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--gold-600)',
            }}
          >
            <FileText size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Jurnal Belajar</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {todayClasses.length > 0 ? 'Terjadwal' : '0 Jurnal'}
            </div>
            <div style={{ fontSize: '0.72rem', color: 'var(--gold-600)', fontWeight: 600 }}>
              {todayClasses.length > 0 ? 'Siap disinkronkan' : 'Belum ada sesi KBM'}
            </div>
          </div>
        </div>
      </div>

      {/* ── Main Content Grid ── */}
      <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr', gap: '24px' }}>
        {/* Today's Teaching Schedule */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '18px' }}>
            <div>
              <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-main)' }}>
                Jadwal Mengajar Hari Ini
              </h2>
              <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                Daftar halaqah dan mata pelajaran yang Anda ampu
              </p>
            </div>
            <button
              onClick={() => onNavigate('jadwal')}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
                color: 'var(--emerald-600)',
                fontSize: '0.85rem',
                fontWeight: 600,
                background: 'none',
                border: 'none',
                cursor: 'pointer',
              }}
            >
              Lihat Kalender <ArrowRight size={14} />
            </button>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
            {todayClasses.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '36px 16px', color: 'var(--text-secondary)' }}>
                <BookOpen size={36} style={{ margin: '0 auto 8px', opacity: 0.4 }} />
                <p style={{ fontWeight: 600, fontSize: '0.9rem', margin: 0 }}>Belum ada jadwal mengajar aktif hari ini</p>
                <p style={{ fontSize: '0.78rem', margin: '4px 0 0', opacity: 0.8 }}>Jadwal KBM akan sinkron secara otomatis dari master data</p>
              </div>
            ) : (
              todayClasses.map((item) => (
                <div
                  key={item.id}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    padding: '14px 18px',
                    backgroundColor: 'var(--bg-app)',
                    borderRadius: '12px',
                    border: '1px solid rgba(0, 0, 0, 0.05)',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                    <div
                      style={{
                        width: '40px',
                        height: '40px',
                        borderRadius: '10px',
                        backgroundColor: 'rgba(13, 92, 58, 0.1)',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        color: 'var(--emerald-800)',
                      }}
                    >
                      <BookOpen size={20} />
                    </div>
                    <div>
                      <div style={{ fontWeight: 700, fontSize: '0.95rem', color: 'var(--text-main)' }}>
                        {item.mata_pelajaran_nama || item.mapel || item.mata_pelajaran || 'Mata Pelajaran'}
                      </div>
                      <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)' }}>
                        {item.kelas_nama || item.kelas || 'Rombel Kelas'} •{' '}
                        {item.jam_mulai && item.jam_selesai
                          ? `${String(item.jam_mulai).slice(0, 5)}–${String(item.jam_selesai).slice(0, 5)} WIB`
                          : item.jam || (item.jam_mulai ? `${String(item.jam_mulai).slice(0, 5)} WIB` : '-')}{' '}
                        • {item.ruangan || 'Ruang KBM'}
                      </div>
                    </div>
                  </div>

                  <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
                    <span
                      style={{
                        fontSize: '0.75rem',
                        fontWeight: 700,
                        padding: '4px 10px',
                        borderRadius: '8px',
                        backgroundColor:
                          item.status === 'Selesai'
                            ? 'rgba(16, 185, 129, 0.12)'
                            : item.status === 'Sedang Berlangsung'
                            ? 'rgba(245, 158, 11, 0.15)'
                            : 'rgba(100, 116, 139, 0.12)',
                        color:
                          item.status === 'Selesai'
                            ? '#10B981'
                            : item.status === 'Sedang Berlangsung'
                            ? '#D97706'
                            : '#64748B',
                      }}
                    >
                      {item.status || 'Terjadwal'}
                    </span>
                    <button
                      onClick={() => onNavigate('presensi_santri')}
                      className="btn btn-primary"
                      style={{ fontSize: '0.8rem', padding: '6px 12px' }}
                    >
                      Presensi
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>

        {/* Absence / Permission Alerts */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ marginBottom: '16px' }}>
            <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-main)' }}>
              Catatan Izin Santri
            </h2>
            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Laporan ketidakhadiran santri binaan
            </p>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
            {recentStudentAlerts.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '36px 16px', color: 'var(--text-secondary)' }}>
                <p style={{ fontWeight: 600, fontSize: '0.9rem', margin: 0 }}>Tidak ada catatan izin santri yang tertunda</p>
                <p style={{ fontSize: '0.78rem', margin: '4px 0 0', opacity: 0.8 }}>Semua santri hadir atau belum mengajukan perizinan</p>
              </div>
            ) : (
              recentStudentAlerts.map((alert) => (
                <div
                  key={alert.id}
                  style={{
                    padding: '12px 14px',
                    backgroundColor: 'rgba(239, 68, 68, 0.05)',
                    borderRadius: '10px',
                    border: '1px solid rgba(239, 68, 68, 0.15)',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
                    <div style={{ fontWeight: 700, fontSize: '0.88rem', color: 'var(--text-main)' }}>
                      {alert.nama || alert.santri_nama || 'Santri'}
                    </div>
                    <span style={{ fontSize: '0.72rem', color: 'var(--text-secondary)' }}>{alert.tanggal || alert.created_at?.split('T')[0] || '-'}</span>
                  </div>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', marginTop: '2px' }}>
                    {alert.nis || '-'} • {alert.kelas || '-'}
                  </div>
                  <div style={{ fontSize: '0.8rem', color: '#DC2626', fontWeight: 500, marginTop: '6px' }}>
                    {alert.alasan || alert.keterangan || 'Izin/Sakit'}
                  </div>
                </div>
              ))
            )}
          </div>

          <div style={{ marginTop: '20px', paddingTop: '16px', borderTop: '1px solid rgba(0, 0, 0, 0.06)' }}>
            <button
              onClick={() => onNavigate('santri')}
              className="btn btn-secondary"
              style={{ width: '100%', display: 'flex', justifyContent: 'center', alignItems: 'center', gap: '8px' }}
            >
              <Users size={16} />
              Daftar Santri Binaan
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

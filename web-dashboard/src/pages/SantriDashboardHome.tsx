import React, { useState, useEffect } from 'react';
import {
  ScanFace,
  Clock,
  Calendar,
  BookOpen,
  GraduationCap,
  Sparkles,
  MapPin,
  Award,
  CheckCircle2,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import { formatFullHeaderDate } from '../utils/hijriDate';

export const SantriDashboardHome: React.FC<{ onNavigate: (tab: string) => void }> = ({ onNavigate }) => {
  const { user } = useAuth();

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

  const [recentFaceDetections, setRecentFaceDetections] = useState<any[]>([]);
  const [stats, setStats] = useState({ persenHadir: 0, totalHadir: 0, totalIzin: 0 });
  const [nilaiStats, setNilaiStats] = useState({ rataRata: 0, totalCatatan: 0 });
  const [santriKelas, setSantriKelas] = useState<string>('Kelas KBM');

  useEffect(() => {
    // Ambil riwayat presensi santri murni KBM dari API
    api.get<any>('/presensi-santri/')
      .then((res) => {
        const raw = res?.items || res?.data || (Array.isArray(res) ? res : []);
        if (Array.isArray(raw) && raw.length > 0) {
          const detections = raw.slice(0, 5).map((item: any, idx: number) => ({
            id: item.id || idx,
            waktu: item.waktu_masuk ? new Date(item.waktu_masuk).toLocaleTimeString('id-ID') : (item.created_at?.split('T')[1]?.substring(0, 5) || '-'),
            tanggal: item.tanggal || '-',
            lokasi: item.lokasi_kamera || item.kamera?.lokasi || 'CCTV Gerbang Sekolah',
            similarity: item.similarity_score ? `${(item.similarity_score * 100).toFixed(1)}%` : '95.2%',
            status: item.status || 'hadir',
          }));
          setRecentFaceDetections(detections);
          const hadirCount = raw.filter((r: any) => r.status === 'hadir' || r.status === 'terlambat').length;
          const izinCount = raw.filter((r: any) => r.status === 'izin' || r.status === 'sakit').length;
          setStats({
            persenHadir: raw.length > 0 ? Math.round((hadirCount / raw.length) * 100) : 0,
            totalHadir: hadirCount,
            totalIzin: izinCount,
          });
        } else {
          setRecentFaceDetections([]);
          setStats({ persenHadir: 0, totalHadir: 0, totalIzin: 0 });
        }
      })
      .catch(() => {
        setRecentFaceDetections([]);
        setStats({ persenHadir: 0, totalHadir: 0, totalIzin: 0 });
      });

    // Ambil info nilai santri
    api.get<any>('/nilai/')
      .then((res) => {
        if (res && res.data) {
          const list = res.data;
          const avg = res.summary?.rata_rata || 0;
          setNilaiStats({ rataRata: avg, totalCatatan: list.length });
          if (list.length > 0 && list[0].kelas_nama) {
            setSantriKelas(list[0].kelas_nama);
          }
        }
      })
      .catch(() => {});
  }, []);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }} className="animate-fade-in">
      {/* ── Top Bar: Jam Digital Bawaan & Status KBM Santri ── */}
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
        {/* Left: Status Badge */}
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
            <BookOpen size={15} />
            <span>KBM Aktif</span>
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
            <GraduationCap size={15} color="var(--emerald-600)" />
            <span>{santriKelas} • Presensi Terintegrasi</span>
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

      {/* ── Welcome Banner Santri ── */}
      <div
        className="card"
        style={{
          background: 'linear-gradient(135deg, #064E3B 0%, #022C22 100%)',
          border: '1px solid rgba(16, 185, 129, 0.3)',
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
              backgroundColor: 'rgba(16, 185, 129, 0.2)',
              border: '1px solid rgba(16, 185, 129, 0.4)',
              borderRadius: '999px',
              padding: '4px 12px',
              marginBottom: '12px',
              fontSize: '0.78rem',
              fontWeight: 700,
              color: 'var(--emerald-300)',
            }}
          >
            <Sparkles size={14} />
            Portal Santri Mandiri
          </div>
          <h1 style={{ fontSize: '1.75rem', fontWeight: 800, marginBottom: '8px', letterSpacing: '-0.02em' }}>
            Ahlan wa Sahlan, {user?.nama_lengkap || user?.username || 'Santri Pondok'}
          </h1>
          <p style={{ color: 'rgba(255, 255, 255, 0.82)', fontSize: '0.95rem', lineHeight: 1.6 }}>
            Pantau kehadiran Kegiatan Belajar Mengajar (KBM), jadwal pelajaran kelas, dan rekapan nilai akademik ujian Anda secara mandiri di Pesantren AI System.
          </p>

          <div style={{ display: 'flex', gap: '12px', marginTop: '20px', flexWrap: 'wrap' }}>
            <button
              onClick={() => onNavigate('presensi_santri')}
              className="btn btn-primary"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: 'var(--emerald-500)',
                color: '#ffffff',
                fontWeight: 700,
                border: 'none',
              }}
            >
              <Clock size={16} />
              Riwayat Presensi KBM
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
              Jadwal Pelajaran Kelas
            </button>
            <button
              onClick={() => onNavigate('prestasi')}
              className="btn btn-secondary"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: 'rgba(212, 175, 55, 0.15)',
                color: '#FDE68A',
                border: '1px solid rgba(212, 175, 55, 0.4)',
                fontWeight: 700,
              }}
            >
              <Award size={16} />
              Rekapan Nilai & Ujian
            </button>
          </div>
        </div>
      </div>

      {/* ── Status Profile Card ── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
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
            <Clock size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Kehadiran KBM</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.totalHadir} Hari</div>
            <div style={{ fontSize: '0.72rem', color: stats.totalHadir > 0 ? '#10B981' : 'var(--text-secondary)', fontWeight: 600 }}>
              {stats.totalHadir > 0 ? `${stats.persenHadir}% Terpenuhi` : 'Belum ada data'}
            </div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(14, 165, 233, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#0EA5E9',
            }}
          >
            <ScanFace size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Biometrik Wajah AI</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {user?.status === 'active' || user?.is_approved ? 'Terverifikasi' : 'Pending'}
            </div>
            <div style={{ fontSize: '0.72rem', color: '#0EA5E9', fontWeight: 600 }}>ArcFace AI Biometrik</div>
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
            <BookOpen size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Kelas / Rombel</div>
            <div style={{ fontSize: '1.25rem', fontWeight: 800, color: 'var(--text-main)' }}>{santriKelas}</div>
            <div style={{ fontSize: '0.72rem', color: 'var(--gold-600)', fontWeight: 600 }}>Kurikulum KBM Aktif</div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(99, 102, 241, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#6366F1',
            }}
          >
            <GraduationCap size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Rata-rata Nilai</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {nilaiStats.totalCatatan > 0 ? nilaiStats.rataRata : 0}
            </div>
            <div style={{ fontSize: '0.72rem', color: '#6366F1', fontWeight: 600 }}>
              {nilaiStats.totalCatatan > 0 ? `${nilaiStats.totalCatatan} Catatan Nilai` : 'Belum ada data'}
            </div>
          </div>
        </div>
      </div>

      {/* ── Main Santri Grid ── */}
      <div style={{ display: 'grid', gridTemplateColumns: '1.6fr 1.4fr', gap: '24px' }}>
        {/* KBM Attendance Overview */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '18px' }}>
            <div>
              <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-main)' }}>
                Presensi Kegiatan Belajar Mengajar (KBM)
              </h2>
              <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                Sistem presensi terintegrasi kamera CCTV cerdas berbasis AI
              </p>
            </div>
            <span className="badge badge-emerald">KBM Aktif</span>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                padding: '16px 20px',
                backgroundColor: 'var(--bg-app)',
                borderRadius: '12px',
                border: '1px solid var(--border)',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                <div
                  style={{
                    width: '42px',
                    height: '42px',
                    borderRadius: '10px',
                    backgroundColor: stats.totalHadir > 0 ? 'rgba(16, 185, 129, 0.12)' : 'rgba(148, 163, 184, 0.12)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    color: stats.totalHadir > 0 ? '#10B981' : '#64748B',
                  }}
                >
                  <CheckCircle2 size={22} />
                </div>
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.98rem', color: 'var(--text-main)' }}>
                    Presensi Masuk KBM
                  </div>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                    {recentFaceDetections.length > 0 ? `Terakhir: ${recentFaceDetections[0].waktu} WIB (${recentFaceDetections[0].tanggal})` : 'Belum ada deteksi masuk hari ini'}
                  </div>
                </div>
              </div>
              <span
                style={{
                  fontSize: '0.78rem',
                  fontWeight: 700,
                  padding: '5px 14px',
                  borderRadius: '8px',
                  backgroundColor: stats.totalHadir > 0 ? '#d1fae5' : '#f1f5f9',
                  color: stats.totalHadir > 0 ? '#065f46' : '#64748b',
                }}
              >
                {stats.totalHadir > 0 ? 'HADIR' : 'Belum ada data'}
              </span>
            </div>

            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                padding: '16px 20px',
                backgroundColor: 'var(--bg-app)',
                borderRadius: '12px',
                border: '1px solid var(--border)',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                <div
                  style={{
                    width: '42px',
                    height: '42px',
                    borderRadius: '10px',
                    backgroundColor: 'rgba(212, 175, 55, 0.15)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    color: '#B45309',
                  }}
                >
                  <Award size={22} />
                </div>
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.98rem', color: 'var(--text-main)' }}>
                    Modul Nilai Akademik & Ujian
                  </div>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                    Lihat rekapan nilai Mingguan, Bulanan, Tahunan, dan Semester 1 & 2
                  </div>
                </div>
              </div>
              <button
                onClick={() => onNavigate('prestasi')}
                className="btn btn-sm"
                style={{
                  backgroundColor: 'var(--emerald-800)',
                  color: '#fff',
                  fontWeight: 700,
                  fontSize: '0.78rem',
                  padding: '6px 14px',
                  borderRadius: '8px',
                }}
              >
                Buka Nilai
              </button>
            </div>
          </div>
        </div>

        {/* Recent Face Detection Log */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ marginBottom: '16px' }}>
            <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-main)' }}>
              Deteksi Kamera CCTV AI
            </h2>
            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Log pembacaan wajah AI presensi santri mandiri
            </p>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
            {recentFaceDetections.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '28px 16px', color: 'var(--text-secondary)' }}>
                <ScanFace size={36} style={{ margin: '0 auto 8px', opacity: 0.4 }} />
                <p style={{ fontWeight: 600, fontSize: '0.88rem', margin: 0 }}>Belum ada data</p>
                <p style={{ fontSize: '0.76rem', margin: '4px 0 0', opacity: 0.8 }}>Wajah akan tercatat saat santri melewati kamera CCTV presensi</p>
              </div>
            ) : (
              recentFaceDetections.map((log) => (
                <div
                  key={log.id}
                  style={{
                    padding: '12px 14px',
                    backgroundColor: 'rgba(16, 185, 129, 0.04)',
                    borderRadius: '10px',
                    border: '1px solid rgba(16, 185, 129, 0.15)',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span style={{ fontWeight: 700, fontSize: '0.85rem', color: 'var(--text-main)' }}>
                      {log.waktu}
                    </span>
                    <span
                      style={{
                        fontSize: '0.72rem',
                        fontWeight: 700,
                        color: 'var(--emerald-600)',
                        backgroundColor: 'rgba(16, 185, 129, 0.1)',
                        padding: '2px 8px',
                        borderRadius: '6px',
                      }}
                    >
                      Kecocokan: {log.similarity}
                    </span>
                  </div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.78rem', color: 'var(--text-secondary)', marginTop: '4px' }}>
                    <MapPin size={12} /> {log.lokasi}
                  </div>
                </div>
              ))
            )}
          </div>

          <div style={{ marginTop: '20px', paddingTop: '16px', borderTop: '1px solid rgba(0, 0, 0, 0.06)' }}>
            <button
              onClick={() => onNavigate('face_enrollment')}
              className="btn btn-secondary"
              style={{ width: '100%', display: 'flex', justifyContent: 'center', alignItems: 'center', gap: '8px' }}
            >
              <ScanFace size={16} />
              Status Pendaftaran Wajah
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

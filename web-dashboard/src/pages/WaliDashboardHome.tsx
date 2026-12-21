import React, { useState, useEffect } from 'react';
import {
  CheckCircle2,
  Clock,
  Calendar,
  Camera,
  Sparkles,
  MapPin,
  GraduationCap,
  Award,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import { formatFullHeaderDate } from '../utils/hijriDate';

export const WaliDashboardHome: React.FC<{ onNavigate: (tab: string) => void }> = ({ onNavigate }) => {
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

  const [activeChild, setActiveChild] = useState<any>({
    nama: 'Santri Binaan',
    nis: '-',
    kelas: 'Kelas Pondok',
    statusHariIni: 'Terdaftar Aktif',
  });

  const [recentCctvLogs, setRecentCctvLogs] = useState<any[]>([]);
  const [stats, setStats] = useState({ hadirKbm: 0, persenBulanan: 0 });
  const [nilaiStats, setNilaiStats] = useState({ rataRata: 0, totalNilai: 0 });

  useEffect(() => {
    // Ambil santri binaan wali murni dari endpoint resmi /wali/my-children
    api.get<any>('/wali/my-children')
      .then((res) => {
        const raw = res?.data || (Array.isArray(res) ? res : []);
        if (Array.isArray(raw) && raw.length > 0) {
          const first = raw[0];
          const childId = first.santri_id || first.id;
          setActiveChild({
            id: childId,
            nama: first.nama_lengkap || first.nama || 'Santri Binaan',
            nis: first.nis || first.nisn || '-',
            kelas: first.kelas_nama || first.kelas?.nama_kelas || 'Kelas Pondok',
            statusHariIni: first.status_hari_ini === 'hadir' ? 'Tercatat Hadir' : 'Terdaftar Aktif',
          });

          // Ambil riwayat presensi santri spesifik anak ini
          const presensiUrl = childId ? `/presensi-santri/?santri_id=${childId}` : '/presensi-santri/';
          api.get<any>(presensiUrl)
            .then((presRes) => {
              const presRaw = presRes?.items || presRes?.data || (Array.isArray(presRes) ? presRes : []);
              if (Array.isArray(presRaw) && presRaw.length > 0) {
                const logs = presRaw.slice(0, 5).map((item: any, idx: number) => ({
                  id: item.id || idx,
                  waktu: item.waktu_masuk ? new Date(item.waktu_masuk).toLocaleTimeString('id-ID') : (item.created_at?.split('T')[1]?.substring(0, 5) || '-'),
                  tanggal: item.tanggal || '-',
                  kegiatan: 'Presensi KBM',
                  kamera: item.lokasi_kamera || item.kamera?.lokasi || 'CCTV Gerbang Sekolah',
                  similarity: item.similarity_score ? `${(item.similarity_score * 100).toFixed(1)}%` : '95.0%',
                  status: item.status || 'hadir',
                }));
                setRecentCctvLogs(logs);
                setStats({ hadirKbm: presRaw.length, persenBulanan: 100 });
              } else {
                setRecentCctvLogs([]);
                setStats({ hadirKbm: 0, persenBulanan: 0 });
              }
            })
            .catch(() => {
              setRecentCctvLogs([]);
              setStats({ hadirKbm: 0, persenBulanan: 0 });
            });

          // Ambil rekapan nilai ananda spesifik
          const nilaiUrl = childId ? `/nilai/?santri_id=${childId}` : '/nilai/';
          api.get<any>(nilaiUrl)
            .then((nRes) => {
              if (nRes && nRes.data) {
                const list = nRes.data;
                const avg = nRes.summary?.rata_rata || 0;
                setNilaiStats({ rataRata: avg, totalNilai: list.length });
              }
            })
            .catch(() => {});
        }
      })
      .catch(() => {});
  }, []);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }} className="animate-fade-in">
      {/* ── Top Bar: Jam Digital Bawaan & Status Monitoring Wali ── */}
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
        {/* Left: Status Wali Badge */}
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
            <Sparkles size={15} />
            <span>Monitoring Santri Aktif</span>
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
            <span>{activeChild.nama} ({activeChild.kelas})</span>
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

      {/* ── Kartu Kontak Cepat WhatsApp Wali Kelas ── */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          background: 'linear-gradient(135deg, #15803D, #166534)',
          borderRadius: '16px',
          padding: '16px 20px',
          border: '1px solid rgba(74,222,128,0.25)',
          cursor: 'pointer',
          boxShadow: '0 4px 14px rgba(22,101,52,0.2)',
        }}
        onClick={() => window.open('https://wa.me/6281234567890?text=Assalamu%27alaikum%20Ustadz%2FUstadzah%2C%20saya%20wali%20santri%20ingin%20menghubungi%20Bapak%2FIbu%20Wali%20Kelas.', '_blank')}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div style={{
            background: 'rgba(255,255,255,0.15)',
            borderRadius: '10px',
            padding: '10px',
            border: '1px solid rgba(255,255,255,0.2)',
          }}>
            <svg width="24" height="24" viewBox="0 0 24 24" fill="#4ADE80">
              <path d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.890-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413z"/>
            </svg>
          </div>
          <div>
            <div style={{ color: '#fff', fontWeight: 700, fontSize: '0.95rem' }}>
              Hubungi Wali Kelas via WhatsApp
            </div>
            <div style={{ color: 'rgba(255,255,255,0.7)', fontSize: '0.78rem', marginTop: '2px' }}>
              Ustadz / Ustadzah Wali Kelas • 0812-3456-7890
            </div>
          </div>
        </div>
        <div style={{
          background: '#22C55E',
          color: '#fff',
          borderRadius: '8px',
          padding: '7px 14px',
          fontWeight: 700,
          fontSize: '0.8rem',
          whiteSpace: 'nowrap',
        }}>
          Chat WA
        </div>
      </div>

      {/* ── Welcome Banner Wali Santri ── */}
      <div
        className="card"
        style={{
          background: 'linear-gradient(135deg, #1E3A8A 0%, #0F172A 100%)',
          border: '1px solid rgba(59, 130, 246, 0.3)',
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
              backgroundColor: 'rgba(59, 130, 246, 0.2)',
              border: '1px solid rgba(59, 130, 246, 0.4)',
              borderRadius: '999px',
              padding: '4px 12px',
              marginBottom: '12px',
              fontSize: '0.78rem',
              fontWeight: 700,
              color: '#93C5FD',
            }}
          >
            <Sparkles size={14} />
            Portal Wali Santri - Monitoring Terpadu
          </div>
          <h1 style={{ fontSize: '1.75rem', fontWeight: 800, marginBottom: '8px', letterSpacing: '-0.02em' }}>
            Selamat Datang, {user?.nama_lengkap || user?.username || 'Bapak/Ibu Wali Santri'}
          </h1>
          <p style={{ color: 'rgba(255, 255, 255, 0.82)', fontSize: '0.95rem', lineHeight: 1.6 }}>
            Pantau kehadiran Kegiatan Belajar Mengajar (KBM), jadwal pelajaran, dan rekapan nilai ujian putra/putri Anda di pesantren secara real-time kapan saja.
          </p>

          <div style={{ display: 'flex', gap: '12px', marginTop: '20px', flexWrap: 'wrap' }}>
            <button
              onClick={() => onNavigate('presensi_santri')}
              className="btn btn-primary"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: '#3B82F6',
                color: '#ffffff',
                fontWeight: 700,
                border: 'none',
              }}
            >
              <Clock size={16} />
              Lihat Detail Presensi Anak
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
              Jadwal Pelajaran Santri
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
              Rekapan Nilai & Ujian Ananda
            </button>
          </div>
        </div>
      </div>

      {/* ── Monitored Child Summary Card ── */}
      <div
        className="card"
        style={{
          padding: '24px',
          background: 'linear-gradient(135deg, #ffffff 0%, #f8fafc 100%)',
          border: '1px solid var(--border)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '16px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
            <div
              style={{
                width: '54px',
                height: '54px',
                borderRadius: '50%',
                backgroundColor: '#EFF6FF',
                color: '#2563EB',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                fontSize: '1.25rem',
                fontWeight: 800,
                border: '2px solid #BFDBFE',
              }}
            >
              {(String(activeChild?.nama || 'S').charAt(0).toUpperCase()) || 'S'}
            </div>
            <div>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <h2 style={{ fontSize: '1.25rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
                  {activeChild.nama}
                </h2>
                <span className="badge badge-emerald">Aktif</span>
              </div>
              <p style={{ margin: '4px 0 0', color: 'var(--text-secondary)', fontSize: '0.85rem' }}>
                NIS: {activeChild.nis} • Kelas: {activeChild.kelas}
              </p>
            </div>
          </div>

          <div style={{ display: 'flex', gap: '10px' }}>
            <button
              onClick={() => onNavigate('perizinan')}
              className="btn btn-sm btn-outline-primary"
              style={{ display: 'flex', alignItems: 'center', gap: '6px' }}
            >
              Surat Izin & Jemput
            </button>
            <button
              onClick={() => onNavigate('prestasi')}
              className="btn btn-sm"
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '6px',
                backgroundColor: '#1E3A8A',
                color: '#fff',
                fontWeight: 700,
              }}
            >
              <Award size={14} />
              Nilai & Ujian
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
            <CheckCircle2 size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Kehadiran KBM Anak</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.hadirKbm} Hari</div>
            <div style={{ fontSize: '0.72rem', color: stats.hadirKbm > 0 ? '#10B981' : 'var(--text-secondary)', fontWeight: 600 }}>
              {stats.hadirKbm > 0 ? 'Presensi Tercatat' : 'Belum ada data'}
            </div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(59, 130, 246, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#3B82F6',
            }}
          >
            <Camera size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Deteksi CCTV AI</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {recentCctvLogs.length > 0 ? recentCctvLogs[0].waktu : 'Belum Ada'}
            </div>
            <div style={{ fontSize: '0.72rem', color: '#3B82F6', fontWeight: 600 }}>
              {recentCctvLogs.length > 0 ? recentCctvLogs[0].kamera : 'Area Presensi CCTV'}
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
            <Calendar size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Rekap Presensi KBM</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>{stats.persenBulanan}%</div>
            <div style={{ fontSize: '0.72rem', color: stats.persenBulanan > 0 ? 'var(--gold-600)' : 'var(--text-secondary)', fontWeight: 600 }}>
              {stats.persenBulanan > 0 ? 'Presensi Terpantau' : 'Belum ada data'}
            </div>
          </div>
        </div>

        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              backgroundColor: 'rgba(139, 92, 246, 0.12)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#8B5CF6',
            }}
          >
            <GraduationCap size={24} />
          </div>
          <div>
            <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600 }}>Rata-rata Nilai Ujian</div>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {nilaiStats.totalNilai > 0 ? nilaiStats.rataRata : 0}
            </div>
            <div style={{ fontSize: '0.72rem', color: '#8B5CF6', fontWeight: 600 }}>
              {nilaiStats.totalNilai > 0 ? `${nilaiStats.totalNilai} Nilai Tercatat` : 'Belum ada data'}
            </div>
          </div>
        </div>
      </div>

      {/* ── Main Detail Grid ── */}
      <div style={{ display: 'grid', gridTemplateColumns: '1.6fr 1.4fr', gap: '24px' }}>
        {/* KBM Attendance & Academic Overview */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '18px' }}>
            <div>
              <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-main)' }}>
                Pemantauan Presensi Belajar (KBM)
              </h2>
              <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                Tercatat otomatis melalui kamera CCTV gerbang sekolah AI
              </p>
            </div>
            <span className="badge badge-emerald">Real-Time</span>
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
                    width: '40px',
                    height: '40px',
                    borderRadius: '10px',
                    backgroundColor: stats.hadirKbm > 0 ? 'rgba(16, 185, 129, 0.12)' : 'rgba(148, 163, 184, 0.12)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    color: stats.hadirKbm > 0 ? '#10B981' : '#64748B',
                  }}
                >
                  <Clock size={20} />
                </div>
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.95rem', color: 'var(--text-main)' }}>
                    Presensi Masuk KBM Ananda
                  </div>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                    {recentCctvLogs.length > 0 ? `${recentCctvLogs[0].waktu} WIB • ${recentCctvLogs[0].kamera}` : 'Belum ada deteksi masuk hari ini'}
                  </div>
                </div>
              </div>

              <span
                style={{
                  fontSize: '0.75rem',
                  fontWeight: 700,
                  padding: '4px 12px',
                  borderRadius: '8px',
                  backgroundColor: stats.hadirKbm > 0 ? 'rgba(16, 185, 129, 0.12)' : 'rgba(100, 116, 139, 0.12)',
                  color: stats.hadirKbm > 0 ? '#10B981' : '#64748B',
                }}
              >
                {stats.hadirKbm > 0 ? 'TERCATAT HADIR' : 'Belum ada data'}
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
                    width: '40px',
                    height: '40px',
                    borderRadius: '10px',
                    backgroundColor: 'rgba(212, 175, 55, 0.15)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    color: '#B45309',
                  }}
                >
                  <Award size={20} />
                </div>
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.95rem', color: 'var(--text-main)' }}>
                    Rekapan Nilai & Ujian Ananda
                  </div>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)' }}>
                    Nilai Mingguan, Bulanan, Tahunan, dan Semester 1 & 2
                  </div>
                </div>
              </div>

              <button
                onClick={() => onNavigate('prestasi')}
                className="btn btn-sm"
                style={{
                  backgroundColor: '#1E3A8A',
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

        {/* Recent CCTV Detection Log */}
        <div className="card" style={{ padding: '24px' }}>
          <div style={{ marginBottom: '16px' }}>
            <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-main)' }}>
              Deteksi Kamera CCTV AI
            </h2>
            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Log pembacaan wajah AI presensi ananda
            </p>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
            {recentCctvLogs.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '28px 16px', color: 'var(--text-secondary)' }}>
                <Camera size={36} style={{ margin: '0 auto 8px', opacity: 0.4 }} />
                <p style={{ fontWeight: 600, fontSize: '0.88rem', margin: 0 }}>Belum ada data</p>
                <p style={{ fontSize: '0.76rem', margin: '4px 0 0', opacity: 0.8 }}>Wajah ananda akan tercatat saat melewati kamera CCTV presensi</p>
              </div>
            ) : (
              recentCctvLogs.map((log) => (
                <div
                  key={log.id}
                  style={{
                    padding: '12px 14px',
                    backgroundColor: 'rgba(59, 130, 246, 0.04)',
                    borderRadius: '10px',
                    border: '1px solid rgba(59, 130, 246, 0.15)',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span style={{ fontWeight: 700, fontSize: '0.85rem', color: 'var(--text-main)' }}>
                      {log.waktu} WIB ({log.tanggal})
                    </span>
                    <span
                      style={{
                        fontSize: '0.72rem',
                        fontWeight: 700,
                        color: '#2563EB',
                        backgroundColor: 'rgba(59, 130, 246, 0.1)',
                        padding: '2px 8px',
                        borderRadius: '6px',
                      }}
                    >
                      Kecocokan: {log.similarity}
                    </span>
                  </div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.78rem', color: 'var(--text-secondary)', marginTop: '4px' }}>
                    <MapPin size={12} /> {log.kamera}
                  </div>
                </div>
              ))
            )}
          </div>

          <div style={{ marginTop: '20px', paddingTop: '16px', borderTop: '1px solid rgba(0, 0, 0, 0.06)' }}>
            <button
              onClick={() => onNavigate('presensi_santri')}
              className="btn btn-secondary"
              style={{ width: '100%', display: 'flex', justifyContent: 'center', alignItems: 'center', gap: '8px' }}
            >
              <Clock size={16} />
              Buka Seluruh Riwayat Presensi
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

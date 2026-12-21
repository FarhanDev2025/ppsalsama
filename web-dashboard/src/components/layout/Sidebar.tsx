import React from 'react';
import {
  LayoutDashboard,
  Users,
  GraduationCap,
  BookOpen,
  Calendar,
  Camera,
  ScanFace,
  Clock,
  ShieldCheck,
  LogOut,
  Server,
  Layers,
  HeartHandshake,
  BarChart3,
  Bell,
  UserCog,
  Settings,
  FileCheck,
  Award,
  UserCheck,
  X,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import logoPesantren from '../../assets/logo_pesantren.jpg';

interface SidebarProps {
  activeTab: string;
  setActiveTab: (tab: string) => void;
  isOpen?: boolean;
  setIsOpen?: (isOpen: boolean) => void;
  collapsed?: boolean;
  setCollapsed?: (collapsed: boolean) => void;
}

export const Sidebar: React.FC<SidebarProps> = ({
  activeTab,
  setActiveTab,
  isOpen,
  setIsOpen,
  collapsed,
  setCollapsed,
}) => {
  const { user, logout } = useAuth();

  // Dukungan isOpen (overlay drawer) dengan fallback ke !collapsed
  const isDrawerOpen = isOpen !== undefined ? isOpen : (collapsed !== undefined ? !collapsed : false);
  const handleClose = () => {
    if (setIsOpen) setIsOpen(false);
    if (setCollapsed) setCollapsed(true);
  };

  const rawRole = String(user?.role || (user as any)?.role_nama || 'admin').toLowerCase();
  const role = rawRole === 'wali_santri' ? 'wali' : rawRole;

  const navigationSections = (() => {
    if (role === 'guru') {
      return [
        {
          title: 'Akademik Asatidz',
          items: [
            { id: 'guru_dashboard', label: 'Dashboard Guru', icon: GraduationCap },
            { id: 'jadwal', label: 'Jadwal Mengajar', icon: Calendar },
            { id: 'cctv_live', label: 'CCTV Live (AI Kamera)', icon: Camera },
            { id: 'presensi_santri', label: 'Presensi Kelas yang Diampu', icon: Clock },
            { id: 'prestasi', label: 'Nilai Akademik & Ujian', icon: Award },
            { id: 'santri', label: 'Data Santri Binaan', icon: Users },
            { id: 'perizinan', label: 'Perizinan', icon: FileCheck },
            { id: 'laporan', label: 'Rekap Laporan', icon: BarChart3 },
          ],
        },
        {
          title: 'Komunikasi',
          items: [
            { id: 'notifikasi', label: 'Pusat Notifikasi', icon: Bell, badge: 'NEW' },
          ],
        },
      ];
    }

    if (role === 'santri') {
      return [
        {
          title: 'Portal Santri',
          items: [
            { id: 'santri_dashboard', label: 'Beranda Santri', icon: LayoutDashboard },
            { id: 'teman_dan_guru', label: 'Teman Sekelas', icon: Users },
            { id: 'presensi_santri', label: 'Riwayat Presensi Saya', icon: Clock },
            { id: 'perizinan', label: 'Surat Izin Keluar/Sakit', icon: FileCheck },
            { id: 'prestasi', label: 'Rekapan Nilai & Ujian', icon: Award },
            { id: 'jadwal', label: 'Jadwal KBM Pelajaran', icon: Calendar },
          ],
        },
        {
          title: 'Informasi',
          items: [
            { id: 'notifikasi', label: 'Pengumuman Pondok', icon: Bell },
          ],
        },
      ];
    }

    if (role === 'wali') {
      return [
        {
          title: 'Portal Wali',
          items: [
            { id: 'wali_dashboard', label: 'Monitoring Putra/Putri', icon: HeartHandshake },
            { id: 'teman_dan_guru', label: 'Teman Sekelas', icon: Users },
            { id: 'presensi_santri', label: 'Riwayat Presensi Anak', icon: Clock },
            { id: 'perizinan', label: 'Surat Izin & Jemput', icon: FileCheck },
            { id: 'prestasi', label: 'Rekapan Nilai & Ujian Ananda', icon: Award },
            { id: 'jadwal', label: 'Jadwal Pelajaran Ananda', icon: Calendar },
          ],
        },
        {
          title: 'Informasi & Layanan',
          items: [
            { id: 'notifikasi', label: 'Laporan & Notifikasi', icon: Bell },
          ],
        },
      ];
    }

    // Default: Admin (Akses Penuh)
    return [
      {
        title: 'Utama',
        items: [
          { id: 'dashboard', label: 'Dashboard Utama', icon: LayoutDashboard },
          { id: 'cctv_live', label: 'CCTV AI Live Feed', icon: Camera, badge: 'LIVE' },
          { id: 'presensi_santri', label: 'Monitoring Presensi', icon: Clock },
          { id: 'laporan', label: 'Rekap & Laporan', icon: BarChart3 },
        ],
      },
      {
        title: 'Kesiswaan & Operasional',
        items: [
          { id: 'approval_akun', label: 'Antrean Approval Akun', icon: UserCheck, badge: 'VERIF' },
          { id: 'perizinan', label: 'Persetujuan Perizinan', icon: FileCheck },
          { id: 'prestasi', label: 'Nilai Akademik & Ujian', icon: Award },
        ],
      },
      {
        title: 'Data Master',
        items: [
          { id: 'santri', label: 'Data Santri', icon: Users },
          { id: 'guru', label: 'Data Asatidz / Guru', icon: GraduationCap },
          { id: 'wali', label: 'Relasi Wali-Santri', icon: HeartHandshake },
          { id: 'kelas_mapel', label: 'Kelas & Mapel', icon: BookOpen },
          { id: 'jadwal', label: 'Jadwal Belajar', icon: Calendar },
        ],
      },
      {
        title: 'Biometrik & AI',
        items: [
          { id: 'face_enrollment', label: 'Registrasi Wajah', icon: ScanFace, badge: 'AI' },
          { id: 'kamera_config', label: 'Konfigurasi Kamera', icon: Layers },
        ],
      },
      {
        title: 'Sistem & Keamanan',
        items: [
          { id: 'notifikasi', label: 'Pusat Notifikasi', icon: Bell, badge: 'NEW' },
          { id: 'user_manajemen', label: 'Manajemen Akun & RBAC', icon: UserCog, badge: 'NEW' },
          { id: 'pengaturan_sistem', label: 'Pengaturan Sistem', icon: Settings },
          { id: 'audit_log', label: 'Audit Trail & Log', icon: ShieldCheck },
        ],
      },
    ];
  })();

  return (
    <aside
      style={{
        position: 'fixed',
        top: 0,
        left: 0,
        bottom: 0,
        height: '100vh',
        width: '280px',
        backgroundColor: 'var(--bg-sidebar)',
        backgroundImage: 'linear-gradient(180deg, var(--emerald-900) 0%, var(--emerald-950) 100%)',
        color: 'var(--text-inverse)',
        display: 'flex',
        flexDirection: 'column',
        transform: isDrawerOpen ? 'translateX(0)' : 'translateX(-100%)',
        transition: 'transform 0.3s cubic-bezier(0.4, 0, 0.2, 1)',
        zIndex: 50,
        boxShadow: isDrawerOpen ? '8px 0 36px rgba(0, 0, 0, 0.40)' : 'none',
        borderRight: '1px solid rgba(255, 255, 255, 0.08)',
        pointerEvents: isDrawerOpen ? 'auto' : 'none',
      }}
    >
      {/* Brand Logo Header */}
      <div
        style={{
          padding: '24px 20px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          borderBottom: '1px solid rgba(255, 255, 255, 0.08)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', overflow: 'hidden' }}>
          {/* Logo Asli Aplikasi Pesantren */}
          <div
            style={{
              width: '44px',
              height: '44px',
              borderRadius: 'var(--radius-md)',
              overflow: 'hidden',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-gold)',
              border: '2px solid var(--gold-400)',
              backgroundColor: '#ffffff',
              flexShrink: 0,
            }}
          >
            <img
              src={logoPesantren}
              alt="Logo Absensi Pesantren"
              style={{
                width: '100%',
                height: '100%',
                objectFit: 'cover',
              }}
              onError={(e) => {
                (e.currentTarget as HTMLImageElement).src = '/logo_pesantren.jpg';
              }}
            />
          </div>

          <div style={{ display: 'flex', flexDirection: 'column' }}>
            <span
              className="font-brand"
              style={{
                fontSize: '0.96rem',
                fontWeight: 800,
                letterSpacing: '0.08em',
                background: 'linear-gradient(135deg, #FFF9D6 0%, #D4AF37 60%, #AA7C11 100%)',
                WebkitBackgroundClip: 'text',
                WebkitTextFillColor: 'transparent',
                lineHeight: 1.2,
              }}
            >
              ABSENSI PPSALSAMA
            </span>
            <span
              style={{
                fontSize: '0.68rem',
                fontWeight: 700,
                color: 'var(--gold-400)',
                letterSpacing: '0.12em',
                textTransform: 'uppercase',
                marginTop: '2px',
              }}
            >
              SISTEM ABSENSI AI
            </span>
          </div>
        </div>

        {/* Close Drawer Button */}
        <button
          onClick={handleClose}
          style={{
            background: 'rgba(255, 255, 255, 0.12)',
            border: 'none',
            borderRadius: 'var(--radius-sm)',
            width: '32px',
            height: '32px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            color: '#ffffff',
            cursor: 'pointer',
            transition: 'background var(--transition-fast)',
          }}
          title="Tutup Menu"
        >
          <X size={18} />
        </button>
      </div>

      {/* Navigation Sections */}
      <div
        style={{
          flex: 1,
          overflowY: 'auto',
          padding: '20px 14px',
          display: 'flex',
          flexDirection: 'column',
          gap: '24px',
        }}
      >
        {navigationSections.map((sec, secIdx) => (
          <div key={secIdx}>
            <div
              style={{
                fontSize: '0.70rem',
                fontWeight: 700,
                color: 'var(--emerald-300)',
                textTransform: 'uppercase',
                letterSpacing: '0.08em',
                marginBottom: '8px',
                paddingLeft: '12px',
                opacity: 0.8,
              }}
            >
              {sec.title}
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '4px' }}>
              {sec.items
                .filter((item) => {
                  // Pembatasan Khusus Role Santri: Jangan tampilkan menu Status & Edit Wajah AI / Registrasi Wajah
                  if (role === 'santri') {
                    const idLower = item.id.toLowerCase();
                    const labelLower = item.label.toLowerCase();
                    if (
                      idLower === 'face_enrollment' ||
                      idLower.includes('face') ||
                      labelLower.includes('wajah') ||
                      labelLower.includes('edit wajah') ||
                      labelLower.includes('biometrik')
                    ) {
                      return false;
                    }
                  }
                  return true;
                })
                .map((item) => {
                const Icon = item.icon;
                const isActive = activeTab === item.id;

                return (
                  <button
                    key={item.id}
                    onClick={() => {
                      setActiveTab(item.id);
                      handleClose();
                    }}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: '12px',
                      padding: '10px 14px',
                      borderRadius: 'var(--radius-md)',
                      border: 'none',
                      background: isActive
                        ? 'linear-gradient(90deg, rgba(16, 185, 129, 0.28) 0%, rgba(16, 185, 129, 0.08) 100%)'
                        : 'transparent',
                      color: isActive ? '#ffffff' : 'rgba(255, 255, 255, 0.75)',
                      fontWeight: isActive ? 700 : 500,
                      fontSize: '0.88rem',
                      cursor: 'pointer',
                      transition: 'all var(--transition-fast)',
                      justifyContent: 'flex-start',
                      position: 'relative',
                      borderLeft: isActive ? '3px solid var(--gold-400)' : '3px solid transparent',
                    }}
                    title={item.label}
                  >
                    <Icon size={20} color={isActive ? 'var(--gold-400)' : 'currentColor'} />

                    <span style={{ flex: 1, textAlign: 'left', whiteSpace: 'nowrap' }}>
                      {item.label}
                    </span>

                    {item.badge && (
                      <span
                        style={{
                          fontSize: '0.65rem',
                          fontWeight: 800,
                          padding: '2px 6px',
                          borderRadius: 'var(--radius-sm)',
                          backgroundColor: item.badge === 'LIVE' ? '#dc2626' : item.badge === 'NEW' ? '#7c3aed' : 'var(--gold-500)',
                          color: '#ffffff',
                          letterSpacing: '0.04em',
                        }}
                      >
                        {item.badge}
                      </span>
                    )}
                  </button>
                );
              })}
            </div>
          </div>
        ))}
      </div>

      {/* System Hardware & Status Card */}
      <div
        style={{
          margin: '0 14px 16px 14px',
          padding: '12px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: 'rgba(2, 44, 34, 0.65)',
          border: '1px solid rgba(16, 185, 129, 0.25)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '6px' }}>
          <Server size={16} color="var(--emerald-400)" />
          <span style={{ fontSize: '0.75rem', fontWeight: 700, color: '#ffffff' }}>
            Hardware Telemetri
          </span>
        </div>
        <div style={{ fontSize: '0.70rem', color: 'rgba(255, 255, 255, 0.70)', lineHeight: 1.4 }}>
          <div>CPU: Intel Core i3-N305 (8C)</div>
          <div>CV: YOLOv8n + Deep SORT + ArcFace</div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '5px', marginTop: '4px' }}>
            <span
              style={{
                width: '7px',
                height: '7px',
                borderRadius: '50%',
                backgroundColor: 'var(--emerald-400)',
                display: 'inline-block',
              }}
            />
            <span style={{ color: 'var(--emerald-300)', fontWeight: 600 }}>Engine Online</span>
          </div>
        </div>
      </div>

      {/* User Footer Profile & Logout */}
      <div
        style={{
          padding: '16px 14px',
          borderTop: '1px solid rgba(255, 255, 255, 0.08)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', overflow: 'hidden' }}>
          <div
            style={{
              width: '36px',
              height: '36px',
              borderRadius: '50%',
              background: 'linear-gradient(135deg, var(--emerald-500) 0%, var(--emerald-700) 100%)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontWeight: 700,
              color: '#ffffff',
              fontSize: '0.85rem',
              border: '2px solid var(--gold-400)',
            }}
          >
            {user?.username?.charAt(0).toUpperCase() || 'A'}
          </div>
          <div style={{ display: 'flex', flexDirection: 'column' }}>
            <span style={{ fontSize: '0.82rem', fontWeight: 700, color: '#ffffff' }}>
              {user?.username || 'Administrator'}
            </span>
            <span style={{ fontSize: '0.70rem', color: 'var(--gold-300)' }}>
              {user?.role?.toUpperCase() || 'ADMIN'}
            </span>
          </div>
        </div>

        <button
          onClick={logout}
          style={{
            background: 'rgba(220, 38, 38, 0.15)',
            border: '1px solid rgba(220, 38, 38, 0.35)',
            borderRadius: 'var(--radius-sm)',
            width: '34px',
            height: '34px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            color: '#f87171',
            cursor: 'pointer',
            transition: 'all var(--transition-fast)',
          }}
          title="Keluar / Logout"
        >
          <LogOut size={16} />
        </button>
      </div>
    </aside>
  );
};

import React, { useState, useEffect, useRef } from 'react';
import {
  Bell,
  Search,
  LogOut,
  CheckCircle2,
  AlertTriangle,
  Info,
  Trash2,
  X,
  BellOff,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { AccountSettingsModal } from '../common/AccountSettingsModal';
import { api } from '../../services/api';

interface HeaderProps {
  currentTab: string;
  onNavigate?: (tab: string) => void;
}

interface HeaderNotification {
  id: string;
  judul: string;
  pesan: string;
  waktu: string;
  tipe: 'info' | 'peringatan' | 'sukses';
}

const INITIAL_NOTIFICATIONS: HeaderNotification[] = [];

export const Header: React.FC<HeaderProps> = ({ currentTab, onNavigate }) => {
  const { user, logout } = useAuth();
  const [isSettingsOpen, setIsSettingsOpen] = useState<boolean>(false);
  const [notifications, setNotifications] = useState<HeaderNotification[]>(INITIAL_NOTIFICATIONS);
  const [isNotifOpen, setIsNotifOpen] = useState<boolean>(false);
  const notifRef = useRef<HTMLDivElement>(null);

  // Fetch real notifications from Backend on load
  useEffect(() => {
    const fetchNotifications = async () => {
      try {
        const res = await api.get<any>('/notifikasi/');
        const raw = Array.isArray(res) ? res : (res?.data || res?.items || []);
        if (Array.isArray(raw)) {
          const mapped: HeaderNotification[] = raw.map((n: any) => {
            let waktuStr = 'Baru saja';
            if (n.created_at) {
              try {
                const d = new Date(n.created_at);
                if (!isNaN(d.getTime())) {
                  waktuStr = d.toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' });
                }
              } catch (_) {}
            }
            return {
              id: String(n.id || Math.random()),
              judul: n.judul || 'Pengumuman Pesantren',
              pesan: n.pesan || '',
              waktu: waktuStr,
              tipe: n.tipe?.toString().toLowerCase().includes('peringatan')
                ? 'peringatan'
                : n.tipe?.toString().toLowerCase().includes('presensi')
                ? 'sukses'
                : 'info',
            };
          });
          setNotifications(mapped);
        } else {
          setNotifications([]);
        }
      } catch {
        setNotifications([]);
      }
    };

    fetchNotifications();
  }, []);

  // Close dropdown on outside click
  useEffect(() => {
    const handleClickOutside = (event: MouseEvent) => {
      if (notifRef.current && !notifRef.current.contains(event.target as Node)) {
        setIsNotifOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  const handleDeleteNotif = async (id: string, e: React.MouseEvent) => {
    e.stopPropagation();
    try {
      await api.delete(`/notifikasi/${id}`);
    } catch (_) {}
    setNotifications((prev) => prev.filter((n) => n.id !== id));
  };

  const handleClearAll = async (e: React.MouseEvent) => {
    e.stopPropagation();
    try {
      await api.delete('/notifikasi/');
    } catch (_) {}
    setNotifications([]);
  };

  const getBreadcrumbTitle = (tab: string) => {
    switch (tab) {
      case 'dashboard':
        return 'Ringkasan Eksekutif & Statistik';
      case 'cctv_live':
        return 'Monitoring AI CCTV & Face Recognition';
      case 'presensi_santri':
        return 'Monitoring Presensi Santri & Guru Real-Time';
      case 'laporan':
        return 'Rekapitulasi Kehadiran & Laporan Statistik';
      case 'santri':
        return 'Manajemen Biodata Santri & Roster Kelas';
      case 'guru':
        return 'Manajemen Dewan Guru & Asatidz';
      case 'wali':
        return 'Manajemen Relasi Wali & Santri';
      case 'kelas_mapel':
        return 'Struktur Kelas & Kurikulum Pembelajaran';
      case 'jadwal':
        return 'Jadwal Pelajaran & Alokasi Ruangan';
      case 'face_enrollment':
        return 'Pendaftaran Biometrik Wajah Santri (Multi-Foto)';
      case 'kamera_config':
        return 'Konfigurasi IP Camera & RTSP Stream';
      case 'audit_log':
      case '/admin/audit-log':
        return 'Transparansi Audit Trail & Catatan Sistem';
      case 'notifikasi':
      case '/admin/notifikasi':
      case 'admin/notifikasi':
        return 'Pusat Pengumuman & Notifikasi Pesantren';
      case 'teman_dan_guru':
        return 'Data Teman Sekelas';
      default:
        return 'Dashboard Sistem';
    }
  };

  return (
    <header
      style={{
        height: '74px',
        backgroundColor: 'var(--bg-card)',
        borderBottom: '1px solid var(--border-subtle)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        padding: '0 28px',
        position: 'sticky',
        top: 0,
        zIndex: 30,
        boxShadow: 'var(--shadow-sm)',
      }}
    >
      {/* Left: Breadcrumbs & Page Title */}
      <div style={{ display: 'flex', flexDirection: 'column', minWidth: 0, flexShrink: 1, paddingRight: '16px' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.75rem', color: 'var(--text-muted)' }}>
          <span style={{ fontWeight: 700, color: 'var(--emerald-800)', whiteSpace: 'nowrap' }}>ABSENSI PPSALSAMA</span>
          <span>/</span>
          <span style={{ color: 'var(--gold-600)', fontWeight: 600, whiteSpace: 'nowrap' }}>{currentTab.replace('_', ' ').toUpperCase()}</span>
        </div>
        <h1
          style={{
            fontSize: '1.20rem',
            fontWeight: 800,
            color: 'var(--text-main)',
            letterSpacing: '-0.02em',
            whiteSpace: 'nowrap',
            overflow: 'hidden',
            textOverflow: 'ellipsis',
          }}
        >
          {getBreadcrumbTitle(currentTab)}
        </h1>
      </div>

      {/* Center: Search Bar */}
      <div style={{ display: 'flex', alignItems: 'center' }}>
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            backgroundColor: 'var(--bg-app)',
            padding: '8px 16px',
            borderRadius: 'var(--radius-full)',
            border: '1px solid var(--border-subtle)',
            width: '280px',
          }}
        >
          <Search size={16} color="var(--text-muted)" />
          <input
            type="text"
            placeholder="Cari santri, NIS, kelas..."
            style={{
              border: 'none',
              background: 'transparent',
              outline: 'none',
              fontSize: '0.85rem',
              color: 'var(--text-main)',
              width: '100%',
            }}
          />
        </div>
      </div>

      {/* Right: Notifications & Admin Profile */}
      <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
        {/* Notification Dropdown Container */}
        <div ref={notifRef} style={{ position: 'relative' }}>
          <button
            onClick={() => {
              setIsNotifOpen(false);
              onNavigate?.('notifikasi');
            }}
            style={{
              position: 'relative',
              background: isNotifOpen ? 'var(--emerald-50)' : 'var(--bg-app)',
              border: isNotifOpen ? '1px solid var(--emerald-600)' : '1px solid var(--border-subtle)',
              borderRadius: 'var(--radius-md)',
              width: '40px',
              height: '40px',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: 'pointer',
              color: isNotifOpen ? 'var(--emerald-800)' : 'var(--text-secondary)',
              transition: 'all 0.2s',
            }}
            title="Pusat Notifikasi"
          >
            <Bell size={18} />
            {/* Conditional Notification Badge */}
            {notifications.length > 0 && (
              <span
                style={{
                  position: 'absolute',
                  top: '-4px',
                  right: '-4px',
                  minWidth: '18px',
                  height: '18px',
                  padding: '0 4px',
                  borderRadius: '9999px',
                  backgroundColor: '#ef4444',
                  color: '#ffffff',
                  fontSize: '0.68rem',
                  fontWeight: 800,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  border: '2px solid #ffffff',
                  boxShadow: '0 2px 4px rgba(0,0,0,0.15)',
                }}
              >
                {notifications.length}
              </span>
            )}
          </button>

          {/* Dropdown Panel */}
          {isNotifOpen && (
            <div
              style={{
                position: 'absolute',
                top: '48px',
                right: 0,
                width: '360px',
                maxWidth: '90vw',
                backgroundColor: '#ffffff',
                borderRadius: 'var(--radius-lg)',
                boxShadow: '0 16px 36px rgba(0,0,0,0.16)',
                border: '1px solid var(--border-subtle)',
                zIndex: 1000,
                animation: 'fadeIn 0.2s ease-out',
                overflow: 'hidden',
              }}
            >
              {/* Dropdown Header */}
              <div
                style={{
                  padding: '14px 18px',
                  background: 'linear-gradient(135deg, var(--emerald-800) 0%, var(--emerald-950) 100%)',
                  color: '#ffffff',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Bell size={16} color="var(--gold-400)" />
                  <span style={{ fontSize: '0.90rem', fontWeight: 800 }}>Pusat Notifikasi</span>
                  {notifications.length > 0 && (
                    <span
                      style={{
                        backgroundColor: 'rgba(245, 158, 11, 0.25)',
                        color: 'var(--gold-300)',
                        fontSize: '0.72rem',
                        fontWeight: 800,
                        padding: '2px 8px',
                        borderRadius: '9999px',
                        border: '1px solid rgba(245, 158, 11, 0.4)',
                      }}
                    >
                      {notifications.length} Baru
                    </span>
                  )}
                </div>

                {notifications.length > 0 && (
                  <button
                    onClick={handleClearAll}
                    style={{
                      background: 'none',
                      border: 'none',
                      color: 'rgba(255, 255, 255, 0.85)',
                      fontSize: '0.74rem',
                      fontWeight: 700,
                      cursor: 'pointer',
                      display: 'flex',
                      alignItems: 'center',
                      gap: '4px',
                      padding: '4px 8px',
                      borderRadius: '4px',
                    }}
                    title="Bersihkan semua notifikasi"
                  >
                    <Trash2 size={13} />
                    <span>Hapus Semua</span>
                  </button>
                )}
              </div>

              {/* Dropdown Body: Notification List */}
              <div style={{ maxHeight: '360px', overflowY: 'auto' }}>
                {notifications.length === 0 ? (
                  <div style={{ padding: '36px 20px', textAlign: 'center', color: 'var(--text-muted)' }}>
                    <BellOff size={36} style={{ margin: '0 auto 10px', opacity: 0.4 }} />
                    <div style={{ fontSize: '0.88rem', fontWeight: 700, color: 'var(--text-main)', marginBottom: '4px' }}>
                      Tidak Ada Notifikasi Baru
                    </div>
                    <div style={{ fontSize: '0.78rem' }}>Semua notifikasi telah dibersihkan.</div>
                  </div>
                ) : (
                  <div style={{ display: 'flex', flexDirection: 'column' }}>
                    {notifications.map((item, index) => {
                      const isLast = index === notifications.length - 1;
                      return (
                        <div
                          key={item.id}
                          style={{
                            padding: '12px 16px',
                            display: 'flex',
                            gap: '12px',
                            borderBottom: isLast ? 'none' : '1px solid var(--border-subtle)',
                            backgroundColor: '#ffffff',
                            transition: 'background 0.15s',
                          }}
                        >
                          {/* Type Icon */}
                          <div style={{ marginTop: '2px', flexShrink: 0 }}>
                            {item.tipe === 'sukses' && <CheckCircle2 size={18} color="var(--emerald-600)" />}
                            {item.tipe === 'peringatan' && <AlertTriangle size={18} color="#d97706" />}
                            {item.tipe === 'info' && <Info size={18} color="#2563eb" />}
                          </div>

                          {/* Text Content */}
                          <div style={{ flex: 1, minWidth: 0 }}>
                            <div style={{ fontSize: '0.84rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '2px' }}>
                              {item.judul}
                            </div>
                            <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', lineHeight: 1.4, marginBottom: '4px' }}>
                              {item.pesan}
                            </div>
                            <div style={{ fontSize: '0.70rem', color: 'var(--text-muted)', fontWeight: 600 }}>
                              {item.waktu}
                            </div>
                          </div>

                          {/* Delete Item Button */}
                          <button
                            onClick={(e) => handleDeleteNotif(item.id, e)}
                            style={{
                              background: 'none',
                              border: 'none',
                              color: 'var(--text-muted)',
                              cursor: 'pointer',
                              padding: '2px 4px',
                              borderRadius: '4px',
                              alignSelf: 'flex-start',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                            }}
                            title="Hapus notifikasi ini"
                          >
                            <X size={15} />
                          </button>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>

              {/* Footer: Buka Halaman Pengumuman */}
              <div
                style={{
                  padding: '10px 16px',
                  borderTop: '1px solid var(--border-subtle)',
                  backgroundColor: '#f8fafc',
                  textAlign: 'center',
                }}
              >
                <button
                  type="button"
                  onClick={() => {
                    setIsNotifOpen(false);
                    onNavigate?.('notifikasi');
                  }}
                  style={{
                    background: 'none',
                    border: 'none',
                    color: 'var(--emerald-800)',
                    fontSize: '0.82rem',
                    fontWeight: 800,
                    cursor: 'pointer',
                  }}
                >
                  Buka Pusat Pengumuman & Broadcast &rarr;
                </button>
              </div>
            </div>
          )}
        </div>

        {/* User Profile Badge (Clickable for Account Settings) */}
        <div
          onClick={() => setIsSettingsOpen(true)}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
            paddingLeft: '8px',
            borderLeft: '1px solid var(--border-subtle)',
            cursor: 'pointer',
            padding: '4px 8px',
            borderRadius: 'var(--radius-md)',
            transition: 'background 0.2s',
          }}
          title="Klik untuk Pengaturan Akun & Profil"
        >
          <div
            style={{
              width: '40px',
              height: '40px',
              borderRadius: '50%',
              background: user?.foto_profil
                ? `url(${user.foto_profil}) center/cover no-repeat`
                : 'linear-gradient(135deg, var(--emerald-600) 0%, var(--emerald-800) 100%)',
              color: '#ffffff',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontWeight: 800,
              fontSize: '0.90rem',
              boxShadow: 'var(--shadow-sm)',
              border: '2px solid #D4AF37',
            }}
          >
            {!user?.foto_profil && (user?.username?.charAt(0).toUpperCase() || 'A')}
          </div>
          <div style={{ display: 'flex', flexDirection: 'column' }}>
            <span style={{ fontSize: '0.85rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {user?.nama_lengkap || user?.username || 'Admin Utama'}
            </span>
            <span
              style={{
                fontSize: '0.68rem',
                fontWeight: 700,
                color: 'var(--gold-600)',
                textTransform: 'uppercase',
                letterSpacing: '0.04em',
              }}
            >
              {user?.role || 'Administrator'}
            </span>
          </div>
        </div>

        {/* Tombol Logout Jelas */}
        <button
          onClick={() => {
            if (window.confirm('Apakah Anda yakin ingin keluar dari akun?')) {
              logout();
            }
          }}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '6px',
            padding: '7px 12px',
            borderRadius: 'var(--radius-md)',
            backgroundColor: '#FEF2F2',
            color: '#DC2626',
            border: '1px solid #FECACA',
            fontWeight: 700,
            fontSize: '0.78rem',
            cursor: 'pointer',
            transition: 'all 0.2s',
          }}
          title="Keluar dari Akun"
        >
          <LogOut size={16} />
          <span>Keluar</span>
        </button>
      </div>

      {/* Modal Pengaturan Akun & Profil */}
      <AccountSettingsModal
        isOpen={isSettingsOpen}
        onClose={() => setIsSettingsOpen(false)}
      />
    </header>
  );
};

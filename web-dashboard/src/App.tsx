import React, { useState, useEffect } from 'react';
import { AuthProvider, useAuth } from './context/AuthContext';
import { LoginPage } from './pages/LoginPage';
import { DashboardLayout } from './components/layout/DashboardLayout';
import { DashboardHome } from './pages/DashboardHome';
import { GuruDashboardHome } from './pages/GuruDashboardHome';
import { SantriDashboardHome } from './pages/SantriDashboardHome';
import { WaliDashboardHome } from './pages/WaliDashboardHome';
import { CCTVLivePage } from './pages/CCTVLivePage';
import { MonitoringPresensiPage } from './pages/MonitoringPresensiPage';
import { LaporanStatistikPage } from './pages/LaporanStatistikPage';
import { FaceEnrollmentPage } from './pages/FaceEnrollmentPage';
import { KameraConfigPage } from './pages/KameraConfigPage';
import { AuditLogPage } from './pages/AuditLogPage';
import { SantriPage } from './pages/SantriPage';
import { GuruPage } from './pages/GuruPage';
import { WaliSantriPage } from './pages/WaliSantriPage';
import { KelasMapelPage } from './pages/KelasMapelPage';
import { JadwalPage } from './pages/JadwalPage';
// Fase 14
import { NotifikasiPage } from './pages/NotifikasiPage';
import { UserManajemenPage } from './pages/UserManajemenPage';
import { PengaturanSistemPage } from './pages/PengaturanSistemPage';
// Operasional & Kesiswaan CRUD
import { PerizinanPage } from './pages/PerizinanPage';
import { PrestasiPoinPage } from './pages/PrestasiPoinPage';
import { TemanGuruPage } from './pages/TemanGuruPage';
import { ApprovalAkunPage } from './pages/ApprovalAkunPage';
import { NetworkErrorBanner } from './components/common/NetworkErrorBanner';
import { ErrorBoundary } from './components/common/ErrorBoundary';
import { Sparkles, Construction, ArrowLeft } from 'lucide-react';

export const getDefaultTabForRole = (role?: string): string => {
  const normalized = String(role || '').toLowerCase();
  if (normalized === 'guru') return 'guru_dashboard';
  if (normalized === 'santri') return 'santri_dashboard';
  if (normalized === 'wali' || normalized === 'wali_santri') return 'wali_dashboard';
  return 'dashboard'; // admin
};

const ModulePlaceholder: React.FC<{ tabId: string; onBack: () => void }> = ({ tabId, onBack }) => {
  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      <div
        className="card"
        style={{
          padding: '48px 32px',
          textAlign: 'center',
          maxWidth: '680px',
          margin: '40px auto',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
        }}
      >
        <div
          style={{
            width: '64px',
            height: '64px',
            borderRadius: '50%',
            background: 'rgba(217, 119, 6, 0.12)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            marginBottom: '16px',
            color: 'var(--gold-600)',
          }}
        >
          <Construction size={32} />
        </div>

        <div className="badge badge-gold" style={{ marginBottom: '12px' }}>
          <Sparkles size={12} />
          Fase Pengembangan Mendatang
        </div>

        <h2 style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '8px' }}>
          Modul {tabId}
        </h2>
        <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', lineHeight: 1.6, maxWidth: '480px', marginBottom: '24px' }}>
          Fitur ini sedang dalam tahapan pipeline pengembangan sistem informasi pesantren.
        </p>

        <button
          onClick={onBack}
          className="btn btn-secondary"
          style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
        >
          <ArrowLeft size={16} />
          Kembali ke Dashboard Utama
        </button>
      </div>
    </div>
  );
};

const MainDashboardApp: React.FC = () => {
  const { user, isAuthenticated, isLoading } = useAuth();
  const [currentTab, setCurrentTab] = useState<string>('dashboard');
  const [monitoringInitialTab, setMonitoringInitialTab] = useState<'santri' | 'guru'>('santri');
  const [monitoringNavKey, setMonitoringNavKey] = useState<number>(0);
  const rawRole = String(user?.role || (user as any)?.role_nama || 'admin').toLowerCase();
  const role = rawRole === 'wali_santri' ? 'wali' : rawRole;

  // Otomatis arahkan ke dashboard yang sesuai peran saat login
  useEffect(() => {
    if (user?.role || (user as any)?.role_nama) {
      const activeRole = user?.role || (user as any)?.role_nama;
      const targetDefaultTab = getDefaultTabForRole(activeRole);
      setCurrentTab(targetDefaultTab);
    }
  }, [user?.role, (user as any)?.role_nama]);

  if (isLoading) {
    return (
      <div
        style={{
          display: 'flex',
          minHeight: '100vh',
          alignItems: 'center',
          justifyContent: 'center',
          backgroundColor: 'var(--bg-app)',
          flexDirection: 'column',
          gap: '16px',
        }}
      >
        <div
          style={{
            width: '48px',
            height: '48px',
            border: '4px solid rgba(13, 92, 58, 0.15)',
            borderTopColor: 'var(--emerald-600)',
            borderRadius: '50%',
            animation: 'spin 0.8s linear infinite',
          }}
        />
        <p style={{ color: 'var(--emerald-800)', fontWeight: 600, fontSize: '0.92rem' }}>
          Memuat Sistem Informasi Pesantren...
        </p>
      </div>
    );
  }

  if (!isAuthenticated) {
    return (
      <LoginPage
        onLoginSuccess={(loggedInUser) => {
          const role = loggedInUser.role || (loggedInUser as any)?.role_nama;
          setCurrentTab(getDefaultTabForRole(role));
        }}
      />
    );
  }

  const handleSetTab = (tab: string) => {
    const normalized = (tab || '').trim().toLowerCase();
    if (normalized === '/admin/notifikasi' || normalized === 'admin/notifikasi') {
      setCurrentTab('notifikasi');
    } else if (normalized === '/admin/audit-log' || normalized === 'admin/audit-log') {
      setCurrentTab('audit_log');
    } else if (normalized === 'presensi_santri:guru' || normalized === 'presensi_guru') {
      setMonitoringInitialTab('guru');
      setMonitoringNavKey((k) => k + 1);
      setCurrentTab('presensi_santri');
    } else if (normalized === 'presensi_santri:santri' || normalized === 'presensi_santri') {
      setMonitoringInitialTab('santri');
      setMonitoringNavKey((k) => k + 1);
      setCurrentTab('presensi_santri');
    } else {
      setCurrentTab(tab);
    }
  };

  return (
    <DashboardLayout currentTab={currentTab} setCurrentTab={handleSetTab}>
      <ErrorBoundary key={currentTab} fallbackTitle="Terjadi Kendala Pada Halaman Ini">
      {/* ── Role-Specific Dashboards (Utama per Peran) ── */}
      {currentTab === 'dashboard' && <DashboardHome onNavigate={(tab) => handleSetTab(tab)} />}
      {currentTab === 'guru_dashboard' && <GuruDashboardHome onNavigate={(tab) => handleSetTab(tab)} />}
      {currentTab === 'santri_dashboard' && <SantriDashboardHome onNavigate={(tab) => handleSetTab(tab)} />}
      {currentTab === 'wali_dashboard' && <WaliDashboardHome onNavigate={(tab) => handleSetTab(tab)} />}

      {/* ── Fitur Monitoring & Presensi ── */}
      {currentTab === 'cctv_live' && <CCTVLivePage />}
      {currentTab === 'presensi_santri' && (
        <MonitoringPresensiPage
          key={`monitoring-${monitoringInitialTab}-${monitoringNavKey}`}
          initialTab={monitoringInitialTab}
        />
      )}
      {currentTab === 'laporan' && <LaporanStatistikPage />}

      {/* ── Data Master (Fase 12) ── */}
      {currentTab === 'santri' && <SantriPage onNavigate={(tab) => handleSetTab(tab)} />}
      {currentTab === 'guru' && <GuruPage />}
      {currentTab === 'wali' && <WaliSantriPage />}
      {currentTab === 'kelas_mapel' && <KelasMapelPage />}
      {currentTab === 'jadwal' && <JadwalPage />}

      {/* ── Biometrik & Keamanan (Fase 13) ── */}
      {currentTab === 'face_enrollment' && (role === 'santri' ? <SantriDashboardHome onNavigate={(tab) => handleSetTab(tab)} /> : <FaceEnrollmentPage />)}
      {currentTab === 'kamera_config' && <KameraConfigPage />}
      {(currentTab === 'audit_log' || currentTab === '/admin/audit-log' || currentTab === 'admin/audit-log') && <AuditLogPage />}

      {/* ── Fitur Lanjutan (Fase 14) ── */}
      {(currentTab === 'notifikasi' || currentTab === '/admin/notifikasi' || currentTab === 'admin/notifikasi') && <NotifikasiPage />}
      {currentTab === 'user_manajemen' && <UserManajemenPage />}
      {currentTab === 'pengaturan_sistem' && <PengaturanSistemPage />}

      {/* ── Kesiswaan & Operasional (CRUD Lengkap) ── */}
      {currentTab === 'perizinan' && <PerizinanPage />}
      {currentTab === 'prestasi' && <PrestasiPoinPage />}
      {currentTab === 'teman_dan_guru' && <TemanGuruPage />}
      {currentTab === 'approval_akun' && <ApprovalAkunPage />}

      {/* ── Fallback Module ── */}
      {![
        'dashboard',
        'guru_dashboard',
        'santri_dashboard',
        'wali_dashboard',
        'teman_dan_guru',
        'cctv_live',
        'presensi_santri',
        'laporan',
        'approval_akun',
        'perizinan',
        'prestasi',
        'santri',
        'guru',
        'wali',
        'kelas_mapel',
        'jadwal',
        'face_enrollment',
        'kamera_config',
        'audit_log',
        '/admin/audit-log',
        'admin/audit-log',
        'notifikasi',
        '/admin/notifikasi',
        'admin/notifikasi',
        'user_manajemen',
        'pengaturan_sistem',
      ].includes(currentTab) && (
        <ModulePlaceholder
          tabId={currentTab}
          onBack={() => {
            const role = user?.role || (user as any)?.role_nama;
            setCurrentTab(getDefaultTabForRole(role));
          }}
        />
      )}
      </ErrorBoundary>
    </DashboardLayout>
  );
};

export default function App() {
  return (
    <ErrorBoundary fallbackTitle="Terjadi Kendala Pada Aplikasi">
      <AuthProvider>
        <NetworkErrorBanner />
        <MainDashboardApp />
      </AuthProvider>
    </ErrorBoundary>
  );
}

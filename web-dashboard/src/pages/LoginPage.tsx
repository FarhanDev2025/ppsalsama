import React, { useState } from 'react';
import {
  Lock,
  Eye,
  EyeOff,
  Shield,
  GraduationCap,
  Users,
  BookOpen,
  Mail,
  Phone,
  User,
  ShieldAlert,
  CheckCircle,
  X,
  AlertCircle,
  KeyRound,
  Send,
  Clock,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import type { User as UserProfile } from '../types';

type RoleKey = 'admin' | 'guru' | 'santri' | 'wali';

interface RoleConfig {
  key: RoleKey;
  label: string;
  badgeLabel: string;
  buttonLabel: string;
  submitButtonText: string;
  inputLabel: string;
  inputBadge: string;
  placeholder: string;
  defaultIdentifier: string;
  defaultPassword: string;
  buttonIcon: React.ComponentType<{ size?: number; color?: string; className?: string }>;
  inputIcon: React.ComponentType<{ size?: number; color?: string; className?: string }>;
}

const ROLES: RoleConfig[] = [
  {
    key: 'admin',
    label: 'Admin',
    badgeLabel: 'Administrator',
    buttonLabel: 'Admin',
    submitButtonText: 'Masuk sebagai Admin',
    inputLabel: 'Email / Username / ID',
    inputBadge: 'Email / Username / ID',
    placeholder: 'Email / Username / ID',
    defaultIdentifier: '',
    defaultPassword: '',
    buttonIcon: Shield,
    inputIcon: Mail,
  },
  {
    key: 'guru',
    label: 'Dewan Guru',
    badgeLabel: 'Tenaga Pengajar',
    buttonLabel: 'Dewan Guru',
    submitButtonText: 'Masuk sebagai Dewan Guru',
    inputLabel: 'Email / Username / ID',
    inputBadge: 'Email / Username / ID',
    placeholder: 'Email / Username / ID',
    defaultIdentifier: '',
    defaultPassword: '',
    buttonIcon: GraduationCap,
    inputIcon: Phone,
  },
  {
    key: 'santri',
    label: 'Santri',
    badgeLabel: 'Santriwan / Wati',
    buttonLabel: 'Santri',
    submitButtonText: 'Masuk sebagai Santri',
    inputLabel: 'Email / Username / ID',
    inputBadge: 'Email / Username / ID',
    placeholder: 'Email / Username / ID',
    defaultIdentifier: '',
    defaultPassword: '',
    buttonIcon: User,
    inputIcon: BookOpen,
  },
  {
    key: 'wali',
    label: 'Wali Santri',
    badgeLabel: 'Orang Tua / Wali',
    buttonLabel: 'Wali Santri',
    submitButtonText: 'Masuk sebagai Wali Santri',
    inputLabel: 'Email / Username',
    inputBadge: 'Email / Username',
    placeholder: 'Email / Username',
    defaultIdentifier: '',
    defaultPassword: '',
    buttonIcon: Users,
    inputIcon: Phone,
  },
];

interface LoginPageProps {
  onLoginSuccess?: (user: UserProfile) => void;
}

export const LoginPage: React.FC<LoginPageProps> = ({ onLoginSuccess }) => {
  const { login } = useAuth();
  const [selectedRole, setSelectedRole] = useState<RoleKey>('admin');
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [toast, setToast] = useState<{ show: boolean; message: string; type: 'error' | 'success' }>({
    show: false,
    message: '',
    type: 'error',
  });

  // ── Modal Registrasi Akun Baru
  const [showRegisterModal, setShowRegisterModal] = useState(false);
  const [regForm, setRegForm] = useState({
    nama_lengkap: '',
    tempat_lahir: '',
    tanggal_lahir: '',
    jenis_kelamin: 'laki-laki',
    alamat: '',
    role: 'santri',
    email: '',
    no_telepon: '',
    nomor_hp_wali: '',
    identitas_id: '',
    anak_nis: '',
    password: '',
    confirm_password: '',
  });
  const [regLoading, setRegLoading] = useState(false);
  const [regSuccessMsg, setRegSuccessMsg] = useState<string | null>(null);
  const [regErrorMsg, setRegErrorMsg] = useState<string | null>(null);

  // ── Modal Lupa Kata Sandi (3-Step OTP Verification via Gmail SMTP)
  const [showForgotModal, setShowForgotModal] = useState(false);
  const [forgotStep, setForgotStep] = useState<1 | 2 | 3>(1);
  const [forgotEmail, setForgotEmail] = useState('');
  const [forgotOtp, setForgotOtp] = useState('');
  const [forgotNewPass, setForgotNewPass] = useState('');
  const [forgotConfirmPass, setForgotConfirmPass] = useState('');
  const [forgotLoading, setForgotLoading] = useState(false);
  const [forgotSuccessMsg, setForgotSuccessMsg] = useState<string | null>(null);
  const [forgotErrorMsg, setForgotErrorMsg] = useState<string | null>(null);

  const activeRole = ROLES.find((r) => r.key === selectedRole) || ROLES[0];
  const InputIconComponent = activeRole.inputIcon;

  const handleRoleSelect = (role: RoleConfig) => {
    setSelectedRole(role.key);
    setIdentifier('');
    setPassword('');
    setErrorMsg(null);
    setToast({ show: false, message: '', type: 'error' });
  };

  const handleRegisterSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setRegErrorMsg(null);
    setRegSuccessMsg(null);

    const isWali = regForm.role === 'wali_santri' || regForm.role === 'wali';
    const isSantri = regForm.role === 'santri';
    const isGuru = regForm.role === 'guru';

    if (
      !regForm.nama_lengkap.trim() ||
      !regForm.tempat_lahir.trim() ||
      !regForm.alamat.trim() ||
      !regForm.jenis_kelamin ||
      !regForm.email.trim() ||
      !regForm.no_telepon.trim() ||
      !regForm.password
    ) {
      setRegErrorMsg('Harap lengkapi semua bidang yang bertanda wajib (*)');
      return;
    }

    if (isSantri && !regForm.identitas_id.trim()) {
      setRegErrorMsg('NIS (Nomor Induk Santri) wajib diisi untuk pendaftaran peran Santri.');
      return;
    }

    if (isGuru && !regForm.identitas_id.trim()) {
      setRegErrorMsg('NIP / ID Guru wajib diisi untuk pendaftaran peran Guru.');
      return;
    }

    if (isWali && !regForm.anak_nis.trim()) {
      setRegErrorMsg('NIS Anak (Santri) yang Diwakili wajib diisi.');
      return;
    }

    if (regForm.password !== regForm.confirm_password) {
      setRegErrorMsg('Konfirmasi kata sandi tidak cocok.');
      return;
    }

    if (regForm.password.length < 6) {
      setRegErrorMsg('Kata sandi minimal 6 karakter.');
      return;
    }

    setRegLoading(true);
    try {
      const payload = {
        nama_lengkap: regForm.nama_lengkap.trim(),
        tempat_lahir: regForm.tempat_lahir.trim(),
        tanggal_lahir: regForm.tanggal_lahir || undefined,
        jenis_kelamin: regForm.jenis_kelamin,
        alamat: regForm.alamat.trim(),
        role: regForm.role,
        email: regForm.email.trim(),
        no_telepon: regForm.no_telepon.trim(),
        nomor_hp_wali: isSantri && regForm.nomor_hp_wali.trim() ? regForm.nomor_hp_wali.trim() : undefined,
        identitas_id: !isWali && regForm.identitas_id.trim() ? regForm.identitas_id.trim() : undefined,
        anak_nis: isWali && regForm.anak_nis.trim() ? regForm.anak_nis.trim() : undefined,
        password: regForm.password,
      };

      const res = await api.post<{ message: string }>('/auth/register', payload);
      setRegSuccessMsg(res.message || 'Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.');
      setRegForm({
        nama_lengkap: '',
        tempat_lahir: '',
        tanggal_lahir: '',
        jenis_kelamin: 'laki-laki',
        alamat: '',
        role: 'santri',
        email: '',
        no_telepon: '',
        nomor_hp_wali: '',
        identitas_id: '',
        anak_nis: '',
        password: '',
        confirm_password: '',
      });
    } catch (err: any) {
      setRegErrorMsg(err.message || 'Gagal melakukan pendaftaran. Silakan coba lagi.');
    } finally {
      setRegLoading(false);
    }
  };

  const handleForgotRequestOtp = async (e?: React.FormEvent) => {
    if (e) e.preventDefault();
    setForgotErrorMsg(null);
    setForgotSuccessMsg(null);
    if (!forgotEmail.trim()) {
      const msg = 'Harap masukkan alamat email Anda.';
      setForgotErrorMsg(msg);
      setToast({ show: true, message: msg, type: 'error' });
      return;
    }

    setForgotLoading(true);
    try {
      const res = await api.post<{ message: string }>('/auth/forgot-password', { email: forgotEmail.trim() });
      setForgotStep(2);
      const successText = res.message || 'Kode OTP telah dikirim';
      setForgotSuccessMsg(successText);
      setToast({
        show: true,
        message: 'Kode OTP telah dikirim ke email Anda. Silakan periksa kotak masuk atau spam.',
        type: 'success',
      });
    } catch (err: any) {
      console.error('Forgot password error:', err);
      const rawMsg = err.message || '';
      const displayError = rawMsg.includes('tidak terdaftar')
        ? 'Email tidak terdaftar'
        : rawMsg || 'Gagal mengirim kode OTP.';
      setForgotErrorMsg(displayError);
      setToast({
        show: true,
        message: displayError,
        type: 'error',
      });
    } finally {
      setForgotLoading(false);
    }
  };

  const handleForgotVerifyOtp = async (e: React.FormEvent) => {
    e.preventDefault();
    setForgotErrorMsg(null);
    setForgotSuccessMsg(null);
    if (!forgotOtp.trim() || forgotOtp.trim().length !== 6) {
      setForgotErrorMsg('Harap masukkan 6 digit kode OTP yang valid.');
      return;
    }

    setForgotLoading(true);
    try {
      await api.post('/auth/verify-otp-step', { email: forgotEmail.trim(), otp: forgotOtp.trim() });
      setForgotStep(3);
      setForgotSuccessMsg('Kode OTP valid! Silakan masukkan kata sandi baru Anda.');
    } catch (err: any) {
      setForgotErrorMsg(err.message || 'Kode OTP tidak valid atau telah kedaluwarsa.');
    } finally {
      setForgotLoading(false);
    }
  };

  const handleForgotResetPassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setForgotErrorMsg(null);
    setForgotSuccessMsg(null);

    if (!forgotNewPass || forgotNewPass.length < 6) {
      setForgotErrorMsg('Kata sandi baru minimal 6 karakter.');
      return;
    }

    if (forgotNewPass !== forgotConfirmPass) {
      setForgotErrorMsg('Konfirmasi kata sandi baru tidak cocok.');
      return;
    }

    setForgotLoading(true);
    try {
      await api.post('/auth/verify-otp', {
        email: forgotEmail.trim(),
        otp: forgotOtp.trim(),
        new_password: forgotNewPass,
      });
      alert('Kata sandi Anda berhasil diperbarui! Silakan masuk dengan kata sandi baru Anda.');
      setShowForgotModal(false);
      setForgotStep(1);
      setForgotEmail('');
      setForgotOtp('');
      setForgotNewPass('');
      setForgotConfirmPass('');
    } catch (err: any) {
      setForgotErrorMsg(err.message || 'Gagal mereset kata sandi.');
    } finally {
      setForgotLoading(false);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!identifier.trim() || !password) {
      const msg = 'Harap masukkan kredensial login dan password Anda.';
      setErrorMsg(msg);
      setToast({ show: true, message: msg, type: 'error' });
      return;
    }

    setErrorMsg(null);
    setToast({ show: false, message: '', type: 'error' });
    setLoading(true);

    try {
      const loggedUser = await login(identifier.trim(), password, selectedRole);
      setToast({
        show: true,
        message: 'Login berhasil! Mengalihkan ke dashboard...',
        type: 'success',
      });
      if (onLoginSuccess && loggedUser) {
        onLoginSuccess(loggedUser);
      }
    } catch (err: any) {
      console.error('Login submit error:', err);
      const rawMsg = err.message || '';
      let msg = 'Email/Username atau Kata Sandi salah';
      if (rawMsg.includes('bukan') || rawMsg.includes('persetujuan') || rawMsg.includes('ditolak')) {
        msg = rawMsg;
      } else {
        msg = 'Email/Username atau Kata Sandi salah';
      }
      setErrorMsg(msg);
      setToast({ show: true, message: msg, type: 'error' });
    } finally {
      setLoading(false);
    }
  };

  return (
    <div
      className="animate-fade-in login-fullscreen-grid"
      style={{
        minHeight: '100vh',
        width: '100%',
        display: 'grid',
        gridTemplateColumns: '1.15fr 1fr',
        margin: 0,
        padding: 0,
        backgroundColor: '#0B3B24',
        position: 'relative',
        overflow: 'hidden',
        fontFamily: "'Plus Jakarta Sans', sans-serif",
      }}
    >
      {/* ── Floating Notification Toast for Clear User Feedback ── */}
      {toast.show && (
        <div
          role="alert"
          style={{
            position: 'fixed',
            top: '24px',
            left: '50%',
            transform: 'translateX(-50%)',
            zIndex: 99999,
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            padding: '14px 20px',
            borderRadius: '12px',
            backgroundColor: toast.type === 'error' ? '#991B1B' : '#065F46',
            color: '#FFFFFF',
            boxShadow: '0 10px 25px -5px rgba(0, 0, 0, 0.5), 0 8px 10px -6px rgba(0, 0, 0, 0.3)',
            border: toast.type === 'error' ? '1px solid #EF4444' : '1px solid #10B981',
            maxWidth: '92%',
            width: '460px',
            animation: 'fadeInDown 0.25s ease-out',
          }}
        >
          {toast.type === 'error' ? (
            <ShieldAlert size={22} color="#FCA5A5" style={{ flexShrink: 0 }} />
          ) : (
            <CheckCircle size={22} color="#6EE7B7" style={{ flexShrink: 0 }} />
          )}
          <div style={{ flex: 1, fontSize: '0.88rem', fontWeight: 600, lineHeight: 1.4 }}>
            {toast.message}
          </div>
          <button
            type="button"
            onClick={() => setToast((prev) => ({ ...prev, show: false }))}
            style={{
              background: 'none',
              border: 'none',
              color: '#FFFFFF',
              cursor: 'pointer',
              padding: '4px',
              display: 'flex',
              alignItems: 'center',
              opacity: 0.85,
            }}
            title="Tutup Notifikasi"
          >
            <X size={18} />
          </button>
        </div>
      )}

      {/* ── Keyframe Animations for Golden Light Rays & Glowing Badges ── */}
      <style>{`
        @keyframes flowingGoldStream {
          0% {
            stroke-dashoffset: 400;
          }
          100% {
            stroke-dashoffset: 0;
          }
        }

        @keyframes wavePulseGlow {
          0%, 100% {
            opacity: 0.65;
            filter: drop-shadow(0 0 6px rgba(255, 230, 138, 0.35));
          }
          50% {
            opacity: 0.95;
            filter: drop-shadow(0 0 16px rgba(255, 230, 138, 0.75));
          }
        }

        @keyframes goldAuraPulse {
          0%, 100% {
            transform: scale(1);
            opacity: 0.45;
          }
          50% {
            transform: scale(1.22);
            opacity: 0.85;
          }
        }

        @keyframes badgeShineGlow {
          0%, 100% {
            box-shadow: 0 0 18px rgba(212, 175, 55, 0.45), inset 0 0 14px rgba(212, 175, 55, 0.25);
            border-color: #D4AF37;
          }
          50% {
            box-shadow: 0 0 32px rgba(255, 230, 138, 0.80), inset 0 0 22px rgba(255, 230, 138, 0.55);
            border-color: #FDE68A;
          }
        }

        @keyframes metallicTextShine {
          0% {
            background-position: 0% 50%;
          }
          50% {
            background-position: 100% 50%;
          }
          100% {
            background-position: 0% 50%;
          }
        }

        .gold-stream-1 {
          stroke-dasharray: 8 6;
          animation: flowingGoldStream 12s linear infinite;
        }

        .gold-stream-2 {
          stroke-dasharray: 12 8;
          animation: flowingGoldStream 9s linear infinite reverse;
        }

        .gold-wave-glow {
          animation: wavePulseGlow 4s ease-in-out infinite;
        }

        .badge-glow-anim-1 {
          animation: badgeShineGlow 3.5s ease-in-out infinite;
        }
        .badge-glow-anim-2 {
          animation: badgeShineGlow 3.5s ease-in-out infinite 0.6s;
        }
        .badge-glow-anim-3 {
          animation: badgeShineGlow 3.5s ease-in-out infinite 1.2s;
        }

        .gold-text-shimmer {
          background-size: 200% auto;
          animation: metallicTextShine 7s ease-in-out infinite;
        }

        @media (max-width: 1024px) {
          .login-fullscreen-grid {
            grid-template-columns: 1fr !important;
            overflow-y: auto !important;
            height: auto !important;
            min-height: 100vh !important;
          }
          .login-left-panel {
            min-height: 520px !important;
            padding: 48px 24px 36px 24px !important;
            border-right: none !important;
            border-bottom: 1px solid rgba(212, 175, 55, 0.3) !important;
          }
          .login-right-panel {
            min-height: auto !important;
            padding: 44px 20px !important;
          }
        }
      `}</style>

      {/* ══════════════════════════════════════════════════════════════════
          SISI KIRI: PANEL INFORMASI FITUR AI DENGAN CAHAYA MENYALA (FULL SCREEN)
      ══════════════════════════════════════════════════════════════════ */}
      <div
        className="login-left-panel"
        style={{
          position: 'relative',
          minHeight: '100vh',
          padding: '60px 48px 40px 48px',
          display: 'flex',
          flexDirection: 'column',
          justifyContent: 'space-between',
          alignItems: 'center',
          background: 'linear-gradient(145deg, #0e452a 0%, #0B3B24 55%, #052417 100%)',
          overflow: 'hidden',
          borderRight: '1px solid rgba(212, 175, 55, 0.22)',
          boxShadow: '8px 0 28px rgba(0, 0, 0, 0.12)',
          zIndex: 2,
        }}
      >
          {/* Animated SVG Golden Curved Wave Rays (Pulsing Glow & Moving Strands) */}
          <svg
            style={{
              position: 'absolute',
              top: 0,
              left: 0,
              width: '100%',
              height: '100%',
              pointerEvents: 'none',
              zIndex: 1,
            }}
            viewBox="0 0 600 500"
            preserveAspectRatio="none"
          >
            <defs>
              <linearGradient id="goldGradientBeam" x1="0%" y1="100%" x2="100%" y2="0%">
                <stop offset="0%" stopColor="#AA7C11" stopOpacity="0.1" />
                <stop offset="35%" stopColor="#D4AF37" stopOpacity="0.75" />
                <stop offset="65%" stopColor="#FFF4C2" stopOpacity="0.95" />
                <stop offset="100%" stopColor="#D4AF37" stopOpacity="0.2" />
              </linearGradient>

              <linearGradient id="goldGradientSoft" x1="0%" y1="100%" x2="100%" y2="0%">
                <stop offset="0%" stopColor="#0B3B24" stopOpacity="0" />
                <stop offset="50%" stopColor="#FDE68A" stopOpacity="0.6" />
                <stop offset="100%" stopColor="#AA7C11" stopOpacity="0.05" />
              </linearGradient>

              <filter id="glowEffect" x="-30%" y="-30%" width="160%" height="160%">
                <feGaussianBlur stdDeviation="3.5" result="coloredBlur" />
                <feMerge>
                  <feMergeNode in="coloredBlur" />
                  <feMergeNode in="SourceGraphic" />
                </feMerge>
              </filter>
            </defs>

            {/* Glowing Main Radiant Arc */}
            <path
              d="M-50,430 Q120,385 250,250 T580,30"
              fill="none"
              stroke="url(#goldGradientBeam)"
              strokeWidth="2.8"
              filter="url(#glowEffect)"
              className="gold-wave-glow"
            />

            {/* Continuous Moving Particle Streams (Animated Stream 1) */}
            <path
              d="M-40,450 Q140,400 280,230 T600,50"
              fill="none"
              stroke="url(#goldGradientBeam)"
              strokeWidth="1.6"
              className="gold-stream-1"
            />

            {/* Continuous Moving Particle Streams (Animated Stream 2) */}
            <path
              d="M-30,470 Q160,415 310,210 T620,70"
              fill="none"
              stroke="url(#goldGradientSoft)"
              strokeWidth="1.8"
              className="gold-stream-2"
            />

            {/* Outer Subtle Wave Lines */}
            <path
              d="M-20,490 Q180,430 340,190 T640,90"
              fill="none"
              stroke="url(#goldGradientBeam)"
              strokeWidth="1.2"
              opacity="0.65"
              strokeDasharray="5 3"
            />

            <path
              d="M-10,510 Q200,445 370,170 T660,110"
              fill="none"
              stroke="url(#goldGradientSoft)"
              strokeWidth="0.9"
              opacity="0.5"
            />

            <path
              d="M0,530 Q220,460 400,150 T680,130"
              fill="none"
              stroke="url(#goldGradientBeam)"
              strokeWidth="1.4"
              opacity="0.6"
            />
          </svg>

          {/* Pulsing Golden Radial Light Orb (Ambient Flare) */}
          <div
            style={{
              position: 'absolute',
              top: '22%',
              right: '8%',
              width: '280px',
              height: '280px',
              borderRadius: '50%',
              background: 'radial-gradient(circle, rgba(255, 230, 138, 0.28) 0%, rgba(212, 175, 55, 0.14) 40%, transparent 70%)',
              filter: 'blur(35px)',
              pointerEvents: 'none',
              zIndex: 1,
              animation: 'goldAuraPulse 5s ease-in-out infinite',
            }}
          />

          {/* ── Brand Header (Top) ── */}
          <div style={{ position: 'relative', zIndex: 2, textAlign: 'center', width: '100%' }}>
            <h1
              className="font-brand gold-text-shimmer"
              style={{
                fontSize: '2.25rem',
                fontWeight: 800,
                letterSpacing: '0.12em',
                lineHeight: 1.2,
                margin: 0,
                background: 'linear-gradient(135deg, #FFF9D6 0%, #F5DE94 25%, #D4AF37 55%, #FFF1B0 75%, #9E7A1C 100%)',
                WebkitBackgroundClip: 'text',
                WebkitTextFillColor: 'transparent',
                filter: 'drop-shadow(0 3px 12px rgba(0, 0, 0, 0.5))',
                textTransform: 'uppercase',
              }}
            >
              ABSENSI PPSALSAMA
            </h1>
            <p
              style={{
                marginTop: '10px',
                fontSize: '0.78rem',
                fontWeight: 600,
                color: '#E5D7B5',
                letterSpacing: '0.22em',
                textTransform: 'uppercase',
                opacity: 0.95,
              }}
            >
              SISTEM ABSENSI OTOMATIS BERBASIS AI
            </p>
          </div>

          {/* ── 3 Circular Feature Badges (Center) with Animated Glow ── */}
          <div
            style={{
              position: 'relative',
              zIndex: 2,
              display: 'flex',
              justifyContent: 'center',
              alignItems: 'flex-start',
              gap: '28px',
              margin: '36px 0',
              width: '100%',
            }}
          >
            {/* Feature 1: Kecerdasan Buatan (AI) */}
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', width: '105px' }}>
              <div
                className="badge-glow-anim-1"
                style={{
                  width: '84px',
                  height: '84px',
                  borderRadius: '50%',
                  background: 'radial-gradient(circle, rgba(16, 78, 48, 0.92) 0%, rgba(6, 42, 24, 0.98) 100%)',
                  border: '2px solid #D4AF37',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  cursor: 'default',
                  transition: 'transform 0.3s ease',
                }}
              >
                {/* Custom Exact SVG: Microchip with Brain Circuitry */}
                <svg
                  width="40"
                  height="40"
                  viewBox="0 0 48 48"
                  fill="none"
                  stroke="#FDE68A"
                  strokeWidth="2.2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                >
                  <rect x="11" y="11" width="26" height="26" rx="5" stroke="#FDE68A" strokeWidth="2.2" />
                  {/* Top & Bottom Pins */}
                  <path d="M17 5v6M24 5v6M31 5v6" />
                  <path d="M17 37v6M24 37v6M31 37v6" />
                  {/* Left & Right Pins */}
                  <path d="M5 17h6M5 24h6M5 31h6" />
                  <path d="M37 17h6M37 24h6M37 31h6" />
                  {/* Brain Circuit Nodes */}
                  <path d="M20 20c-1.2 0-2.4 1-2.4 2.5 0 1.2.8 2.2 2 2.5-.2.5-.4 1-.4 1.6 0 1.5 1.2 2.7 2.7 2.7h1.5" />
                  <path d="M28 20c1.2 0 2.4 1 2.4 2.5 0 1.2-.8 2.2-2 2.5.2.5.4 1 .4 1.6 0 1.5-1.2 2.7-2.7 2.7h-1.5" />
                  <circle cx="24" cy="24" r="1.8" fill="#FDE68A" />
                </svg>
              </div>
              <span
                style={{
                  marginTop: '12px',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: '#FAF6EA',
                  textAlign: 'center',
                  lineHeight: 1.35,
                  textShadow: '0 2px 4px rgba(0,0,0,0.4)',
                }}
              >
                Kecerdasan<br />Buatan (AI)
              </span>
            </div>

            {/* Feature 2: Kamera Pemantau IP */}
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', width: '105px' }}>
              <div
                className="badge-glow-anim-2"
                style={{
                  width: '84px',
                  height: '84px',
                  borderRadius: '50%',
                  background: 'radial-gradient(circle, rgba(16, 78, 48, 0.92) 0%, rgba(6, 42, 24, 0.98) 100%)',
                  border: '2px solid #D4AF37',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  cursor: 'default',
                  transition: 'transform 0.3s ease',
                }}
              >
                {/* Custom Exact SVG: CCTV IP Camera */}
                <svg
                  width="40"
                  height="40"
                  viewBox="0 0 48 48"
                  fill="none"
                  stroke="#FDE68A"
                  strokeWidth="2.2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                >
                  {/* Angled CCTV Body */}
                  <path d="M10 21l18-9 8 5-18 9-8-5z" strokeWidth="2.4" />
                  <path d="M10 21v6l18 9v-6l-18-9z" />
                  <path d="M28 26l8-4v-5l-8 4v5z" />
                  {/* Camera Front Lens */}
                  <ellipse cx="15" cy="23.5" rx="2.5" ry="4" strokeWidth="2" />
                  {/* Wall Bracket & Joint */}
                  <path d="M30 18v10h4" strokeWidth="2.5" />
                  <path d="M34 28v6" strokeWidth="2.5" />
                  <circle cx="34" cy="36" r="2.5" fill="#FDE68A" />
                </svg>
              </div>
              <span
                style={{
                  marginTop: '12px',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: '#FAF6EA',
                  textAlign: 'center',
                  lineHeight: 1.35,
                  textShadow: '0 2px 4px rgba(0,0,0,0.4)',
                }}
              >
                Kamera<br />Pemantau IP
              </span>
            </div>

            {/* Feature 3: Pengenalan Wajah */}
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', width: '105px' }}>
              <div
                className="badge-glow-anim-3"
                style={{
                  width: '84px',
                  height: '84px',
                  borderRadius: '50%',
                  background: 'radial-gradient(circle, rgba(16, 78, 48, 0.92) 0%, rgba(6, 42, 24, 0.98) 100%)',
                  border: '2px solid #D4AF37',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  cursor: 'default',
                  transition: 'transform 0.3s ease',
                }}
              >
                {/* Custom Exact SVG: Face Recognition Viewfinder */}
                <svg
                  width="40"
                  height="40"
                  viewBox="0 0 48 48"
                  fill="none"
                  stroke="#FDE68A"
                  strokeWidth="2.2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                >
                  {/* 4 Corner Viewfinder Brackets */}
                  <path d="M9 16V9h7" strokeWidth="2.6" />
                  <path d="M39 16V9h-7" strokeWidth="2.6" />
                  <path d="M9 32v7h7" strokeWidth="2.6" />
                  <path d="M39 32v7h-7" strokeWidth="2.6" />
                  {/* Face Outline */}
                  <path d="M17 22c0-3.8 3.1-7 7-7s7 3.2 7 7v4c0 4.5-3.5 8-7 8s-7-3.5-7-8v-4z" strokeWidth="2" />
                  {/* Eyes & Smile */}
                  <circle cx="21" cy="22" r="1.5" fill="#FDE68A" />
                  <circle cx="27" cy="22" r="1.5" fill="#FDE68A" />
                  <path d="M21 27c1 1.2 2 1.8 3 1.8s2-.6 3-1.8" strokeWidth="1.8" />
                </svg>
              </div>
              <span
                style={{
                  marginTop: '12px',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: '#FAF6EA',
                  textAlign: 'center',
                  lineHeight: 1.35,
                  textShadow: '0 2px 4px rgba(0,0,0,0.4)',
                }}
              >
                Pengenalan<br />Wajah
              </span>
            </div>
          </div>

          {/* ── Footer Branding (Bottom) ── */}
          <div
            style={{
              position: 'relative',
              zIndex: 2,
              textAlign: 'center',
              fontSize: '0.76rem',
              fontWeight: 500,
              color: 'rgba(235, 225, 200, 0.65)',
              letterSpacing: '0.04em',
            }}
          >
            Versi 1.1.0 — Tugas Akhir Teknik Informatika
          </div>
        </div>

        {/* ══════════════════════════════════════════════════════════════════
            SISI KANAN: KARTU PUTIH FORM LOGIN BERSIH & ADAPTIF (FULL SCREEN)
        ══════════════════════════════════════════════════════════════════ */}
        <div
          className="login-right-panel"
          style={{
            minHeight: '100vh',
            backgroundColor: '#FFFFFF',
            padding: '48px 40px',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            position: 'relative',
            overflowY: 'auto',
          }}
        >
          {/* Centered Form Wrapper */}
          <div
            style={{
              width: '100%',
              maxWidth: '460px',
              display: 'flex',
              flexDirection: 'column',
            }}
          >
            {/* Top Pill Badge: PORTAL MASUK */}
            <div style={{ marginBottom: '8px' }}>
            <span
              style={{
                display: 'inline-block',
                padding: '4px 14px',
                borderRadius: '999px',
                backgroundColor: '#EAF3EC',
                border: '1px solid #C5E0CC',
                color: '#135C35',
                fontSize: '0.72rem',
                fontWeight: 800,
                letterSpacing: '0.08em',
                textTransform: 'uppercase',
              }}
            >
              PORTAL MASUK
            </span>
          </div>

          {/* Title: Selamat Datang */}
          <h2
            style={{
              fontSize: '2rem',
              fontWeight: 800,
              color: '#0F172A',
              letterSpacing: '-0.02em',
              marginBottom: '20px',
            }}
          >
            Selamat Datang
          </h2>

          {/* Role Selection Header */}
          <div
            style={{
              fontSize: '0.72rem',
              fontWeight: 700,
              color: '#64748B',
              letterSpacing: '0.06em',
              textTransform: 'uppercase',
              marginBottom: '10px',
            }}
          >
            PILIH PERAN MASUK (ROLE):
          </div>

          {/* 4 Role Selector Buttons (2x2 Grid) */}
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: '1fr 1fr',
              gap: '10px',
              marginBottom: '22px',
            }}
          >
            {ROLES.map((r) => {
              const isSelected = selectedRole === r.key;
              const IconComp = r.buttonIcon;

              return (
                <button
                  key={r.key}
                  type="button"
                  onClick={() => handleRoleSelect(r)}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: '8px',
                    padding: '11px 12px',
                    borderRadius: '12px',
                    border: isSelected ? '1.5px solid #0B3B24' : '1px solid #E2E8F0',
                    backgroundColor: isSelected ? '#EBF2EC' : '#FFFFFF',
                    color: isSelected ? '#0B3B24' : '#64748B',
                    fontWeight: isSelected ? 700 : 500,
                    fontSize: '0.86rem',
                    cursor: 'pointer',
                    transition: 'all 0.18s ease-in-out',
                    boxShadow: isSelected ? '0 2px 8px rgba(11, 59, 36, 0.12)' : 'none',
                  }}
                >
                  <IconComp
                    size={16}
                    color={isSelected ? '#0B3B24' : '#94A3B8'}
                  />
                  <span>{r.buttonLabel}</span>
                </button>
              );
            })}
          </div>

          {/* Error Message Alert */}
          {errorMsg && (
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                padding: '10px 14px',
                borderRadius: '10px',
                backgroundColor: '#FEF2F2',
                border: '1px solid #FECACA',
                color: '#B91C1C',
                fontSize: '0.82rem',
                marginBottom: '16px',
              }}
            >
              <ShieldAlert size={16} color="#DC2626" />
              <span>{errorMsg}</span>
            </div>
          )}

          {/* Form */}
          <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            {/* Input 1: Dynamic Identifier */}
            <div>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  marginBottom: '6px',
                }}
              >
                <label
                  style={{
                    fontSize: '0.82rem',
                    fontWeight: 700,
                    color: '#1E293B',
                  }}
                >
                  {activeRole.inputLabel}
                </label>
                <span
                  style={{
                    fontSize: '0.68rem',
                    fontWeight: 700,
                    padding: '2px 8px',
                    borderRadius: '999px',
                    backgroundColor: '#EBF3ED',
                    color: '#135C35',
                    border: '1px solid #C5E0CC',
                  }}
                >
                  {activeRole.inputBadge}
                </span>
              </div>

              <div
                style={{
                  position: 'relative',
                  display: 'flex',
                  alignItems: 'center',
                }}
              >
                <div
                  style={{
                    position: 'absolute',
                    left: '14px',
                    color: '#94A3B8',
                    display: 'flex',
                    alignItems: 'center',
                    pointerEvents: 'none',
                  }}
                >
                  <InputIconComponent size={18} />
                </div>
                <input
                  type="text"
                  value={identifier}
                  onChange={(e) => setIdentifier(e.target.value)}
                  placeholder={activeRole.placeholder}
                  required
                  style={{
                    width: '100%',
                    padding: '11px 14px 11px 42px',
                    borderRadius: '12px',
                    border: '1.5px solid #E2E8F0',
                    fontSize: '0.88rem',
                    color: '#0F172A',
                    backgroundColor: '#FFFFFF',
                    outline: 'none',
                    transition: 'all 0.15s ease',
                  }}
                  onFocus={(e) => {
                    e.target.style.borderColor = '#0B3B24';
                    e.target.style.boxShadow = '0 0 0 3px rgba(11, 59, 36, 0.12)';
                  }}
                  onBlur={(e) => {
                    e.target.style.borderColor = '#E2E8F0';
                    e.target.style.boxShadow = 'none';
                  }}
                />
              </div>
            </div>

            {/* Input 2: Password */}
            <div>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  marginBottom: '6px',
                }}
              >
                <label
                  style={{
                    fontSize: '0.82rem',
                    fontWeight: 700,
                    color: '#1E293B',
                  }}
                >
                  Password
                </label>
              </div>

              <div
                style={{
                  position: 'relative',
                  display: 'flex',
                  alignItems: 'center',
                }}
              >
                <div
                  style={{
                    position: 'absolute',
                    left: '14px',
                    color: '#94A3B8',
                    display: 'flex',
                    alignItems: 'center',
                    pointerEvents: 'none',
                  }}
                >
                  <Lock size={18} />
                </div>
                <input
                  type={showPassword ? 'text' : 'password'}
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••••••"
                  required
                  style={{
                    width: '100%',
                    padding: '11px 42px 11px 42px',
                    borderRadius: '12px',
                    border: '1.5px solid #E2E8F0',
                    fontSize: '0.88rem',
                    color: '#0F172A',
                    backgroundColor: '#FFFFFF',
                    outline: 'none',
                    transition: 'all 0.15s ease',
                  }}
                  onFocus={(e) => {
                    e.target.style.borderColor = '#0B3B24';
                    e.target.style.boxShadow = '0 0 0 3px rgba(11, 59, 36, 0.12)';
                  }}
                  onBlur={(e) => {
                    e.target.style.borderColor = '#E2E8F0';
                    e.target.style.boxShadow = 'none';
                  }}
                />
                <button
                  type="button"
                  onClick={() => setShowPassword(!showPassword)}
                  style={{
                    position: 'absolute',
                    right: '12px',
                    background: 'none',
                    border: 'none',
                    color: '#94A3B8',
                    cursor: 'pointer',
                    display: 'flex',
                    alignItems: 'center',
                    padding: '4px',
                  }}
                  title={showPassword ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi'}
                >
                  {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
                </button>
              </div>
            </div>

            {/* Submit Button (Deep Emerald & Gold Sheen) */}
            <button
              type="submit"
              disabled={loading}
              style={{
                marginTop: '6px',
                width: '100%',
                padding: '13px 20px',
                borderRadius: '12px',
                background: 'linear-gradient(135deg, #0B3B24 0%, #062617 100%)',
                color: '#FFFFFF',
                border: '1px solid rgba(212, 175, 55, 0.40)',
                fontSize: '0.94rem',
                fontWeight: 700,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                gap: '8px',
                cursor: loading ? 'not-allowed' : 'pointer',
                boxShadow: '0 6px 18px rgba(11, 59, 36, 0.35)',
                transition: 'all 0.18s ease',
                opacity: loading ? 0.7 : 1,
              }}
              onMouseEnter={(e) => {
                if (!loading) {
                  e.currentTarget.style.transform = 'translateY(-1px)';
                  e.currentTarget.style.boxShadow = '0 8px 24px rgba(11, 59, 36, 0.45)';
                  e.currentTarget.style.borderColor = '#E5C158';
                }
              }}
              onMouseLeave={(e) => {
                e.currentTarget.style.transform = 'translateY(0)';
                e.currentTarget.style.boxShadow = '0 6px 18px rgba(11, 59, 36, 0.35)';
                e.currentTarget.style.borderColor = 'rgba(212, 175, 55, 0.40)';
              }}
            >
              <span>{loading ? 'Memverifikasi Kredensial...' : `${activeRole.submitButtonText} →`}</span>
            </button>

            {/* Warning message di bawah form login */}
            {errorMsg && (
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '8px',
                  padding: '11px 14px',
                  borderRadius: '10px',
                  backgroundColor: '#FEF2F2',
                  border: '1px solid #FECACA',
                  color: '#B91C1C',
                  fontSize: '0.84rem',
                  marginTop: '4px',
                }}
              >
                <ShieldAlert size={16} color="#DC2626" />
                <span style={{ fontWeight: 600 }}>{errorMsg}</span>
              </div>
            )}
          </form>

          {/* Links: Lupa Kata Sandi & Daftar Akun Baru */}
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '16px', fontSize: '0.82rem' }}>
            <button
              type="button"
              onClick={() => {
                setShowForgotModal(true);
                setForgotStep(1);
                setForgotErrorMsg(null);
                setForgotSuccessMsg(null);
              }}
              style={{
                background: 'none',
                border: 'none',
                color: '#64748B',
                cursor: 'pointer',
                fontWeight: 600,
                padding: '4px 0',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
              }}
              onMouseEnter={(e) => (e.currentTarget.style.color = '#0B3B24')}
              onMouseLeave={(e) => (e.currentTarget.style.color = '#64748B')}
            >
              <KeyRound size={14} />
              Lupa Password?
            </button>

            <button
              type="button"
              onClick={() => {
                setShowRegisterModal(true);
                setRegErrorMsg(null);
                setRegSuccessMsg(null);
              }}
              style={{
                background: 'none',
                border: 'none',
                color: '#0B3B24',
                cursor: 'pointer',
                fontWeight: 700,
                padding: '4px 0',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
              }}
              onMouseEnter={(e) => (e.currentTarget.style.textDecoration = 'underline')}
              onMouseLeave={(e) => (e.currentTarget.style.textDecoration = 'none')}
            >
              <User size={14} />
              Daftar Akun Baru
            </button>
          </div>
        </div>
      </div>

      {/* ══════════════════════════════════════════════════════════════════
          MODAL REGISTRASI AKUN BARU (DENGAN PERSETUJUAN ADMIN - TANPA OTP)
      ══════════════════════════════════════════════════════════════════ */}
      {showRegisterModal && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            zIndex: 9999,
            backgroundColor: 'rgba(5, 23, 15, 0.75)',
            backdropFilter: 'blur(6px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '20px',
            overflowY: 'auto',
          }}
        >
          <div
            style={{
              backgroundColor: '#FFFFFF',
              borderRadius: '20px',
              maxWidth: '560px',
              width: '100%',
              maxHeight: '90vh',
              overflowY: 'auto',
              boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.35)',
              border: '1px solid #E2E8F0',
              padding: '28px',
              position: 'relative',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '18px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <div style={{ width: '40px', height: '40px', borderRadius: '10px', background: '#ecfdf5', color: '#065f46', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <User size={22} />
                </div>
                <div>
                  <h3 style={{ margin: 0, fontSize: '1.18rem', fontWeight: 800, color: '#0f172a' }}>Pendaftaran Akun Baru</h3>
                  <p style={{ margin: 0, fontSize: '0.80rem', color: '#64748b' }}>Pondok Pesantren AI System</p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setShowRegisterModal(false)}
                style={{ background: '#f1f5f9', border: 'none', borderRadius: '50%', width: '32px', height: '32px', cursor: 'pointer', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#64748b' }}
              >
                <X size={18} />
              </button>
            </div>

            {regSuccessMsg ? (
              <div style={{ padding: '24px', backgroundColor: '#ecfdf5', borderRadius: '16px', border: '1.5px solid #a7f3d0', textAlign: 'center' }}>
                <div style={{ width: '56px', height: '56px', borderRadius: '50%', background: '#d1fae5', color: '#065f46', display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 14px auto' }}>
                  <CheckCircle size={32} />
                </div>
                <h4 style={{ margin: '0 0 8px 0', fontSize: '1.08rem', fontWeight: 800, color: '#064e3b' }}>
                  Pendaftaran Berhasil!
                </h4>
                <p style={{ margin: 0, fontSize: '0.90rem', color: '#065f46', lineHeight: 1.5 }}>
                  {regSuccessMsg}
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setShowRegisterModal(false);
                    setRegSuccessMsg(null);
                  }}
                  style={{
                    marginTop: '20px',
                    padding: '10px 24px',
                    borderRadius: '10px',
                    backgroundColor: '#065f46',
                    color: '#ffffff',
                    border: 'none',
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  Tutup & Kembali ke Login
                </button>
              </div>
            ) : (
              <form onSubmit={handleRegisterSubmit}>
                {regErrorMsg && (
                  <div style={{ padding: '10px 14px', backgroundColor: '#fef2f2', border: '1px solid #fecaca', borderRadius: '10px', color: '#b91c1c', fontSize: '0.84rem', marginBottom: '14px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                    <AlertCircle size={16} />
                    <span>{regErrorMsg}</span>
                  </div>
                )}

                {/* ── 1. Pemilihan Peran Dinamis Terlebih Dahulu ── */}
                <div style={{ marginBottom: '16px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
                    <label style={{ fontSize: '0.82rem', fontWeight: 700, color: '#1e293b', margin: 0 }}>
                      1. Pilih Peran Akun <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <span style={{ fontSize: '0.74rem', fontWeight: 600, color: '#059669' }}>
                      {regForm.role === 'santri'
                        ? 'Form: NIS Santri'
                        : (regForm.role === 'guru' ? 'Form: NIP Guru' : 'Form: Tanpa NIS/NIP')}
                    </span>
                  </div>
                  <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '8px' }}>
                    {[
                      { key: 'santri', label: 'Santri', desc: 'Wajib NIS', icon: GraduationCap },
                      { key: 'guru', label: 'Guru / Asatidz', desc: 'Wajib NIP', icon: BookOpen },
                      { key: 'wali_santri', label: 'Wali Santri', desc: 'Tanpa NIS/NIP', icon: Users },
                    ].map((item) => {
                      const isSelected = regForm.role === item.key || (item.key === 'wali_santri' && regForm.role === 'wali');
                      const IconComponent = item.icon;
                      return (
                        <button
                          key={item.key}
                          type="button"
                          onClick={() => {
                            setRegForm({
                              ...regForm,
                              role: item.key,
                              identitas_id: (item.key === 'wali_santri' || item.key === 'wali') ? '' : regForm.identitas_id,
                            });
                            setRegErrorMsg(null);
                          }}
                          style={{
                            padding: '12px 8px',
                            borderRadius: '12px',
                            border: isSelected ? '2px solid #059669' : '1px solid #cbd5e1',
                            backgroundColor: isSelected ? '#ecfdf5' : '#ffffff',
                            color: isSelected ? '#064e3b' : '#475569',
                            cursor: 'pointer',
                            display: 'flex',
                            flexDirection: 'column',
                            alignItems: 'center',
                            justifyContent: 'center',
                            gap: '4px',
                            transition: 'all 0.15s ease',
                          }}
                        >
                          <IconComponent size={20} color={isSelected ? '#059669' : '#64748b'} />
                          <span style={{ fontSize: '0.82rem', fontWeight: isSelected ? 800 : 600 }}>{item.label}</span>
                          <span style={{ fontSize: '0.68rem', color: isSelected ? '#047857' : '#94a3b8' }}>{item.desc}</span>
                        </button>
                      );
                    })}
                  </div>
                </div>

                {/* ── 2. Data Registrasi Sesuai Peran ── */}
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px', marginBottom: '12px' }}>
                  <div style={{ gridColumn: 'span 2' }}>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Nama Lengkap <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="text"
                      required
                      placeholder="Contoh: Ahmad Al-Faruq"
                      value={regForm.nama_lengkap}
                      onChange={(e) => setRegForm({ ...regForm, nama_lengkap: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Tempat Lahir <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="text"
                      required
                      placeholder="Contoh: Surabaya"
                      value={regForm.tempat_lahir}
                      onChange={(e) => setRegForm({ ...regForm, tempat_lahir: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Tanggal Lahir <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="date"
                      required
                      value={regForm.tanggal_lahir}
                      onChange={(e) => setRegForm({ ...regForm, tanggal_lahir: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Jenis Kelamin <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <select
                      required
                      value={regForm.jenis_kelamin}
                      onChange={(e) => setRegForm({ ...regForm, jenis_kelamin: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem', backgroundColor: '#ffffff' }}
                    >
                      <option value="laki-laki">Laki-laki</option>
                      <option value="perempuan">Perempuan</option>
                    </select>
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Email Aktif <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="email"
                      required
                      placeholder="nama@email.com"
                      value={regForm.email}
                      onChange={(e) => setRegForm({ ...regForm, email: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Nomor HP <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="tel"
                      required
                      placeholder="081234567890"
                      value={regForm.no_telepon}
                      onChange={(e) => setRegForm({ ...regForm, no_telepon: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>

                  <div style={{ gridColumn: 'span 2' }}>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Alamat Lengkap <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <textarea
                      required
                      rows={2}
                      placeholder="Contoh: Jl. Pesantren No. 12, RT 02/05, Desa Sukamaju"
                      value={regForm.alamat}
                      onChange={(e) => setRegForm({ ...regForm, alamat: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem', resize: 'vertical' }}
                    />
                  </div>

                  {/* Dinamis Santri: NIS (Wajib) & HP Wali (Opsional) */}
                  {regForm.role === 'santri' && (
                    <>
                      <div>
                        <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                          NIS (Nomor Induk Santri) <span style={{ color: '#ef4444' }}>*</span>
                        </label>
                        <input
                          type="text"
                          required
                          placeholder="Contoh: 2024001"
                          value={regForm.identitas_id}
                          onChange={(e) => setRegForm({ ...regForm, identitas_id: e.target.value })}
                          style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                        />
                      </div>
                      <div>
                        <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                          Nomor HP Wali <span style={{ color: '#94a3b8', fontWeight: 400 }}>(Opsional)</span>
                        </label>
                        <input
                          type="tel"
                          placeholder="Bisa dikosongkan"
                          value={regForm.nomor_hp_wali}
                          onChange={(e) => setRegForm({ ...regForm, nomor_hp_wali: e.target.value })}
                          style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                        />
                      </div>
                    </>
                  )}

                  {/* Dinamis Guru: NIP / ID Guru (Wajib), Nomor HP Wali disembunyikan */}
                  {regForm.role === 'guru' && (
                    <div style={{ gridColumn: 'span 2' }}>
                      <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                        NIP / ID Guru <span style={{ color: '#ef4444' }}>*</span>
                      </label>
                      <input
                        type="text"
                        required
                        placeholder="Contoh: 198501012010011001"
                        value={regForm.identitas_id}
                        onChange={(e) => setRegForm({ ...regForm, identitas_id: e.target.value })}
                        style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                      />
                    </div>
                  )}

                  {/* Dinamis Wali Santri: NIS Anak yang Diwakili * (Wajib), ID & HP Wali disembunyikan */}
                  {(regForm.role === 'wali_santri' || regForm.role === 'wali') && (
                    <div style={{ gridColumn: 'span 2' }}>
                      <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                        NIS Anak (Santri) yang Diwakili <span style={{ color: '#ef4444' }}>*</span>
                      </label>
                      <input
                        type="text"
                        required
                        placeholder="Masukkan NIS Santri putra/putri Anda (Contoh: 2024001)"
                        value={regForm.anak_nis}
                        onChange={(e) => setRegForm({ ...regForm, anak_nis: e.target.value })}
                        style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                      />
                      <span style={{ fontSize: '0.74rem', color: '#059669', display: 'block', marginTop: '4px' }}>
                        ✓ Digunakan untuk menghubungkan akun Anda dengan data presensi anak di pondok
                      </span>
                    </div>
                  )}

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Kata Sandi <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="password"
                      required
                      placeholder="Minimal 6 karakter"
                      value={regForm.password}
                      onChange={(e) => setRegForm({ ...regForm, password: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>

                  <div>
                    <label style={{ display: 'block', fontSize: '0.80rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                      Konfirmasi Sandi <span style={{ color: '#ef4444' }}>*</span>
                    </label>
                    <input
                      type="password"
                      required
                      placeholder="Ulangi kata sandi"
                      value={regForm.confirm_password}
                      onChange={(e) => setRegForm({ ...regForm, confirm_password: e.target.value })}
                      style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>
                </div>

                <div style={{ backgroundColor: '#fffbeb', border: '1px solid #fef3c7', borderRadius: '10px', padding: '10px 14px', marginBottom: '16px' }}>
                  <p style={{ margin: 0, fontSize: '0.76rem', color: '#92400e', lineHeight: 1.4 }}>
                    ℹ️ <strong>Informasi Verifikasi:</strong> Pendaftaran akun baru tidak memerlukan OTP. Akun akan langsung masuk antrean persetujuan dan harus disetujui oleh Admin Pondok sebelum dapat digunakan untuk login.
                  </p>
                </div>

                <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
                  <button
                    type="button"
                    onClick={() => setShowRegisterModal(false)}
                    style={{ padding: '9px 18px', borderRadius: '8px', border: '1px solid #cbd5e1', backgroundColor: '#FFFFFF', color: '#475569', fontSize: '0.86rem', fontWeight: 600, cursor: 'pointer' }}
                  >
                    Batal
                  </button>
                  <button
                    type="submit"
                    disabled={regLoading}
                    style={{ padding: '9px 22px', borderRadius: '8px', border: 'none', backgroundColor: '#0B3B24', color: '#FFFFFF', fontSize: '0.86rem', fontWeight: 700, cursor: regLoading ? 'not-allowed' : 'pointer', opacity: regLoading ? 0.7 : 1 }}
                  >
                    {regLoading ? 'Mendaftarkan...' : 'Kirim Pendaftaran'}
                  </button>
                </div>
              </form>
            )}
          </div>
        </div>
      )}

      {/* ══════════════════════════════════════════════════════════════════
          MODAL LUPA PASSWORD (3-STEP DENGAN VERIFIKASI OTP GMAIL SMTP)
      ══════════════════════════════════════════════════════════════════ */}
      {showForgotModal && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            zIndex: 9999,
            backgroundColor: 'rgba(5, 23, 15, 0.75)',
            backdropFilter: 'blur(6px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '20px',
          }}
        >
          <div
            style={{
              backgroundColor: '#FFFFFF',
              borderRadius: '20px',
              maxWidth: '460px',
              width: '100%',
              boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.35)',
              border: '1px solid #E2E8F0',
              padding: '28px',
              position: 'relative',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '18px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <div style={{ width: '40px', height: '40px', borderRadius: '10px', background: '#fef3c7', color: '#b45309', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <KeyRound size={22} />
                </div>
                <div>
                  <h3 style={{ margin: 0, fontSize: '1.14rem', fontWeight: 800, color: '#0f172a' }}>Atur Ulang Kata Sandi</h3>
                  <p style={{ margin: 0, fontSize: '0.78rem', color: '#64748b' }}>Verifikasi OTP via Email (Gmail SMTP)</p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setShowForgotModal(false)}
                style={{ background: '#f1f5f9', border: 'none', borderRadius: '50%', width: '32px', height: '32px', cursor: 'pointer', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#64748b' }}
              >
                <X size={18} />
              </button>
            </div>

            {/* Stepper Header */}
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '20px', padding: '0 8px' }}>
              <div style={{ textAlign: 'center', flex: 1 }}>
                <div style={{ width: '28px', height: '28px', borderRadius: '50%', backgroundColor: forgotStep >= 1 ? '#0B3B24' : '#e2e8f0', color: forgotStep >= 1 ? '#ffffff' : '#64748b', display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 4px auto', fontSize: '0.80rem', fontWeight: 700 }}>1</div>
                <span style={{ fontSize: '0.72rem', fontWeight: forgotStep === 1 ? 700 : 500, color: forgotStep === 1 ? '#0B3B24' : '#94a3b8' }}>Email</span>
              </div>
              <div style={{ height: '2px', backgroundColor: forgotStep >= 2 ? '#0B3B24' : '#e2e8f0', flex: 1, margin: '-14px 4px 0 4px' }} />
              <div style={{ textAlign: 'center', flex: 1 }}>
                <div style={{ width: '28px', height: '28px', borderRadius: '50%', backgroundColor: forgotStep >= 2 ? '#0B3B24' : '#e2e8f0', color: forgotStep >= 2 ? '#ffffff' : '#64748b', display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 4px auto', fontSize: '0.80rem', fontWeight: 700 }}>2</div>
                <span style={{ fontSize: '0.72rem', fontWeight: forgotStep === 2 ? 700 : 500, color: forgotStep === 2 ? '#0B3B24' : '#94a3b8' }}>OTP 6-Digit</span>
              </div>
              <div style={{ height: '2px', backgroundColor: forgotStep >= 3 ? '#0B3B24' : '#e2e8f0', flex: 1, margin: '-14px 4px 0 4px' }} />
              <div style={{ textAlign: 'center', flex: 1 }}>
                <div style={{ width: '28px', height: '28px', borderRadius: '50%', backgroundColor: forgotStep >= 3 ? '#0B3B24' : '#e2e8f0', color: forgotStep >= 3 ? '#ffffff' : '#64748b', display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 4px auto', fontSize: '0.80rem', fontWeight: 700 }}>3</div>
                <span style={{ fontSize: '0.72rem', fontWeight: forgotStep === 3 ? 700 : 500, color: forgotStep === 3 ? '#0B3B24' : '#94a3b8' }}>Sandi Baru</span>
              </div>
            </div>

            {forgotErrorMsg && (
              <div style={{ padding: '10px 14px', backgroundColor: '#fef2f2', border: '1px solid #fecaca', borderRadius: '10px', color: '#b91c1c', fontSize: '0.82rem', marginBottom: '14px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                <AlertCircle size={16} />
                <span>{forgotErrorMsg}</span>
              </div>
            )}

            {forgotSuccessMsg && (
              <div style={{ padding: '10px 14px', backgroundColor: '#ecfdf5', border: '1px solid #a7f3d0', borderRadius: '10px', color: '#065f46', fontSize: '0.82rem', marginBottom: '14px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                <CheckCircle size={16} />
                <span>{forgotSuccessMsg}</span>
              </div>
            )}

            {/* Step 1: Input Email */}
            {forgotStep === 1 && (
              <form onSubmit={handleForgotRequestOtp}>
                <div style={{ marginBottom: '16px' }}>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                    Alamat Email Terdaftar
                  </label>
                  <div style={{ position: 'relative' }}>
                    <div style={{ position: 'absolute', left: '12px', top: '50%', transform: 'translateY(-50%)', color: '#94a3b8' }}>
                      <Mail size={16} />
                    </div>
                    <input
                      type="email"
                      required
                      placeholder="contoh: guru@pesantren.id"
                      value={forgotEmail}
                      onChange={(e) => setForgotEmail(e.target.value)}
                      style={{ width: '100%', padding: '10px 12px 10px 38px', borderRadius: '10px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                    />
                  </div>
                  <p style={{ margin: '6px 0 0 0', fontSize: '0.75rem', color: '#64748b' }}>
                    Sistem akan mengirim 6 digit kode OTP ke email ini dengan masa berlaku 5 menit.
                  </p>
                </div>

                <button
                  type="submit"
                  disabled={forgotLoading}
                  style={{ width: '100%', padding: '11px', borderRadius: '10px', border: 'none', backgroundColor: '#0B3B24', color: '#FFFFFF', fontSize: '0.90rem', fontWeight: 700, cursor: forgotLoading ? 'not-allowed' : 'pointer', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px' }}
                >
                  <Send size={16} />
                  <span>{forgotLoading ? 'Mengirim OTP...' : 'Kirim Kode Verifikasi'}</span>
                </button>
              </form>
            )}

            {/* Step 2: Input 6-Digit OTP */}
            {forgotStep === 2 && (
              <form onSubmit={handleForgotVerifyOtp}>
                <div style={{ marginBottom: '16px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '6px' }}>
                    <label style={{ fontSize: '0.82rem', fontWeight: 700, color: '#334155' }}>
                      Kode Verifikasi (6-Digit OTP)
                    </label>
                    <span style={{ fontSize: '0.75rem', color: '#b45309', fontWeight: 600, display: 'flex', alignItems: 'center', gap: '4px' }}>
                      <Clock size={12} /> Berlaku 5 Menit
                    </span>
                  </div>
                  <input
                    type="text"
                    required
                    maxLength={6}
                    placeholder="123456"
                    value={forgotOtp}
                    onChange={(e) => setForgotOtp(e.target.value.replace(/[^0-9]/g, ''))}
                    style={{ width: '100%', padding: '12px', borderRadius: '10px', border: '2px solid #0B3B24', fontSize: '1.4rem', fontWeight: 800, textAlign: 'center', letterSpacing: '8px', color: '#0B3B24', backgroundColor: '#f0fdf4' }}
                  />
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '8px' }}>
                    <button
                      type="button"
                      onClick={() => setForgotStep(1)}
                      style={{ background: 'none', border: 'none', color: '#64748b', fontSize: '0.78rem', cursor: 'pointer', padding: 0 }}
                    >
                      ← Ganti Email
                    </button>
                    <button
                      type="button"
                      onClick={handleForgotRequestOtp}
                      style={{ background: 'none', border: 'none', color: '#0B3B24', fontSize: '0.78rem', fontWeight: 600, cursor: 'pointer', padding: 0 }}
                    >
                      Kirim Ulang OTP
                    </button>
                  </div>
                </div>

                <button
                  type="submit"
                  disabled={forgotLoading}
                  style={{ width: '100%', padding: '11px', borderRadius: '10px', border: 'none', backgroundColor: '#0B3B24', color: '#FFFFFF', fontSize: '0.90rem', fontWeight: 700, cursor: forgotLoading ? 'not-allowed' : 'pointer' }}
                >
                  {forgotLoading ? 'Memverifikasi...' : 'Verifikasi Kode OTP →'}
                </button>
              </form>
            )}

            {/* Step 3: Set Password Baru */}
            {forgotStep === 3 && (
              <form onSubmit={handleForgotResetPassword}>
                <div style={{ marginBottom: '12px' }}>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                    Kata Sandi Baru
                  </label>
                  <input
                    type="password"
                    required
                    placeholder="Minimal 6 karakter"
                    value={forgotNewPass}
                    onChange={(e) => setForgotNewPass(e.target.value)}
                    style={{ width: '100%', padding: '10px 12px', borderRadius: '10px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                  />
                </div>

                <div style={{ marginBottom: '18px' }}>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                    Konfirmasi Kata Sandi Baru
                  </label>
                  <input
                    type="password"
                    required
                    placeholder="Ulangi kata sandi baru"
                    value={forgotConfirmPass}
                    onChange={(e) => setForgotConfirmPass(e.target.value)}
                    style={{ width: '100%', padding: '10px 12px', borderRadius: '10px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
                  />
                </div>

                <button
                  type="submit"
                  disabled={forgotLoading}
                  style={{ width: '100%', padding: '11px', borderRadius: '10px', border: 'none', backgroundColor: '#0B3B24', color: '#FFFFFF', fontSize: '0.90rem', fontWeight: 700, cursor: forgotLoading ? 'not-allowed' : 'pointer' }}
                >
                  {forgotLoading ? 'Menyimpan Sandi...' : 'Simpan Kata Sandi Baru'}
                </button>
              </form>
            )}
          </div>
        </div>
      )}
    </div>
  );
};

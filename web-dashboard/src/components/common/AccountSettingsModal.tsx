// web-dashboard/src/components/common/AccountSettingsModal.tsx
import React, { useState } from 'react';
import { X, User, Camera, Check, AlertCircle, LogOut, Lock } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { authService } from '../../services/auth';

interface AccountSettingsModalProps {
  isOpen: boolean;
  onClose: () => void;
}

export const AccountSettingsModal: React.FC<AccountSettingsModalProps> = ({ isOpen, onClose }) => {
  const { user, logout, updateUser, refreshUser } = useAuth();

  const [activeTab, setActiveTab] = useState<'profil' | 'password'>('profil');
  const [namaLengkap, setNamaLengkap] = useState(user?.nama_lengkap || '');
  const [email, setEmail] = useState(user?.email || '');
  const [noTelepon, setNoTelepon] = useState(user?.no_telepon || '');
  const [avatarPreview, setAvatarPreview] = useState(user?.foto_profil || '');

  const [oldPassword, setOldPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');

  const [isLoading, setIsLoading] = useState(false);
  const [successMsg, setSuccessMsg] = useState('');
  const [errorMsg, setErrorMsg] = useState('');

  // Sinkronkan state form setiap kali modal dibuka atau data user diperbarui
  React.useEffect(() => {
    if (isOpen && user) {
      setNamaLengkap(user.nama_lengkap || '');
      setEmail(user.email || '');
      setNoTelepon(user.no_telepon || '');
      setAvatarPreview(user.foto_profil || '');
      setSuccessMsg('');
      setErrorMsg('');
    }
  }, [isOpen, user]);

  if (!isOpen) return null;

  const handleImageChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (file) {
      if (file.size > 2 * 1024 * 1024) {
        setErrorMsg('Ukuran file maksimal 2 MB');
        return;
      }
      const reader = new FileReader();
      reader.onloadend = () => {
        setAvatarPreview(reader.result as string);
      };
      reader.readAsDataURL(file);
    }
  };

  const handleSaveProfile = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmedEmail = email.trim();
    if (trimmedEmail && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmedEmail)) {
      setErrorMsg('Format email tidak valid (contoh: user@pesantren.id)');
      return;
    }

    setIsLoading(true);
    setSuccessMsg('');
    setErrorMsg('');

    try {
      const updatedUser = await authService.updateProfile({
        nama_lengkap: namaLengkap.trim(),
        email: trimmedEmail,
        no_telepon: noTelepon.trim(),
        foto_profil: avatarPreview,
      });

      // Update state authContext dan localStorage seketika tanpa harus logout-login
      updateUser(updatedUser);
      await refreshUser();

      setSuccessMsg('Profil akun berhasil disimpan secara permanen!');
      setTimeout(() => {
        setSuccessMsg('');
        onClose();
      }, 1200);
    } catch (err: any) {
      setErrorMsg(err?.message || 'Gagal memperbarui profil');
    } finally {
      setIsLoading(false);
    }
  };

  const handleSavePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    if (newPassword.length < 8) {
      setErrorMsg('Kata sandi baru minimal 8 karakter');
      return;
    }
    if (newPassword !== confirmPassword) {
      setErrorMsg('Konfirmasi kata sandi tidak cocok');
      return;
    }

    setIsLoading(true);
    setSuccessMsg('');
    setErrorMsg('');

    try {
      await authService.changePassword(oldPassword, newPassword);
      setSuccessMsg('Kata sandi berhasil diperbarui!');
      setOldPassword('');
      setNewPassword('');
      setConfirmPassword('');
    } catch (err: any) {
      setErrorMsg(err?.message || 'Gagal mengubah kata sandi');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        backgroundColor: 'rgba(0, 0, 0, 0.65)',
        backdropFilter: 'blur(4px)',
        zIndex: 9999,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '16px',
      }}
      onClick={onClose}
    >
      <div
        style={{
          width: '100%',
          maxWidth: '520px',
          backgroundColor: '#ffffff',
          borderRadius: '20px',
          boxShadow: '0 20px 40px rgba(0,0,0,0.2)',
          overflow: 'hidden',
          display: 'flex',
          flexDirection: 'column',
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div
          style={{
            padding: '20px 24px',
            background: 'linear-gradient(135deg, #0B4619 0%, #165B37 100%)',
            color: '#ffffff',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div
              style={{
                width: '42px',
                height: '42px',
                borderRadius: '50%',
                backgroundColor: 'rgba(212, 175, 55, 0.2)',
                border: '1.5px solid #D4AF37',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <User size={22} color="#FDE68A" />
            </div>
            <div>
              <h2 style={{ margin: 0, fontSize: '1.15rem', fontWeight: 800 }}>Pengaturan Akun & Profil</h2>
              <p style={{ margin: 0, fontSize: '0.78rem', opacity: 0.85 }}>
                Role: <span style={{ textTransform: 'uppercase', fontWeight: 700, color: '#FDE68A' }}>{user?.role || 'User'}</span>
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            style={{
              background: 'transparent',
              border: 'none',
              color: '#ffffff',
              cursor: 'pointer',
              padding: '6px',
              borderRadius: '8px',
            }}
          >
            <X size={20} />
          </button>
        </div>

        {/* Tabs */}
        <div
          style={{
            display: 'flex',
            borderBottom: '1px solid #E2E8F0',
            backgroundColor: '#F8FAFC',
          }}
        >
          <button
            onClick={() => { setActiveTab('profil'); setSuccessMsg(''); setErrorMsg(''); }}
            style={{
              flex: 1,
              padding: '12px',
              border: 'none',
              borderBottom: activeTab === 'profil' ? '2.5px solid #0B4619' : 'none',
              backgroundColor: activeTab === 'profil' ? '#ffffff' : 'transparent',
              color: activeTab === 'profil' ? '#0B4619' : '#64748B',
              fontWeight: activeTab === 'profil' ? 800 : 600,
              fontSize: '0.85rem',
              cursor: 'pointer',
            }}
          >
            Edit Profil & Foto
          </button>
          <button
            onClick={() => { setActiveTab('password'); setSuccessMsg(''); setErrorMsg(''); }}
            style={{
              flex: 1,
              padding: '12px',
              border: 'none',
              borderBottom: activeTab === 'password' ? '2.5px solid #0B4619' : 'none',
              backgroundColor: activeTab === 'password' ? '#ffffff' : 'transparent',
              color: activeTab === 'password' ? '#0B4619' : '#64748B',
              fontWeight: activeTab === 'password' ? 800 : 600,
              fontSize: '0.85rem',
              cursor: 'pointer',
            }}
          >
            Ganti Kata Sandi
          </button>
        </div>

        {/* Alert Messages */}
        {successMsg && (
          <div style={{ margin: '12px 20px 0', padding: '10px 14px', borderRadius: '10px', backgroundColor: '#ECFDF5', border: '1px solid #A7F3D0', color: '#065F46', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '0.82rem', fontWeight: 600 }}>
            <Check size={16} />
            <span>{successMsg}</span>
          </div>
        )}
        {errorMsg && (
          <div style={{ margin: '12px 20px 0', padding: '10px 14px', borderRadius: '10px', backgroundColor: '#FEF2F2', border: '1px solid #FECACA', color: '#991B1B', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '0.82rem', fontWeight: 600 }}>
            <AlertCircle size={16} />
            <span>{errorMsg}</span>
          </div>
        )}

        {/* Form Body */}
        <div style={{ padding: '20px', maxHeight: '65vh', overflowY: 'auto' }}>
          {activeTab === 'profil' ? (
            <form onSubmit={handleSaveProfile} style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              {/* Avatar Upload */}
              <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
                <div style={{ position: 'relative' }}>
                  <div
                    style={{
                      width: '90px',
                      height: '90px',
                      borderRadius: '50%',
                      border: '3px solid #D4AF37',
                      overflow: 'hidden',
                      backgroundColor: '#0B4619',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      boxShadow: '0 4px 12px rgba(0,0,0,0.1)',
                    }}
                  >
                    {avatarPreview ? (
                      <img src={avatarPreview} alt="Avatar" style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                    ) : (
                      <span style={{ fontSize: '2rem', fontWeight: 800, color: '#FDE68A' }}>
                        {user?.username?.charAt(0).toUpperCase() || 'U'}
                      </span>
                    )}
                  </div>
                  <label
                    htmlFor="avatar-upload"
                    style={{
                      position: 'absolute',
                      bottom: 0,
                      right: 0,
                      backgroundColor: '#D4AF37',
                      color: '#041C10',
                      borderRadius: '50%',
                      width: '30px',
                      height: '30px',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      cursor: 'pointer',
                      boxShadow: '0 2px 6px rgba(0,0,0,0.2)',
                    }}
                    title="Upload Foto Baru"
                  >
                    <Camera size={16} />
                    <input id="avatar-upload" type="file" accept="image/*" onChange={handleImageChange} style={{ display: 'none' }} />
                  </label>
                </div>
                <span style={{ fontSize: '0.74rem', color: '#64748B' }}>Klik ikon kamera untuk ganti foto profil</span>
              </div>

              {/* Read-Only Locked Fields: Username & NIS / ID Santri */}
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
                <div>
                  <label style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '0.8rem', fontWeight: 700, color: '#64748B', marginBottom: '4px' }}>
                    <Lock size={12} />
                    Username (ID Akun)
                  </label>
                  <input
                    type="text"
                    value={user?.username || '-'}
                    disabled
                    readOnly
                    style={{
                      width: '100%',
                      padding: '10px 14px',
                      borderRadius: '10px',
                      border: '1px solid #E2E8F0',
                      backgroundColor: '#F1F5F9',
                      color: '#475569',
                      fontSize: '0.85rem',
                      outline: 'none',
                      boxSizing: 'border-box',
                      cursor: 'not-allowed',
                      fontWeight: 600,
                    }}
                  />
                </div>
                <div>
                  <label style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '0.8rem', fontWeight: 700, color: '#64748B', marginBottom: '4px' }}>
                    <Lock size={12} />
                    NIS / NIP (Terkunci)
                  </label>
                  <input
                    type="text"
                    value={(user as any)?.nis || (user as any)?.nip || user?.username || '-'}
                    disabled
                    readOnly
                    style={{
                      width: '100%',
                      padding: '10px 14px',
                      borderRadius: '10px',
                      border: '1px solid #E2E8F0',
                      backgroundColor: '#F1F5F9',
                      color: '#475569',
                      fontSize: '0.85rem',
                      outline: 'none',
                      boxSizing: 'border-box',
                      cursor: 'not-allowed',
                      fontWeight: 600,
                    }}
                  />
                </div>
              </div>
              <div style={{ fontSize: '0.72rem', color: '#94A3B8', marginTop: '-6px' }}>
                * Username dan NIS/NIP bersifat permanen dan tidak dapat diubah oleh pengguna.
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                  Nama Lengkap
                </label>
                <input
                  type="text"
                  value={namaLengkap}
                  onChange={(e) => setNamaLengkap(e.target.value)}
                  required
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '0.85rem',
                    outline: 'none',
                    boxSizing: 'border-box',
                  }}
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                  Email (Opsional)
                </label>
                <input
                  type="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="Belum diatur (opsional)"
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '0.85rem',
                    outline: 'none',
                    boxSizing: 'border-box',
                  }}
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                  Nomor HP / WhatsApp (Opsional)
                </label>
                <input
                  type="text"
                  value={noTelepon}
                  onChange={(e) => setNoTelepon(e.target.value)}
                  placeholder="Belum diatur (contoh: 08123456789)"
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '0.85rem',
                    outline: 'none',
                    boxSizing: 'border-box',
                  }}
                />
              </div>

              <button
                type="submit"
                disabled={isLoading}
                style={{
                  marginTop: '8px',
                  padding: '12px',
                  borderRadius: '12px',
                  backgroundColor: '#0B4619',
                  color: '#ffffff',
                  fontWeight: 700,
                  fontSize: '0.88rem',
                  border: 'none',
                  cursor: isLoading ? 'not-allowed' : 'pointer',
                  boxShadow: '0 4px 10px rgba(11, 70, 25, 0.25)',
                }}
              >
                {isLoading ? 'Menyimpan...' : 'Simpan Perubahan'}
              </button>
            </form>
          ) : (
            <form onSubmit={handleSavePassword} style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                  Kata Sandi Lama
                </label>
                <input
                  type="password"
                  value={oldPassword}
                  onChange={(e) => setOldPassword(e.target.value)}
                  required
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '0.85rem',
                    outline: 'none',
                    boxSizing: 'border-box',
                  }}
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                  Kata Sandi Baru (Minimal 8 Karakter)
                </label>
                <input
                  type="password"
                  value={newPassword}
                  onChange={(e) => setNewPassword(e.target.value)}
                  required
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '0.85rem',
                    outline: 'none',
                    boxSizing: 'border-box',
                  }}
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                  Konfirmasi Kata Sandi Baru
                </label>
                <input
                  type="password"
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  required
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '0.85rem',
                    outline: 'none',
                    boxSizing: 'border-box',
                  }}
                />
              </div>

              <button
                type="submit"
                disabled={isLoading}
                style={{
                  marginTop: '8px',
                  padding: '12px',
                  borderRadius: '12px',
                  backgroundColor: '#0B4619',
                  color: '#ffffff',
                  fontWeight: 700,
                  fontSize: '0.88rem',
                  border: 'none',
                  cursor: isLoading ? 'not-allowed' : 'pointer',
                  boxShadow: '0 4px 10px rgba(11, 70, 25, 0.25)',
                }}
              >
                {isLoading ? 'Menyimpan...' : 'Perbarui Kata Sandi'}
              </button>
            </form>
          )}

          {/* Logout Section */}
          <div style={{ marginTop: '24px', paddingTop: '16px', borderTop: '1px dashed #E2E8F0', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <div>
              <div style={{ fontSize: '0.82rem', fontWeight: 700, color: '#1E293B' }}>Sesi Pengguna</div>
              <div style={{ fontSize: '0.72rem', color: '#64748B' }}>Keluar dari akun Anda saat ini</div>
            </div>
            <button
              onClick={() => {
                if (window.confirm('Apakah Anda yakin ingin keluar dari akun?')) {
                  logout();
                  window.location.href = '/login';
                }
              }}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '6px',
                padding: '8px 14px',
                borderRadius: '10px',
                backgroundColor: '#FEF2F2',
                color: '#DC2626',
                border: '1px solid #FECACA',
                fontWeight: 700,
                fontSize: '0.8rem',
                cursor: 'pointer',
              }}
            >
              <LogOut size={15} />
              <span>Keluar Akun</span>
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

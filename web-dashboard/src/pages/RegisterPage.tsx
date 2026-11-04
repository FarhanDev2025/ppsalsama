import React, { useState } from 'react';
import {
  User,
  GraduationCap,
  BookOpen,
  Users,
  CheckCircle,
  AlertCircle,
  ArrowLeft,
} from 'lucide-react';
import { api } from '../services/api';

interface RegisterPageProps {
  onBackToLogin?: () => void;
}

export const RegisterPage: React.FC<RegisterPageProps> = ({ onBackToLogin }) => {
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

  const [loading, setLoading] = useState(false);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const isWali = regForm.role === 'wali_santri' || regForm.role === 'wali';
  const isSantri = regForm.role === 'santri';
  const isGuru = regForm.role === 'guru';

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    setSuccessMsg(null);

    if (
      !regForm.nama_lengkap.trim() ||
      !regForm.tempat_lahir.trim() ||
      !regForm.alamat.trim() ||
      !regForm.jenis_kelamin ||
      !regForm.email.trim() ||
      !regForm.no_telepon.trim() ||
      !regForm.password
    ) {
      setErrorMsg('Harap lengkapi semua bidang yang bertanda wajib (*)');
      return;
    }

    if (isSantri && !regForm.identitas_id.trim()) {
      setErrorMsg('NIS (Nomor Induk Santri) wajib diisi untuk pendaftaran peran Santri.');
      return;
    }

    if (isGuru && !regForm.identitas_id.trim()) {
      setErrorMsg('NIP / ID Guru wajib diisi untuk pendaftaran peran Guru.');
      return;
    }

    if (isWali && !regForm.anak_nis.trim()) {
      setErrorMsg('NIS Anak (Santri) yang Diwakili wajib diisi.');
      return;
    }

    if (regForm.password !== regForm.confirm_password) {
      setErrorMsg('Konfirmasi kata sandi tidak cocok.');
      return;
    }

    if (regForm.password.length < 6) {
      setErrorMsg('Kata sandi minimal 6 karakter.');
      return;
    }

    setLoading(true);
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
      setSuccessMsg(res.message || 'Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.');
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
      setErrorMsg(err.message || 'Gagal melakukan pendaftaran. Silakan coba lagi.');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div
      style={{
        minHeight: '100vh',
        backgroundColor: '#05170f',
        backgroundImage: 'radial-gradient(circle at 50% 20%, rgba(16, 78, 48, 0.4) 0%, rgba(5, 23, 15, 0.95) 100%)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '24px 16px',
      }}
    >
      <div
        style={{
          backgroundColor: '#FFFFFF',
          borderRadius: '20px',
          maxWidth: '620px',
          width: '100%',
          boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.45)',
          border: '1px solid #E2E8F0',
          padding: '32px',
        }}
      >
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div style={{ width: '44px', height: '44px', borderRadius: '12px', background: '#ecfdf5', color: '#065f46', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
              <User size={24} />
            </div>
            <div>
              <h2 style={{ margin: 0, fontSize: '1.25rem', fontWeight: 800, color: '#0f172a' }}>Pendaftaran Akun Baru</h2>
              <p style={{ margin: 0, fontSize: '0.82rem', color: '#64748b' }}>Pesantren AI System Portal</p>
            </div>
          </div>
          {onBackToLogin && (
            <button
              type="button"
              onClick={onBackToLogin}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
                padding: '6px 12px',
                borderRadius: '8px',
                border: '1px solid #cbd5e1',
                backgroundColor: '#f8fafc',
                color: '#475569',
                fontSize: '0.80rem',
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              <ArrowLeft size={14} />
              Kembali ke Login
            </button>
          )}
        </div>

        {successMsg ? (
          <div style={{ padding: '24px', backgroundColor: '#ecfdf5', borderRadius: '16px', border: '1.5px solid #a7f3d0', textAlign: 'center' }}>
            <div style={{ width: '56px', height: '56px', borderRadius: '50%', background: '#d1fae5', color: '#065f46', display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 14px auto' }}>
              <CheckCircle size={32} />
            </div>
            <h4 style={{ margin: '0 0 8px 0', fontSize: '1.10rem', fontWeight: 800, color: '#064e3b' }}>
              Pendaftaran Berhasil!
            </h4>
            <p style={{ margin: 0, fontSize: '0.90rem', color: '#065f46', lineHeight: 1.5 }}>
              {successMsg}
            </p>
            {onBackToLogin && (
              <button
                type="button"
                onClick={onBackToLogin}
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
                Kembali ke Halaman Login
              </button>
            )}
          </div>
        ) : (
          <form onSubmit={handleSubmit}>
            {errorMsg && (
              <div style={{ padding: '10px 14px', backgroundColor: '#fef2f2', border: '1px solid #fecaca', borderRadius: '10px', color: '#b91c1c', fontSize: '0.84rem', marginBottom: '14px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                <AlertCircle size={16} />
                <span>{errorMsg}</span>
              </div>
            )}

            {/* 1. Pilih Peran */}
            <div style={{ marginBottom: '16px' }}>
              <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, color: '#1e293b', marginBottom: '8px' }}>
                1. Pilih Peran Akun <span style={{ color: '#ef4444' }}>*</span>
              </label>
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
                        setErrorMsg(null);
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

            {/* 2. Biodata Form */}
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

              {/* Dinamis Santri */}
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

              {/* Dinamis Guru */}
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

              {/* Dinamis Wali Santri */}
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

            <button
              type="submit"
              disabled={loading}
              style={{
                width: '100%',
                padding: '12px',
                borderRadius: '10px',
                border: 'none',
                backgroundColor: '#0B3B24',
                color: '#FFFFFF',
                fontSize: '0.95rem',
                fontWeight: 700,
                cursor: loading ? 'not-allowed' : 'pointer',
                opacity: loading ? 0.7 : 1,
                marginTop: '8px',
              }}
            >
              {loading ? 'Memproses Pendaftaran...' : 'Daftar Akun'}
            </button>
          </form>
        )}
      </div>
    </div>
  );
};

import React, { useState, useEffect } from 'react';
import {
  UserCheck,
  Clock,
  RefreshCw,
  CheckCircle,
  AlertTriangle,
  Mail,
  Phone,
  Calendar,
  IdCard,
  GraduationCap,
  HeartHandshake,
  User,
  ShieldCheck,
  Check,
  X,
} from 'lucide-react';
import { api } from '../services/api';

interface PendingUserItem {
  id: number;
  username: string;
  email: string;
  nama_lengkap: string;
  no_telepon?: string;
  nomor_hp_wali?: string;
  tanggal_lahir?: string;
  identitas_id?: string;
  is_approved: boolean;
  role_id: number;
  role_nama: string;
  role?: string;
  status: string;
  created_at: string;
}

const ROLE_BADGES: Record<string, { label: string; color: string; bg: string; icon: React.ElementType }> = {
  admin: { label: 'Administrator', color: '#064E3B', bg: '#d1fae5', icon: ShieldCheck },
  guru: { label: 'Dewan Guru', color: '#1d4ed8', bg: '#dbeafe', icon: GraduationCap },
  wali: { label: 'Wali Santri', color: '#7c3aed', bg: '#ede9fe', icon: HeartHandshake },
  wali_santri: { label: 'Wali Santri', color: '#7c3aed', bg: '#ede9fe', icon: HeartHandshake },
  santri: { label: 'Santri Pondok', color: '#b45309', bg: '#fef3c7', icon: User },
};

export const ApprovalAkunPage: React.FC = () => {
  const [pendingUsers, setPendingUsers] = useState<PendingUserItem[]>([]);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [actionLoading, setActionLoading] = useState<number | null>(null);

  const fetchPendingUsers = async () => {
    try {
      setIsLoading(true);
      setErrorMsg(null);
      // Memanggil endpoint API sinkron dengan Mobile App: GET /users/pending atau GET /users?status=pending
      let rawRes: any = null;
      try {
        rawRes = await api.get('/users/pending');
      } catch (firstErr) {
        // Fallback endpoint yang sama dengan mobile app jika ada variasi query
        rawRes = await api.get('/users?status=pending');
      }

      let list: PendingUserItem[] = [];
      if (Array.isArray(rawRes)) {
        list = rawRes;
      } else if (rawRes && Array.isArray(rawRes.data)) {
        list = rawRes.data;
      } else if (rawRes && Array.isArray(rawRes.items)) {
        list = rawRes.items;
      }

      // Pastikan data murni dari server PostgreSQL, tanpa dummy/mock
      setPendingUsers(list);
    } catch (err: any) {
      console.error('Error fetching pending users:', err);
      // Jika database kosong atau terjadi error jaringan, UI wajib menampilkan list kosong (0 pending)
      setPendingUsers([]);
      setErrorMsg(err.message || 'Gagal memuat antrean approval dari server.');
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchPendingUsers();
  }, []);

  const handleApprove = async (user: PendingUserItem) => {
    if (!window.confirm(`Setujui dan aktifkan akun "${user.nama_lengkap || user.username}" sebagai ${user.role_nama?.toUpperCase() || 'PENGGUNA'}?`)) {
      return;
    }

    const token = localStorage.getItem('access_token');
    if (!token) {
      alert('Sesi admin tidak ditemukan. Silakan login kembali.');
      return;
    }

    try {
      setActionLoading(user.id);
      
      // Memanggil endpoint approve: POST /users/{id}/approve dengan fallback PUT
      try {
        await api.post(`/users/${user.id}/approve`);
      } catch (postErr) {
        try {
          await api.put(`/users/${user.id}/approve`);
        } catch {
          await api.put(`/users/${user.id}/verify`, { status: 'active' });
        }
      }

      // Segera perbarui state tabel (hapus baris tersebut dari antrean seketika)
      setPendingUsers((prev) => prev.filter((u) => u.id !== user.id));
      
      const successMessage = `Akun ${user.nama_lengkap || user.username} berhasil DISETUJUI & DIAKTIFKAN!`;
      setActionSuccess(successMessage);
      alert(`Berhasil: ${successMessage}`);
      setTimeout(() => setActionSuccess(null), 4000);

      // Re-fetch untuk sinkronisasi mutlak dengan database
      await fetchPendingUsers();
    } catch (err: any) {
      console.error('Approve error:', err);
      alert(`Gagal menyetujui akun: ${err.message || 'Terjadi kesalahan pada server'}`);
    } finally {
      setActionLoading(null);
    }
  };

  const handleReject = async (user: PendingUserItem) => {
    const reason = window.prompt(`Masukkan alasan penolakan untuk "${user.nama_lengkap || user.username}" (opsional):`, 'Data tidak sesuai / belum terdaftar resmi');
    if (reason === null) return; // Batal

    const token = localStorage.getItem('access_token');
    if (!token) {
      alert('Sesi admin tidak ditemukan. Silakan login kembali.');
      return;
    }

    try {
      setActionLoading(user.id);
      
      try {
        await api.post(`/users/${user.id}/reject`, { catatan: reason });
      } catch {
        try {
          await api.put(`/users/${user.id}/reject`, { catatan: reason });
        } catch {
          await api.put(`/users/${user.id}/verify`, { status: 'rejected', catatan: reason });
        }
      }

      // Segera perbarui state tabel (hapus baris tersebut dari antrean seketika)
      setPendingUsers((prev) => prev.filter((u) => u.id !== user.id));

      const rejectMessage = `Akun ${user.nama_lengkap || user.username} telah DITOLAK.`;
      setActionSuccess(rejectMessage);
      alert(`Informasi: ${rejectMessage}`);
      setTimeout(() => setActionSuccess(null), 4000);

      await fetchPendingUsers();
    } catch (err: any) {
      console.error('Reject error:', err);
      alert(`Gagal menolak akun: ${err.message || 'Terjadi kesalahan pada server'}`);
    } finally {
      setActionLoading(null);
    }
  };

  const totalSantri = pendingUsers.filter((u) => (u.role_nama || u.role || '').toLowerCase() === 'santri').length;
  const totalGuru = pendingUsers.filter((u) => (u.role_nama || u.role || '').toLowerCase() === 'guru').length;
  const totalWali = pendingUsers.filter((u) => ['wali', 'wali_santri'].includes((u.role_nama || u.role || '').toLowerCase())).length;

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* ── Header Title & Actions ── */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '16px' }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
            <div
              style={{
                width: '36px',
                height: '36px',
                borderRadius: 'var(--radius-md)',
                background: 'rgba(217, 119, 6, 0.15)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                color: 'var(--gold-600)',
              }}
            >
              <UserCheck size={22} />
            </div>
            <h1 style={{ fontSize: '1.45rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
              Antrean Approval Akun Baru
            </h1>
            <span
              style={{
                background: pendingUsers.length > 0 ? '#fef3c7' : '#ecfdf5',
                color: pendingUsers.length > 0 ? '#b45309' : '#047857',
                padding: '3px 10px',
                borderRadius: '9999px',
                fontSize: '0.78rem',
                fontWeight: 800,
                border: pendingUsers.length > 0 ? '1px solid #fde68a' : '1px solid #a7f3d0',
              }}
            >
              {pendingUsers.length} Pending
            </span>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.88rem', margin: 0 }}>
            Verifikasi dan berikan persetujuan akses bagi Santri, Dewan Guru, dan Wali Santri yang mendaftar via aplikasi Mobile atau Web.
          </p>
        </div>

        <button
          onClick={fetchPendingUsers}
          disabled={isLoading}
          className="btn btn-secondary"
          style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
        >
          <RefreshCw size={16} className={isLoading ? 'animate-spin' : ''} />
          <span>Refresh Data</span>
        </button>
      </div>

      {/* ── Success Alert Banner ── */}
      {actionSuccess && (
        <div
          style={{
            padding: '14px 20px',
            borderRadius: 'var(--radius-md)',
            background: 'linear-gradient(135deg, #ecfdf5 0%, #d1fae5 100%)',
            border: '1px solid #a7f3d0',
            color: '#065f46',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            fontSize: '0.90rem',
            fontWeight: 600,
          }}
        >
          <CheckCircle size={20} color="#059669" />
          <span>{actionSuccess}</span>
        </div>
      )}

      {/* ── Error Alert Banner ── */}
      {errorMsg && (
        <div
          style={{
            padding: '14px 20px',
            borderRadius: 'var(--radius-md)',
            background: '#fef2f2',
            border: '1px solid #fecaca',
            color: '#b91c1c',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            fontSize: '0.90rem',
            fontWeight: 600,
          }}
        >
          <AlertTriangle size={20} color="#dc2626" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* ── KPI Summary Cards ── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
        <div className="card" style={{ padding: '18px', background: 'linear-gradient(135deg, #fffbeb, #fef3c7)', border: '1px solid #fde68a' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.78rem', fontWeight: 700, color: '#92400e', textTransform: 'uppercase' }}>
              Total Menunggu Verifikasi
            </span>
            <Clock size={18} color="#b45309" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 900, color: '#78350f' }}>
            {pendingUsers.length} <span style={{ fontSize: '0.85rem', fontWeight: 600, color: '#92400e' }}>Akun</span>
          </div>
        </div>

        <div className="card" style={{ padding: '18px', background: 'linear-gradient(135deg, #eff6ff, #dbeafe)', border: '1px solid #bfdbfe' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.78rem', fontWeight: 700, color: '#1e40af', textTransform: 'uppercase' }}>
              Santri Pending
            </span>
            <User size={18} color="#2563eb" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 900, color: '#1e3a8a' }}>
            {totalSantri} <span style={{ fontSize: '0.85rem', fontWeight: 600, color: '#1e40af' }}>Orang</span>
          </div>
        </div>

        <div className="card" style={{ padding: '18px', background: 'linear-gradient(135deg, #f0fdf4, #dcfce7)', border: '1px solid #bbf7d0' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.78rem', fontWeight: 700, color: '#166534', textTransform: 'uppercase' }}>
              Dewan Guru Pending
            </span>
            <GraduationCap size={18} color="#16a34a" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 900, color: '#14532d' }}>
            {totalGuru} <span style={{ fontSize: '0.85rem', fontWeight: 600, color: '#166534' }}>Asatidz</span>
          </div>
        </div>

        <div className="card" style={{ padding: '18px', background: 'linear-gradient(135deg, #faf5ff, #f3e8ff)', border: '1px solid #e9d5ff' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
            <span style={{ fontSize: '0.78rem', fontWeight: 700, color: '#6b21a8', textTransform: 'uppercase' }}>
              Wali Santri Pending
            </span>
            <HeartHandshake size={18} color="#9333ea" />
          </div>
          <div style={{ fontSize: '1.8rem', fontWeight: 900, color: '#581c87' }}>
            {totalWali} <span style={{ fontSize: '0.85rem', fontWeight: 600, color: '#6b21a8' }}>Orang</span>
          </div>
        </div>
      </div>

      {/* ── Main Content: List of Pending Users ── */}
      <div className="card" style={{ padding: '24px' }}>
        <h3 style={{ fontSize: '1.05rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '16px' }}>
          Daftar Pendaftar Baru Menunggu Persetujuan
        </h3>

        {isLoading ? (
          <div style={{ textAlign: 'center', padding: '48px 0', color: 'var(--text-secondary)' }}>
            <div
              style={{
                width: '36px',
                height: '36px',
                border: '3px solid rgba(13, 92, 58, 0.2)',
                borderTopColor: 'var(--emerald-600)',
                borderRadius: '50%',
                animation: 'spin 0.8s linear infinite',
                margin: '0 auto 12px',
              }}
            />
            <p style={{ fontSize: '0.90rem', fontWeight: 600 }}>Memeriksa antrean approval dari server...</p>
          </div>
        ) : pendingUsers.length === 0 ? (
          /* Empty State: Database Bersih / Tidak Ada Akun Pending */
          <div
            style={{
              padding: '60px 24px',
              textAlign: 'center',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <div
              style={{
                width: '64px',
                height: '64px',
                borderRadius: '50%',
                backgroundColor: 'rgba(5, 150, 105, 0.12)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                marginBottom: '16px',
                color: 'var(--emerald-600)',
              }}
            >
              <CheckCircle size={36} />
            </div>
            <h4 style={{ fontSize: '1.2rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '8px' }}>
              Tidak Ada Antrean Approval
            </h4>
            <p style={{ color: 'var(--text-secondary)', fontSize: '0.88rem', maxWidth: '420px', lineHeight: 1.5, margin: '0 0 20px' }}>
              Seluruh akun pengguna baru telah diverifikasi atau belum ada pendaftaran baru. Database dalam kondisi bersih (0 pending).
            </p>
            <button
              onClick={fetchPendingUsers}
              className="btn btn-secondary"
              style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
            >
              <RefreshCw size={14} />
              <span>Cek Ulang Server</span>
            </button>
          </div>
        ) : (
          /* List of Real Pending Users from PostgreSQL */
          <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            {pendingUsers.map((user) => {
              const roleKey = (user.role_nama || user.role || 'santri').toLowerCase();
              const badge = ROLE_BADGES[roleKey] || ROLE_BADGES.santri;
              const RoleIcon = badge.icon;
              const isProcessing = actionLoading === user.id;

              return (
                <div
                  key={user.id}
                  style={{
                    borderRadius: 'var(--radius-md)',
                    border: '1.5px solid #fde68a',
                    background: 'linear-gradient(135deg, #ffffff 0%, #fffbeb 100%)',
                    padding: '20px 24px',
                    display: 'flex',
                    flexDirection: 'column',
                    gap: '16px',
                    boxShadow: '0 4px 16px rgba(217, 119, 6, 0.08)',
                    transition: 'transform 0.2s ease',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', flexWrap: 'wrap', gap: '14px' }}>
                    {/* User Identity & Avatar */}
                    <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
                      <div
                        style={{
                          width: '52px',
                          height: '52px',
                          borderRadius: '50%',
                          background: badge.bg,
                          color: badge.color,
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          border: `2px solid ${badge.color}`,
                          flexShrink: 0,
                        }}
                      >
                        <RoleIcon size={26} />
                      </div>

                      <div>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
                          <span style={{ fontSize: '1.15rem', fontWeight: 800, color: 'var(--text-main)' }}>
                            {user.nama_lengkap || user.username}
                          </span>
                          <span
                            style={{
                              background: badge.bg,
                              color: badge.color,
                              padding: '2px 8px',
                              borderRadius: '4px',
                              fontSize: '0.72rem',
                              fontWeight: 800,
                              textTransform: 'uppercase',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '4px',
                            }}
                          >
                            <RoleIcon size={12} />
                            {badge.label}
                          </span>
                          <span
                            style={{
                              background: '#fef3c7',
                              color: '#b45309',
                              padding: '2px 8px',
                              borderRadius: '4px',
                              fontSize: '0.72rem',
                              fontWeight: 700,
                              border: '1px solid #fde68a',
                            }}
                          >
                            ⏳ Status: Pending
                          </span>
                        </div>

                        <div style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', marginTop: '4px' }}>
                          Username: <strong style={{ color: 'var(--text-main)' }}>@{user.username}</strong> • ID Akun: <strong>#{user.id}</strong>
                        </div>
                      </div>
                    </div>

                    {/* Action Buttons */}
                    <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                      <button
                        onClick={() => handleReject(user)}
                        disabled={isProcessing}
                        className="btn"
                        style={{
                          backgroundColor: '#fee2e2',
                          color: '#b91c1c',
                          border: '1px solid #fca5a5',
                          padding: '8px 16px',
                          fontSize: '0.84rem',
                          fontWeight: 700,
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '6px',
                          cursor: isProcessing ? 'not-allowed' : 'pointer',
                        }}
                      >
                        <X size={16} />
                        <span>Tolak</span>
                      </button>

                      <button
                        onClick={() => handleApprove(user)}
                        disabled={isProcessing}
                        className="btn btn-primary"
                        style={{
                          backgroundColor: 'var(--emerald-600)',
                          padding: '8px 18px',
                          fontSize: '0.84rem',
                          fontWeight: 700,
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '6px',
                          cursor: isProcessing ? 'not-allowed' : 'pointer',
                          boxShadow: 'var(--shadow-sm)',
                        }}
                      >
                        <Check size={16} />
                        <span>{isProcessing ? 'Memproses...' : 'Setujui & Aktifkan'}</span>
                      </button>
                    </div>
                  </div>

                  {/* Detailed Meta Grid */}
                  <div
                    style={{
                      display: 'grid',
                      gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))',
                      gap: '12px',
                      padding: '12px 16px',
                      borderRadius: 'var(--radius-sm)',
                      background: 'rgba(255, 255, 255, 0.7)',
                      border: '1px solid rgba(251, 191, 36, 0.25)',
                      fontSize: '0.82rem',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <Mail size={14} color="var(--emerald-700)" />
                      <span style={{ color: 'var(--text-secondary)' }}>Email:</span>
                      <strong style={{ color: 'var(--text-main)' }}>{user.email}</strong>
                    </div>

                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <Phone size={14} color="var(--emerald-700)" />
                      <span style={{ color: 'var(--text-secondary)' }}>No. HP:</span>
                      <strong style={{ color: 'var(--text-main)' }}>{user.no_telepon || '-'}</strong>
                    </div>

                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <IdCard size={14} color="var(--emerald-700)" />
                      <span style={{ color: 'var(--text-secondary)' }}>NIS / NIP / ID:</span>
                      <strong style={{ color: 'var(--text-main)' }}>{user.identitas_id || '-'}</strong>
                    </div>

                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <Calendar size={14} color="var(--emerald-700)" />
                      <span style={{ color: 'var(--text-secondary)' }}>Tgl Lahir:</span>
                      <strong style={{ color: 'var(--text-main)' }}>{user.tanggal_lahir || '-'}</strong>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
};

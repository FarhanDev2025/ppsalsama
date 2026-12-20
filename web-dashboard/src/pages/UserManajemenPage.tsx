import React, { useState } from 'react';
import {
  Users,
  Shield,
  UserCheck,
  UserX,
  Search,
  Filter,
  Eye,
  Key,
  CheckCircle,
  XCircle,
  Clock,
  X,
  Lock,
  Unlock,
  AlertTriangle,
  Crown,
  GraduationCap,
  HeartHandshake,
  User,
  Loader,
  UserPlus,
  Plus,
  Trash2,
  CheckCircle2,
} from 'lucide-react';

import { api } from '../services/api';
import { useAuth } from '../context/AuthContext';

// ─── Types ────────────────────────────────────────────────────────────────────
interface UserAkun {
  id: string | number;
  username: string;
  email: string;
  role: 'admin' | 'guru' | 'wali' | 'santri';
  status: 'active' | 'pending' | 'suspended' | 'rejected';
  nama_lengkap?: string;
  last_login?: string;
  created_at: string;
  phone?: string;
  no_telepon?: string;
  nomor_hp_wali?: string;
  identitas_id?: string;
  tanggal_lahir?: string;
  is_approved?: boolean;
}

const ROLE_CONFIG: Record<string, { label: string; color: string; bg: string; icon: React.ElementType }> = {
  admin: { label: 'Admin', color: '#064E3B', bg: '#d1fae5', icon: Crown },
  guru: { label: 'Guru', color: '#1d4ed8', bg: '#dbeafe', icon: GraduationCap },
  wali: { label: 'Wali', color: '#7c3aed', bg: '#ede9fe', icon: HeartHandshake },
  wali_santri: { label: 'Wali', color: '#7c3aed', bg: '#ede9fe', icon: HeartHandshake },
  santri: { label: 'Santri', color: '#b45309', bg: '#fef3c7', icon: User },
};

const STATUS_CONFIG: Record<string, { label: string; color: string; bg: string; icon: React.ElementType }> = {
  active: { label: 'Aktif', color: '#065f46', bg: '#d1fae5', icon: CheckCircle },
  pending: { label: 'Pending Verifikasi', color: '#b45309', bg: '#fef3c7', icon: Clock },
  suspended: { label: 'Dinonaktifkan', color: '#991b1b', bg: '#fee2e2', icon: XCircle },
  rejected: { label: 'Ditolak', color: '#991b1b', bg: '#fee2e2', icon: XCircle },
};

// ─── Component ────────────────────────────────────────────────────────────────
export const UserManajemenPage: React.FC = () => {
  const { user: currentUser } = useAuth();
  const [users, setUsers] = useState<UserAkun[]>([]);
  const [isLoadingData, setIsLoadingData] = useState(true);
  const [filterRole, setFilterRole] = useState('semua');
  const [filterStatus, setFilterStatus] = useState('semua');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedUser, setSelectedUser] = useState<UserAkun | null>(null);
  const [showModal, setShowModal] = useState(false);
  const [actionLoading, setActionLoading] = useState<string | number | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<UserAkun | null>(null);
  const [isDeleting, setIsDeleting] = useState(false);
  const [toast, setToast] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setToast({ type, message });
    setTimeout(() => setToast(null), 4000);
  };

  // ── Form Tambah Admin Baru ──
  const [showAddAdminModal, setShowAddAdminModal] = useState(false);
  const [adminForm, setAdminForm] = useState({
    nama_lengkap: '',
    username: '',
    email: '',
    password: '',
  });
  const [isSubmittingAdmin, setIsSubmittingAdmin] = useState(false);
  const [adminFormFeedback, setAdminFormFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const handleCreateAdmin = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!adminForm.nama_lengkap || !adminForm.username || !adminForm.email || !adminForm.password) {
      setAdminFormFeedback({ type: 'error', message: 'Semua kolom wajib diisi!' });
      return;
    }
    try {
      setIsSubmittingAdmin(true);
      setAdminFormFeedback(null);
      const res = await api.post<{ success: boolean; message: string }>('/users/admin', adminForm);
      setAdminFormFeedback({ type: 'success', message: res.message || 'Admin baru berhasil ditambahkan!' });
      setAdminForm({ nama_lengkap: '', username: '', email: '', password: '' });
      fetchUsers();
      setTimeout(() => {
        setShowAddAdminModal(false);
        setAdminFormFeedback(null);
      }, 1500);
    } catch (err: any) {
      setAdminFormFeedback({ type: 'error', message: err.message || 'Gagal menambahkan admin baru.' });
    } finally {
      setIsSubmittingAdmin(false);
    }
  };

  const fetchUsers = async () => {
    try {
      setIsLoadingData(true);
      const [resAll, resPending] = await Promise.all([
        api.get<{ data: any[] }>('/users?per_page=100').catch(() => ({ data: [] })),
        api.get<{ data: any[] }>('/users/pending').catch(() => ({ data: [] })),
      ]);

      const allList = (resAll && resAll.data) ? resAll.data : [];
      const pendingList = (resPending && resPending.data) ? resPending.data : [];

      const userMap = new Map<number | string, any>();
      allList.forEach((u: any) => userMap.set(u.id, u));
      pendingList.forEach((u: any) => userMap.set(u.id, u));

      const combined = Array.from(userMap.values());
      const mapped: UserAkun[] = combined.map((u) => ({
        id: u.id,
        username: u.username,
        email: u.email,
        role: (u.role_nama || u.role || 'santri').toLowerCase() as any,
        status: u.status as any,
        nama_lengkap: u.nama_lengkap,
        last_login: u.last_login,
        created_at: u.created_at || new Date().toISOString(),
        phone: u.no_telepon,
        no_telepon: u.no_telepon,
        nomor_hp_wali: u.nomor_hp_wali,
        identitas_id: u.identitas_id,
        tanggal_lahir: u.tanggal_lahir,
        is_approved: u.is_approved,
      }));
      setUsers(mapped);
    } catch (err) {
      console.error('Error fetching users:', err);
    } finally {
      setIsLoadingData(false);
    }
  };

  React.useEffect(() => {
    fetchUsers();
  }, []);

  // Pending approvals (status is pending or is_approved is false, excluding rejected/suspended)
  const pendingUsers = users.filter((u) => u.status === 'pending' || (!u.is_approved && u.status !== 'rejected' && u.status !== 'suspended' && u.role !== 'admin'));

  const filteredUsers = users.filter((u) => {
    if (filterRole !== 'semua' && u.role !== filterRole) return false;
    if (filterStatus !== 'semua' && u.status !== filterStatus) return false;
    if (searchQuery) {
      const q = searchQuery.toLowerCase();
      return (
        u.username.toLowerCase().includes(q) ||
        u.email.toLowerCase().includes(q) ||
        (u.nama_lengkap || '').toLowerCase().includes(q) ||
        (u.identitas_id || '').toLowerCase().includes(q)
      );
    }
    return true;
  });

  // Stats
  const statCards = [
    { label: 'Total Pengguna', nilai: users.length, color: '#0d5c3a', bg: 'linear-gradient(135deg, #ecfdf5, #d1fae5)', icon: Users },
    { label: 'Aktif', nilai: users.filter((u) => u.status === 'active' && u.is_approved !== false).length, color: '#065f46', bg: 'linear-gradient(135deg, #d1fae5, #a7f3d0)', icon: UserCheck },
    { label: 'Pending Verifikasi', nilai: pendingUsers.length, color: '#b45309', bg: 'linear-gradient(135deg, #fffbeb, #fef3c7)', icon: Clock },
    { label: 'Dinonaktifkan / Ditolak', nilai: users.filter((u) => u.status === 'suspended' || u.status === 'rejected').length, color: '#991b1b', bg: 'linear-gradient(135deg, #fef2f2, #fee2e2)', icon: UserX },
  ];

  const handleApprove = async (userId: string | number) => {
    setActionLoading(userId);
    try {
      await api.put(`/users/${userId}/verify`, { status: 'active' });
      showToast('success', 'Akun pengguna berhasil disetujui.');
      await fetchUsers();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menyetujui akun');
    } finally {
      setActionLoading(null);
    }
  };

  const handleReject = async (userId: string | number) => {
    setActionLoading(userId);
    try {
      await api.put(`/users/${userId}/verify`, { status: 'rejected' });
      showToast('success', 'Akun pengguna berhasil ditolak.');
      await fetchUsers();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menolak akun');
    } finally {
      setActionLoading(null);
    }
  };

  const handleToggleSuspend = async (user: UserAkun) => {
    setActionLoading(user.id);
    try {
      const nextStatus = user.status === 'active' ? 'suspended' : 'active';
      await api.put(`/users/${user.id}/verify`, { status: nextStatus });
      showToast(
        'success',
        `Status akun ${user.nama_lengkap || user.username} berhasil diubah menjadi ${nextStatus === 'active' ? 'Aktif' : 'Dinonaktifkan'}.`
      );
      await fetchUsers();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal mengubah status akun');
    } finally {
      setActionLoading(null);
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteTarget || isDeleting) return;
    const targetId = deleteTarget.id;
    const targetName = deleteTarget.nama_lengkap || deleteTarget.username;
    const targetRole = deleteTarget.role;

    setIsDeleting(true);
    setActionLoading(targetId);
    try {
      await api.delete(`/users/${targetId}`);
      setUsers((prev) => prev.filter((item) => String(item.id) !== String(targetId)));
      if (selectedUser && String(selectedUser.id) === String(targetId)) {
        setShowModal(false);
        setSelectedUser(null);
      }
      setDeleteTarget(null);
      showToast(
        'success',
        targetRole === 'guru'
          ? `Guru ${targetName} berhasil dihapus.`
          : `Pengguna ${targetName} berhasil dihapus.`
      );
      await fetchUsers();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus pengguna');
    } finally {
      setIsDeleting(false);
      setActionLoading(null);
    }
  };

  const formatDate = (dateStr?: string) => {
    if (!dateStr) return '—';
    const d = new Date(dateStr);
    return d.toLocaleDateString('id-ID', { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
  };

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* ── Toast Feedback ──────────────────────────────────────────────── */}
      {toast && (
        <div
          style={{
            position: 'fixed',
            top: '20px',
            right: '24px',
            zIndex: 9999,
            backgroundColor: toast.type === 'success' ? 'var(--emerald-800)' : '#dc2626',
            color: '#ffffff',
            padding: '12px 20px',
            borderRadius: 'var(--radius-md)',
            boxShadow: 'var(--shadow-lg)',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
            fontSize: '0.90rem',
            fontWeight: 700,
          }}
        >
          {toast.type === 'success' ? <CheckCircle2 size={18} /> : <XCircle size={18} />}
          <span>{toast.message}</span>
        </div>
      )}

      {/* ── Page Header ───────────────────────────────────────────────────── */}
      <div
        style={{
          background: 'linear-gradient(135deg, var(--emerald-800) 0%, var(--emerald-950) 100%)',
          borderRadius: 'var(--radius-xl)',
          padding: '28px 32px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          boxShadow: 'var(--shadow-emerald)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '52px',
              height: '52px',
              borderRadius: 'var(--radius-md)',
              background: 'linear-gradient(135deg, var(--gold-400) 0%, var(--gold-600) 100%)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-gold)',
            }}
          >
            <Shield size={28} color="#064E3B" />
          </div>
          <div>
            <h1 style={{ fontSize: '1.5rem', fontWeight: 800, color: '#ffffff', marginBottom: '4px' }}>
              Manajemen Akun & Hak Akses
            </h1>
            <p style={{ color: 'var(--emerald-300)', fontSize: '0.88rem' }}>
              Kontrol pengguna sistem, verifikasi pendaftaran baru, dan kelola Role-Based Access Control (RBAC)
            </p>
          </div>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
          <button
            onClick={() => {
              setAdminFormFeedback(null);
              setShowAddAdminModal(true);
            }}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              background: 'linear-gradient(135deg, var(--gold-400), var(--gold-600))',
              color: '#064E3B',
              fontWeight: 800,
              fontSize: '0.88rem',
              border: 'none',
              borderRadius: 'var(--radius-md)',
              padding: '11px 20px',
              cursor: 'pointer',
              boxShadow: 'var(--shadow-gold)',
            }}
          >
            <UserPlus size={18} />
            <span>Tambah Admin Baru</span>
          </button>
          {pendingUsers.length > 0 && (
            <div
              style={{
                background: 'rgba(251, 191, 36, 0.15)',
                border: '1px solid rgba(251, 191, 36, 0.35)',
                borderRadius: 'var(--radius-md)',
                padding: '10px 18px',
                display: 'flex',
                alignItems: 'center',
                gap: '10px',
              }}
            >
              <AlertTriangle size={18} color="var(--gold-400)" />
              <div>
                <div style={{ fontSize: '0.90rem', fontWeight: 700, color: 'var(--gold-300)' }}>
                  {pendingUsers.length} Akun Menunggu
                </div>
                <div style={{ fontSize: '0.72rem', color: 'rgba(255,255,255,0.6)' }}>Perlu persetujuan admin</div>
              </div>
            </div>
          )}
        </div>
      </div>

      {/* ── Stat Cards ────────────────────────────────────────────────────── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))', gap: '16px' }}>
        {statCards.map((s) => {
          const Icon = s.icon;
          return (
            <div key={s.label} className="card" style={{ padding: '20px', background: s.bg, border: 'none' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
                <span style={{ fontSize: '0.75rem', fontWeight: 700, color: s.color, textTransform: 'uppercase', letterSpacing: '0.04em' }}>{s.label}</span>
                <Icon size={18} color={s.color} />
              </div>
              <div style={{ fontSize: '2rem', fontWeight: 900, color: s.color }}>{s.nilai}</div>
            </div>
          );
        })}
      </div>

      {/* ── Pending Approvals Banner ───────────────────────────────────────── */}
      {pendingUsers.length > 0 && (
        <div
          className="card"
          style={{
            overflow: 'hidden',
            border: '1.5px solid rgba(251, 191, 36, 0.4)',
            background: 'linear-gradient(135deg, #fffbeb 0%, #fef3c7 100%)',
          }}
        >
          <div
            style={{
              padding: '14px 24px',
              background: 'linear-gradient(90deg, rgba(217, 119, 6, 0.12) 0%, transparent 100%)',
              borderBottom: '1px solid rgba(251, 191, 36, 0.3)',
              display: 'flex',
              alignItems: 'center',
              gap: '10px',
            }}
          >
            <Clock size={18} color="#b45309" />
            <span style={{ fontWeight: 700, color: '#92400e', fontSize: '0.92rem' }}>
              Antrian Verifikasi Akun Baru ({pendingUsers.length})
            </span>
          </div>
          <div style={{ display: 'flex', flexDirection: 'column' }}>
            {pendingUsers.map((u, idx) => {
              const roleCfg = ROLE_CONFIG[u.role] || ROLE_CONFIG.santri;
              const RoleIcon = roleCfg.icon;
              return (
                <div
                  key={u.id}
                  style={{
                    padding: '14px 24px',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    borderBottom: idx < pendingUsers.length - 1 ? '1px solid rgba(251,191,36,0.2)' : 'none',
                    gap: '16px',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                    <div
                      style={{
                        width: '38px',
                        height: '38px',
                        borderRadius: '50%',
                        background: roleCfg.bg,
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <RoleIcon size={18} color={roleCfg.color} />
                    </div>
                    <div>
                      <div style={{ fontWeight: 700, fontSize: '0.94rem', color: '#78350f', display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span>{u.nama_lengkap || u.username}</span>
                        {u.identitas_id && (
                          <span style={{ fontSize: '0.72rem', background: '#fde68a', color: '#92400e', padding: '1px 6px', borderRadius: '4px', fontWeight: 600 }}>
                            ID/NIS/NIP: {u.identitas_id}
                          </span>
                        )}
                        <span style={{ fontSize: '0.72rem', background: ROLE_CONFIG[u.role]?.bg || '#f1f5f9', color: ROLE_CONFIG[u.role]?.color || '#475569', padding: '1px 6px', borderRadius: '4px', fontWeight: 700, textTransform: 'uppercase' }}>
                          {ROLE_CONFIG[u.role]?.label || u.role}
                        </span>
                      </div>
                      <div style={{ fontSize: '0.80rem', color: '#92400e', marginTop: '2px', display: 'flex', flexWrap: 'wrap', gap: '10px' }}>
                        <span>✉️ {u.email}</span>
                        {u.no_telepon && <span>📱 HP: {u.no_telepon}</span>}
                        {u.nomor_hp_wali && <span>👨‍👩‍👧 HP Wali: {u.nomor_hp_wali}</span>}
                        {u.tanggal_lahir && <span>🎂 Lahir: {u.tanggal_lahir}</span>}
                        <span style={{ color: '#b45309' }}>⏱️ Daftar: {formatDate(u.created_at)}</span>
                      </div>
                    </div>
                  </div>
                  <div style={{ display: 'flex', gap: '8px', flexShrink: 0 }}>
                    <button
                      className="btn btn-sm"
                      onClick={() => handleReject(u.id)}
                      disabled={actionLoading === u.id}
                      style={{ background: '#fee2e2', color: '#991b1b', border: '1px solid #fca5a5', display: 'flex', alignItems: 'center', gap: '6px' }}
                    >
                      {actionLoading === u.id ? <Loader size={14} style={{ animation: 'spin 0.8s linear infinite' }} /> : <XCircle size={14} />}
                      Tolak
                    </button>
                    <button
                      className="btn btn-sm btn-primary"
                      onClick={() => handleApprove(u.id)}
                      disabled={actionLoading === u.id}
                      style={{ display: 'flex', alignItems: 'center', gap: '6px' }}
                    >
                      {actionLoading === u.id ? <Loader size={14} style={{ animation: 'spin 0.8s linear infinite' }} /> : <CheckCircle size={14} />}
                      Setujui
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      )}

      {/* ── Filter Bar ───────────────────────────────────────────────────── */}
      <div className="card" style={{ padding: '16px 20px', display: 'flex', alignItems: 'center', gap: '12px', flexWrap: 'wrap' }}>
        <Filter size={16} color="var(--emerald-700)" />
        <div style={{ position: 'relative', flex: '1 1 220px', maxWidth: '300px' }}>
          <Search size={14} style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            className="form-input"
            placeholder="Cari nama, username, email..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            style={{ paddingLeft: '32px', padding: '8px 12px 8px 32px', fontSize: '0.84rem' }}
          />
        </div>
        <select className="form-select" value={filterRole} onChange={(e) => setFilterRole(e.target.value)} style={{ width: 'auto', padding: '8px 12px', fontSize: '0.84rem' }}>
          <option value="semua">Semua Role</option>
          <option value="admin">Admin</option>
          <option value="guru">Guru</option>
          <option value="wali">Wali</option>
          <option value="santri">Santri</option>
        </select>
        <select className="form-select" value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)} style={{ width: 'auto', padding: '8px 12px', fontSize: '0.84rem' }}>
          <option value="semua">Semua Status</option>
          <option value="active">Aktif</option>
          <option value="pending">Pending</option>
          <option value="suspended">Nonaktif</option>
        </select>
        <span style={{ marginLeft: 'auto', fontSize: '0.82rem', color: 'var(--text-muted)' }}>{filteredUsers.length} pengguna</span>
      </div>

      {/* ── User Table ───────────────────────────────────────────────────── */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div style={{ padding: '16px 24px', borderBottom: '1px solid var(--border-subtle)', display: 'flex', alignItems: 'center', gap: '10px' }}>
          <Users size={18} color="var(--emerald-700)" />
          <h2 style={{ fontSize: '1rem', fontWeight: 700, color: 'var(--text-main)' }}>Daftar Pengguna Sistem</h2>
        </div>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th>Pengguna</th>
                <th>Role</th>
                <th>Status</th>
                <th>Login Terakhir</th>
                <th>Bergabung</th>
                <th style={{ textAlign: 'center' }}>Aksi</th>
              </tr>
            </thead>
            <tbody>
              {isLoadingData ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-muted)' }}>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
                      <Loader size={18} style={{ animation: 'spin 0.8s linear infinite' }} />
                      <span>Memuat data pengguna sistem...</span>
                    </div>
                  </td>
                </tr>
              ) : filteredUsers.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-muted)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                filteredUsers.map((u) => {
                const roleCfg = ROLE_CONFIG[u.role] || ROLE_CONFIG.santri;
                const statusCfg = STATUS_CONFIG[u.status] || STATUS_CONFIG.active;
                const RoleIcon = roleCfg.icon;
                const StatusIcon = statusCfg.icon;
                const isSelf = currentUser?.id !== undefined && String(u.id) === String(currentUser.id);
                return (
                  <tr key={u.id}>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                        <div
                          style={{
                            width: '38px',
                            height: '38px',
                            borderRadius: '50%',
                            background: `linear-gradient(135deg, var(--emerald-500) 0%, var(--emerald-700) 100%)`,
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            fontWeight: 700,
                            color: '#fff',
                            fontSize: '0.9rem',
                            flexShrink: 0,
                          }}
                        >
                          {(u.nama_lengkap || u.username).charAt(0).toUpperCase()}
                        </div>
                        <div>
                          <div style={{ fontWeight: 700, fontSize: '0.90rem', color: 'var(--text-main)' }}>{u.nama_lengkap || u.username}</div>
                          <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>@{u.username} · {u.email}</div>
                        </div>
                      </div>
                    </td>
                    <td>
                      <span
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '5px',
                          padding: '3px 10px',
                          borderRadius: 'var(--radius-full)',
                          background: roleCfg.bg,
                          color: roleCfg.color,
                          fontSize: '0.76rem',
                          fontWeight: 700,
                        }}
                      >
                        <RoleIcon size={12} />
                        {roleCfg.label}
                      </span>
                    </td>
                    <td>
                      <span
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '5px',
                          padding: '3px 10px',
                          borderRadius: 'var(--radius-full)',
                          background: statusCfg.bg,
                          color: statusCfg.color,
                          fontSize: '0.76rem',
                          fontWeight: 700,
                        }}
                      >
                        <StatusIcon size={12} />
                        {statusCfg.label}
                      </span>
                    </td>
                    <td style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                      {formatDate(u.last_login)}
                    </td>
                    <td style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                      {new Date(u.created_at).toLocaleDateString('id-ID', { day: '2-digit', month: 'short', year: 'numeric' })}
                    </td>
                    <td>
                      <div style={{ display: 'flex', justifyContent: 'center', gap: '6px' }}>
                        <button
                          className="btn btn-sm btn-outline"
                          onClick={() => { setSelectedUser(u); setShowModal(true); }}
                          title="Detail"
                          style={{ padding: '5px 8px' }}
                        >
                          <Eye size={14} />
                        </button>
                        {u.status === 'pending' && (
                          <>
                            <button
                              className="btn btn-sm"
                              onClick={() => handleApprove(u.id)}
                              disabled={actionLoading === u.id}
                              title="Setujui"
                              style={{ padding: '5px 8px', background: '#d1fae5', color: '#065f46', border: '1px solid #a7f3d0' }}
                            >
                              {actionLoading === u.id ? <Loader size={14} style={{ animation: 'spin 0.8s linear infinite' }} /> : <CheckCircle size={14} />}
                            </button>
                            <button
                              className="btn btn-sm btn-danger"
                              onClick={() => handleReject(u.id)}
                              disabled={actionLoading === u.id}
                              title="Tolak"
                              style={{ padding: '5px 8px' }}
                            >
                              <XCircle size={14} />
                            </button>
                          </>
                        )}
                        {u.status !== 'pending' && (
                          <button
                            className="btn btn-sm"
                            onClick={() => handleToggleSuspend(u)}
                            disabled={actionLoading === u.id}
                            title={u.status === 'active' ? 'Nonaktifkan' : 'Aktifkan'}
                            style={{
                              padding: '5px 8px',
                              background: u.status === 'active' ? '#fee2e2' : '#d1fae5',
                              color: u.status === 'active' ? '#991b1b' : '#065f46',
                              border: `1px solid ${u.status === 'active' ? '#fca5a5' : '#a7f3d0'}`,
                            }}
                          >
                            {actionLoading === u.id ? (
                              <Loader size={14} style={{ animation: 'spin 0.8s linear infinite' }} />
                            ) : u.status === 'active' ? (
                              <Lock size={14} />
                            ) : (
                              <Unlock size={14} />
                            )}
                          </button>
                        )}
                        {!isSelf && (
                          <button
                            className="btn btn-sm btn-secondary"
                            onClick={() => setDeleteTarget(u)}
                            disabled={actionLoading === u.id || isDeleting}
                            title={u.role === 'guru' ? 'Hapus Guru' : 'Hapus Pengguna'}
                            style={{
                              padding: '5px 8px',
                              color: '#dc2626',
                              borderColor: '#fecaca',
                              background: '#fff5f5',
                            }}
                          >
                            <Trash2 size={14} />
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                );
              }))}
            </tbody>
          </table>
        </div>
      </div>

      {/* ── RBAC Info Card ─────────────────────────────────────────────── */}
      <div className="card" style={{ padding: '24px', overflow: 'hidden' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '20px' }}>
          <Key size={20} color="var(--emerald-700)" />
          <h2 style={{ fontSize: '1rem', fontWeight: 700, color: 'var(--text-main)' }}>Matriks Hak Akses RBAC</h2>
          <span className="badge badge-emerald" style={{ fontSize: '0.70rem' }}>Read Only</span>
        </div>
        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '0.82rem' }}>
            <thead>
              <tr>
                <th style={{ padding: '10px 14px', textAlign: 'left', background: 'var(--emerald-900)', color: '#fff', borderRadius: 'var(--radius-sm) 0 0 0' }}>Fitur / Modul</th>
                {(['Admin', 'Guru', 'Wali', 'Santri'] as const).map((r) => (
                  <th key={r} style={{ padding: '10px 14px', textAlign: 'center', background: 'var(--emerald-900)', color: '#fff' }}>{r}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {[
                { modul: 'Dashboard Statistik', admin: '✅', guru: '✅', wali: '⬜', santri: '⬜' },
                { modul: 'Data Master (Santri, Guru)', admin: '✅', guru: '👁️ View', wali: '⬜', santri: '⬜' },
                { modul: 'Monitoring Presensi', admin: '✅', guru: '✅', wali: '👁️ Anak', santri: '👁️ Diri' },
                { modul: 'Face Enrollment', admin: '✅', guru: '⬜', wali: '⬜', santri: '⬜' },
                { modul: 'Konfigurasi Kamera', admin: '✅', guru: '⬜', wali: '⬜', santri: '⬜' },
                { modul: 'Laporan & Ekspor', admin: '✅', guru: '✅', wali: '👁️ Anak', santri: '⬜' },
                { modul: 'Notifikasi Broadcast', admin: '✅', guru: '⬜', wali: '👁️ Terima', santri: '⬜' },
                { modul: 'Manajemen Akun', admin: '✅', guru: '⬜', wali: '⬜', santri: '⬜' },
                { modul: 'Audit Log', admin: '✅', guru: '⬜', wali: '⬜', santri: '⬜' },
                { modul: 'Pengaturan Sistem', admin: '✅', guru: '⬜', wali: '⬜', santri: '⬜' },
              ].map((row, idx) => (
                <tr key={row.modul} style={{ background: idx % 2 === 0 ? '#f8fafc' : '#ffffff' }}>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: 'var(--text-main)', borderBottom: '1px solid var(--border-subtle)' }}>{row.modul}</td>
                  {[row.admin, row.guru, row.wali, row.santri].map((val, i) => (
                    <td key={i} style={{ padding: '10px 14px', textAlign: 'center', borderBottom: '1px solid var(--border-subtle)', color: val === '⬜' ? 'var(--text-muted)' : 'var(--text-main)' }}>{val}</td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* ── Detail Modal ─────────────────────────────────────────────────── */}
      {showModal && selectedUser && (
        <div className="modal-overlay" onClick={() => setShowModal(false)}>
          <div className="modal-container" style={{ maxWidth: '520px' }} onClick={(e) => e.stopPropagation()}>
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                <Shield size={20} color="var(--gold-300)" />
                <div>
                  <div style={{ fontWeight: 700, fontSize: '1rem' }}>Detail Akun Pengguna</div>
                  <div style={{ fontSize: '0.78rem', color: 'rgba(255,255,255,0.6)' }}>@{selectedUser.username}</div>
                </div>
              </div>
              <button
                onClick={() => setShowModal(false)}
                style={{ background: 'rgba(255,255,255,0.12)', border: 'none', borderRadius: 'var(--radius-sm)', width: '32px', height: '32px', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#fff', cursor: 'pointer' }}
              >
                <X size={18} />
              </button>
            </div>
            <div className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '16px', padding: '16px', background: 'var(--emerald-50)', borderRadius: 'var(--radius-md)' }}>
                <div
                  style={{
                    width: '56px',
                    height: '56px',
                    borderRadius: '50%',
                    background: 'linear-gradient(135deg, var(--emerald-500), var(--emerald-800))',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    fontWeight: 800,
                    color: '#fff',
                    fontSize: '1.3rem',
                    border: '3px solid var(--gold-400)',
                  }}
                >
                  {(selectedUser.nama_lengkap || selectedUser.username).charAt(0).toUpperCase()}
                </div>
                <div>
                  <div style={{ fontWeight: 800, fontSize: '1.05rem', color: 'var(--text-main)' }}>{selectedUser.nama_lengkap || selectedUser.username}</div>
                  <div style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>{selectedUser.email}</div>
                  <div style={{ display: 'flex', gap: '6px', marginTop: '6px' }}>
                    <span style={{ padding: '2px 8px', borderRadius: 'var(--radius-full)', background: (ROLE_CONFIG[selectedUser.role] || ROLE_CONFIG.santri).bg, color: (ROLE_CONFIG[selectedUser.role] || ROLE_CONFIG.santri).color, fontSize: '0.72rem', fontWeight: 700 }}>
                      {(ROLE_CONFIG[selectedUser.role] || ROLE_CONFIG.santri).label}
                    </span>
                    <span style={{ padding: '2px 8px', borderRadius: 'var(--radius-full)', background: (STATUS_CONFIG[selectedUser.status] || STATUS_CONFIG.active).bg, color: (STATUS_CONFIG[selectedUser.status] || STATUS_CONFIG.active).color, fontSize: '0.72rem', fontWeight: 700 }}>
                      {(STATUS_CONFIG[selectedUser.status] || STATUS_CONFIG.active).label}
                    </span>
                  </div>
                </div>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                {[
                  { label: 'Username', value: selectedUser.username },
                  { label: 'No. HP', value: selectedUser.phone || '—' },
                  { label: 'Login Terakhir', value: formatDate(selectedUser.last_login) },
                  { label: 'Bergabung', value: formatDate(selectedUser.created_at) },
                ].map((row) => (
                  <div key={row.label}>
                    <div style={{ fontSize: '0.72rem', fontWeight: 700, color: 'var(--text-muted)', textTransform: 'uppercase', marginBottom: '4px' }}>{row.label}</div>
                    <div style={{ fontSize: '0.88rem', fontWeight: 600, color: 'var(--text-main)' }}>{row.value}</div>
                  </div>
                ))}
              </div>
            </div>
            <div className="modal-footer">
              <button className="btn btn-secondary btn-sm" onClick={() => setShowModal(false)}>Tutup</button>
              <button
                className="btn btn-sm"
                onClick={() => handleToggleSuspend(selectedUser)}
                style={{
                  background: selectedUser.status === 'active' ? '#fee2e2' : '#d1fae5',
                  color: selectedUser.status === 'active' ? '#991b1b' : '#065f46',
                  border: `1px solid ${selectedUser.status === 'active' ? '#fca5a5' : '#a7f3d0'}`,
                  display: 'flex', alignItems: 'center', gap: '6px',
                }}
              >
                {selectedUser.status === 'active' ? <Lock size={14} /> : <Unlock size={14} />}
                {selectedUser.status === 'active' ? 'Nonaktifkan' : 'Aktifkan Kembali'}
              </button>
              {(currentUser?.id === undefined || String(selectedUser.id) !== String(currentUser.id)) && (
                <button
                  className="btn btn-sm btn-danger"
                  onClick={() => setDeleteTarget(selectedUser)}
                  style={{ display: 'flex', alignItems: 'center', gap: '6px' }}
                >
                  <Trash2 size={14} />
                  Hapus Akun
                </button>
              )}
            </div>
          </div>
        </div>
      )}

      {/* ── Modal Konfirmasi Hapus Pengguna / Guru ─────────────────────────── */}
      {deleteTarget && (
        <div className="modal-overlay" onClick={() => !isDeleting && setDeleteTarget(null)}>
          <div className="modal-container" style={{ maxWidth: '440px' }} onClick={(e) => e.stopPropagation()}>
            <div className="modal-body" style={{ textAlign: 'center', padding: '32px 24px' }}>
              <div
                style={{
                  width: '56px',
                  height: '56px',
                  borderRadius: '50%',
                  backgroundColor: '#fee2e2',
                  color: '#dc2626',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  margin: '0 auto 16px',
                }}
              >
                <AlertTriangle size={28} />
              </div>
              <h4 style={{ fontSize: '1.20rem', fontWeight: 800, color: 'var(--text-main)', marginBottom: '8px' }}>
                {deleteTarget.role === 'guru' ? 'Hapus Data Guru?' : 'Hapus Akun Pengguna?'}
              </h4>
              <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', lineHeight: 1.5, marginBottom: '20px' }}>
                Apakah Anda yakin ingin menghapus {deleteTarget.role === 'guru' ? 'guru' : 'pengguna'}{' '}
                <strong>{deleteTarget.nama_lengkap || deleteTarget.username}</strong>?{' '}
                {deleteTarget.role === 'guru'
                  ? 'Profil guru, jadwal mengajar, dan riwayat absensi terkait akan ikut dihapus permanen.'
                  : 'Seluruh data profil dan riwayat terkait akun ini akan ikut dihapus permanen.'}
              </p>
              <div style={{ display: 'flex', gap: '12px', justifyContent: 'center' }}>
                <button
                  type="button"
                  onClick={() => setDeleteTarget(null)}
                  disabled={isDeleting}
                  className="btn btn-secondary"
                  style={{ flex: 1 }}
                >
                  Batal
                </button>
                <button
                  type="button"
                  onClick={handleConfirmDelete}
                  disabled={isDeleting}
                  className="btn btn-danger"
                  style={{ flex: 1 }}
                >
                  {isDeleting ? 'Menghapus...' : 'Ya, Hapus'}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ── Modal Tambah Admin Baru ────────────────────────────────────────── */}
      {showAddAdminModal && (
        <div className="modal-overlay" onClick={() => !isSubmittingAdmin && setShowAddAdminModal(false)}>
          <div
            className="modal-container"
            onClick={(e) => e.stopPropagation()}
            style={{ maxWidth: '480px', borderRadius: 'var(--radius-lg)' }}
          >
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <div
                  style={{
                    width: '36px',
                    height: '36px',
                    borderRadius: '8px',
                    background: 'linear-gradient(135deg, var(--gold-400), var(--gold-600))',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <Crown size={20} color="#064E3B" />
                </div>
                <div>
                  <h3 style={{ margin: 0, fontSize: '1.15rem', fontWeight: 800 }}>Tambah Admin Baru</h3>
                  <p style={{ margin: 0, fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                    Admin baru akan memiliki akses penuh terhadap operasional sistem
                  </p>
                </div>
              </div>
              <button
                className="btn-close"
                onClick={() => setShowAddAdminModal(false)}
                disabled={isSubmittingAdmin}
                style={{ background: 'none', border: 'none', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleCreateAdmin}>
              <div className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '16px', padding: '20px' }}>
                {adminFormFeedback && (
                  <div
                    style={{
                      padding: '10px 14px',
                      borderRadius: '8px',
                      backgroundColor: adminFormFeedback.type === 'success' ? '#d1fae5' : '#fee2e2',
                      color: adminFormFeedback.type === 'success' ? '#065f46' : '#991b1b',
                      fontSize: '0.85rem',
                      fontWeight: 600,
                      display: 'flex',
                      alignItems: 'center',
                      gap: '8px',
                    }}
                  >
                    {adminFormFeedback.type === 'success' ? <CheckCircle size={16} /> : <AlertTriangle size={16} />}
                    <span>{adminFormFeedback.message}</span>
                  </div>
                )}

                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px', color: 'var(--text-main)' }}>
                    Nama Lengkap Admin <span style={{ color: '#dc2626' }}>*</span>
                  </label>
                  <input
                    type="text"
                    className="form-control"
                    placeholder="Contoh: Ustadz Ahmad Fauzi"
                    value={adminForm.nama_lengkap}
                    onChange={(e) => setAdminForm({ ...adminForm, nama_lengkap: e.target.value })}
                    required
                    style={{ width: '100%', padding: '10px 14px', borderRadius: '8px', border: '1px solid var(--border)' }}
                  />
                </div>

                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px', color: 'var(--text-main)' }}>
                    Username Login <span style={{ color: '#dc2626' }}>*</span>
                  </label>
                  <input
                    type="text"
                    className="form-control"
                    placeholder="Contoh: admin_fauzi"
                    value={adminForm.username}
                    onChange={(e) => setAdminForm({ ...adminForm, username: e.target.value })}
                    required
                    style={{ width: '100%', padding: '10px 14px', borderRadius: '8px', border: '1px solid var(--border)' }}
                  />
                </div>

                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px', color: 'var(--text-main)' }}>
                    Email / Gmail <span style={{ color: '#dc2626' }}>*</span>
                  </label>
                  <input
                    type="email"
                    className="form-control"
                    placeholder="Contoh: ahmad.fauzi@gmail.com"
                    value={adminForm.email}
                    onChange={(e) => setAdminForm({ ...adminForm, email: e.target.value })}
                    required
                    style={{ width: '100%', padding: '10px 14px', borderRadius: '8px', border: '1px solid var(--border)' }}
                  />
                </div>

                <div>
                  <label style={{ display: 'block', fontSize: '0.82rem', fontWeight: 700, marginBottom: '6px', color: 'var(--text-main)' }}>
                    Kata Sandi (Password) <span style={{ color: '#dc2626' }}>*</span>
                  </label>
                  <input
                    type="password"
                    className="form-control"
                    placeholder="Minimal 6 karakter"
                    value={adminForm.password}
                    onChange={(e) => setAdminForm({ ...adminForm, password: e.target.value })}
                    required
                    minLength={6}
                    style={{ width: '100%', padding: '10px 14px', borderRadius: '8px', border: '1px solid var(--border)' }}
                  />
                </div>
              </div>

              <div className="modal-footer" style={{ padding: '16px 20px', borderTop: '1px solid var(--border-subtle)', display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  onClick={() => setShowAddAdminModal(false)}
                  disabled={isSubmittingAdmin}
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="btn btn-primary btn-sm"
                  disabled={isSubmittingAdmin}
                  style={{
                    background: 'var(--emerald-800)',
                    color: '#fff',
                    fontWeight: 700,
                    display: 'flex',
                    alignItems: 'center',
                    gap: '6px',
                  }}
                >
                  {isSubmittingAdmin ? <Loader size={16} style={{ animation: 'spin 0.8s linear infinite' }} /> : <Plus size={16} />}
                  <span>{isSubmittingAdmin ? 'Menyimpan...' : 'Simpan Admin Baru'}</span>
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

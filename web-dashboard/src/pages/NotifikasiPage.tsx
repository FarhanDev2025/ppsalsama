import React, { useState, useEffect } from 'react';
import { api } from '../services/api';
import {
  Bell,
  BellRing,
  Send,
  Filter,
  CheckCheck,
  Search,
  Users,
  AlertTriangle,
  Info,
  CheckCircle,
  XCircle,
  Clock,
  Megaphone,
  Radio,
  Eye,
  X,
  Smartphone,
  Globe,
  Loader,
  Trash2,
} from 'lucide-react';

// ─── Types ────────────────────────────────────────────────────────────────────
interface NotifikasiItem {
  id: string;
  judul: string;
  pesan: string;
  tipe: 'info' | 'peringatan' | 'sukses' | 'error';
  channel: 'web' | 'whatsapp' | 'broadcast';
  penerima_nama?: string;
  penerima_tipe: 'wali' | 'guru' | 'semua';
  santri_nama?: string;
  dibaca: boolean;
  created_at: string;
  status_kirim?: 'terkirim' | 'gagal' | 'pending';
}

interface StatKartu {
  label: string;
  nilai: number;
  icon: React.ElementType;
  warna: string;
  bg: string;
}

// ─── Helpers ──────────────────────────────────────────────────────────────────
const formatRelativeTime = (dateStr?: string | null): string => {
  if (!dateStr) return 'Baru saja';
  try {
    const now = new Date();
    const date = new Date(dateStr);
    if (isNaN(date.getTime())) return 'Baru saja';
    const diffMs = now.getTime() - date.getTime();
    if (diffMs < 0) return 'Baru saja';
    const diffMin = Math.floor(diffMs / 60000);
    if (diffMin < 1) return 'Baru saja';
    if (diffMin < 60) return `${diffMin} menit lalu`;
    const diffHour = Math.floor(diffMin / 60);
    if (diffHour < 24) return `${diffHour} jam lalu`;
    const diffDay = Math.floor(diffHour / 24);
    return `${diffDay} hari lalu`;
  } catch {
    return 'Baru saja';
  }
};

const TIPE_CONFIG: Record<NotifikasiItem['tipe'], { label: string; color: string; bg: string; icon: React.ElementType }> = {
  info:       { label: 'Info',      color: '#1d4ed8', bg: '#dbeafe', icon: Info },
  peringatan: { label: 'Peringatan',color: '#b45309', bg: '#fef3c7', icon: AlertTriangle },
  sukses:     { label: 'Sukses',    color: '#065f46', bg: '#d1fae5', icon: CheckCircle },
  error:      { label: 'Error',     color: '#991b1b', bg: '#fee2e2', icon: XCircle },
};

const CHANNEL_CONFIG: Record<string, { label: string; color: string; icon: React.ElementType }> = {
  web:       { label: 'Web Push',  color: '#2563eb', icon: Globe },
  whatsapp:  { label: 'WhatsApp',  color: '#16a34a', icon: Smartphone },
  broadcast: { label: 'Broadcast', color: '#7c3aed', icon: Radio },
};

// ─── Component ────────────────────────────────────────────────────────────────
export const NotifikasiPage: React.FC = () => {
  const [notifikasi, setNotifikasi] = useState<NotifikasiItem[]>([]);
  const [filterChannel, setFilterChannel] = useState<string>('semua');
  const [filterTipe, setFilterTipe] = useState<string>('semua');
  const [filterDibaca, setFilterDibaca] = useState<string>('semua');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedNotif, setSelectedNotif] = useState<NotifikasiItem | null>(null);
  const [showBroadcastModal, setShowBroadcastModal] = useState(false);

  const fetchNotifikasi = () => {
    api.get<any>('/notifikasi/')
      .then((res) => {
        const raw = res?.data || res?.items || (Array.isArray(res) ? res : []);
        if (Array.isArray(raw)) {
          const mapped: NotifikasiItem[] = raw
            .filter(Boolean)
            .map((n: any) => {
              const dataObj = (typeof n.data_json === 'object' && n.data_json !== null) ? n.data_json : {};
              const ch = dataObj.channel || (dataObj.broadcast ? 'broadcast' : 'web');
              const targetRole = dataObj.target_role || 'semua';
              const rawTipe = (n.tipe || '').toString().toLowerCase();
              const safeTipe = ['info', 'peringatan', 'sukses', 'error'].includes(rawTipe) ? rawTipe : 'info';
              return {
                id: String(n.id || Math.random()),
                judul: n.judul || 'Pengumuman Pesantren',
                pesan: n.pesan || '',
                tipe: safeTipe as NotifikasiItem['tipe'],
                channel: (['web', 'whatsapp', 'broadcast'].includes(ch) ? ch : 'web') as NotifikasiItem['channel'],
                penerima_nama: targetRole === 'semua' ? 'Semua Pengguna' : targetRole === 'wali' ? 'Wali Santri' : targetRole === 'guru' ? 'Dewan Guru' : 'Santri',
                penerima_tipe: targetRole as any,
                dibaca: Boolean(n.is_read),
                created_at: n.created_at || new Date().toISOString(),
                status_kirim: 'terkirim',
              };
            });
          setNotifikasi(mapped);
        } else {
          setNotifikasi([]);
        }
      })
      .catch(() => {
        setNotifikasi([]);
      });
  };

  useEffect(() => {
    fetchNotifikasi();
  }, []);

  // Broadcast form
  const [broadcastForm, setBroadcastForm] = useState({
    judul: '',
    pesan: '',
    tipe: 'info' as NotifikasiItem['tipe'],
    channel: 'broadcast' as 'web' | 'whatsapp' | 'broadcast',
    penerima_tipe: 'semua' as 'wali' | 'guru' | 'semua',
  });
  const [isLoading, setIsLoading] = useState(false);

  // ── Stats ──────────────────────────────────────────────────────────────────
  const statsKartu: StatKartu[] = [
    {
      label: 'Total Notifikasi',
      nilai: notifikasi.length,
      icon: Bell,
      warna: '#0d5c3a',
      bg: 'linear-gradient(135deg, #ecfdf5 0%, #d1fae5 100%)',
    },
    {
      label: 'Belum Dibaca',
      nilai: notifikasi.filter((n) => !n.dibaca).length,
      icon: BellRing,
      warna: '#b45309',
      bg: 'linear-gradient(135deg, #fffbeb 0%, #fef3c7 100%)',
    },
    {
      label: 'Terkirim Sukses',
      nilai: notifikasi.filter((n) => n.status_kirim === 'terkirim').length,
      icon: CheckCheck,
      warna: '#065f46',
      bg: 'linear-gradient(135deg, #d1fae5 0%, #a7f3d0 100%)',
    },
    {
      label: 'Gagal Kirim',
      nilai: notifikasi.filter((n) => n.status_kirim === 'gagal').length,
      icon: XCircle,
      warna: '#991b1b',
      bg: 'linear-gradient(135deg, #fef2f2 0%, #fee2e2 100%)',
    },
  ];

  // ── Filter ─────────────────────────────────────────────────────────────────
  const filteredNotif = (notifikasi || []).filter((n) => {
    if (!n) return false;
    if (filterChannel !== 'semua' && n.channel !== filterChannel) return false;
    if (filterTipe !== 'semua' && n.tipe !== filterTipe) return false;
    if (filterDibaca === 'belum' && n.dibaca) return false;
    if (filterDibaca === 'sudah' && !n.dibaca) return false;
    if (searchQuery) {
      const q = searchQuery.toLowerCase();
      return (
        (n.judul || '').toLowerCase().includes(q) ||
        (n.pesan || '').toLowerCase().includes(q) ||
        (n.penerima_nama || '').toLowerCase().includes(q) ||
        (n.santri_nama || '').toLowerCase().includes(q)
      );
    }
    return true;
  });

  // ── Actions ────────────────────────────────────────────────────────────────
  const handleMarkRead = async (id: string) => {
    try {
      await api.put(`/notifikasi/${id}/read`);
      setNotifikasi((prev) => prev.map((n) => (n.id === id ? { ...n, dibaca: true } : n)));
    } catch {
      setNotifikasi((prev) => prev.map((n) => (n.id === id ? { ...n, dibaca: true } : n)));
    }
  };

  const handleMarkAllRead = async () => {
    try {
      await api.put('/notifikasi/read-all');
      setNotifikasi((prev) => prev.map((n) => ({ ...n, dibaca: true })));
    } catch {
      setNotifikasi((prev) => prev.map((n) => ({ ...n, dibaca: true })));
    }
  };

  const handleDeleteNotif = async (id: string, e: React.MouseEvent) => {
    e.stopPropagation();
    if (!window.confirm('Hapus notifikasi ini dari database?')) return;
    try {
      await api.delete(`/notifikasi/${id}`);
      setNotifikasi((prev) => prev.filter((n) => n.id !== id));
      if (selectedNotif?.id === id) setSelectedNotif(null);
    } catch (err: any) {
      alert('Gagal menghapus: ' + (err?.message || 'Server error'));
    }
  };

  const handleDeleteAll = async () => {
    if (!window.confirm(`Hapus SEMUA ${notifikasi.length} notifikasi dari database secara permanen?`)) return;
    try {
      await (api as any).delete('/notifikasi/');
      setNotifikasi([]);
      setSelectedNotif(null);
    } catch (err: any) {
      alert('Gagal menghapus semua: ' + (err?.message || 'Server error'));
    }
  };

  const handleSendBroadcast = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isLoading) return;
    if (!broadcastForm.judul.trim() || !broadcastForm.pesan.trim()) return;
    setIsLoading(true);
    try {
      await api.post('/notifikasi', {
        judul: broadcastForm.judul.trim(),
        pesan: broadcastForm.pesan.trim(),
        tipe: broadcastForm.tipe,
        channel: broadcastForm.channel,
        target_role: broadcastForm.penerima_tipe,
      });
      setShowBroadcastModal(false);
      setBroadcastForm({ judul: '', pesan: '', tipe: 'info', channel: 'broadcast', penerima_tipe: 'semua' });
      fetchNotifikasi();
    } catch (e: any) {
      console.error('Gagal broadcast pengumuman:', e);
      alert('Gagal mengirim pengumuman: ' + (e?.message || 'Server error'));
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* ── Page Header ─────────────────────────────────────────────────────── */}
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
            <Megaphone size={28} color="#064E3B" />
          </div>
          <div>
            <h1 style={{ fontSize: '1.5rem', fontWeight: 800, color: '#ffffff', marginBottom: '4px' }}>
              Pusat Notifikasi & Broadcast
            </h1>
            <p style={{ color: 'var(--emerald-300)', fontSize: '0.88rem' }}>
              Kirim pesan ke wali santri via WhatsApp & Web Push — Otomatis dari AI Presensi
            </p>
          </div>
        </div>
        <div style={{ display: 'flex', gap: '12px', flexWrap: 'wrap' }}>
          <button
            className="btn btn-secondary btn-sm"
            onClick={handleMarkAllRead}
            style={{ display: 'flex', alignItems: 'center', gap: '6px', background: 'rgba(255,255,255,0.12)', color: '#fff', border: '1px solid rgba(255,255,255,0.2)' }}
          >
            <CheckCheck size={16} /> Tandai Semua Dibaca
          </button>
          {notifikasi.length > 0 && (
            <button
              className="btn btn-secondary btn-sm"
              onClick={handleDeleteAll}
              style={{ display: 'flex', alignItems: 'center', gap: '6px', background: 'rgba(239,68,68,0.18)', color: '#fca5a5', border: '1px solid rgba(239,68,68,0.35)' }}
            >
              <Trash2 size={16} /> Hapus Semua
            </button>
          )}
          <button
            className="btn btn-gold"
            onClick={() => !isLoading && setShowBroadcastModal(true)}
            disabled={isLoading}
            style={{ display: 'flex', alignItems: 'center', gap: '6px' }}
          >
            <Send size={16} /> Kirim Broadcast
          </button>
        </div>
      </div>

      {/* ── Stats KPI ───────────────────────────────────────────────────────── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: '16px' }}>
        {statsKartu.map((s) => {
          const Icon = s.icon;
          return (
            <div
              key={s.label}
              className="card"
              style={{ padding: '20px', background: s.bg, border: 'none' }}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '12px' }}>
                <span style={{ fontSize: '0.78rem', fontWeight: 700, color: s.warna, textTransform: 'uppercase', letterSpacing: '0.05em' }}>
                  {s.label}
                </span>
                <Icon size={18} color={s.warna} />
              </div>
              <div style={{ fontSize: '2rem', fontWeight: 900, color: s.warna }}>
                {s.nilai}
              </div>
            </div>
          );
        })}
      </div>

      {/* ── Filter Bar ──────────────────────────────────────────────────────── */}
      <div
        className="card"
        style={{
          padding: '16px 20px',
          display: 'flex',
          alignItems: 'center',
          gap: '12px',
          flexWrap: 'wrap',
        }}
      >
        <Filter size={16} color="var(--emerald-700)" />

        {/* Search */}
        <div style={{ position: 'relative', flex: '1 1 200px', maxWidth: '280px' }}>
          <Search size={14} style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            className="form-input"
            placeholder="Cari notifikasi..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            style={{ paddingLeft: '32px', padding: '8px 12px 8px 32px', fontSize: '0.84rem' }}
          />
        </div>

        <select
          className="form-select"
          value={filterChannel}
          onChange={(e) => setFilterChannel(e.target.value)}
          style={{ width: 'auto', padding: '8px 12px', fontSize: '0.84rem' }}
        >
          <option value="semua">Semua Channel</option>
          <option value="whatsapp">WhatsApp</option>
          <option value="web">Web Push</option>
          <option value="broadcast">Broadcast</option>
        </select>

        <select
          className="form-select"
          value={filterTipe}
          onChange={(e) => setFilterTipe(e.target.value)}
          style={{ width: 'auto', padding: '8px 12px', fontSize: '0.84rem' }}
        >
          <option value="semua">Semua Tipe</option>
          <option value="info">Info</option>
          <option value="sukses">Sukses</option>
          <option value="peringatan">Peringatan</option>
          <option value="error">Error</option>
        </select>

        <select
          className="form-select"
          value={filterDibaca}
          onChange={(e) => setFilterDibaca(e.target.value)}
          style={{ width: 'auto', padding: '8px 12px', fontSize: '0.84rem' }}
        >
          <option value="semua">Semua Status Baca</option>
          <option value="belum">Belum Dibaca</option>
          <option value="sudah">Sudah Dibaca</option>
        </select>

        <span style={{ marginLeft: 'auto', fontSize: '0.82rem', color: 'var(--text-muted)' }}>
          {filteredNotif.length} notifikasi
        </span>
      </div>

      {/* ── Notification List ───────────────────────────────────────────────── */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div
          style={{
            padding: '16px 24px',
            borderBottom: '1px solid var(--border-subtle)',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
          }}
        >
          <Bell size={18} color="var(--emerald-700)" />
          <h2 style={{ fontSize: '1rem', fontWeight: 700, color: 'var(--text-main)' }}>
            Riwayat Notifikasi
          </h2>
          {notifikasi.filter((n) => !n.dibaca).length > 0 && (
            <span
              style={{
                background: '#ef4444',
                color: '#fff',
                fontSize: '0.70rem',
                fontWeight: 800,
                padding: '2px 8px',
                borderRadius: 'var(--radius-full)',
              }}
            >
              {notifikasi.filter((n) => !n.dibaca).length} baru
            </span>
          )}
        </div>

        {filteredNotif.length === 0 ? (
          <div style={{ padding: '48px', textAlign: 'center', color: 'var(--text-muted)' }}>
            <Bell size={40} style={{ marginBottom: '12px', opacity: 0.3 }} />
            <p>Tidak ada notifikasi ditemukan</p>
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column' }}>
            {filteredNotif.map((notif, idx) => {
              const safeTipe: NotifikasiItem['tipe'] = (['info', 'peringatan', 'sukses', 'error'].includes(notif.tipe) ? notif.tipe : 'info') as NotifikasiItem['tipe'];
              const safeChan = (['web', 'whatsapp', 'broadcast'].includes(notif.channel) ? notif.channel : 'web');
              const tipeConf = TIPE_CONFIG[safeTipe] || TIPE_CONFIG['info'];
              const chanConf = CHANNEL_CONFIG[safeChan] || CHANNEL_CONFIG['web'];
              const TipeIcon = tipeConf?.icon || Info;
              const ChanIcon = chanConf?.icon || Globe;

              return (
                <div
                  key={notif.id}
                  style={{
                    padding: '16px 24px',
                    borderBottom: idx < filteredNotif.length - 1 ? '1px solid var(--border-subtle)' : 'none',
                    backgroundColor: notif.dibaca ? 'transparent' : 'rgba(16, 185, 129, 0.04)',
                    display: 'flex',
                    gap: '16px',
                    alignItems: 'center',
                    transition: 'background var(--transition-fast)',
                    cursor: 'pointer',
                  }}
                  onClick={() => { setSelectedNotif(notif); handleMarkRead(notif.id); }}
                >
                  {/* Tipe Icon */}
                  <div
                    style={{
                      width: '40px',
                      height: '40px',
                      borderRadius: 'var(--radius-md)',
                      background: tipeConf.bg,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      flexShrink: 0,
                    }}
                  >
                    <TipeIcon size={20} color={tipeConf.color} />
                  </div>

                  {/* Content */}
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px', flexWrap: 'wrap' }}>
                      <span
                        style={{
                          fontWeight: notif.dibaca ? 600 : 800,
                          fontSize: '0.90rem',
                          color: 'var(--text-main)',
                        }}
                      >
                        {notif.judul}
                      </span>
                      {!notif.dibaca && (
                        <span
                          style={{
                            width: '8px',
                            height: '8px',
                            borderRadius: '50%',
                            background: '#10b981',
                            flexShrink: 0,
                          }}
                        />
                      )}
                    </div>

                    <p
                      style={{
                        fontSize: '0.82rem',
                        color: 'var(--text-secondary)',
                        marginBottom: '8px',
                        lineHeight: 1.5,
                        overflow: 'hidden',
                        display: '-webkit-box',
                        WebkitLineClamp: 2,
                        WebkitBoxOrient: 'vertical',
                      }}
                    >
                      {notif.pesan}
                    </p>

                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                      {/* Channel badge */}
                      <span
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px',
                          fontSize: '0.72rem',
                          fontWeight: 700,
                          padding: '2px 8px',
                          borderRadius: 'var(--radius-full)',
                          background: `${chanConf.color}18`,
                          color: chanConf.color,
                          border: `1px solid ${chanConf.color}30`,
                        }}
                      >
                        <ChanIcon size={11} />
                        {chanConf.label}
                      </span>

                      {/* Penerima */}
                      <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)', display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <Users size={12} />
                        {notif.penerima_nama}
                      </span>

                      {/* Status kirim */}
                      {notif.status_kirim && (
                        <span
                          style={{
                            fontSize: '0.72rem',
                            fontWeight: 700,
                            padding: '2px 7px',
                            borderRadius: 'var(--radius-full)',
                            background:
                              notif.status_kirim === 'terkirim'
                                ? '#d1fae5'
                                : notif.status_kirim === 'gagal'
                                ? '#fee2e2'
                                : '#fef3c7',
                            color:
                              notif.status_kirim === 'terkirim'
                                ? '#065f46'
                                : notif.status_kirim === 'gagal'
                                ? '#991b1b'
                                : '#b45309',
                          }}
                        >
                          {notif.status_kirim === 'terkirim' ? '✓ Terkirim' : notif.status_kirim === 'gagal' ? '✗ Gagal' : '⋯ Pending'}
                        </span>
                      )}

                      {/* Time */}
                      <span style={{ marginLeft: 'auto', fontSize: '0.75rem', color: 'var(--text-muted)', display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <Clock size={12} />
                        {formatRelativeTime(notif.created_at)}
                      </span>
                    </div>
                  </div>

                  {/* Action Buttons */}
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexShrink: 0 }}>
                    <button
                      onClick={(e) => { e.stopPropagation(); setSelectedNotif(notif); handleMarkRead(notif.id); }}
                      className="btn btn-secondary btn-sm"
                      style={{ padding: '6px 10px', fontSize: '0.75rem', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                      title="Lihat Detail"
                    >
                      <Eye size={14} />
                      <span>Detail</span>
                    </button>
                    <button
                      onClick={(e) => handleDeleteNotif(notif.id, e)}
                      style={{
                        backgroundColor: '#FEF2F2',
                        color: '#DC2626',
                        border: '1px solid #FECACA',
                        padding: '6px 10px',
                        borderRadius: 'var(--radius-sm)',
                        cursor: 'pointer',
                        fontSize: '0.75rem',
                        fontWeight: 700,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '4px',
                        transition: 'all 0.2s',
                      }}
                      title="Hapus Pengumuman / Notifikasi ini dari Database"
                    >
                      <Trash2 size={14} />
                      <span>Hapus</span>
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* ── Detail Modal ────────────────────────────────────────────────────── */}
      {selectedNotif && (
        <div className="modal-overlay" onClick={() => setSelectedNotif(null)}>
          <div className="modal-container" style={{ maxWidth: '560px' }} onClick={(e) => e.stopPropagation()}>
            <div className="modal-header">
              <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                {(() => {
                  const safeTipe = (selectedNotif.tipe && TIPE_CONFIG[selectedNotif.tipe]) ? selectedNotif.tipe : 'info';
                  const Icon = (TIPE_CONFIG[safeTipe] || TIPE_CONFIG['info']).icon;
                  return <Icon size={20} color="var(--gold-300)" />;
                })()}
                <span style={{ fontWeight: 700, fontSize: '1rem' }}>{selectedNotif.judul}</span>
              </div>
              <button
                onClick={() => setSelectedNotif(null)}
                style={{ background: 'rgba(255,255,255,0.12)', border: 'none', borderRadius: 'var(--radius-sm)', width: '32px', height: '32px', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#fff', cursor: 'pointer' }}
              >
                <X size={18} />
              </button>
            </div>
            <div className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              <p style={{ fontSize: '0.92rem', color: 'var(--text-main)', lineHeight: 1.7, background: 'var(--emerald-50)', padding: '16px', borderRadius: 'var(--radius-md)', border: '1px solid var(--border-emerald)' }}>
                {selectedNotif.pesan}
              </p>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                {[
                  { label: 'Channel', value: (CHANNEL_CONFIG[selectedNotif.channel] || CHANNEL_CONFIG['web']).label },
                  { label: 'Tipe', value: (TIPE_CONFIG[selectedNotif.tipe] || TIPE_CONFIG['info']).label },
                  { label: 'Penerima', value: selectedNotif.penerima_nama || '-' },
                  { label: 'Status Kirim', value: selectedNotif.status_kirim || '-' },
                  { label: 'Santri', value: selectedNotif.santri_nama || '-' },
                  { label: 'Waktu', value: (() => {
                    try {
                      return new Date(selectedNotif.created_at).toLocaleString('id-ID');
                    } catch {
                      return selectedNotif.created_at || '-';
                    }
                  })() },
                ].map((row) => (
                  <div key={row.label}>
                    <div style={{ fontSize: '0.72rem', fontWeight: 700, color: 'var(--text-muted)', textTransform: 'uppercase', marginBottom: '4px' }}>{row.label}</div>
                    <div style={{ fontSize: '0.88rem', fontWeight: 600, color: 'var(--text-main)' }}>{row.value}</div>
                  </div>
                ))}
              </div>
            </div>
            <div className="modal-footer">
              <button className="btn btn-secondary btn-sm" onClick={() => setSelectedNotif(null)}>Tutup</button>
            </div>
          </div>
        </div>
      )}

      {/* ── Broadcast Modal ─────────────────────────────────────────────────── */}
      {showBroadcastModal && (
        <div className="modal-overlay" onClick={() => !isLoading && setShowBroadcastModal(false)}>
          <div className="modal-container" style={{ maxWidth: '580px' }} onClick={(e) => e.stopPropagation()}>
            <form onSubmit={handleSendBroadcast}>
              <div className="modal-header">
                <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                  <Megaphone size={20} color="var(--gold-300)" />
                  <div>
                    <div style={{ fontWeight: 700, fontSize: '1rem' }}>Kirim Broadcast Baru</div>
                    <div style={{ fontSize: '0.78rem', color: 'rgba(255,255,255,0.65)' }}>Kirim pesan massal ke wali santri atau guru</div>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setShowBroadcastModal(false)}
                  disabled={isLoading}
                  style={{ background: 'rgba(255,255,255,0.12)', border: 'none', borderRadius: 'var(--radius-sm)', width: '32px', height: '32px', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#fff', cursor: 'pointer' }}
                >
                  <X size={18} />
                </button>
              </div>

              <div className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '0' }}>
                <div className="form-group">
                  <label className="form-label">Judul Notifikasi *</label>
                  <input
                    className="form-input"
                    placeholder="Contoh: Libur Nasional 17 Agustus"
                    value={broadcastForm.judul}
                    disabled={isLoading}
                    onChange={(e) => setBroadcastForm((p) => ({ ...p, judul: e.target.value }))}
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">Isi Pesan *</label>
                  <textarea
                    className="form-textarea"
                    placeholder="Tulis pesan lengkap di sini..."
                    rows={4}
                    value={broadcastForm.pesan}
                    disabled={isLoading}
                    onChange={(e) => setBroadcastForm((p) => ({ ...p, pesan: e.target.value }))}
                    style={{ resize: 'vertical' }}
                  />
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '12px' }}>
                  <div className="form-group" style={{ marginBottom: 0 }}>
                    <label className="form-label">Tipe</label>
                    <select
                      className="form-select"
                      value={broadcastForm.tipe}
                      disabled={isLoading}
                      onChange={(e) => setBroadcastForm((p) => ({ ...p, tipe: e.target.value as any }))}
                    >
                      <option value="info">Info</option>
                      <option value="peringatan">Peringatan</option>
                      <option value="sukses">Sukses</option>
                      <option value="error">Error</option>
                    </select>
                  </div>

                  <div className="form-group" style={{ marginBottom: 0 }}>
                    <label className="form-label">Channel</label>
                    <select
                      className="form-select"
                      value={broadcastForm.channel}
                      disabled={isLoading}
                      onChange={(e) => setBroadcastForm((p) => ({ ...p, channel: e.target.value as any }))}
                    >
                      <option value="broadcast">Broadcast</option>
                      <option value="whatsapp">WhatsApp</option>
                      <option value="web">Web Push</option>
                    </select>
                  </div>

                  <div className="form-group" style={{ marginBottom: 0 }}>
                    <label className="form-label">Penerima</label>
                    <select
                      className="form-select"
                      value={broadcastForm.penerima_tipe}
                      disabled={isLoading}
                      onChange={(e) => setBroadcastForm((p) => ({ ...p, penerima_tipe: e.target.value as any }))}
                    >
                      <option value="semua">Semua</option>
                      <option value="wali">Wali Santri</option>
                      <option value="guru">Guru</option>
                    </select>
                  </div>
                </div>

                {/* Preview strip */}
                {broadcastForm.judul && (
                  <div
                    style={{
                      marginTop: '16px',
                      padding: '14px',
                      borderRadius: 'var(--radius-md)',
                      background: TIPE_CONFIG[broadcastForm.tipe].bg,
                      border: `1px solid ${TIPE_CONFIG[broadcastForm.tipe].color}30`,
                      display: 'flex',
                      gap: '10px',
                    }}
                  >
                    {(() => {
                      const Icon = TIPE_CONFIG[broadcastForm.tipe].icon;
                      return <Icon size={18} color={TIPE_CONFIG[broadcastForm.tipe].color} style={{ flexShrink: 0, marginTop: '2px' }} />;
                    })()}
                    <div>
                      <div style={{ fontSize: '0.82rem', fontWeight: 800, color: TIPE_CONFIG[broadcastForm.tipe].color }}>{broadcastForm.judul}</div>
                      {broadcastForm.pesan && <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', marginTop: '2px' }}>{broadcastForm.pesan.slice(0, 80)}{broadcastForm.pesan.length > 80 ? '...' : ''}</div>}
                    </div>
                  </div>
                )}
              </div>

              <div className="modal-footer">
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  onClick={() => setShowBroadcastModal(false)}
                  disabled={isLoading}
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={isLoading || !broadcastForm.judul.trim() || !broadcastForm.pesan.trim()}
                  style={{ display: 'flex', alignItems: 'center', gap: '8px', opacity: (isLoading || !broadcastForm.judul.trim() || !broadcastForm.pesan.trim()) ? 0.6 : 1 }}
                >
                  {isLoading ? <Loader size={16} className="animate-spin" style={{ animation: 'spin 0.8s linear infinite' }} /> : <Send size={16} />}
                  {isLoading ? 'Mengirim...' : 'Kirim Sekarang'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

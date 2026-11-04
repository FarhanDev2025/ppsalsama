import React, { useState, useEffect, useCallback } from 'react';
import {
  ShieldCheck,
  Search,
  RefreshCw,
  Calendar,
  User,
  Activity,
  ChevronLeft,
  ChevronRight,
  Trash2,
} from 'lucide-react';
import { api } from '../services/api';
import type { AuditLogEntry } from '../types';

export const AuditLogPage: React.FC = () => {
  const [logs, setLogs] = useState<AuditLogEntry[]>([]);
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(1);
  const perPage = 25;
  const [totalRecords, setTotalRecords] = useState(0);
  const [totalPages, setTotalPages] = useState(1);

  // Filters
  const [actionFilter, setActionFilter] = useState('all');
  const [search, setSearch] = useState('');
  const [startDate, setStartDate] = useState('');
  const [endDate, setEndDate] = useState('');

  // Selected Log for detail modal
  const [selectedLog, setSelectedLog] = useState<AuditLogEntry | null>(null);

  // Delete handlers
  const handleDeleteLog = async (logId: number | string, e: React.MouseEvent) => {
    e.stopPropagation();
    if (!window.confirm(`Hapus audit log #${logId} dari database secara permanen?`)) return;
    try {
      await api.delete(`/audit-log/${logId}`);
      setLogs((prev) => prev.filter((l) => String(l.id) !== String(logId)));
      setTotalRecords((prev) => Math.max(0, prev - 1));
      if (selectedLog && String(selectedLog.id) === String(logId)) setSelectedLog(null);
    } catch (err: any) {
      alert('Gagal menghapus log: ' + (err?.message || 'Server error'));
    }
  };

  const handleClearAll = async () => {
    if (!window.confirm(`HAPUS SEMUA audit log dari database? Tindakan ini tidak dapat dibatalkan!`)) return;
    try {
      await api.delete('/audit-log/clear');
      setLogs([]);
      setTotalRecords(0);
      setTotalPages(1);
      setSelectedLog(null);
    } catch (err: any) {
      alert('Gagal membersihkan semua log: ' + (err?.message || 'Server error'));
    }
  };

  // Action badge categories
  const getActionBadgeClass = (action: string) => {
    const act = action.toUpperCase();
    if (act.includes('LOGIN') || act.includes('AUTH')) return 'badge-emerald';
    if (act.includes('MANUAL') || act.includes('KOREKSI')) return 'badge-gold';
    if (act.includes('DELETE') || act.includes('HAPUS') || act.includes('FAIL')) return 'badge-danger';
    if (act.includes('AI') || act.includes('CAMERA') || act.includes('FACE')) return 'badge-primary';
    return 'badge-secondary';
  };

  const fetchLogs = useCallback(async () => {
    setLoading(true);
    try {
      let url = `/audit-log/?page=${page}&per_page=${perPage}`;
      if (actionFilter !== 'all') url += `&action=${actionFilter}`;
      if (search.trim()) url += `&search=${encodeURIComponent(search.trim())}`;
      if (startDate) url += `&tanggal_mulai=${startDate}`;
      if (endDate) url += `&tanggal_selesai=${endDate}`;

      const res = await api.get<{
        success: boolean;
        data: AuditLogEntry[];
        pagination: { total: number; page: number; per_page: number; pages: number };
      }>(url);

      if (res && res.data) {
        setLogs(res.data);
        if (res.pagination) {
          setTotalRecords(res.pagination.total);
          setTotalPages(res.pagination.pages);
        }
      }
    } catch (err: any) {
      console.error('Gagal mengambil audit log:', err);
    } finally {
      setLoading(false);
    }
  }, [page, perPage, actionFilter, search, startDate, endDate]);

  useEffect(() => {
    fetchLogs();
  }, [fetchLogs]);

  // Quick stats computed
  const stats = React.useMemo(() => {
    const total = totalRecords;
    const manualCorrections = logs.filter(
      (l) => l.action.includes('MANUAL') || l.action.includes('KOREKSI')
    ).length;
    const logins = logs.filter((l) => l.action.includes('LOGIN')).length;
    return { total, manualCorrections, logins };
  }, [logs, totalRecords]);

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* Header Bar */}
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'flex-start',
          flexWrap: 'wrap',
          gap: '16px',
        }}
      >
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
            <span
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                justifyContent: 'center',
                width: '36px',
                height: '36px',
                borderRadius: '10px',
                background: 'rgba(13, 92, 58, 0.1)',
                color: 'var(--emerald-700)',
              }}
            >
              <ShieldCheck size={20} />
            </span>
            <h1 style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
              Audit Trail & Aktivitas Sistem
            </h1>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', margin: 0 }}>
            Rekam jejak transparansi seluruh aktivitas administratif, koreksi presensi santri/guru, dan otentikasi sistem.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '12px', flexWrap: 'wrap', alignItems: 'center' }}>
          <button
            onClick={fetchLogs}
            disabled={loading}
            className="btn btn-secondary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
          >
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
            Segarkan Log
          </button>
          <button
            onClick={handleClearAll}
            disabled={loading || logs.length === 0}
            className="btn btn-secondary"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              backgroundColor: '#FEF2F2',
              color: '#DC2626',
              border: '1px solid #FECACA',
              fontWeight: 700,
              opacity: (loading || logs.length === 0) ? 0.6 : 1,
            }}
          >
            <Trash2 size={16} />
            Bersihkan Semua Log
          </button>
        </div>
      </div>

      {/* Analytical KPI Cards */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
          gap: '16px',
        }}
      >
        <div className="card" style={{ padding: '18px', display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              background: 'rgba(13, 92, 58, 0.1)',
              color: 'var(--emerald-600)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <Activity size={24} />
          </div>
          <div>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>TOTAL REKAM JEJAK</span>
            <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {stats.total.toLocaleString()}
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>Entri dalam database</span>
          </div>
        </div>

        <div className="card" style={{ padding: '18px', display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              background: 'rgba(217, 119, 6, 0.1)',
              color: 'var(--gold-600)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <ShieldCheck size={24} />
          </div>
          <div>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>KOREKSI PRESENSI MANUAL</span>
            <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--gold-700)' }}>
              {stats.manualCorrections}
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>Dengan catatan audit wajib</span>
          </div>
        </div>

        <div className="card" style={{ padding: '18px', display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div
            style={{
              width: '48px',
              height: '48px',
              borderRadius: '12px',
              background: 'rgba(59, 130, 246, 0.1)',
              color: '#2563eb',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <User size={24} />
          </div>
          <div>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>SESI LOGIN TERCATAT</span>
            <div style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)' }}>
              {stats.logins}
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>Akses autentikasi admin/guru</span>
          </div>
        </div>
      </div>

      {/* Filter and Search Controls */}
      <div
        className="card"
        style={{
          padding: '16px 20px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '12px',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flex: 1, minWidth: '300px' }}>
          {/* Keyword Search */}
          <div style={{ position: 'relative', width: '100%', maxWidth: '320px' }}>
            <Search
              size={16}
              style={{ position: 'absolute', left: '12px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }}
            />
            <input
              type="text"
              placeholder="Cari aktivitas, user, IP..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="form-control"
              style={{ paddingLeft: '36px' }}
            />
          </div>

          {/* Action Filter */}
          <select
            value={actionFilter}
            onChange={(e) => {
              setActionFilter(e.target.value);
              setPage(1);
            }}
            className="form-control"
            style={{ maxWidth: '200px' }}
          >
            <option value="all">Semua Jenis Aksi</option>
            <option value="LOGIN">LOGIN</option>
            <option value="MANUAL_ATTENDANCE">Presensi Manual Santri</option>
            <option value="KOREKSI_PRESENSI_GURU">Koreksi Presensi Guru</option>
            <option value="AI_ABSENSI">AI Absensi Santri</option>
            <option value="CREATE">Pendaftaran / Pembuatan Data</option>
            <option value="UPDATE">Pembaruan Data</option>
            <option value="DELETE">Penghapusan Data</option>
          </select>
        </div>

        {/* Date Filter */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Calendar size={15} style={{ color: 'var(--text-secondary)' }} />
          <input
            type="date"
            value={startDate}
            onChange={(e) => {
              setStartDate(e.target.value);
              setPage(1);
            }}
            className="form-control"
            style={{ padding: '6px 10px', fontSize: '0.85rem' }}
          />
          <span style={{ color: 'var(--text-muted)', fontSize: '0.85rem' }}>s/d</span>
          <input
            type="date"
            value={endDate}
            onChange={(e) => {
              setEndDate(e.target.value);
              setPage(1);
            }}
            className="form-control"
            style={{ padding: '6px 10px', fontSize: '0.85rem' }}
          />
        </div>
      </div>

      {/* Main Table */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div
          style={{
            padding: '16px 20px',
            borderBottom: '1px solid rgba(0,0,0,0.06)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <h3 style={{ margin: 0, fontSize: '1.05rem', fontWeight: 700, color: 'var(--text-main)' }}>
              Daftar Riwayat Audit Sistem
            </h3>
            <span className="badge badge-emerald">
              Halaman {page} dari {totalPages || 1}
            </span>
          </div>

          <span style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
            Menampilkan {logs.length} dari {totalRecords} total log
          </span>
        </div>

        <div style={{ overflowX: 'auto' }}>
          <table className="table" style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead>
              <tr style={{ background: 'rgba(0,0,0,0.02)' }}>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>WAKTU & TANGGAL</th>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>AKTOR / PENGGUNA</th>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'center' }}>AKSI</th>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>ENTITAS</th>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>DETAIL KETERANGAN</th>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>IP ADDRESS</th>
                <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'center' }}>AKSI</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={7} style={{ textAlign: 'center', padding: '36px' }}>
                    <div className="spinner" style={{ margin: '0 auto 12px' }} />
                    <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>Memuat riwayat audit trail...</p>
                  </td>
                </tr>
              ) : logs.length === 0 ? (
                <tr>
                  <td colSpan={7} style={{ textAlign: 'center', padding: '48px 20px' }}>
                    <ShieldCheck size={32} style={{ color: 'var(--text-muted)', margin: '0 auto 10px' }} />
                    <p style={{ fontWeight: 600, color: 'var(--text-main)', margin: '0 0 4px' }}>
                      Tidak Ada Audit Log Ditemukan
                    </p>
                    <p style={{ color: 'var(--text-secondary)', fontSize: '0.85rem', margin: 0 }}>
                      Coba bersihkan kata kunci pencarian atau sesuaikan filter jenis aksi.
                    </p>
                  </td>
                </tr>
              ) : (
                logs.map((log) => {
                  const badgeClass = getActionBadgeClass(log.action);
                  const formattedDate = new Date(log.created_at).toLocaleString('id-ID', {
                    day: '2-digit',
                    month: 'short',
                    year: 'numeric',
                    hour: '2-digit',
                    minute: '2-digit',
                    second: '2-digit',
                  });

                  return (
                    <tr
                      key={log.id}
                      style={{ borderBottom: '1px solid rgba(0,0,0,0.04)', cursor: 'pointer' }}
                      onClick={() => setSelectedLog(log)}
                    >
                      <td style={{ padding: '12px 16px', whiteSpace: 'nowrap' }}>
                        <div style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-main)' }}>
                          {formattedDate}
                        </div>
                      </td>
                      <td style={{ padding: '12px 16px' }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                          <span
                            style={{
                              width: '24px',
                              height: '24px',
                              borderRadius: '50%',
                              backgroundColor: 'rgba(13, 92, 58, 0.1)',
                              color: 'var(--emerald-800)',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              fontSize: '0.72rem',
                              fontWeight: 700,
                            }}
                          >
                            {log.username ? log.username[0].toUpperCase() : 'S'}
                          </span>
                          <div>
                            <div style={{ fontWeight: 700, fontSize: '0.88rem', color: 'var(--text-main)' }}>
                              {log.username || (log.user_id ? `User #${log.user_id}` : 'System / AI')}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td style={{ padding: '12px 16px', textAlign: 'center' }}>
                        <span className={`badge ${badgeClass}`} style={{ fontSize: '0.72rem', textTransform: 'uppercase' }}>
                          {log.action}
                        </span>
                      </td>
                      <td style={{ padding: '12px 16px', fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
                        <span style={{ fontFamily: 'monospace', background: 'rgba(0,0,0,0.03)', padding: '2px 6px', borderRadius: '4px' }}>
                          {log.entity_type || '-'}:{log.entity_id || '*'}
                        </span>
                      </td>
                      <td style={{ padding: '12px 16px', fontSize: '0.85rem', color: 'var(--text-main)', maxWidth: '320px' }}>
                        <div style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                          {log.detail || '-'}
                        </div>
                      </td>
                      <td style={{ padding: '12px 16px', fontSize: '0.82rem', fontFamily: 'monospace', color: 'var(--text-muted)' }}>
                        {log.ip_address || '127.0.0.1'}
                      </td>
                      <td style={{ padding: '12px 16px', textAlign: 'center' }}>
                        <div style={{ display: 'flex', gap: '6px', justifyContent: 'center' }}>
                          <button
                            onClick={(e) => {
                              e.stopPropagation();
                              setSelectedLog(log);
                            }}
                            className="btn btn-sm btn-secondary"
                            style={{ padding: '4px 8px', fontSize: '0.75rem' }}
                          >
                            Detail
                          </button>
                          <button
                            onClick={(e) => handleDeleteLog(log.id, e)}
                            className="btn btn-sm"
                            style={{
                              padding: '4px 8px',
                              fontSize: '0.75rem',
                              backgroundColor: '#FEF2F2',
                              color: '#DC2626',
                              border: '1px solid #FECACA',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '3px',
                            }}
                            title="Hapus log ini dari database"
                          >
                            <Trash2 size={12} />
                            Hapus
                          </button>
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        {/* Pagination Bar */}
        <div
          style={{
            padding: '12px 20px',
            borderTop: '1px solid rgba(0,0,0,0.06)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <div style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
            Halaman {page} dari {totalPages || 1}
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <button
              onClick={() => setPage((p) => Math.max(1, p - 1))}
              disabled={page <= 1 || loading}
              className="btn btn-sm btn-secondary"
              style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}
            >
              <ChevronLeft size={14} /> Sebelumnya
            </button>
            <button
              onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
              disabled={page >= totalPages || loading}
              className="btn btn-sm btn-secondary"
              style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}
            >
              Selanjutnya <ChevronRight size={14} />
            </button>
          </div>
        </div>
      </div>

      {/* Log Detail Modal */}
      {selectedLog && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            backgroundColor: 'rgba(0,0,0,0.5)',
            backdropFilter: 'blur(4px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            zIndex: 1000,
            padding: '20px',
          }}
        >
          <div
            className="card animate-fade-in"
            style={{
              width: '100%',
              maxWidth: '560px',
              padding: '24px',
              boxShadow: '0 20px 40px rgba(0,0,0,0.25)',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <span
                  style={{
                    width: '32px',
                    height: '32px',
                    borderRadius: '8px',
                    background: 'rgba(13,92,58,0.1)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    color: 'var(--emerald-700)',
                  }}
                >
                  <ShieldCheck size={18} />
                </span>
                <h3 style={{ fontSize: '1.2rem', fontWeight: 800, margin: 0, color: 'var(--text-main)' }}>
                  Rincian Audit Log #{selectedLog.id}
                </h3>
              </div>
              <button
                onClick={() => setSelectedLog(null)}
                className="btn btn-sm btn-secondary"
                style={{ padding: '4px 8px' }}
              >
                ✕
              </button>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <div style={{ background: 'rgba(0,0,0,0.02)', padding: '10px 12px', borderRadius: '8px' }}>
                  <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 600 }}>TANGGAL & WAKTU</span>
                  <div style={{ fontSize: '0.88rem', fontWeight: 700, color: 'var(--text-main)', marginTop: '2px' }}>
                    {new Date(selectedLog.created_at).toLocaleString('id-ID')}
                  </div>
                </div>

                <div style={{ background: 'rgba(0,0,0,0.02)', padding: '10px 12px', borderRadius: '8px' }}>
                  <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 600 }}>AKSI SISTEM</span>
                  <div style={{ marginTop: '2px' }}>
                    <span className={`badge ${getActionBadgeClass(selectedLog.action)}`}>
                      {selectedLog.action}
                    </span>
                  </div>
                </div>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <div style={{ background: 'rgba(0,0,0,0.02)', padding: '10px 12px', borderRadius: '8px' }}>
                  <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 600 }}>PENGGUNA / AKTOR</span>
                  <div style={{ fontSize: '0.88rem', fontWeight: 700, color: 'var(--text-main)', marginTop: '2px' }}>
                    {selectedLog.username || 'System AI'} (ID: {selectedLog.user_id || 'System'})
                  </div>
                </div>

                <div style={{ background: 'rgba(0,0,0,0.02)', padding: '10px 12px', borderRadius: '8px' }}>
                  <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 600 }}>IP ADDRESS</span>
                  <div style={{ fontSize: '0.88rem', fontFamily: 'monospace', color: 'var(--text-main)', marginTop: '2px' }}>
                    {selectedLog.ip_address || '127.0.0.1'}
                  </div>
                </div>
              </div>

              <div style={{ background: 'rgba(0,0,0,0.02)', padding: '12px', borderRadius: '8px' }}>
                <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 600 }}>DETAIL KETERANGAN</span>
                <p style={{ margin: '4px 0 0', fontSize: '0.88rem', color: 'var(--text-main)', lineHeight: 1.5 }}>
                  {selectedLog.detail || 'Tidak ada detail tambahan.'}
                </p>
              </div>

              {selectedLog.user_agent && (
                <div style={{ background: 'rgba(0,0,0,0.02)', padding: '10px 12px', borderRadius: '8px' }}>
                  <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontWeight: 600 }}>USER AGENT / DEVICE</span>
                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', wordBreak: 'break-all', marginTop: '2px' }}>
                    {selectedLog.user_agent}
                  </div>
                </div>
              )}
            </div>

            <div style={{ display: 'flex', justifyContent: 'flex-end', marginTop: '20px' }}>
              <button onClick={() => setSelectedLog(null)} className="btn btn-secondary">
                Tutup
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

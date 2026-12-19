import React, { useState, useEffect } from 'react';
import {
  X,
  Users,
  GraduationCap,
  Video,
  CheckCircle2,
  XCircle,
  MapPin,
  FileCheck,
  Search,
} from 'lucide-react';
import { api } from '../../services/api';

export type DrillDownType = 'santri_hadir' | 'guru_hadir' | 'kamera_online' | 'rekap_izin';

interface DrillDownStatsModalProps {
  type: DrillDownType | null;
  onClose: () => void;
  onNavigate?: (tab: string) => void;
}

const extractList = (res: unknown): any[] => {
  if (Array.isArray(res)) return res;
  if (res && typeof res === 'object') {
    const obj = res as Record<string, unknown>;
    if (Array.isArray(obj.data)) return obj.data;
    if (Array.isArray(obj.items)) return obj.items;
  }
  return [];
};

const formatWaktuItem = (rawTime?: unknown, rawTanggal?: unknown): string => {
  const s = typeof rawTime === 'string' ? rawTime.trim() : '';
  if (s) {
    if (s.includes('T')) {
      const parsed = new Date(s);
      if (!Number.isNaN(parsed.getTime())) {
        return `${parsed.toLocaleTimeString('id-ID', {
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
        })} WIB`;
      }
      const afterT = s.split('T')[1]?.slice(0, 8);
      if (afterT) return `${afterT} WIB`;
    }
    return s.toUpperCase().includes('WIB') ? s : `${s} WIB`;
  }
  const tgl = typeof rawTanggal === 'string' ? rawTanggal.trim() : '';
  return tgl || '-';
};

export const DrillDownStatsModal: React.FC<DrillDownStatsModalProps> = ({
  type,
  onClose,
  onNavigate,
}) => {
  const [searchTerm, setSearchTerm] = useState('');
  const [filterStatus, setFilterStatus] = useState<string>('all');
  const [isLoading, setIsLoading] = useState(Boolean(type));
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);

  // Data states (murni dinamis dari API, default kosong 0 data)
  const [santriList, setSantriList] = useState<any[]>([]);
  const [guruList, setGuruList] = useState<any[]>([]);
  const [kameraList, setKameraList] = useState<any[]>([]);
  const [perizinanList, setPerizinanList] = useState<any[]>([]);

  useEffect(() => {
    if (!type) return;
    let active = true;

    const endpointMap: Record<DrillDownType, string> = {
      santri_hadir: '/presensi-santri/riwayat',
      guru_hadir: '/presensi-guru/riwayat',
      kamera_online: '/kamera',
      rekap_izin: '/perizinan',
    };

    const loadDrillDown = async () => {
      try {
        const res = await api.get<any>(endpointMap[type]);
        if (!active) return;
        const list = extractList(res).filter((item) => item && typeof item === 'object');
        if (type === 'santri_hadir') setSantriList(list);
        else if (type === 'guru_hadir') setGuruList(list);
        else if (type === 'kamera_online') setKameraList(list);
        else if (type === 'rekap_izin') setPerizinanList(list);
      } catch {
        if (!active) return;
        if (type === 'santri_hadir') setSantriList([]);
        else if (type === 'guru_hadir') setGuruList([]);
        else if (type === 'kamera_online') setKameraList([]);
        else if (type === 'rekap_izin') setPerizinanList([]);
      } finally {
        if (active) setIsLoading(false);
      }
    };

    loadDrillDown();
    return () => {
      active = false;
    };
  }, [type]);

  if (!type) return null;

  const handleApproveIzin = async (id: number) => {
    try {
      await api.patch(`/perizinan/${id}/approve`, {
        status: 'disetujui',
        catatan_petugas: 'Disetujui via Dashboard',
      });
      setPerizinanList((prev) =>
        prev.map((item) => (item.id === id ? { ...item, status: 'disetujui' } : item))
      );
      setActionSuccess('Izin santri berhasil DISETUJUI dan tersinkron ke database!');
      setTimeout(() => setActionSuccess(null), 3500);
    } catch (e: any) {
      alert(e?.message || 'Gagal memproses persetujuan izin');
    }
  };

  const handleRejectIzin = async (id: number) => {
    try {
      await api.patch(`/perizinan/${id}/approve`, {
        status: 'ditolak',
        catatan_petugas: 'Ditolak via Dashboard',
      });
      setPerizinanList((prev) =>
        prev.map((item) => (item.id === id ? { ...item, status: 'ditolak' } : item))
      );
      setActionSuccess('Izin santri telah DITOLAK dan tersinkron ke database.');
      setTimeout(() => setActionSuccess(null), 3500);
    } catch (e: any) {
      alert(e?.message || 'Gagal memproses penolakan izin');
    }
  };

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        backgroundColor: 'rgba(0, 0, 0, 0.65)',
        backdropFilter: 'blur(6px)',
        zIndex: 9999,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '20px',
        animation: 'fadeIn 0.2s ease-out',
      }}
      onClick={onClose}
    >
      <div
        style={{
          width: '100%',
          maxWidth: '920px',
          maxHeight: '90vh',
          backgroundColor: 'var(--bg-card, #ffffff)',
          borderRadius: 'var(--radius-xl, 16px)',
          boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
          border: '1px solid var(--border-subtle, rgba(0,0,0,0.1))',
          display: 'flex',
          flexDirection: 'column',
          overflow: 'hidden',
          animation: 'scaleIn 0.25s ease-out',
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header Modal */}
        <div
          style={{
            padding: '20px 24px',
            background: 'linear-gradient(135deg, var(--emerald-800, #064e3b) 0%, var(--emerald-950, #022c22) 100%)',
            color: '#ffffff',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            borderBottom: '1px solid rgba(245, 158, 11, 0.25)',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div
              style={{
                width: '42px',
                height: '42px',
                borderRadius: '10px',
                backgroundColor: 'rgba(245, 158, 11, 0.20)',
                border: '1px solid rgba(245, 158, 11, 0.40)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                color: 'var(--gold-400, #fbbf24)',
              }}
            >
              {type === 'santri_hadir' && <Users size={22} />}
              {type === 'guru_hadir' && <GraduationCap size={22} />}
              {type === 'kamera_online' && <Video size={22} />}
              {type === 'rekap_izin' && <FileCheck size={22} />}
            </div>
            <div>
              <h3 style={{ margin: 0, fontSize: '1.20rem', fontWeight: 800, letterSpacing: '0.02em' }}>
                {type === 'santri_hadir' && 'Daftar Rinci Santri Hadir Hari Ini'}
                {type === 'guru_hadir' && 'Daftar Presensi Dewan Guru & Asatidz'}
                {type === 'kamera_online' && 'Status Operasional Kamera AI & CCTV'}
                {type === 'rekap_izin' && 'Rekap Kehadiran Bulan Ini & Persetujuan Izin'}
              </h3>
              <p style={{ margin: 0, fontSize: '0.80rem', color: 'rgba(255, 255, 255, 0.75)' }}>
                {type === 'santri_hadir' && 'Hasil deteksi real-time CCTV AI YOLOv8 + ArcFace gerbang pesantren'}
                {type === 'guru_hadir' && 'Verifikasi presensi mengajar mandiri berbasis Foto Kamera + Geofencing GPS'}
                {type === 'kamera_online' && 'Konektivitas live video stream CV Lab (8765), RTSP, dan Webcam lokal via Proxy 8000'}
                {type === 'rekap_izin' && 'Persetujuan instan izin santri & rekap absensi 30 hari kalender'}
              </p>
            </div>
          </div>

          <button
            onClick={onClose}
            style={{
              background: 'rgba(255, 255, 255, 0.12)',
              border: 'none',
              color: '#ffffff',
              width: '36px',
              height: '36px',
              borderRadius: '50%',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: 'pointer',
              transition: 'background 0.2s',
            }}
          >
            <X size={20} />
          </button>
        </div>

        {/* Action Notification Banner */}
        {actionSuccess && (
          <div
            style={{
              padding: '10px 24px',
              backgroundColor: '#dcfce7',
              color: '#166534',
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              fontSize: '0.86rem',
              fontWeight: 700,
              borderBottom: '1px solid #bbf7d0',
            }}
          >
            <CheckCircle2 size={16} />
            <span>{actionSuccess}</span>
          </div>
        )}

        {/* Filter & Search Bar */}
        <div
          style={{
            padding: '14px 24px',
            backgroundColor: 'var(--bg-app, #f8fafc)',
            borderBottom: '1px solid var(--border-subtle, rgba(0,0,0,0.06))',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: '16px',
            flexWrap: 'wrap',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flex: 1, minWidth: '240px' }}>
            <Search size={16} color="var(--text-secondary, #64748b)" />
            <input
              type="text"
              placeholder="Cari nama, kelas, atau NIP/NIS..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{
                border: '1px solid var(--border-subtle, #cbd5e1)',
                borderRadius: 'var(--radius-md, 8px)',
                padding: '6px 12px',
                fontSize: '0.86rem',
                outline: 'none',
                width: '100%',
                maxWidth: '320px',
                backgroundColor: '#ffffff',
              }}
            />
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '0.82rem' }}>
            <span style={{ color: 'var(--text-secondary, #64748b)', fontWeight: 600 }}>Tampilkan:</span>
            <button
              onClick={() => setFilterStatus('all')}
              style={{
                padding: '4px 10px',
                borderRadius: '6px',
                border: '1px solid',
                borderColor: filterStatus === 'all' ? 'var(--emerald-600, #059669)' : 'var(--border-subtle, #e2e8f0)',
                backgroundColor: filterStatus === 'all' ? 'var(--emerald-600, #059669)' : '#ffffff',
                color: filterStatus === 'all' ? '#ffffff' : 'inherit',
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              Semua
            </button>
            {type === 'rekap_izin' && (
              <button
                onClick={() => setFilterStatus('pending')}
                style={{
                  padding: '4px 10px',
                  borderRadius: '6px',
                  border: '1px solid',
                  borderColor: filterStatus === 'pending' ? 'var(--gold-600, #d97706)' : 'var(--border-subtle, #e2e8f0)',
                  backgroundColor: filterStatus === 'pending' ? 'var(--gold-600, #d97706)' : '#ffffff',
                  color: filterStatus === 'pending' ? '#ffffff' : 'inherit',
                  fontWeight: 600,
                  cursor: 'pointer',
                }}
              >
                Hanya Pending ({perizinanList.filter((p) => p.status === 'pending').length})
              </button>
            )}
          </div>
        </div>

        {/* Modal Body / Scrollable Content */}
        <div style={{ padding: '24px', overflowY: 'auto', flex: 1, maxHeight: '60vh' }}>
          {isLoading ? (
            <div style={{ padding: '44px 16px', textAlign: 'center', color: 'var(--text-secondary)' }}>
              <div style={{ fontWeight: 700, fontSize: '0.94rem' }}>Memuat data rincian dari server...</div>
            </div>
          ) : (
            <>
              {/* TYPE 1: SANTRI HADIR */}
              {type === 'santri_hadir' && (() => {
                const q = searchTerm.trim().toLowerCase();
                const filteredSantri = santriList.filter((s) => {
                  const nama = String(s?.santri_nama || s?.nama || '').toLowerCase();
                  const nis = String(s?.santri_nis || s?.nis || '').toLowerCase();
                  const kelas = String(s?.kelas_nama || s?.kelas || '').toLowerCase();
                  return !q || nama.includes(q) || nis.includes(q) || kelas.includes(q);
                });
                return (
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                    {filteredSantri.length === 0 ? (
                      <div style={{ padding: '40px 16px', textAlign: 'center', color: 'var(--text-secondary)' }}>
                        <div style={{ fontSize: '1.8rem', marginBottom: '8px' }}>👤</div>
                        <div style={{ fontWeight: 700, fontSize: '0.94rem', color: 'var(--text-main)', marginBottom: '4px' }}>
                          Belum Ada Data Santri Hadir
                        </div>
                        <div style={{ fontSize: '0.78rem' }}>Database mencatat 0 santri hadir pada sesi ini.</div>
                      </div>
                    ) : (
                      filteredSantri.map((santri, idx) => {
                        const nama = String(santri?.santri_nama || santri?.nama || `Santri #${santri?.santri_id ?? '-'}`).trim() || 'Santri';
                        const initial = nama.charAt(0).toUpperCase();
                        const nis = santri?.santri_nis || santri?.nis || '-';
                        const kelas = santri?.kelas_nama || santri?.kelas || '-';
                        const lokasi = santri?.lokasi_kamera || santri?.lokasi || 'Gerbang AI';
                        const waktu = formatWaktuItem(santri?.waktu_masuk ?? santri?.jam_masuk ?? santri?.waktu, santri?.tanggal);
                        const rawSim = santri?.similarity_score ?? santri?.similarity ?? santri?.confidence_score;
                        const hasSim = rawSim !== null && rawSim !== undefined && rawSim !== '' && Number.isFinite(Number(rawSim));
                        const statusVal = String(santri?.status || 'hadir').toLowerCase();

                        return (
                          <div
                            key={santri?.id ?? `santri-${idx}`}
                            style={{
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'space-between',
                              padding: '14px 18px',
                              borderRadius: 'var(--radius-md, 10px)',
                              backgroundColor: 'var(--bg-app, #f8fafc)',
                              border: '1px solid var(--border-subtle, #e2e8f0)',
                              transition: 'all 0.2s',
                              gap: '12px',
                            }}
                          >
                            <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                              <div
                                style={{
                                  width: '44px',
                                  height: '44px',
                                  borderRadius: '50%',
                                  background: 'linear-gradient(135deg, var(--emerald-600, #059669) 0%, var(--emerald-800, #064e3b) 100%)',
                                  color: '#ffffff',
                                  display: 'flex',
                                  alignItems: 'center',
                                  justifyContent: 'center',
                                  fontWeight: 700,
                                  fontSize: '1rem',
                                  flexShrink: 0,
                                }}
                              >
                                {initial}
                              </div>
                              <div>
                                <div style={{ fontWeight: 800, color: 'var(--text-main, #0f172a)', fontSize: '0.96rem' }}>
                                  {nama}
                                </div>
                                <div style={{ fontSize: '0.80rem', color: 'var(--text-secondary, #64748b)' }}>
                                  {nis} • Kelas <strong style={{ color: 'var(--emerald-700, #047857)' }}>{kelas}</strong>
                                </div>
                                <div style={{ fontSize: '0.74rem', color: 'var(--text-secondary, #64748b)', marginTop: '2px' }}>
                                  Kamera: {lokasi}
                                </div>
                              </div>
                            </div>

                            <div style={{ textAlign: 'right', display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: '4px' }}>
                              <div style={{ fontSize: '0.88rem', fontWeight: 800, color: 'var(--text-main, #0f172a)' }}>
                                {waktu}
                              </div>
                              <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                                <span style={{ fontSize: '0.74rem', color: hasSim ? 'var(--emerald-600, #059669)' : 'var(--text-muted, #64748b)', fontWeight: 700 }}>
                                  {hasSim ? `Sim: ${(Number(rawSim) * 100).toFixed(1)}%` : 'Manual'}
                                </span>
                                <span
                                  className={`badge ${statusVal === 'hadir' ? 'badge-emerald' : 'badge-gold'}`}
                                  style={{
                                    padding: '2px 8px',
                                    fontSize: '0.72rem',
                                    fontWeight: 700,
                                    borderRadius: '4px',
                                    backgroundColor: statusVal === 'hadir' ? '#dcfce7' : '#fef3c7',
                                    color: statusVal === 'hadir' ? '#15803d' : '#b45309',
                                  }}
                                >
                                  {statusVal === 'hadir' ? 'Tepat Waktu' : statusVal === 'terlambat' ? 'Terlambat' : statusVal.toUpperCase()}
                                </span>
                              </div>
                            </div>
                          </div>
                        );
                      })
                    )}
                  </div>
                );
              })()}

              {/* TYPE 2: GURU HADIR */}
              {type === 'guru_hadir' && (() => {
                const q = searchTerm.trim().toLowerCase();
                const filteredGuru = guruList.filter((g) => {
                  const nama = String(g?.guru_nama || g?.nama || '').toLowerCase();
                  const nip = String(g?.nip || '').toLowerCase();
                  const catatan = String(g?.catatan || g?.mapel || '').toLowerCase();
                  return !q || nama.includes(q) || nip.includes(q) || catatan.includes(q);
                });
                return (
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                    {filteredGuru.length === 0 ? (
                      <div style={{ padding: '40px 16px', textAlign: 'center', color: 'var(--text-secondary)' }}>
                        <div style={{ fontSize: '1.8rem', marginBottom: '8px' }}>👨‍🏫</div>
                        <div style={{ fontWeight: 700, fontSize: '0.94rem', color: 'var(--text-main)', marginBottom: '4px' }}>
                          Belum Ada Dewan Guru Hadir
                        </div>
                        <div style={{ fontSize: '0.78rem' }}>Database mencatat 0 guru hadir pada sesi ini.</div>
                      </div>
                    ) : (
                      filteredGuru.map((guru, idx) => {
                        const nama = String(guru?.guru_nama || guru?.nama || `Guru #${guru?.guru_id ?? '-'}`);
                        const hasCoords = typeof guru?.latitude === 'number' && typeof guru?.longitude === 'number';
                        const lokasiInfo = hasCoords
                          ? `${guru.latitude.toFixed(4)}, ${guru.longitude.toFixed(4)}`
                          : (guru?.gps_distance || 'Presensi Terverifikasi');
                        const waktu = formatWaktuItem(guru?.waktu ?? guru?.jam_masuk, guru?.tanggal);
                        const metode = guru?.metode || String(guru?.status || 'HADIR').toUpperCase();

                        return (
                          <div
                            key={guru?.id ?? `guru-${idx}`}
                            style={{
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'space-between',
                              padding: '14px 18px',
                              borderRadius: 'var(--radius-md, 10px)',
                              backgroundColor: 'var(--bg-app, #f8fafc)',
                              border: '1px solid var(--border-subtle, #e2e8f0)',
                              gap: '12px',
                            }}
                          >
                            <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                              <div
                                style={{
                                  width: '44px',
                                  height: '44px',
                                  borderRadius: '12px',
                                  background: 'linear-gradient(135deg, #2563eb 0%, #1d4ed8 100%)',
                                  color: '#ffffff',
                                  display: 'flex',
                                  alignItems: 'center',
                                  justifyContent: 'center',
                                  fontWeight: 700,
                                  fontSize: '1.1rem',
                                  flexShrink: 0,
                                }}
                              >
                                <GraduationCap size={22} />
                              </div>
                              <div>
                                <div style={{ fontWeight: 800, color: 'var(--text-main, #0f172a)', fontSize: '0.96rem' }}>
                                  {nama}
                                </div>
                                <div style={{ fontSize: '0.80rem', color: 'var(--text-secondary, #64748b)' }}>
                                  {guru?.nip || `ID #${guru?.guru_id ?? '-'}`} • <strong style={{ color: '#2563eb' }}>{guru?.mapel || guru?.catatan || 'Dewan Guru'}</strong>
                                </div>
                                <div style={{ fontSize: '0.74rem', color: 'var(--emerald-600, #059669)', marginTop: '2px', display: 'flex', alignItems: 'center', gap: '4px' }}>
                                  <MapPin size={12} />
                                  <span>{lokasiInfo}</span>
                                </div>
                              </div>
                            </div>

                            <div style={{ textAlign: 'right', display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: '4px' }}>
                              <div style={{ fontSize: '0.88rem', fontWeight: 800, color: 'var(--text-main, #0f172a)' }}>
                                {waktu}
                              </div>
                              <span
                                style={{
                                  padding: '2px 8px',
                                  fontSize: '0.72rem',
                                  fontWeight: 700,
                                  borderRadius: '4px',
                                  backgroundColor: '#eff6ff',
                                  color: '#1d4ed8',
                                }}
                              >
                                {metode}
                              </span>
                            </div>
                          </div>
                        );
                      })
                    )}
                  </div>
                );
              })()}

              {/* TYPE 3: KAMERA ONLINE */}
              {type === 'kamera_online' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                  {kameraList.length === 0 ? (
                    <div style={{ padding: '40px 16px', textAlign: 'center', color: 'var(--text-secondary)' }}>
                      <div style={{ fontSize: '1.8rem', marginBottom: '8px' }}>📹</div>
                      <div style={{ fontWeight: 700, fontSize: '0.94rem', color: 'var(--text-main)', marginBottom: '4px' }}>
                        Belum Ada Kamera AI Terhubung
                      </div>
                      <div style={{ fontSize: '0.78rem' }}>Database mencatat 0 kamera aktif saat ini.</div>
                    </div>
                  ) : (
                    kameraList.map((cam, idx) => {
                      const isOnline = cam?.status === 'online' || cam?.status === 'active' || cam?.is_active === true;
                      const streamUrl = cam?.stream_url || cam?.url || '-';
                      const resolusi =
                        cam?.resolution_width && cam?.resolution_height
                          ? `${cam.resolution_width}x${cam.resolution_height}`
                          : (cam?.resolusi || 'Auto');
                      const pipeline = cam?.model_aktif || `${String(cam?.protokol || cam?.tipe || 'HTTP').toUpperCase()}`;

                      return (
                        <div
                          key={cam?.id ?? `cam-${idx}`}
                          style={{
                            padding: '16px 20px',
                            borderRadius: 'var(--radius-md, 10px)',
                            backgroundColor: 'var(--bg-app, #f8fafc)',
                            border: '1px solid var(--border-subtle, #e2e8f0)',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'space-between',
                            gap: '16px',
                          }}
                        >
                          <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                            <div
                              style={{
                                width: '46px',
                                height: '46px',
                                borderRadius: '12px',
                                backgroundColor: isOnline ? '#dcfce7' : '#fef3c7',
                                color: isOnline ? '#16a34a' : '#d97706',
                                display: 'flex',
                                alignItems: 'center',
                                justifyContent: 'center',
                                flexShrink: 0,
                              }}
                            >
                              <Video size={24} />
                            </div>
                            <div>
                              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                                <span style={{ fontWeight: 800, color: 'var(--text-main, #0f172a)', fontSize: '0.98rem' }}>
                                  {cam?.nama || `Kamera #${cam?.id ?? idx + 1}`}
                                </span>
                                <span
                                  style={{
                                    padding: '2px 8px',
                                    borderRadius: '9999px',
                                    fontSize: '0.70rem',
                                    fontWeight: 800,
                                    textTransform: 'uppercase',
                                    backgroundColor: isOnline ? '#16a34a' : '#f59e0b',
                                    color: '#ffffff',
                                  }}
                                >
                                  {cam?.status || (isOnline ? 'ACTIVE' : 'INACTIVE')}
                                </span>
                              </div>
                              <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary, #64748b)', fontFamily: 'monospace', marginTop: '3px', wordBreak: 'break-all' }}>
                                Stream: {streamUrl}
                              </div>
                              <div style={{ fontSize: '0.74rem', color: 'var(--text-secondary, #64748b)', marginTop: '2px' }}>
                                Lokasi: {cam?.lokasi || '-'} • Resolusi: {resolusi} • Pipeline: {pipeline}
                              </div>
                            </div>
                          </div>

                          <div style={{ textAlign: 'right', flexShrink: 0 }}>
                            <div style={{ fontSize: '1.10rem', fontWeight: 800, color: 'var(--emerald-600, #059669)' }}>
                              {cam?.fps ?? 15} FPS
                            </div>
                            {onNavigate && (
                              <button
                                onClick={() => {
                                  onClose();
                                  onNavigate('kamera_config');
                                }}
                                style={{
                                  marginTop: '6px',
                                  padding: '6px 12px',
                                  borderRadius: '6px',
                                  border: '1px solid var(--emerald-600, #059669)',
                                  backgroundColor: '#ffffff',
                                  color: 'var(--emerald-700, #047857)',
                                  fontSize: '0.76rem',
                                  fontWeight: 700,
                                  cursor: 'pointer',
                                }}
                              >
                                Konfigurasi
                              </button>
                            )}
                          </div>
                        </div>
                      );
                    })
                  )}
                </div>
              )}

              {/* TYPE 4: REKAP BULAN INI & PERIZINAN PENDING */}
              {type === 'rekap_izin' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '22px' }}>
                  {/* Badge Global Recap */}
                  <div
                    style={{
                      padding: '18px 22px',
                      borderRadius: '12px',
                      background: 'linear-gradient(135deg, #f0fdf4 0%, #ecfdf5 100%)',
                      border: '1px solid #bbf7d0',
                      display: 'grid',
                      gridTemplateColumns: 'repeat(auto-fit, minmax(130px, 1fr))',
                      gap: '16px',
                      textAlign: 'center',
                    }}
                  >
                    <div>
                      <div style={{ fontSize: '0.78rem', color: '#166534', fontWeight: 700, textTransform: 'uppercase' }}>
                        Total Pengajuan
                      </div>
                      <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#15803d' }}>
                        {perizinanList.length}
                      </div>
                      <div style={{ fontSize: '0.72rem', color: '#166534' }}>
                        Surat Izin
                      </div>
                    </div>

                    <div>
                      <div style={{ fontSize: '0.78rem', color: '#b45309', fontWeight: 700, textTransform: 'uppercase' }}>
                        Disetujui
                      </div>
                      <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#d97706' }}>
                        {perizinanList.filter((p) => p?.status === 'disetujui').length}
                      </div>
                      <div style={{ fontSize: '0.72rem', color: '#b45309' }}>
                        Izin Disetujui
                      </div>
                    </div>

                    <div>
                      <div style={{ fontSize: '0.78rem', color: '#991b1b', fontWeight: 700, textTransform: 'uppercase' }}>
                        Ditolak
                      </div>
                      <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#dc2626' }}>
                        {perizinanList.filter((p) => p?.status === 'ditolak').length}
                      </div>
                      <div style={{ fontSize: '0.72rem', color: '#991b1b' }}>
                        Pengajuan Ditolak
                      </div>
                    </div>

                    <div>
                      <div style={{ fontSize: '0.78rem', color: '#1e40af', fontWeight: 700, textTransform: 'uppercase' }}>
                        Izin Pending
                      </div>
                      <div style={{ fontSize: '1.8rem', fontWeight: 800, color: '#2563eb' }}>
                        {perizinanList.filter((p) => p?.status === 'pending').length}
                      </div>
                      <div style={{ fontSize: '0.72rem', color: '#1e40af' }}>
                        Memerlukan Approval
                      </div>
                    </div>
                  </div>

                  {/* Title Section Pending Approvals */}
                  <div>
                    <h4 style={{ margin: '0 0 12px 0', fontSize: '1rem', fontWeight: 800, color: 'var(--text-main, #0f172a)' }}>
                      Daftar Pengajuan Surat Izin Santri (Aksi Admin)
                    </h4>

                    <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                      {perizinanList.filter((p) => filterStatus === 'all' || p?.status === filterStatus).length === 0 ? (
                        <div style={{ padding: '40px 16px', textAlign: 'center', color: 'var(--text-secondary)' }}>
                          <div style={{ fontSize: '1.8rem', marginBottom: '8px' }}>📝</div>
                          <div style={{ fontWeight: 700, fontSize: '0.94rem', color: 'var(--text-main)', marginBottom: '4px' }}>
                            Tidak Ada Pengajuan Surat Izin
                          </div>
                          <div style={{ fontSize: '0.78rem' }}>Belum ada santri yang mengajukan izin (0 data pending).</div>
                        </div>
                      ) : (
                        perizinanList
                          .filter((p) => filterStatus === 'all' || p?.status === filterStatus)
                          .map((item, idx) => {
                            const pemohon = item?.santri_nama || item?.nama_santri || item?.guru_nama || 'Pemohon';
                            const subInfo = item?.kelas
                              ? `Kelas ${item.kelas}`
                              : item?.santri_nis
                              ? `NIS: ${item.santri_nis}`
                              : '';
                            const tglLabel =
                              item?.tanggal ||
                              (item?.tanggal_mulai && item?.tanggal_selesai
                                ? `${item.tanggal_mulai} s/d ${item.tanggal_selesai}`
                                : item?.tanggal_mulai || '-');

                            return (
                              <div
                                key={item?.id ?? `izin-${idx}`}
                                style={{
                                  padding: '16px 20px',
                                  borderRadius: 'var(--radius-md, 10px)',
                                  backgroundColor: '#ffffff',
                                  border: item?.status === 'pending' ? '1px solid #f59e0b' : '1px solid #e2e8f0',
                                  boxShadow: item?.status === 'pending' ? '0 4px 12px rgba(245, 158, 11, 0.12)' : 'none',
                                  display: 'flex',
                                  flexDirection: 'column',
                                  gap: '12px',
                                }}
                              >
                                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px' }}>
                                  <div>
                                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                                      <span style={{ fontWeight: 800, fontSize: '0.96rem', color: 'var(--text-main, #0f172a)' }}>
                                        {pemohon}
                                      </span>
                                      {subInfo && (
                                        <span style={{ fontSize: '0.80rem', color: 'var(--emerald-700, #047857)', fontWeight: 700 }}>
                                          {subInfo}
                                        </span>
                                      )}
                                    </div>
                                    <div style={{ fontSize: '0.76rem', color: 'var(--text-secondary, #64748b)', marginTop: '2px' }}>
                                      {item?.diajukan_oleh ? `Diajukan: ${item.diajukan_oleh} • ` : ''}Tanggal: {tglLabel}
                                    </div>
                                  </div>

                                  <span
                                    style={{
                                      padding: '4px 10px',
                                      borderRadius: '6px',
                                      fontSize: '0.74rem',
                                      fontWeight: 800,
                                      textTransform: 'uppercase',
                                      backgroundColor:
                                        item?.status === 'pending'
                                          ? '#fef3c7'
                                          : item?.status === 'disetujui'
                                          ? '#dcfce7'
                                          : '#fee2e2',
                                      color:
                                        item?.status === 'pending'
                                          ? '#b45309'
                                          : item?.status === 'disetujui'
                                          ? '#15803d'
                                          : '#b91c1c',
                                    }}
                                  >
                                    {item?.status === 'pending' ? 'Menunggu Persetujuan' : (item?.status || '-')}
                                  </span>
                                </div>

                                <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary, #334155)', lineHeight: 1.5, backgroundColor: 'var(--bg-app, #f8fafc)', padding: '10px 14px', borderRadius: '8px' }}>
                                  <strong style={{ color: 'var(--text-main, #0f172a)' }}>[{item?.tipe || item?.tipe_izin || 'Izin'}]</strong>: {item?.alasan || '-'}
                                  <div style={{ fontSize: '0.76rem', color: '#64748b', marginTop: '4px' }}>
                                    Selesai / Kembali ke pondok: <strong>{item?.tanggal_selesai || item?.jam_kembali || '-'}</strong>
                                  </div>
                                </div>

                                {/* Action Buttons for Pending Status */}
                                {item?.status === 'pending' && typeof item?.id === 'number' && (
                                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'flex-end', gap: '10px', marginTop: '4px' }}>
                                    <button
                                      onClick={() => handleRejectIzin(item.id)}
                                      style={{
                                        padding: '8px 16px',
                                        borderRadius: '8px',
                                        border: '1px solid #ef4444',
                                        backgroundColor: '#ffffff',
                                        color: '#dc2626',
                                        fontWeight: 700,
                                        fontSize: '0.82rem',
                                        display: 'inline-flex',
                                        alignItems: 'center',
                                        gap: '6px',
                                        cursor: 'pointer',
                                      }}
                                    >
                                      <XCircle size={16} />
                                      <span>Tolak (Reject)</span>
                                    </button>

                                    <button
                                      onClick={() => handleApproveIzin(item.id)}
                                      style={{
                                        padding: '8px 18px',
                                        borderRadius: '8px',
                                        border: 'none',
                                        background: 'linear-gradient(135deg, #059669 0%, #047857 100%)',
                                        color: '#ffffff',
                                        fontWeight: 700,
                                        fontSize: '0.82rem',
                                        display: 'inline-flex',
                                        alignItems: 'center',
                                        gap: '6px',
                                        cursor: 'pointer',
                                        boxShadow: '0 2px 6px rgba(5, 150, 105, 0.3)',
                                      }}
                                    >
                                      <CheckCircle2 size={16} />
                                      <span>Setujui (Approve)</span>
                                    </button>
                                  </div>
                                )}
                              </div>
                            );
                          })
                      )}
                    </div>
                  </div>
                </div>
              )}
            </>
          )}
        </div>

        {/* Modal Footer */}
        <div
          style={{
            padding: '14px 24px',
            backgroundColor: 'var(--bg-app, #f8fafc)',
            borderTop: '1px solid var(--border-subtle, #e2e8f0)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary, #64748b)' }}>
            Pesantren AI Attendance System — Data sinkron dengan PostgreSQL & YOLOv8 Engine
          </span>

          <button
            onClick={onClose}
            style={{
              padding: '8px 20px',
              borderRadius: '8px',
              border: '1px solid var(--border-subtle, #cbd5e1)',
              backgroundColor: '#ffffff',
              color: 'var(--text-main, #0f172a)',
              fontWeight: 700,
              fontSize: '0.84rem',
              cursor: 'pointer',
            }}
          >
            Tutup
          </button>
        </div>
      </div>
    </div>
  );
};

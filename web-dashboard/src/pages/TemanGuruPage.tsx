// web-dashboard/src/pages/TemanGuruPage.tsx
// Halaman Khusus Santri: Teman Sekelas (Murni Data Santri Satu Rombel)

import React, { useState, useEffect } from 'react';
import {
  Users,
  Search,
  BookOpen,
  RefreshCw,
  Sparkles,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { api } from '../services/api';
import type { Santri, ApiResponse } from '../types';

export const TemanGuruPage: React.FC = () => {
  const { user } = useAuth();

  // Teman Sekelas state
  const [temanList, setTemanList] = useState<Santri[]>([]);
  const [currentKelasId, setCurrentKelasId] = useState<number | string | null>(null);
  const [namaKelas, setNamaKelas] = useState<string>('Kelas Pembelajaran');
  const [totalTeman, setTotalTeman] = useState<number>(0);
  const [searchTeman, setSearchTeman] = useState<string>('');
  const [loadingTeman, setLoadingTeman] = useState<boolean>(true);

  const fetchTeman = async () => {
    setLoadingTeman(true);
    let resolvedKelasId = currentKelasId;

    try {
      // 1. Panggil endpoint resmi teman-sekelas
      const res = await api.get<any>('/santri/teman-sekelas');
      if (res && res.data && Array.isArray(res.data)) {
        if (res.kelas_id) {
          resolvedKelasId = res.kelas_id;
          setCurrentKelasId(res.kelas_id);
        }
        if (res.nama_kelas && res.nama_kelas !== '-') {
          setNamaKelas(res.nama_kelas);
        }

        // Filter ketat: HANYA role == 'santri' DAN ID kelas yang sama
        const santriClassmates = res.data.filter((item: any) => {
          const role = (item.role || item.role_nama || '').toLowerCase();
          if (role && role !== 'santri') return false;
          if (['guru', 'admin', 'administrator', 'staf', 'staff', 'wali', 'wali_santri'].includes(role)) return false;
          if (item.nip || item.bidang_studi || item.spesialisasi) return false;
          if (resolvedKelasId && item.kelas_id && String(item.kelas_id) !== String(resolvedKelasId)) return false;
          return true;
        });

        setTemanList(santriClassmates);
        setTotalTeman(santriClassmates.length);
        setLoadingTeman(false);
        return;
      }
    } catch (e) {
      console.warn('Endpoint /santri/teman-sekelas gagal, menggunakan fallback terfilter:', e);
    }

    // 2. Fallback: Jika endpoint spesifik gagal, pastikan HANYA memanggil /santri/?kelas_id=X (BUKAN /users/all)
    try {
      // Jika ID kelas belum terdeteksi, cari data santri milik user yang sedang login
      if (!resolvedKelasId && user) {
        try {
          const mySantriRes = await api.get<ApiResponse<Santri[]>>(`/santri/?search=${encodeURIComponent(user.nama_lengkap || user.username)}`);
          if (mySantriRes && mySantriRes.data && mySantriRes.data.length > 0) {
            const me = mySantriRes.data.find((s) => s.user_id === user.id || s.nama_lengkap === user.nama_lengkap) || mySantriRes.data[0];
            if (me.kelas_id) {
              resolvedKelasId = me.kelas_id;
              setCurrentKelasId(me.kelas_id);
              if (me.kelas_nama) setNamaKelas(me.kelas_nama);
            }
          }
        } catch (_) {}
      }

      // Pastikan URL dan query parameter spesifik kelas_id
      const queryUrl = resolvedKelasId
        ? `/santri/?kelas_id=${resolvedKelasId}&per_page=100`
        : '/santri/?per_page=100';

      const fallbackRes = await api.get<ApiResponse<Santri[]>>(queryUrl);
      if (fallbackRes && fallbackRes.data && Array.isArray(fallbackRes.data)) {
        // Filter ketat: HANYA role santri & kelas_id yang sama
        const santriClassmates = fallbackRes.data.filter((item: any) => {
          const role = (item.role || item.role_nama || '').toLowerCase();
          if (role && role !== 'santri') return false;
          if (['guru', 'admin', 'administrator', 'staf', 'staff', 'wali', 'wali_santri'].includes(role)) return false;
          if (item.nip || item.bidang_studi || item.spesialisasi) return false;
          if (resolvedKelasId && item.kelas_id && String(item.kelas_id) !== String(resolvedKelasId)) return false;
          return true;
        });

        setTemanList(santriClassmates);
        setTotalTeman(santriClassmates.length);
        if (santriClassmates.length > 0 && santriClassmates[0].kelas_nama) {
          setNamaKelas(santriClassmates[0].kelas_nama);
        }
      } else {
        setTemanList([]);
        setTotalTeman(0);
      }
    } catch (e) {
      console.error('Gagal mengambil data teman:', e);
      setTemanList([]);
      setTotalTeman(0);
    } finally {
      setLoadingTeman(false);
    }
  };

  useEffect(() => {
    fetchTeman();
  }, []);

  // Filter tampilan: Pastikan murni role 'santri' dan kelas yang sama
  const filteredTeman = temanList.filter((s: any) => {
    // 1. Blokir jika bukan role santri
    const role = (s.role || s.role_nama || '').toLowerCase();
    if (role && role !== 'santri') return false;
    if (['guru', 'admin', 'administrator', 'staf', 'staff', 'wali', 'wali_santri'].includes(role)) return false;

    // 2. Blokir jika mengandung atribut guru/staf
    if (s.nip || s.bidang_studi || s.spesialisasi) return false;

    // 3. Pastikan ID kelas sama persis dengan santri login
    if (currentKelasId && s.kelas_id && String(s.kelas_id) !== String(currentKelasId)) {
      return false;
    }

    // 4. Pencarian nama atau NIS
    const q = searchTeman.toLowerCase().trim();
    if (!q) return true;
    return (
      (s.nama_lengkap || '').toLowerCase().includes(q) ||
      (s.nis || '').toLowerCase().includes(q)
    );
  });

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      {/* Top Banner Card */}
      <div
        className="card"
        style={{
          padding: '24px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '16px',
        }}
      >
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
            <span
              style={{
                width: '38px',
                height: '38px',
                borderRadius: 'var(--radius-md)',
                backgroundColor: 'var(--emerald-100)',
                color: 'var(--emerald-700)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Users size={22} />
            </span>
            <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)' }}>
              Data Teman Sekelas
            </h2>
          </div>
          <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            Daftar lengkap kawan satu rombongan belajar (rombel)
          </p>
        </div>

        {/* Count Badge */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', backgroundColor: 'var(--bg-app)', padding: '6px 14px', borderRadius: '12px', border: '1px solid var(--border-subtle)' }}>
          <Users size={16} color="var(--emerald-600)" />
          <span style={{ fontSize: '0.86rem', fontWeight: 700, color: 'var(--text-main)' }}>
            {totalTeman} Santri Terdaftar
          </span>
        </div>
      </div>

      {/* Kelas Banner */}
      <div
        className="card"
        style={{
          padding: '20px 24px',
          background: 'linear-gradient(135deg, #041C10 0%, #0B3B24 100%)',
          color: '#ffffff',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          borderRadius: '16px',
          border: '1px solid #D4AF37',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div
            style={{
              width: '46px',
              height: '46px',
              borderRadius: '50%',
              backgroundColor: 'rgba(212, 175, 55, 0.2)',
              border: '1.5px solid #D4AF37',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#FDE68A',
            }}
          >
            <BookOpen size={24} />
          </div>
          <div>
            <h3 style={{ fontSize: '1.15rem', fontWeight: 800, margin: 0, color: '#ffffff' }}>
              {namaKelas}
            </h3>
            <span style={{ fontSize: '0.80rem', color: '#FDE68A', fontWeight: 600 }}>
              Total {totalTeman} Santri Terdaftar di Kelas Ini
            </span>
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <span className="badge badge-gold" style={{ display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
            <Sparkles size={12} />
            Semester Berjalan
          </span>
        </div>
      </div>

      {/* Search Bar */}
      <div
        className="card"
        style={{
          padding: '14px 20px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '12px',
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            backgroundColor: 'var(--bg-app)',
            padding: '8px 14px',
            borderRadius: 'var(--radius-md)',
            border: '1px solid var(--border-subtle)',
            width: '100%',
            maxWidth: '400px',
          }}
        >
          <Search size={16} color="var(--text-muted)" />
          <input
            type="text"
            placeholder="Cari nama teman atau NIS..."
            value={searchTeman}
            onChange={(e) => setSearchTeman(e.target.value)}
            style={{ border: 'none', background: 'transparent', outline: 'none', width: '100%', fontSize: '0.86rem' }}
          />
        </div>
        <button onClick={fetchTeman} className="btn btn-secondary btn-sm">
          <RefreshCw size={14} />
          <span>Refresh</span>
        </button>
      </div>

      {/* Table Teman Sekelas (Murni Data Santri) */}
      <div className="card" style={{ overflow: 'hidden' }}>
        <div className="table-responsive">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ width: '48px' }}>#</th>
                <th>Nama Santri</th>
                <th>NIS</th>
                <th>Kelas</th>
                <th>Jenis Kelamin</th>
                <th style={{ textAlign: 'center' }}>Status</th>
              </tr>
            </thead>
            <tbody>
              {loadingTeman ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                    <RefreshCw size={18} className="animate-spin" style={{ display: 'inline', marginRight: '8px' }} />
                    Memuat data teman sekelas...
                  </td>
                </tr>
              ) : filteredTeman.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', padding: '36px', color: 'var(--text-secondary)' }}>
                    Belum ada data
                  </td>
                </tr>
              ) : (
                filteredTeman.map((s, idx) => (
                  <tr key={s.id}>
                    <td>{idx + 1}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <div
                          style={{
                            width: '32px',
                            height: '32px',
                            borderRadius: '50%',
                            backgroundColor: 'var(--emerald-50)',
                            color: 'var(--emerald-700)',
                            fontWeight: 800,
                            fontSize: '0.85rem',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                          }}
                        >
                          {(s.nama_lengkap || 'S').charAt(0).toUpperCase()}
                        </div>
                        <span style={{ fontWeight: 700, color: 'var(--text-main)' }}>{s.nama_lengkap}</span>
                      </div>
                    </td>
                    <td>
                      <span style={{ fontFamily: 'monospace', fontWeight: 600 }}>{s.nis || '-'}</span>
                    </td>
                    <td>{s.kelas_nama || namaKelas}</td>
                    <td>
                      <span
                        style={{
                          display: 'inline-block',
                          padding: '2px 8px',
                          borderRadius: '4px',
                          fontSize: '0.78rem',
                          fontWeight: 600,
                          backgroundColor: (s.jenis_kelamin || '').toLowerCase().includes('laki') ? '#EFF6FF' : '#FDF2F8',
                          color: (s.jenis_kelamin || '').toLowerCase().includes('laki') ? '#1D4ED8' : '#DB2777',
                        }}
                      >
                        {(s.jenis_kelamin || '').toLowerCase().includes('laki') ? 'Laki-laki' : 'Perempuan'}
                      </span>
                    </td>
                    <td style={{ textAlign: 'center' }}>
                      <span className="badge badge-emerald">Aktif Belajar</span>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};

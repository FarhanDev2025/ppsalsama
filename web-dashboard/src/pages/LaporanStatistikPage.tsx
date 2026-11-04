import React, { useState, useEffect } from 'react';
import {
  BarChart3,
  Calendar,
  Users,
  GraduationCap,
  Sparkles,
  CheckCircle2,
  Clock,
  AlertTriangle,
  FileSpreadsheet,
  FileText,
  RefreshCw,
  Search,
} from 'lucide-react';
import { api } from '../services/api';
import type { PresensiRecord, AbsensiGuruRecord, Kelas, ApiResponse } from '../types';

interface SummaryStats {
  totalSantri: number;
  santriHadir: number;
  santriTerlambat: number;
  santriIzin: number;
  santriSakit: number;
  santriAlpa: number;
  persentaseSantri: number;
  totalGuru: number;
  guruHadir: number;
  persentaseGuru: number;
  avgAiConfidence: number;
}

export const LaporanStatistikPage: React.FC = () => {
  const [dateRangePreset, setDateRangePreset] = useState<'today' | 'week' | 'month' | 'custom'>('week');
  const [startDate, setStartDate] = useState<string>(() => {
    const d = new Date();
    d.setDate(d.getDate() - 7);
    return d.toISOString().split('T')[0];
  });
  const [endDate, setEndDate] = useState<string>(() => new Date().toISOString().split('T')[0]);

  const [kelasList, setKelasList] = useState<Kelas[]>([]);
  const [selectedKelas, setSelectedKelas] = useState<string>('all');
  const [activeCategory, setActiveCategory] = useState<'santri' | 'guru'>('santri');
  const [searchKeyword, setSearchKeyword] = useState<string>('');

  const [santriData, setSantriData] = useState<PresensiRecord[]>([]);
  const [guruData, setGuruData] = useState<AbsensiGuruRecord[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [exporting, setExporting] = useState<boolean>(false);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 4000);
  };

  // Set date ranges according to presets
  const handlePresetChange = (preset: 'today' | 'week' | 'month') => {
    setDateRangePreset(preset);
    const today = new Date();
    const endStr = today.toISOString().split('T')[0];
    setEndDate(endStr);

    if (preset === 'today') {
      setStartDate(endStr);
    } else if (preset === 'week') {
      const d = new Date();
      d.setDate(d.getDate() - 7);
      setStartDate(d.toISOString().split('T')[0]);
    } else if (preset === 'month') {
      const d = new Date();
      d.setDate(d.getDate() - 30);
      setStartDate(d.toISOString().split('T')[0]);
    }
  };

  // Fetch initial classes
  useEffect(() => {
    api.get<ApiResponse<Kelas[]>>('/kelas/?per_page=50')
      .then((res) => {
        if (res && res.data) setKelasList(res.data);
      })
      .catch((err) => console.error('Gagal mengambil kelas:', err));
  }, []);

  // Fetch report data
  const fetchData = async () => {
    setLoading(true);
    try {
      let santriUrl = `/presensi-santri/?per_page=100&tanggal_mulai=${startDate}&tanggal_selesai=${endDate}`;
      if (selectedKelas !== 'all') santriUrl += `&kelas_id=${selectedKelas}`;

      const [resSantri, resGuru] = await Promise.all([
        api.get<ApiResponse<PresensiRecord[]>>(santriUrl).catch(() => ({ data: [] })),
        api.get<ApiResponse<AbsensiGuruRecord[]>>(`/presensi-guru/?per_page=100`).catch(() => ({ data: [] })),
      ]);

      setSantriData(resSantri.data || []);
      setGuruData(resGuru.data || []);
    } catch (err) {
      console.error('Error fetching laporan data:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchData();
  }, [startDate, endDate, selectedKelas]);

  // Compute calculated statistics
  const stats: SummaryStats = React.useMemo(() => {
    const totalSantriRecords = santriData.length;
    const hadir = santriData.filter((r) => r.status === 'hadir').length;
    const terlambat = santriData.filter((r) => r.status === 'terlambat').length;
    const izin = santriData.filter((r) => r.status === 'izin').length;
    const sakit = santriData.filter((r) => r.status === 'sakit').length;
    const alpa = santriData.filter((r) => r.status === 'tidak_hadir').length;
    const masuk = hadir + terlambat;
    const persentaseSantri = totalSantriRecords > 0 ? Math.round((masuk / totalSantriRecords) * 100) : 0;

    const totalGuruRecords = guruData.length;
    const guruHadir = guruData.filter((r) => r.status === 'hadir' || r.status === 'terlambat').length;
    const persentaseGuru = totalGuruRecords > 0 ? Math.round((guruHadir / totalGuruRecords) * 100) : 0;

    const scores = santriData
      .map((r) => r.similarity_score || r.confidence_score)
      .filter((s): s is number => typeof s === 'number' && s > 0);
    const avgAi = (totalSantriRecords > 0 && scores.length > 0)
      ? (scores.reduce((a, b) => a + b, 0) / scores.length) * 100
      : 0;

    return {
      totalSantri: totalSantriRecords,
      santriHadir: hadir,
      santriTerlambat: terlambat,
      santriIzin: izin,
      santriSakit: sakit,
      santriAlpa: alpa,
      persentaseSantri,
      totalGuru: totalGuruRecords,
      guruHadir,
      persentaseGuru,
      avgAiConfidence: scores.length > 0 ? Math.round(avgAi * 10) / 10 : 0,
    };
  }, [santriData, guruData]);

  // Client-Side Export to CSV
  // Client-Side Export to CSV (Format Siap Cetak Sesuai Standar Mutlak)
  const handleExportCSV = () => {
    try {
      setExporting(true);
      let csvContent = '\uFEFF'; // UTF-8 BOM for Microsoft Excel

      const kelasNamaStr = selectedKelas === 'all'
        ? 'Semua Kelas'
        : (kelasList.find((k) => String(k.id) === selectedKelas)?.nama_kelas || 'Kelas Terpilih');
      
      const filterLabel = dateRangePreset === 'today'
        ? 'REKAP HARIAN'
        : dateRangePreset === 'month'
        ? 'REKAP BULANAN'
        : 'REKAP BULANAN / TAHUNAN';

      const cetakTime = new Date().toLocaleString('id-ID', {
        day: '2-digit', month: 'long', year: 'numeric',
        hour: '2-digit', minute: '2-digit', second: '2-digit',
      }) + ' WIB';

      const periodeDetail = `${startDate} s/d ${endDate}`;

      if (activeCategory === 'santri') {
        const lines: string[] = [
          `"JUDUL LAPORAN: REKAPITULASI PRESENSI KBM SANTRI (${filterLabel})"`,
          `"HARI / TANGGAL / BULAN / TAHUN: ${periodeDetail}"`,
          `"KELAS / ROMBEL: ${kelasNamaStr}"`,
          `"TANGGAL CETAK: ${cetakTime}"`,
          '', // 1 baris kosong
          '"No","NIS","Nama Santri","Kelas","Hari/Tanggal","Jam Deteksi Masuk","Status Kehadiran","Keterangan"',
        ];

        let hadirCount = 0;
        let izinCount = 0;
        let sakitCount = 0;
        let alpaCount = 0;

        filteredSantri.forEach((r, idx) => {
          const stat = (r.status || 'HADIR').toUpperCase();
          if (stat === 'HADIR' || stat === 'TERLAMBAT') hadirCount++;
          else if (stat === 'IZIN') izinCount++;
          else if (stat === 'SAKIT') sakitCount++;
          else alpaCount++;

          const jamMasuk = r.waktu_masuk ? new Date(r.waktu_masuk).toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }) + ' WIB' : '-';
          const ket = r.catatan || (r.similarity_score ? `ArcFace AI (${(r.similarity_score * 100).toFixed(1)}%)` : 'CCTV Presensi');

          lines.push(
            `${idx + 1},"${r.santri_nis || '-'}","${r.santri_nama || '-'}","${r.kelas_nama || kelasNamaStr}","${r.tanggal}","${jamMasuk}","${stat}","${ket}"`
          );
        });

        // Ringkasan Total di Bawah Tabel
        lines.push('');
        lines.push('"RINGKASAN TOTAL REKAPITULASI PRESENSI KBM"');
        lines.push(`"Total Hadir",${hadirCount}`);
        lines.push(`"Total Izin",${izinCount}`);
        lines.push(`"Total Sakit",${sakitCount}`);
        lines.push(`"Total Alpa",${alpaCount}`);
        lines.push(`"Total Keseluruhan Log",${filteredSantri.length}`);

        csvContent += lines.join('\r\n');
      } else {
        const lines: string[] = [
          `"JUDUL LAPORAN: REKAPITULASI PRESENSI GURU / ASATIDZ (${filterLabel})"`,
          `"PERIODE: ${periodeDetail}"`,
          `"TANGGAL CETAK: ${cetakTime}"`,
          '',
          '"No","Tanggal","Waktu Presensi","Nama Guru","Status Kehadiran","Koordinat","Catatan"',
        ];

        filteredGuru.forEach((r, idx) => {
          const jam = r.waktu ? new Date(r.waktu).toLocaleTimeString('id-ID') : '-';
          const koordinat = r.latitude && r.longitude ? `${r.latitude}, ${r.longitude}` : '-';
          lines.push(
            `${idx + 1},"${r.tanggal}","${jam}","${r.guru_nama || 'Asatidz'}","${r.status.toUpperCase()}","${koordinat}","${r.catatan || '-'}"`
          );
        });

        csvContent += lines.join('\r\n');
      }

      const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.setAttribute('href', url);
      link.setAttribute('download', `Rekap_Presensi_${activeCategory.toUpperCase()}_${startDate}_sd_${endDate}.csv`);
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);

      showToast('success', `Laporan siap cetak (${activeCategory.toUpperCase()}) berhasil diekspor ke CSV.`);
    } catch (err: any) {
      showToast('error', `Gagal mengekspor data: ${err.message}`);
    } finally {
      setExporting(false);
    }
  };

  // Client-Side Export to Excel Siap Cetak (Print-Ready)
  const handleExportExcel = () => {
    try {
      setExporting(true);

      const kelasNamaStr = selectedKelas === 'all'
        ? 'Semua Kelas'
        : (kelasList.find((k) => String(k.id) === selectedKelas)?.nama_kelas || 'Kelas Terpilih');
      
      const filterLabel = dateRangePreset === 'today'
        ? 'REKAP HARIAN'
        : dateRangePreset === 'month'
        ? 'REKAP BULANAN'
        : 'REKAP BULANAN / TAHUNAN';

      const cetakTime = new Date().toLocaleString('id-ID', {
        day: '2-digit', month: 'long', year: 'numeric',
        hour: '2-digit', minute: '2-digit', second: '2-digit',
      }) + ' WIB';

      const periodeDetail = `${startDate} s/d ${endDate}`;

      let tableHtml = `<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">
      <head>
        <meta http-equiv="content-type" content="application/vnd.ms-excel; charset=UTF-8">
        <style>
          body { font-family: Calibri, Arial, sans-serif; padding: 20px; }
          .header-box { margin-bottom: 20px; }
          .title { font-size: 16pt; font-weight: bold; color: #064E3B; }
          .meta { font-size: 11pt; color: #333333; margin-top: 4px; }
          table { border-collapse: collapse; width: 100%; margin-top: 15px; }
          th { background-color: #064E3B; color: #ffffff; padding: 10px 8px; border: 1px solid #042f24; font-size: 10pt; text-align: left; }
          td { padding: 8px; border: 1px solid #cbd5e1; font-size: 10pt; }
          .text-center { text-align: center; }
          .summary-card { margin-top: 25px; border-collapse: collapse; width: 350px; }
          .summary-card th { background-color: #065F46; color: white; padding: 8px; font-size: 10pt; }
          .summary-card td { padding: 6px 10px; border: 1px solid #cbd5e1; font-size: 10pt; }
        </style>
      </head>
      <body>
        <div class="header-box">
          <div class="title">REKAPITULASI PRESENSI KBM SANTRI (${filterLabel})</div>
          <div class="meta"><b>HARI / TANGGAL / BULAN / TAHUN:</b> ${periodeDetail}</div>
          <div class="meta"><b>KELAS / ROMBEL:</b> ${kelasNamaStr}</div>
          <div class="meta"><b>TANGGAL CETAK:</b> ${cetakTime}</div>
        </div>
        <br/>
      `;

      if (activeCategory === 'santri') {
        tableHtml += `
          <table>
            <thead>
              <tr>
                <th class="text-center" style="width: 40px;">No</th>
                <th style="width: 120px;">NIS</th>
                <th style="width: 220px;">Nama Santri</th>
                <th style="width: 120px;">Kelas</th>
                <th style="width: 130px;">Hari/Tanggal</th>
                <th style="width: 130px;">Jam Deteksi Masuk</th>
                <th style="width: 110px;">Status Kehadiran</th>
                <th>Keterangan</th>
              </tr>
            </thead>
            <tbody>
        `;

        let hadirCount = 0;
        let izinCount = 0;
        let sakitCount = 0;
        let alpaCount = 0;

        filteredSantri.forEach((r, idx) => {
          const stat = (r.status || 'HADIR').toUpperCase();
          if (stat === 'HADIR' || stat === 'TERLAMBAT') hadirCount++;
          else if (stat === 'IZIN') izinCount++;
          else if (stat === 'SAKIT') sakitCount++;
          else alpaCount++;

          const jamMasuk = r.waktu_masuk ? new Date(r.waktu_masuk).toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }) + ' WIB' : '-';
          const ket = r.catatan || (r.similarity_score ? `ArcFace AI (${(r.similarity_score * 100).toFixed(1)}%)` : 'CCTV Presensi');

          tableHtml += `
            <tr>
              <td class="text-center">${idx + 1}</td>
              <td style="mso-number-format:'\\@';">${r.santri_nis || '-'}</td>
              <td><b>${r.santri_nama || '-'}</b></td>
              <td>${r.kelas_nama || kelasNamaStr}</td>
              <td>${r.tanggal}</td>
              <td>${jamMasuk}</td>
              <td><b>${stat}</b></td>
              <td>${ket}</td>
            </tr>
          `;
        });

        tableHtml += `
            </tbody>
          </table>
          <br/>
          <table class="summary-card">
            <thead>
              <tr><th colspan="2">RINGKASAN TOTAL KEHADIRAN</th></tr>
            </thead>
            <tbody>
              <tr><td>Total Hadir / Masuk</td><td><b>${hadirCount}</b></td></tr>
              <tr><td>Total Izin</td><td><b>${izinCount}</b></td></tr>
              <tr><td>Total Sakit</td><td><b>${sakitCount}</b></td></tr>
              <tr><td>Total Alpa</td><td><b>${alpaCount}</b></td></tr>
              <tr style="background:#f1f5f9;"><td><b>Total Akumulasi Log</b></td><td><b>${filteredSantri.length}</b></td></tr>
            </tbody>
          </table>
        `;
      } else {
        tableHtml += `
          <table>
            <thead>
              <tr>
                <th class="text-center">No</th>
                <th>Tanggal</th>
                <th>Waktu</th>
                <th>Nama Guru / Asatidz</th>
                <th>Status</th>
                <th>Koordinat GPS</th>
                <th>Catatan</th>
              </tr>
            </thead>
            <tbody>
        `;
        filteredGuru.forEach((r, idx) => {
          tableHtml += `
            <tr>
              <td class="text-center">${idx + 1}</td>
              <td>${r.tanggal}</td>
              <td>${r.waktu ? new Date(r.waktu).toLocaleTimeString('id-ID') : '-'}</td>
              <td>${r.guru_nama || 'Asatidz'}</td>
              <td><b>${r.status.toUpperCase()}</b></td>
              <td>${r.latitude && r.longitude ? `${r.latitude}, ${r.longitude}` : '-'}</td>
              <td>${r.catatan || '-'}</td>
            </tr>
          `;
        });
        tableHtml += `</tbody></table>`;
      }

      tableHtml += `</body></html>`;

      const blob = new Blob([tableHtml], { type: 'application/vnd.ms-excel;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.setAttribute('href', url);
      link.setAttribute('download', `Laporan_Siap_Cetak_${activeCategory.toUpperCase()}_${startDate}_sd_${endDate}.xls`);
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);

      showToast('success', `Dokumen siap cetak Excel (${activeCategory.toUpperCase()}) berhasil diunduh.`);
    } catch (err: any) {
      showToast('error', `Gagal mengekspor Excel: ${err.message}`);
    } finally {
      setExporting(false);
    }
  };

  // Filter lists with search keyword
  const filteredSantri = santriData.filter((r) => {
    if (!searchKeyword.trim()) return true;
    const kw = searchKeyword.toLowerCase();
    return (
      (r.santri_nama && r.santri_nama.toLowerCase().includes(kw)) ||
      (r.santri_nis && r.santri_nis.toLowerCase().includes(kw)) ||
      (r.kelas_nama && r.kelas_nama.toLowerCase().includes(kw))
    );
  });

  const filteredGuru = guruData.filter((r) => {
    if (!searchKeyword.trim()) return true;
    const kw = searchKeyword.toLowerCase();
    return (
      (r.guru_nama && r.guru_nama.toLowerCase().includes(kw)) ||
      (r.catatan && r.catatan.toLowerCase().includes(kw))
    );
  });

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* Toast Feedback */}
      {feedback && (
        <div
          style={{
            position: 'fixed',
            top: '24px',
            right: '24px',
            zIndex: 9999,
            padding: '14px 20px',
            borderRadius: '12px',
            backgroundColor: feedback.type === 'success' ? 'var(--emerald-800)' : 'var(--danger-color)',
            color: '#fff',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
            boxShadow: '0 10px 25px rgba(0,0,0,0.2)',
            animation: 'slideDown 0.3s ease',
          }}
        >
          {feedback.type === 'success' ? <CheckCircle2 size={20} /> : <AlertTriangle size={20} />}
          <span style={{ fontSize: '0.92rem', fontWeight: 600 }}>{feedback.message}</span>
        </div>
      )}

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
              <BarChart3 size={20} />
            </span>
            <h1 style={{ fontSize: '1.6rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
              Rekapitulasi & Laporan Statistik
            </h1>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', margin: 0 }}>
            Analitik tren kehadiran santri & asatidz, metrik akurasi biometrik AI, serta ekspor file laporan formal.
          </p>
        </div>

        {/* Export Buttons */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <button
            onClick={fetchData}
            disabled={loading}
            className="btn btn-secondary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
            title="Muat ulang data"
          >
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
            Segarkan
          </button>

          <button
            onClick={handleExportCSV}
            disabled={exporting || loading}
            className="btn btn-secondary"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              borderColor: 'var(--emerald-600)',
              color: 'var(--emerald-800)',
            }}
          >
            <FileText size={16} />
            Ekspor CSV
          </button>

          <button
            onClick={handleExportExcel}
            disabled={exporting || loading}
            className="btn btn-primary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}
          >
            <FileSpreadsheet size={16} />
            Ekspor Excel (.xls)
          </button>
        </div>
      </div>

      {/* KPI Statistic Cards */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))',
          gap: '16px',
        }}
      >
        {/* Santri Attendance Rate */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(13, 92, 58, 0.1)',
              color: 'var(--emerald-600)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Users size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Kehadiran Santri
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {stats.persentaseSantri}%
              </span>
              <span style={{ fontSize: '0.82rem', color: 'var(--emerald-700)', fontWeight: 600 }}>
                {stats.santriHadir + stats.santriTerlambat} / {stats.totalSantri}
              </span>
            </div>
            {/* Progress Bar */}
            <div style={{ width: '100%', height: '6px', background: '#e2e8f0', borderRadius: '4px', marginTop: '8px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${stats.persentaseSantri}%`,
                  height: '100%',
                  background: 'var(--emerald-600)',
                  borderRadius: '4px',
                }}
              />
            </div>
          </div>
        </div>

        {/* Guru Attendance Rate */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(217, 119, 6, 0.1)',
              color: 'var(--gold-600)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <GraduationCap size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Kehadiran Asatidz
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {stats.persentaseGuru}%
              </span>
              <span style={{ fontSize: '0.82rem', color: 'var(--gold-700)', fontWeight: 600 }}>
                {stats.guruHadir} tercatat
              </span>
            </div>
            <div style={{ width: '100%', height: '6px', background: '#e2e8f0', borderRadius: '4px', marginTop: '8px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${stats.persentaseGuru}%`,
                  height: '100%',
                  background: 'var(--gold-500)',
                  borderRadius: '4px',
                }}
              />
            </div>
          </div>
        </div>

        {/* ArcFace AI Accuracy */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(59, 130, 246, 0.1)',
              color: '#2563eb',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Sparkles size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Akurasi Biometrik ArcFace
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {stats.totalSantri === 0 || stats.avgAiConfidence === 0 ? '0%' : `${stats.avgAiConfidence}%`}
              </span>
              <span
                className={`badge ${stats.totalSantri > 0 && stats.avgAiConfidence > 0 ? 'badge-emerald' : 'badge-slate'}`}
                style={{ fontSize: '0.72rem' }}
              >
                {stats.totalSantri > 0 && stats.avgAiConfidence > 0 ? 'Cosine High' : 'N/A'}
              </span>
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
              {stats.totalSantri > 0 && stats.avgAiConfidence > 0
                ? 'Threshold matching \u2265 0.60'
                : 'Belum ada transaksi absensi terdata'}
            </span>
          </div>
        </div>

        {/* Total Events Recorded */}
        <div className="card" style={{ padding: '20px', display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div
            style={{
              width: '54px',
              height: '54px',
              borderRadius: '14px',
              background: 'rgba(16, 185, 129, 0.1)',
              color: 'var(--emerald-700)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Clock size={28} />
          </div>
          <div style={{ flex: 1 }}>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', fontWeight: 600, textTransform: 'uppercase' }}>
              Total Log Terfilter
            </span>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: '8px', marginTop: '2px' }}>
              <span style={{ fontSize: '1.8rem', fontWeight: 800, color: 'var(--text-main)' }}>
                {stats.totalSantri + stats.totalGuru}
              </span>
              <span style={{ fontSize: '0.82rem', color: 'var(--text-muted)' }}>
                Transaksi
              </span>
            </div>
            <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
              Presensi otomatis CCTV & Mobile
            </span>
          </div>
        </div>
      </div>

      {/* Filter and Range Selector Bar */}
      <div
        className="card"
        style={{
          padding: '18px 24px',
          display: 'flex',
          flexDirection: 'column',
          gap: '16px',
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
          }}
        >
          {/* Preset Buttons */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <span style={{ fontSize: '0.85rem', fontWeight: 700, color: 'var(--text-secondary)', marginRight: '6px' }}>
              Rentang Waktu:
            </span>
            <button
              onClick={() => handlePresetChange('today')}
              className={`btn btn-sm ${dateRangePreset === 'today' ? 'btn-primary' : 'btn-secondary'}`}
            >
              Hari Ini
            </button>
            <button
              onClick={() => handlePresetChange('week')}
              className={`btn btn-sm ${dateRangePreset === 'week' ? 'btn-primary' : 'btn-secondary'}`}
            >
              7 Hari Terakhir
            </button>
            <button
              onClick={() => handlePresetChange('month')}
              className={`btn btn-sm ${dateRangePreset === 'month' ? 'btn-primary' : 'btn-secondary'}`}
            >
              30 Hari Terakhir
            </button>
          </div>

          {/* Date Picker Range */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
              <Calendar size={15} style={{ color: 'var(--text-secondary)' }} />
              <input
                type="date"
                value={startDate}
                onChange={(e) => {
                  setStartDate(e.target.value);
                  setDateRangePreset('custom');
                }}
                className="form-control"
                style={{ padding: '6px 10px', fontSize: '0.88rem' }}
              />
            </div>
            <span style={{ color: 'var(--text-muted)', fontSize: '0.85rem' }}>s/d</span>
            <input
              type="date"
              value={endDate}
              onChange={(e) => {
                setEndDate(e.target.value);
                setDateRangePreset('custom');
              }}
              className="form-control"
              style={{ padding: '6px 10px', fontSize: '0.88rem' }}
            />
          </div>
        </div>

        {/* Secondary Filter: Kelas, Search & Entity Selector */}
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '12px',
            borderTop: '1px solid rgba(0,0,0,0.06)',
            paddingTop: '14px',
          }}
        >
          {/* Category Tabs: Santri vs Guru */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <button
              onClick={() => setActiveCategory('santri')}
              className={`btn btn-sm ${activeCategory === 'santri' ? 'btn-primary' : 'btn-secondary'}`}
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              <Users size={14} />
              Presensi Santri ({filteredSantri.length})
            </button>
            <button
              onClick={() => setActiveCategory('guru')}
              className={`btn btn-sm ${activeCategory === 'guru' ? 'btn-primary' : 'btn-secondary'}`}
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              <GraduationCap size={14} />
              Presensi Asatidz ({filteredGuru.length})
            </button>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flex: 1, justifyContent: 'flex-end', minWidth: '280px' }}>
            {/* Kelas filter (only for Santri) */}
            {activeCategory === 'santri' && (
              <select
                value={selectedKelas}
                onChange={(e) => setSelectedKelas(e.target.value)}
                className="form-control"
                style={{ maxWidth: '200px', padding: '6px 10px', fontSize: '0.88rem' }}
              >
                <option value="all">Semua Rombel Kelas</option>
                {kelasList.map((k) => (
                  <option key={k.id} value={k.id}>
                    {k.nama_kelas}
                  </option>
                ))}
              </select>
            )}

            {/* Search Box */}
            <div style={{ position: 'relative', width: '220px' }}>
              <Search
                size={16}
                style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }}
              />
              <input
                type="text"
                placeholder={activeCategory === 'santri' ? 'Cari nama / NIS...' : 'Cari nama guru...'}
                value={searchKeyword}
                onChange={(e) => setSearchKeyword(e.target.value)}
                className="form-control"
                style={{ paddingLeft: '32px', paddingRight: '10px', paddingBlock: '6px', fontSize: '0.88rem' }}
              />
            </div>
          </div>
        </div>
      </div>

      {/* Attendance Distribution Mini Badges */}
      {activeCategory === 'santri' && (
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(140px, 1fr))',
            gap: '12px',
          }}
        >
          <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid var(--emerald-600)' }}>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>HADIR TEPAT</span>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--emerald-800)' }}>
              {stats.santriHadir}
            </div>
          </div>
          <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid var(--gold-500)' }}>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>TERLAMBAT</span>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--gold-700)' }}>
              {stats.santriTerlambat}
            </div>
          </div>
          <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid #3b82f6' }}>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>IZIN RESMI</span>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: '#1d4ed8' }}>
              {stats.santriIzin}
            </div>
          </div>
          <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid #8b5cf6' }}>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>SAKIT</span>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: '#6d28d9' }}>
              {stats.santriSakit}
            </div>
          </div>
          <div className="card" style={{ padding: '12px 16px', borderLeft: '4px solid var(--danger-color)' }}>
            <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', fontWeight: 600 }}>TIDAK HADIR / ALPA</span>
            <div style={{ fontSize: '1.4rem', fontWeight: 800, color: 'var(--danger-color)' }}>
              {stats.santriAlpa}
            </div>
          </div>
        </div>
      )}

      {/* Main Table Preview */}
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
              {activeCategory === 'santri' ? 'Tabel Rincian Presensi Santri' : 'Tabel Rincian Presensi Asatidz'}
            </h3>
            <span className="badge badge-emerald">
              {activeCategory === 'santri' ? filteredSantri.length : filteredGuru.length} Baris
            </span>
          </div>

          <span style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
            Menampilkan data periode {startDate} s/d {endDate}
          </span>
        </div>

        <div style={{ overflowX: 'auto' }}>
          {activeCategory === 'santri' ? (
            <table className="table" style={{ width: '100%', borderCollapse: 'collapse' }}>
              <thead>
                <tr style={{ background: 'rgba(0,0,0,0.02)' }}>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>TANGGAL & WAKTU</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>SANTRI</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>ROMBEL KELAS</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'center' }}>STATUS</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'center' }}>AI CONFIDENCE</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>LOKASI DETEKSI</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr>
                    <td colSpan={6} style={{ textAlign: 'center', padding: '36px' }}>
                      <div className="spinner" style={{ margin: '0 auto 12px' }} />
                      <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>Memuat riwayat presensi...</p>
                    </td>
                  </tr>
                ) : filteredSantri.length === 0 ? (
                  <tr>
                    <td colSpan={6} style={{ textAlign: 'center', padding: '48px 20px' }}>
                      <AlertTriangle size={32} style={{ color: 'var(--gold-500)', margin: '0 auto 10px' }} />
                      <p style={{ fontWeight: 600, color: 'var(--text-main)', margin: '0 0 4px' }}>
                        Belum ada data
                      </p>
                      <p style={{ color: 'var(--text-secondary)', fontSize: '0.85rem', margin: 0 }}>
                        Coba ubah filter rentang tanggal atau kelas rombel di atas.
                      </p>
                    </td>
                  </tr>
                ) : (
                  filteredSantri.map((record) => {
                    const statusClass =
                      record.status === 'hadir'
                        ? 'badge-emerald'
                        : record.status === 'terlambat'
                        ? 'badge-gold'
                        : record.status === 'tidak_hadir'
                        ? 'badge-danger'
                        : 'badge-secondary';

                    return (
                      <tr key={record.id} style={{ borderBottom: '1px solid rgba(0,0,0,0.04)' }}>
                        <td style={{ padding: '12px 16px' }}>
                          <div style={{ fontWeight: 600, fontSize: '0.88rem', color: 'var(--text-main)' }}>
                            {record.tanggal}
                          </div>
                          <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                            {record.waktu_masuk ? new Date(record.waktu_masuk).toLocaleTimeString('id-ID') : '-'}
                          </div>
                        </td>
                        <td style={{ padding: '12px 16px' }}>
                          <div style={{ fontWeight: 700, fontSize: '0.92rem', color: 'var(--text-main)' }}>
                            {record.santri_nama || `Santri #${record.santri_id}`}
                          </div>
                          <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                            NIS: {record.santri_nis || '-'}
                          </div>
                        </td>
                        <td style={{ padding: '12px 16px', fontSize: '0.88rem', color: 'var(--text-main)' }}>
                          {record.kelas_nama || '-'}
                        </td>
                        <td style={{ padding: '12px 16px', textAlign: 'center' }}>
                          <span className={`badge ${statusClass}`} style={{ textTransform: 'capitalize' }}>
                            {record.status.replace('_', ' ')}
                          </span>
                        </td>
                        <td style={{ padding: '12px 16px', textAlign: 'center' }}>
                          {record.similarity_score ? (
                            <span
                              style={{
                                fontWeight: 700,
                                fontSize: '0.85rem',
                                color: record.similarity_score >= 0.7 ? 'var(--emerald-700)' : 'var(--gold-700)',
                              }}
                            >
                              {(record.similarity_score * 100).toFixed(1)}%
                            </span>
                          ) : (
                            <span style={{ color: 'var(--text-muted)', fontSize: '0.82rem' }}>Manual</span>
                          )}
                        </td>
                        <td style={{ padding: '12px 16px', fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
                          {record.lokasi_kamera || 'CCTV Utama'}
                        </td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          ) : (
            <table className="table" style={{ width: '100%', borderCollapse: 'collapse' }}>
              <thead>
                <tr style={{ background: 'rgba(0,0,0,0.02)' }}>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>TANGGAL & WAKTU</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>ASATIDZ / GURU</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'center' }}>STATUS</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>VALIDASI GEOFENCING</th>
                  <th style={{ padding: '12px 16px', fontSize: '0.82rem', textAlign: 'left' }}>CATATAN / KETERANGAN</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr>
                    <td colSpan={5} style={{ textAlign: 'center', padding: '36px' }}>
                      <div className="spinner" style={{ margin: '0 auto 12px' }} />
                      <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>Memuat riwayat asatidz...</p>
                    </td>
                  </tr>
                ) : filteredGuru.length === 0 ? (
                  <tr>
                    <td colSpan={5} style={{ textAlign: 'center', padding: '48px 20px' }}>
                      <AlertTriangle size={32} style={{ color: 'var(--gold-500)', margin: '0 auto 10px' }} />
                      <p style={{ fontWeight: 600, color: 'var(--text-main)', margin: '0 0 4px' }}>
                        Belum ada data
                      </p>
                      <p style={{ color: 'var(--text-secondary)', fontSize: '0.85rem', margin: 0 }}>
                        Coba ubah filter rentang tanggal di atas.
                      </p>
                    </td>
                  </tr>
                ) : (
                  filteredGuru.map((record) => {
                    const statusClass =
                      record.status === 'hadir'
                        ? 'badge-emerald'
                        : record.status === 'terlambat'
                        ? 'badge-gold'
                        : record.status === 'tidak_hadir'
                        ? 'badge-danger'
                        : 'badge-secondary';

                    return (
                      <tr key={record.id} style={{ borderBottom: '1px solid rgba(0,0,0,0.04)' }}>
                        <td style={{ padding: '12px 16px' }}>
                          <div style={{ fontWeight: 600, fontSize: '0.88rem', color: 'var(--text-main)' }}>
                            {record.tanggal}
                          </div>
                          <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                            {record.waktu ? new Date(record.waktu).toLocaleTimeString('id-ID') : '-'}
                          </div>
                        </td>
                        <td style={{ padding: '12px 16px' }}>
                          <div style={{ fontWeight: 700, fontSize: '0.92rem', color: 'var(--text-main)' }}>
                            {record.guru_nama || `Guru #${record.guru_id}`}
                          </div>
                        </td>
                        <td style={{ padding: '12px 16px', textAlign: 'center' }}>
                          <span className={`badge ${statusClass}`} style={{ textTransform: 'capitalize' }}>
                            {record.status.replace('_', ' ')}
                          </span>
                        </td>
                        <td style={{ padding: '12px 16px', fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
                          {record.latitude && record.longitude ? (
                            <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', color: 'var(--emerald-800)' }}>
                              <CheckCircle2 size={14} /> Radius Valid ({record.latitude.toFixed(4)}, {record.longitude.toFixed(4)})
                            </span>
                          ) : (
                            <span style={{ color: 'var(--text-muted)' }}>Presensi Manual Web</span>
                          )}
                        </td>
                        <td style={{ padding: '12px 16px', fontSize: '0.85rem', color: 'var(--text-main)' }}>
                          {record.catatan || '-'}
                        </td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          )}
        </div>
      </div>
    </div>
  );
};

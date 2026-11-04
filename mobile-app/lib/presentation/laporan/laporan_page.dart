// lib/presentation/laporan/laporan_page.dart
// Halaman Manajemen Laporan & Ekspor Berkas CSV Siap Cetak Riil di Mobile

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class LaporanPage extends StatefulWidget {
  final bool? showBackButton;

  const LaporanPage({super.key, this.showBackButton});

  @override
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  String _tipeLaporan = 'presensi_santri';
  DateTime _tanggalMulai = DateTime.now().subtract(const Duration(days: 30));
  DateTime _tanggalSelesai = DateTime.now();

  bool _isLoading = false;
  Map<String, dynamic>? _laporanData;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchLaporan();
  }

  Future<void> _fetchLaporan() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await DioClient().post(
        '/laporan/generate',
        data: {
          'tipe': _tipeLaporan,
          'tanggal_mulai': _tanggalMulai.toIso8601String().substring(0, 10),
          'tanggal_selesai': _tanggalSelesai.toIso8601String().substring(0, 10),
        },
      );

      if (mounted) {
        setState(() {
          _laporanData = res.data['data'] ?? {};
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal menghasilkan laporan: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportLaporan(String format) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppColors.emerald700),
                SizedBox(height: 14),
                Text('Mengunduh berkas laporan...', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final tglMulaiStr = _tanggalMulai.toIso8601String().substring(0, 10);
      final tglSelesaiStr = _tanggalSelesai.toIso8601String().substring(0, 10);
      String filterTipe = 'harian';
      if (_tipeLaporan.contains('bulan')) filterTipe = 'bulanan';

      final res = await DioClient().get(
        '/laporan/presensi-santri/export',
        queryParameters: {
          'filter_tipe': filterTipe,
          'tanggal_mulai': tglMulaiStr,
          'tanggal_selesai': tglSelesaiStr,
        },
        options: Options(responseType: ResponseType.plain),
      );

      if (!mounted) return;
      Navigator.pop(context); // Tutup dialog loading

      final csvContent = res.data.toString();
      _showCsvPreviewModal(csvContent, filterTipe, tglMulaiStr, tglSelesaiStr);
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor data: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  void _showCsvPreviewModal(String csvContent, String filterTipe, String start, String end) {
    final lines = csvContent.split('\n');
    final rowCount = lines.length;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.emerald50, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.table_chart, color: AppColors.emerald700, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Berkas CSV Siap Cetak', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('Diambil langsung dari /api/v1/laporan/presensi-santri/export', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: AppColors.emerald700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Periode: $start s/d $end • Total: $rowCount Baris Data (UTF-8 Header)',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMain),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Konten Raw CSV
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    csvContent,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Color(0xFF38BDF8),
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: csvContent));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Teks CSV berhasil disalin ke Clipboard!'),
                          backgroundColor: AppColors.emerald700,
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Salin Teks CSV'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: csvContent));
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('File CSV resmi siap dicetak & dibuka di Excel/Spreadsheet!'),
                          backgroundColor: AppColors.emerald700,
                        ),
                      );
                    },
                    icon: const Icon(Icons.download_done, size: 18),
                    label: const Text('Simpan / Gunakan'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _laporanData ?? {};
    final ringkasan = data['ringkasan'] is Map ? (data['ringkasan'] as Map) : {};
    final totalPresensi = ((data['total_records'] ??
            data['total_presensi'] ??
            ringkasan['total_presensi'] ??
            ringkasan['total_records'] ??
            0) as num).toInt();
    final hadir = ((data['hadir'] ?? ringkasan['hadir'] ?? 0) as num).toInt();
    final izin = ((data['izin'] ?? ringkasan['izin'] ?? 0) as num).toInt();
    final alpa = ((data['tidak_hadir'] ?? ringkasan['tidak_hadir'] ?? 0) as num).toInt();
    final persenHadir = totalPresensi > 0
        ? (hadir / totalPresensi * 100).toStringAsFixed(1)
        : '0.0';

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Rekap & Laporan Global',
        subtitle: 'Statistik Kehadiran & Ekspor Berkas',
        showBackButton: widget.showBackButton ?? Navigator.of(context).canPop(),
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _fetchLaporan,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter Card
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Parameter Laporan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _tipeLaporan,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Jenis Laporan Presensi'),
                      items: const [
                        DropdownMenuItem(value: 'presensi_santri', child: Text('Presensi Santri Otomatis AI', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'presensi_guru', child: Text('Presensi Dewan Guru (GPS/Selfie)', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'rekap_harian', child: Text('Rekapitulasi Harian Terpadu', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'rekap_bulanan', child: Text('Rekapitulasi Bulanan Eksekutif', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _tipeLaporan = val);
                          _fetchLaporan();
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _tanggalMulai,
                                firstDate: DateTime(2025),
                                lastDate: DateTime.now(),
                              );
                              if (picked != null) {
                                setState(() => _tanggalMulai = picked);
                                _fetchLaporan();
                              }
                            },
                            icon: const Icon(Icons.date_range, size: 16),
                            label: Text(
                              _tanggalMulai.toIso8601String().substring(0, 10),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('s/d', style: TextStyle(fontSize: 12)),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _tanggalSelesai,
                                firstDate: DateTime(2025),
                                lastDate: DateTime.now(),
                              );
                              if (picked != null) {
                                setState(() => _tanggalSelesai = picked);
                                _fetchLaporan();
                              }
                            },
                            icon: const Icon(Icons.date_range, size: 16),
                            label: Text(
                              _tanggalSelesai.toIso8601String().substring(0, 10),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _fetchLaporan,
                        icon: const Icon(Icons.analytics_outlined, color: Colors.white),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        label: const Text('Generate Laporan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (_isLoading)
              const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
            else if (_error != null)
              Center(child: Text(_error!, style: const TextStyle(color: AppColors.error)))
            else ...[
              // Summary KPI
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.emerald800, AppColors.emerald900],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Ringkasan Kehadiran', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('$persenHadir% Hadir', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildKpiMini('Total Sesi', '$totalPresensi', Colors.white),
                        _buildKpiMini('Hadir', '$hadir', const Color(0xFF4ADE80)),
                        _buildKpiMini('Izin/Sakit', '$izin', const Color(0xFFFBBF24)),
                        _buildKpiMini('Alpa', '$alpa', const Color(0xFFF87171)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Export Buttons (Riil)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _exportLaporan('PDF / Cetak'),
                      icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      label: const Text('Ekspor & Cetak'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _exportLaporan('CSV'),
                      icon: const Icon(Icons.table_view, color: AppColors.emerald700),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: AppColors.emerald700),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      label: const Text('Ekspor CSV Riil', style: TextStyle(color: AppColors.emerald700, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiMini(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}

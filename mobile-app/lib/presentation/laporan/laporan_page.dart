// lib/presentation/laporan/laporan_page.dart
// Halaman Rekap & Laporan Global dengan Filter Harian/Mingguan/Bulanan/Semester & Ekspor PDF/CSV Tersinkronisasi

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

typedef FetchReportSummaryFn = Future<Map<String, dynamic>> Function(Map<String, dynamic> query);
typedef FetchKelasListFn = Future<List<Map<String, dynamic>>> Function();
typedef ExportReportBytesFn = Future<List<int>> Function(String format, Map<String, dynamic> query);

class _ReportPeriodOption {
  final String key;
  final String label;
  const _ReportPeriodOption(this.key, this.label);
}

class _MonthOption {
  final int value;
  final String label;
  const _MonthOption(this.value, this.label);
}

class LaporanPage extends StatefulWidget {
  final bool? showBackButton;
  final FetchReportSummaryFn? fetchSummaryHandler;
  final FetchKelasListFn? fetchKelasHandler;
  final ExportReportBytesFn? exportHandler;

  const LaporanPage({
    super.key,
    this.showBackButton,
    this.fetchSummaryHandler,
    this.fetchKelasHandler,
    this.exportHandler,
  });

  @override
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  static const List<_ReportPeriodOption> _periodOptions = [
    _ReportPeriodOption('harian', 'Harian'),
    _ReportPeriodOption('mingguan', 'Mingguan'),
    _ReportPeriodOption('bulanan', 'Bulanan'),
    _ReportPeriodOption('semester', 'Semester'),
  ];

  static const List<_MonthOption> _monthOptions = [
    _MonthOption(1, 'Januari'),
    _MonthOption(2, 'Februari'),
    _MonthOption(3, 'Maret'),
    _MonthOption(4, 'April'),
    _MonthOption(5, 'Mei'),
    _MonthOption(6, 'Juni'),
    _MonthOption(7, 'Juli'),
    _MonthOption(8, 'Agustus'),
    _MonthOption(9, 'September'),
    _MonthOption(10, 'Oktober'),
    _MonthOption(11, 'November'),
    _MonthOption(12, 'Desember'),
  ];

  String _selectedPeriod = 'harian';
  String _selectedRole = 'santri'; // santri | guru
  late DateTime _selectedDate;
  late int _selectedMonth;
  late int _selectedYear;
  late String _selectedSemesterType; // ganjil | genap
  int? _selectedKelasId;

  List<Map<String, dynamic>> _kelasList = [];
  bool _isLoading = false;
  Map<String, dynamic>? _reportResponse;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _selectedMonth = now.month;
    _selectedYear = now.year;
    _selectedSemesterType = now.month >= 7 ? 'ganjil' : 'genap';
    _loadKelas();
    _fetchLaporan();
  }

  List<int> get _yearOptions {
    final nowYear = DateTime.now().year;
    final years = <int>[
      for (int y = nowYear - 3; y <= nowYear + 2; y++) y,
    ];
    if (!years.contains(_selectedYear)) years.add(_selectedYear);
    years.sort();
    return years;
  }

  String _formatIsoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Map<String, dynamic> _buildFilterQueryParams() {
    bool isWali = false;
    try {
      final authUser = context.read<AuthProvider>().currentUser;
      final currentRole = AppConstants.normalizeRole(authUser?.role);
      isWali = currentRole == AppConstants.roleWaliSantri;
    } catch (_) {}

    final effRole = isWali ? 'santri' : _selectedRole;

    final map = <String, dynamic>{
      'period': _selectedPeriod,
      'role': effRole,
    };

    if (_selectedPeriod == 'harian' || _selectedPeriod == 'mingguan') {
      map['date'] = _formatIsoDate(_selectedDate);
    } else if (_selectedPeriod == 'bulanan') {
      map['month'] = _selectedMonth;
      map['year'] = _selectedYear;
    } else if (_selectedPeriod == 'semester') {
      map['semester_type'] = _selectedSemesterType;
      map['year'] = _selectedYear;
    }

    if (!isWali && effRole == 'santri' && _selectedKelasId != null) {
      map['kelas_id'] = _selectedKelasId;
    }

    return map;
  }

  Future<void> _loadKelas() async {
    try {
      if (widget.fetchKelasHandler != null) {
        final list = await widget.fetchKelasHandler!();
        if (mounted) setState(() => _kelasList = list);
        return;
      }
      final res = await DioClient().get('/kelas/', queryParameters: {'per_page': 50});
      final raw = res.data is Map ? (res.data['data'] ?? []) : [];
      if (raw is List && mounted) {
        setState(() {
          _kelasList = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        });
      }
    } catch (_) {
      // Fallback gracefully when class list unavailable
    }
  }

  Future<void> _fetchLaporan() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final query = _buildFilterQueryParams();
      Map<String, dynamic> payload;
      if (widget.fetchSummaryHandler != null) {
        payload = await widget.fetchSummaryHandler!(query);
      } else {
        final res = await DioClient().get('/reports/summary', queryParameters: query);
        payload = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {};
      }

      if (mounted) {
        setState(() {
          _reportResponse = payload;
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
    final normalizedFmt = format.toLowerCase().contains('pdf') ? 'pdf' : 'csv';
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
                Text('Menyiapkan berkas ekspor...', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final query = _buildFilterQueryParams();
      final exportQuery = <String, dynamic>{...query, 'format': normalizedFmt};
      List<int> rawBytes;

      if (widget.exportHandler != null) {
        rawBytes = await widget.exportHandler!(normalizedFmt, exportQuery);
      } else {
        final res = await DioClient().get<List<int>>(
          '/reports/export',
          queryParameters: exportQuery,
          options: Options(responseType: ResponseType.bytes),
        );
        rawBytes = res.data ?? <int>[];
      }

      if (!mounted) return;
      Navigator.pop(context); // Tutup dialog loading

      final meta = (_reportResponse?['metadata'] is Map)
          ? Map<String, dynamic>.from(_reportResponse!['metadata'] as Map)
          : <String, dynamic>{};
      final startStr = meta['start_date']?.toString() ?? _formatIsoDate(_selectedDate);
      final endStr = meta['end_date']?.toString() ?? startStr;
      final filename =
          'Rekap_Presensi_${_selectedRole.toUpperCase()}_${_selectedPeriod.toUpperCase()}_${startStr}_sd_$endStr.$normalizedFmt';

      if (normalizedFmt == 'pdf') {
        String? savedPath;
        if (!kIsWeb) {
          try {
            final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}$filename');
            file.writeAsBytesSync(rawBytes, flush: true);
            savedPath = file.path;
          } catch (_) {
            savedPath = null;
          }
        }
        if (!mounted) return;
        _showPdfReadyModal(
          pdfBytes: rawBytes,
          filename: filename,
          savedPath: savedPath,
          meta: meta,
        );
      } else {
        final csvContent = utf8.decode(rawBytes, allowMalformed: true);
        _showCsvPreviewModal(csvContent, filename, startStr, endStr);
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor data: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  void _showPdfReadyModal({
    required List<int> pdfBytes,
    required String filename,
    required String? savedPath,
    required Map<String, dynamic> meta,
  }) {
    final sizeKb = (pdfBytes.length / 1024).toStringAsFixed(1);
    final headerAscii = pdfBytes.length >= 4 ? ascii.decode(pdfBytes.sublist(0, 4), allowInvalid: true) : '';
    final isValidPdf = headerAscii.startsWith('%PDF');
    final cols = (_reportResponse?['columns'] as List?)?.map((e) => e.toString()).toList() ?? <String>[];
    final rows = (_reportResponse?['rows'] as List?) ?? <dynamic>[];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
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
                  decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.picture_as_pdf, color: Color(0xFFB91C1C), size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Berkas PDF Resmi Siap', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(
                        filename,
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isValidPdf
                        ? 'Format Valid PDF ($sizeKb KB) • ${rows.length} Baris Data'
                        : 'Ukuran Berkas: $sizeKb KB • ${rows.length} Baris Data',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppColors.emerald800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Periode: ${meta['period_label'] ?? _selectedPeriod} (${meta['start_date'] ?? '-'} s/d ${meta['end_date'] ?? '-'})',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMain),
                  ),
                  Text(
                    'Semester: ${meta['semester'] ?? '-'} • Kelas: ${meta['kelas_nama'] ?? 'Semua Kelas'}',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSec),
                  ),
                  if (savedPath != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Tersimpan di: $savedPath',
                      style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace', color: AppColors.textSec),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (cols.isNotEmpty) ...[
              const Text('Kolom Termuat di PDF:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: cols
                        .map(
                          (col) => Chip(
                            label: Text(col, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                            backgroundColor: AppColors.emerald50,
                            side: BorderSide(color: AppColors.emerald700.withValues(alpha: 0.2)),
                            visualDensity: VisualDensity.compact,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ] else
              const Spacer(),
            const SizedBox(height: 12),
            Row(
              children: [
                if (savedPath != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: savedPath));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lokasi file PDF disalin ke Clipboard!'),
                            backgroundColor: AppColors.emerald700,
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 17),
                      label: const Text('Salin Path', overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Ekspor PDF ($filename, $sizeKb KB) selesai.'),
                          backgroundColor: AppColors.emerald700,
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 18, color: Colors.white),
                    label: const Text('Selesai'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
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

  void _showCsvPreviewModal(String csvContent, String filename, String start, String end) {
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Berkas CSV Siap Cetak', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(
                        filename,
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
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
                      'Periode: $start s/d $end • Total: $rowCount Baris (UTF-8)',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMain),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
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
                    label: const Text('Salin CSV', overflow: TextOverflow.ellipsis),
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
                          content: Text('File CSV resmi disalin & siap dibuka di Excel/Spreadsheet!'),
                          backgroundColor: AppColors.emerald700,
                        ),
                      );
                    },
                    icon: const Icon(Icons.download_done, size: 18),
                    label: const Text('Gunakan', overflow: TextOverflow.ellipsis),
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
    bool isWali = false;
    try {
      final authUser = context.watch<AuthProvider>().currentUser;
      final currentRole = AppConstants.normalizeRole(authUser?.role);
      isWali = currentRole == AppConstants.roleWaliSantri;
    } catch (_) {}

    if (isWali && _selectedRole != 'santri') {
      _selectedRole = 'santri';
    }

    final summary = (_reportResponse?['summary'] is Map)
        ? Map<String, dynamic>.from(_reportResponse!['summary'] as Map)
        : <String, dynamic>{};
    final meta = (_reportResponse?['metadata'] is Map)
        ? Map<String, dynamic>.from(_reportResponse!['metadata'] as Map)
        : <String, dynamic>{};
    final columns = (_reportResponse?['columns'] as List?)?.map((e) => e.toString()).toList() ?? <String>[];
    final previewRows = (_reportResponse?['preview_rows'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        <Map<String, dynamic>>[];

    final totalPresensi = ((summary['total_records'] ?? 0) as num).toInt();
    final hadir = ((summary['hadir'] ?? 0) as num).toInt();
    final izin = ((summary['izin'] ?? 0) as num).toInt();
    final sakit = ((summary['sakit'] ?? 0) as num).toInt();
    final alfa = ((summary['alfa'] ?? summary['tidak_hadir'] ?? 0) as num).toInt();
    final persenHadir = ((summary['persentase_kehadiran'] ??
            (totalPresensi > 0 ? (hadir / totalPresensi * 100) : 0)) as num)
        .toStringAsFixed(1);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Rekap & Laporan Global',
        subtitle: 'Filter Periode & Ekspor PDF / CSV',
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
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Filter Card ──────────────────────────────────────────
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Filter Periode & Kategori', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                    const SizedBox(height: 10),

                    // Segmented Period Selector: Harian | Mingguan | Bulanan | Semester
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: _periodOptions.map((opt) {
                          final isSelected = _selectedPeriod == opt.key;
                          return Expanded(
                            child: GestureDetector(
                              key: ValueKey('laporan_period_${opt.key}'),
                              onTap: () {
                                setState(() => _selectedPeriod = opt.key);
                                _fetchLaporan();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                decoration: BoxDecoration(
                                  color: isSelected ? AppColors.emerald700 : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    opt.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected ? Colors.white : AppColors.textSec,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Sub-filter sesuai periode aktif
                    if (_selectedPeriod == 'harian' || _selectedPeriod == 'mingguan')
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('laporan_date_picker'),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2020, 1, 1),
                              lastDate: DateTime(2035, 12, 31),
                              helpText: _selectedPeriod == 'harian'
                                  ? 'Pilih Tanggal Laporan Harian'
                                  : 'Pilih Tanggal Pekan Laporan',
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                              _fetchLaporan();
                            }
                          },
                          icon: const Icon(Icons.calendar_today_outlined, size: 15, color: AppColors.emerald700),
                          label: Text(
                            _selectedPeriod == 'harian'
                                ? 'Tanggal: ${_formatIsoDate(_selectedDate)}'
                                : 'Pekan Tanggal: ${_formatIsoDate(_selectedDate)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMain),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      )
                    else if (_selectedPeriod == 'bulanan')
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<int>(
                              key: const ValueKey('laporan_month_dropdown'),
                              initialValue: _selectedMonth,
                              isExpanded: true,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Bulan',
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                              items: _monthOptions
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m.value,
                                      child: Text(m.label, overflow: TextOverflow.ellipsis, maxLines: 1),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedMonth = val);
                                  _fetchLaporan();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<int>(
                              key: const ValueKey('laporan_year_dropdown'),
                              initialValue: _selectedYear,
                              isExpanded: true,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Tahun',
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                              items: _yearOptions
                                  .map(
                                    (y) => DropdownMenuItem(
                                      value: y,
                                      child: Text('$y', overflow: TextOverflow.ellipsis, maxLines: 1),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedYear = val);
                                  _fetchLaporan();
                                }
                              },
                            ),
                          ),
                        ],
                      )
                    else if (_selectedPeriod == 'semester')
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              key: const ValueKey('laporan_semester_dropdown'),
                              initialValue: _selectedSemesterType,
                              isExpanded: true,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Semester',
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'ganjil',
                                  child: Text('Semester Ganjil', overflow: TextOverflow.ellipsis, maxLines: 1),
                                ),
                                DropdownMenuItem(
                                  value: 'genap',
                                  child: Text('Semester Genap', overflow: TextOverflow.ellipsis, maxLines: 1),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedSemesterType = val);
                                  _fetchLaporan();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<int>(
                              key: const ValueKey('laporan_year_dropdown'),
                              initialValue: _selectedYear,
                              isExpanded: true,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Tahun',
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                              items: _yearOptions
                                  .map(
                                    (y) => DropdownMenuItem(
                                      value: y,
                                      child: Text('$y', overflow: TextOverflow.ellipsis, maxLines: 1),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedYear = val);
                                  _fetchLaporan();
                                }
                              },
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 10),

                    // Role Selector (Santri / Guru) - Disembunyikan untuk Wali
                    if (!isWali)
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              key: const ValueKey('laporan_role_santri'),
                              label: const SizedBox(
                                width: double.infinity,
                                child: Center(
                                  child: Text('Presensi Santri', maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                              ),
                              selected: _selectedRole == 'santri',
                              selectedColor: AppColors.emerald50,
                              labelStyle: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _selectedRole == 'santri' ? AppColors.emerald800 : AppColors.textSec,
                              ),
                              onSelected: (_) {
                                setState(() => _selectedRole = 'santri');
                                _fetchLaporan();
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              key: const ValueKey('laporan_role_guru'),
                              label: const SizedBox(
                                width: double.infinity,
                                child: Center(
                                  child: Text('Presensi Guru', maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                              ),
                              selected: _selectedRole == 'guru',
                              selectedColor: AppColors.emerald50,
                              labelStyle: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _selectedRole == 'guru' ? AppColors.emerald800 : AppColors.textSec,
                              ),
                              onSelected: (_) {
                                setState(() => _selectedRole = 'guru');
                                _fetchLaporan();
                              },
                            ),
                          ),
                        ],
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.emerald50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.emerald500.withValues(alpha: 0.25)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_pin, size: 16, color: AppColors.emerald800),
                            SizedBox(width: 8),
                            Text(
                              'Rekapan Presensi Ananda',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald900),
                            ),
                          ],
                        ),
                      ),

                    if (!isWali && _selectedRole == 'santri') ...[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int?>(
                        key: const ValueKey('laporan_kelas_dropdown'),
                        initialValue: _selectedKelasId,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Rombel Kelas',
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Semua Kelas', overflow: TextOverflow.ellipsis, maxLines: 1),
                          ),
                          ..._kelasList.map(
                            (k) => DropdownMenuItem<int?>(
                              value: (k['id'] as num?)?.toInt(),
                              child: Text(
                                k['nama_kelas']?.toString() ?? 'Kelas #${k['id']}',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedKelasId = val);
                          _fetchLaporan();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            if (meta.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.emerald50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.emerald700.withValues(alpha: 0.25)),
                ),
                child: Text(
                  '${meta['period_label'] ?? _selectedPeriod} • ${meta['start_date'] ?? '-'} s/d ${meta['end_date'] ?? '-'} • ${meta['semester'] ?? ''}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emerald800),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(height: 12),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator(color: AppColors.emerald700)),
              )
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_error!, style: const TextStyle(color: AppColors.error)),
                ),
              )
            else ...[
              // ── Summary KPI Card (4 categories + Total) ──
              Container(
                padding: const EdgeInsets.all(14),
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
                        const Expanded(
                          child: Text(
                            'Ringkasan Kehadiran',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$persenHadir% Hadir',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(child: _buildKpiMini('Total', '$totalPresensi', Colors.white)),
                        Expanded(child: _buildKpiMini('Hadir', '$hadir', const Color(0xFF4ADE80))),
                        Expanded(child: _buildKpiMini('Izin', '$izin', const Color(0xFFFBBF24))),
                        Expanded(child: _buildKpiMini('Sakit', '$sakit', const Color(0xFF93C5FD))),
                        Expanded(child: _buildKpiMini('Alfa', '$alfa', const Color(0xFFF87171))),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ── Export Buttons (PDF & CSV Synchronized) ──
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const ValueKey('laporan_export_pdf_btn'),
                      onPressed: () => _exportLaporan('pdf'),
                      icon: const Icon(Icons.picture_as_pdf, color: Colors.white, size: 18),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFB91C1C),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Ekspor PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('laporan_export_csv_btn'),
                      onPressed: () => _exportLaporan('csv'),
                      icon: const Icon(Icons.table_view, color: AppColors.emerald700, size: 18),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        side: const BorderSide(color: AppColors.emerald700),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Ekspor CSV',
                          style: TextStyle(color: AppColors.emerald700, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Synchronized Preview Table Card ──
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Pratinjau Data Ekspor',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${previewRows.length} baris',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.emerald700, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      if (columns.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Kolom (${columns.length}): ${columns.join(', ')}',
                          style: const TextStyle(fontSize: 10.5, color: AppColors.textSec),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 10),
                      if (previewRows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text(
                              'Belum ada data pada filter yang dipilih.',
                              style: TextStyle(color: AppColors.textSec, fontSize: 12),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: previewRows.length > 25 ? 25 : previewRows.length,
                          separatorBuilder: (_, _) => const Divider(height: 12),
                          itemBuilder: (ctx, idx) {
                            final item = previewRows[idx];
                            final titleName = (_selectedRole == 'santri'
                                    ? (item['Nama Santri'] ?? item['Nama Guru'])
                                    : item['Nama Guru'])
                                ?.toString() ??
                                '-';
                            final subIdentity = _selectedRole == 'santri'
                                ? 'NIS: ${item['NIS'] ?? '-'} • ${item['Kelas'] ?? '-'} • Guru: ${item['Nama Guru'] ?? '-'}'
                                : 'NIP: ${item['NIP'] ?? '-'} • Kelas: ${item['Kelas'] ?? '-'}';
                            final timeMeta = _selectedPeriod == 'harian'
                                ? '${item['Hari'] ?? ''}, ${item['Tanggal'] ?? ''} (${item['Bulan'] ?? ''} ${item['Tahun'] ?? ''}) • ${item['Semester'] ?? ''}'
                                : 'Hadir: ${item['Hadir'] ?? 0} • Izin: ${item['Izin'] ?? 0} • Sakit: ${item['Sakit'] ?? 0} • Alfa: ${item['Alfa'] ?? 0} (${item['% Hadir'] ?? '0%'})';
                            final badgeText = _selectedPeriod == 'harian'
                                ? (item['Status']?.toString() ?? '-')
                                : (item['% Hadir']?.toString() ?? '-');

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        titleName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subIdentity,
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        timeMeta,
                                        style: const TextStyle(fontSize: 10.5, color: AppColors.emerald800),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.emerald50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.emerald700.withValues(alpha: 0.25)),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.emerald800,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiMini(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
        ),
      ],
    );
  }
}

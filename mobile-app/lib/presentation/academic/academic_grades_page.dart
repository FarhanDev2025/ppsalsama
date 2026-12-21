// lib/presentation/academic/academic_grades_page.dart
// Halaman Rekap & Ekspor Laporan Nilai Akademik & Ujian Santri (PDF / CSV) tersinkronisasi dengan Web & Backend.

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

typedef FetchAcademicGradesFn = Future<Map<String, dynamic>> Function(Map<String, dynamic> query);
typedef FetchAcademicOptionsFn = Future<List<Map<String, dynamic>>> Function();
typedef ExportAcademicGradesFn = Future<List<int>> Function(String format, Map<String, dynamic> query);

class AcademicGradesPage extends StatefulWidget {
  final bool? showBackButton;
  final String? forcedRole;
  final FetchAcademicGradesFn? fetchGradesHandler;
  final FetchAcademicOptionsFn? fetchKelasHandler;
  final FetchAcademicOptionsFn? fetchMapelHandler;
  final ExportAcademicGradesFn? exportHandler;

  const AcademicGradesPage({
    super.key,
    this.showBackButton,
    this.forcedRole,
    this.fetchGradesHandler,
    this.fetchKelasHandler,
    this.fetchMapelHandler,
    this.exportHandler,
  });

  @override
  State<AcademicGradesPage> createState() => _AcademicGradesPageState();
}

class _AcademicGradesPageState extends State<AcademicGradesPage> {
  static const List<String> _kategoriOptions = [
    'Nilai Mingguan',
    'Nilai Bulanan',
    'Nilai Tahunan',
    'Nilai Ujian Semester 1',
    'Nilai Ujian Semester 2',
  ];

  // Filter Parameter Laporan
  int? _selectedKelasId;
  String _selectedSemester = 'all'; // 'all' | 'ganjil' | 'genap'
  String _selectedTahunAjaran = 'all'; // 'all' | 'YYYY/YYYY'
  int? _selectedMapelId;
  int? _selectedGuruId;
  String _selectedKategori = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  // Dropdown options
  List<Map<String, dynamic>> _kelasList = [];
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _guruList = [];
  List<Map<String, dynamic>> _santriList = [];
  List<String> _tahunAjaranOptions = [];

  // Report state
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _grades = [];
  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _metadata = {};
  List<String> _columns = [];
  List<dynamic> _rows = [];

  @override
  void initState() {
    super.initState();
    final nowYear = DateTime.now().year;
    _tahunAjaranOptions = [
      '${nowYear + 1}/${nowYear + 2}',
      '$nowYear/${nowYear + 1}',
      '${nowYear - 1}/$nowYear',
      '${nowYear - 2}/${nowYear - 1}',
    ];
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _fetchOptions(),
      _fetchGrades(),
    ]);
  }

  String _resolveUserRole(BuildContext context, {bool listen = true}) {
    if (widget.forcedRole != null) {
      return AppConstants.normalizeRole(widget.forcedRole);
    }
    try {
      final provider = Provider.of<AuthProvider>(context, listen: listen);
      return AppConstants.normalizeRole(provider.currentUser?.role);
    } catch (_) {
      return AppConstants.roleAdmin;
    }
  }

  bool get isWali {
    final role = _resolveUserRole(context, listen: false);
    return role == AppConstants.roleWali || role == AppConstants.roleWaliSantri;
  }

  Map<String, dynamic> _buildFilterQueryParams({String? extraFormat}) {
    final role = _resolveUserRole(context, listen: false);
    final isWali = role == AppConstants.roleWali || role == AppConstants.roleWaliSantri;
    final map = <String, dynamic>{};
    if (!isWali && _selectedKelasId != null) map['kelas'] = _selectedKelasId;
    if (_selectedSemester != 'all') map['semester'] = _selectedSemester;
    if (_selectedTahunAjaran != 'all') map['tahun_ajaran'] = _selectedTahunAjaran;
    if (_selectedMapelId != null) map['mata_pelajaran'] = _selectedMapelId;
    if (_selectedGuruId != null) map['guru_id'] = _selectedGuruId;
    if (_selectedKategori != 'all') {
      map['kategori_nilai'] = _selectedKategori;
      map['jenis_ujian'] = _selectedKategori;
    }
    final q = _searchCtrl.text.trim();
    if (q.isNotEmpty) map['search'] = q;
    if (extraFormat != null) map['format'] = extraFormat;
    return map;
  }

  Future<void> _fetchOptions() async {
    try {
      List<Map<String, dynamic>> kelasItems = [];
      List<Map<String, dynamic>> mapelItems = [];
      List<Map<String, dynamic>> guruItems = [];

      if (widget.fetchKelasHandler != null) {
        kelasItems = await widget.fetchKelasHandler!();
      } else {
        try {
          final kelasRes = await DioClient().get('/kelas/', queryParameters: {'per_page': 100});
          final raw = kelasRes.data is Map ? (kelasRes.data['data'] ?? []) : [];
          if (raw is List) {
            kelasItems = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          }
        } catch (_) {}
      }

      if (widget.fetchMapelHandler != null) {
        mapelItems = await widget.fetchMapelHandler!();
      } else {
        try {
          final mapelRes = await DioClient().get('/mata-pelajaran/', queryParameters: {'per_page': 100});
          final raw = mapelRes.data is Map ? (mapelRes.data['data'] ?? []) : [];
          if (raw is List) {
            mapelItems = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          }
        } catch (_) {}
      }

      try {
        final guruRes = await DioClient().get('/guru/', queryParameters: {'per_page': 100});
        final raw = guruRes.data is Map ? (guruRes.data['data'] ?? []) : [];
        if (raw is List) {
          guruItems = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          if (kelasItems.isNotEmpty) _kelasList = kelasItems;
          if (mapelItems.isNotEmpty) _mapelList = mapelItems;
          if (guruItems.isNotEmpty) _guruList = guruItems;
        });
      }

      // Hanya muat daftar santri untuk form input Guru
      final role = mounted ? _resolveUserRole(context, listen: false) : '';
      if (role == AppConstants.roleGuru && widget.fetchGradesHandler == null) {
        try {
          final santriRes = await DioClient().get('/santri/', queryParameters: {'per_page': 200});
          final raw = santriRes.data is Map ? (santriRes.data['data'] ?? []) : [];
          if (raw is List && mounted) {
            setState(() {
              _santriList = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
            });
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<void> _fetchGrades() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final query = _buildFilterQueryParams();
      Map<String, dynamic> payload;

      if (widget.fetchGradesHandler != null) {
        payload = await widget.fetchGradesHandler!(query);
      } else {
        final res = await DioClient().get('/academic/grades', queryParameters: query);
        payload = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
      }

      final rawData = payload['data'];
      final list = rawData is List
          ? rawData.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];

      final filters = payload['filters'] is Map
          ? Map<String, dynamic>.from(payload['filters'] as Map)
          : <String, dynamic>{};

      if (mounted) {
        setState(() {
          _grades = list;
          _summary = payload['summary'] is Map
              ? Map<String, dynamic>.from(payload['summary'] as Map)
              : <String, dynamic>{};
          _metadata = payload['metadata'] is Map
              ? Map<String, dynamic>.from(payload['metadata'] as Map)
              : <String, dynamic>{};
          _columns = (payload['columns'] as List?)?.map((e) => e.toString()).toList() ?? <String>[];
          _rows = (payload['rows'] as List?) ?? <dynamic>[];

          if (_kelasList.isEmpty && filters['kelas_options'] is List) {
            _kelasList = (filters['kelas_options'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
          if (_mapelList.isEmpty && filters['mata_pelajaran_options'] is List) {
            _mapelList = (filters['mata_pelajaran_options'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
          if (filters['tahun_ajaran_options'] is List) {
            final yrs = (filters['tahun_ajaran_options'] as List).map((e) => e.toString()).toList();
            if (yrs.isNotEmpty) _tahunAjaranOptions = yrs;
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat laporan nilai akademik: $e';
          _isLoading = false;
        });
      }
    }
  }

  void _resetFilters() {
    final role = _resolveUserRole(context, listen: false);
    final isSantri = role == AppConstants.roleSantri;
    final isWali = role == AppConstants.roleWali || role == AppConstants.roleWaliSantri;
    setState(() {
      if (!isSantri && !isWali) {
        _selectedKelasId = null;
      }
      _selectedSemester = 'all';
      _selectedTahunAjaran = 'all';
      _selectedMapelId = null;
      _selectedGuruId = null;
      _selectedKategori = 'all';
      _searchCtrl.clear();
    });
    _fetchGrades();
  }

  Future<void> _exportGrades(String format) async {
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
                Text('Menyiapkan berkas ekspor nilai...', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final exportQuery = _buildFilterQueryParams(extraFormat: normalizedFmt);
      List<int> rawBytes;

      if (widget.exportHandler != null) {
        rawBytes = await widget.exportHandler!(normalizedFmt, exportQuery);
      } else {
        final res = await DioClient().get<List<int>>(
          '/academic/grades/export',
          queryParameters: exportQuery,
          options: Options(responseType: ResponseType.bytes),
        );
        rawBytes = res.data ?? <int>[];
      }

      if (!mounted) return;
      Navigator.pop(context); // Tutup dialog loading

      final semSlug = (_selectedSemester == 'all' ? 'SEMUA' : _selectedSemester).toUpperCase();
      final aySlug = (_selectedTahunAjaran == 'all' ? 'SEMUA_TA' : _selectedTahunAjaran).replaceAll('/', '-');
      final todayStr = DateTime.now().toIso8601String().split('T')[0];
      final filename = 'Rekap_Nilai_Akademik_${semSlug}_${aySlug}_$todayStr.$normalizedFmt';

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
        );
      } else {
        final csvContent = utf8.decode(rawBytes, allowMalformed: true);
        _showCsvPreviewModal(csvContent, filename);
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor nilai: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  void _showPdfReadyModal({
    required List<int> pdfBytes,
    required String filename,
    required String? savedPath,
  }) {
    final sizeKb = (pdfBytes.length / 1024).toStringAsFixed(1);
    final headerAscii = pdfBytes.length >= 4 ? ascii.decode(pdfBytes.sublist(0, 4), allowInvalid: true) : '';
    final isValidPdf = headerAscii.startsWith('%PDF');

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
                        ? 'Format Valid PDF ($sizeKb KB) • ${_rows.isNotEmpty ? _rows.length : _grades.length} Baris Data'
                        : 'Ukuran Berkas: $sizeKb KB • ${_rows.isNotEmpty ? _rows.length : _grades.length} Baris Data',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppColors.emerald800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isWali
                        ? '${(_metadata['kelas_nama'] != null && _metadata['kelas_nama'] != 'Semua Kelas') ? 'Kelas: ${_metadata['kelas_nama']} • ' : ''}${_metadata['semester_label'] ?? 'Semua Semester'}'
                        : 'Kelas: ${_metadata['kelas_nama'] ?? 'Semua Kelas'} • ${_metadata['semester_label'] ?? 'Semua Semester'}',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMain),
                  ),
                  Text(
                    'Tahun Ajaran: ${_metadata['tahun_ajaran_label'] ?? 'Semua'} • Mapel: ${_metadata['mata_pelajaran_nama'] ?? 'Semua'}',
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
            if (_columns.isNotEmpty) ...[
              const Text('Kolom Termuat di PDF:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _columns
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

  void _showCsvPreviewModal(String csvContent, String filename) {
    final rowCount = csvContent.split('\n').length;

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
                      isWali
                          ? '${(_metadata['kelas_nama'] != null && _metadata['kelas_nama'] != 'Semua Kelas') ? '${_metadata['kelas_nama']} • ' : ''}${_metadata['semester_label'] ?? 'Semua Semester'} • Total: $rowCount Baris (UTF-8)'
                          : '${_metadata['kelas_nama'] ?? 'Semua Kelas'} • ${_metadata['semester_label'] ?? 'Semua Semester'} • Total: $rowCount Baris (UTF-8)',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMain),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

  void _showAddEditNilaiDialog([Map<String, dynamic>? existingItem]) {
    final isEdit = existingItem != null;
    int? selectedSantriId = isEdit
        ? (existingItem['santri_id'] as num?)?.toInt()
        : (_santriList.isNotEmpty ? (_santriList[0]['id'] as num?)?.toInt() : null);
    int? selectedKelasId = isEdit
        ? (existingItem['kelas_id'] as num?)?.toInt()
        : (_kelasList.isNotEmpty ? (_kelasList[0]['id'] as num?)?.toInt() : null);
    int? selectedMapelId = isEdit
        ? ((existingItem['mapel_id'] ?? existingItem['mata_pelajaran_id']) as num?)?.toInt()
        : (_mapelList.isNotEmpty ? (_mapelList[0]['id'] as num?)?.toInt() : null);

    final rawKat = isEdit ? (existingItem['kategori_nilai']?.toString() ?? 'Nilai Mingguan') : 'Nilai Mingguan';
    String selectedKategori = _kategoriOptions.firstWhere(
      (k) => k.toLowerCase() == rawKat.toLowerCase(),
      orElse: () => _selectedKategori != 'all' ? _selectedKategori : 'Nilai Mingguan',
    );
    final nowMonth = DateTime.now().month;
    final nowYear = DateTime.now().year;
    String selectedSem = isEdit
        ? (existingItem['semester']?.toString() ?? (nowMonth >= 7 ? 'Ganjil' : 'Genap'))
        : (nowMonth >= 7 ? 'Ganjil' : 'Genap');
    String selectedAy = isEdit
        ? (existingItem['tahun_ajaran']?.toString() ??
            (nowMonth >= 7 ? '$nowYear/${nowYear + 1}' : '${nowYear - 1}/$nowYear'))
        : (nowMonth >= 7 ? '$nowYear/${nowYear + 1}' : '${nowYear - 1}/$nowYear');

    final skorCtrl = TextEditingController(text: isEdit ? '${existingItem['skor_nilai'] ?? 80}' : '85');
    final ketCtrl = TextEditingController(text: isEdit ? (existingItem['keterangan']?.toString() ?? '') : '');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final ayChoices = <String>{..._tahunAjaranOptions, selectedAy}.toList()..sort((a, b) => b.compareTo(a));
          final safeSantriId = _santriList.any((s) => (s['id'] as num?)?.toInt() == selectedSantriId)
              ? selectedSantriId
              : null;
          final safeKelasId = _kelasList.any((k) => (k['id'] as num?)?.toInt() == selectedKelasId)
              ? selectedKelasId
              : null;
          final safeMapelId = _mapelList.any((m) => (m['id'] as num?)?.toInt() == selectedMapelId)
              ? selectedMapelId
              : null;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isEdit ? 'Edit Nilai Santri' : 'Input Nilai Akademik Baru',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: safeSantriId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Pilih Santri*'),
                    items: _santriList.map<DropdownMenuItem<int>>((s) {
                      return DropdownMenuItem<int>(
                        value: (s['id'] as num).toInt(),
                        child: Text(
                          '${s['nama_lengkap'] ?? '-'} (${s['nis'] ?? '-'})',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setDialogState(() {
                        selectedSantriId = val;
                        final matched = _santriList.cast<Map<String, dynamic>?>().firstWhere(
                              (el) => el != null && (el['id'] as num?)?.toInt() == val,
                              orElse: () => null,
                            );
                        if (matched != null && matched['kelas_id'] != null) {
                          selectedKelasId = (matched['kelas_id'] as num).toInt();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: safeKelasId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Rombel Kelas*'),
                    items: _kelasList.map<DropdownMenuItem<int>>((k) {
                      return DropdownMenuItem<int>(
                        value: (k['id'] as num).toInt(),
                        child: Text(
                          '${k['nama_kelas'] ?? '-'}',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedKelasId = val),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: safeMapelId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Mata Pelajaran*'),
                    items: _mapelList.map<DropdownMenuItem<int>>((m) {
                      final mName = (m['nama'] ?? m['nama_pelajaran'] ?? 'Mapel #${m['id']}').toString();
                      return DropdownMenuItem<int>(
                        value: (m['id'] as num).toInt(),
                        child: Text(mName, overflow: TextOverflow.ellipsis, maxLines: 1),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedMapelId = val),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedKategori,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori Penilaian*'),
                    items: _kategoriOptions.map<DropdownMenuItem<String>>((kat) {
                      return DropdownMenuItem<String>(
                        value: kat,
                        child: Text(kat, overflow: TextOverflow.ellipsis, maxLines: 1),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedKategori = val ?? 'Nilai Mingguan'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedSem == 'Genap' ? 'Genap' : 'Ganjil',
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Semester'),
                          items: const [
                            DropdownMenuItem(value: 'Ganjil', child: Text('Ganjil', overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'Genap', child: Text('Genap', overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (val) => setDialogState(() => selectedSem = val ?? 'Ganjil'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedAy,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Tahun Ajaran'),
                          items: ayChoices
                              .map(
                                (ay) => DropdownMenuItem(
                                  value: ay,
                                  child: Text(ay, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (val) => setDialogState(() {
                            if (val != null) selectedAy = val;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: skorCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Skor Nilai (0 - 100)*',
                      hintText: 'Contoh: 88.5',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ketCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan / Catatan Evaluasi',
                      hintText: 'Catatan kemajuan belajar santri...',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  final skor = double.tryParse(skorCtrl.text.trim()) ?? 0.0;
                  if (selectedSantriId == null || selectedMapelId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Lengkapi santri dan mata pelajaran terlebih dahulu.')),
                    );
                    return;
                  }

                  final payload = <String, dynamic>{
                    'santri_id': selectedSantriId,
                    if (selectedKelasId != null) 'kelas_id': selectedKelasId,
                    'mapel_id': selectedMapelId,
                    'kategori_nilai': selectedKategori,
                    'semester': selectedSem,
                    'tahun_ajaran': selectedAy,
                    'skor_nilai': skor,
                    'keterangan': ketCtrl.text.trim(),
                    'tanggal': DateTime.now().toIso8601String().split('T')[0],
                  };

                  try {
                    final dio = DioClient();
                    if (isEdit) {
                      await dio.put('/nilai/${existingItem['id']}', data: payload);
                    } else {
                      await dio.post('/nilai/', data: payload);
                    }
                    if (!context.mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isEdit ? 'Nilai berhasil diperbarui' : 'Nilai santri berhasil disimpan'),
                        backgroundColor: AppColors.emerald700,
                      ),
                    );
                    _fetchGrades();
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gagal menyimpan nilai: $e'), backgroundColor: AppColors.error),
                    );
                  }
                },
                child: Text(isEdit ? 'Perbarui' : 'Simpan Nilai'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteNilai(Map<String, dynamic> item) {
    final mapelNama = (item['mata_pelajaran'] ?? item['mapel_nama'] ?? item['mata_pelajaran_nama'] ?? 'ini').toString();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Catatan Nilai', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text('Yakin ingin menghapus nilai mata pelajaran $mapelNama?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await DioClient().delete('/nilai/${item['id']}');
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Nilai berhasil dihapus'), backgroundColor: AppColors.emerald700),
                );
                _fetchGrades();
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Gagal menghapus: $e'), backgroundColor: AppColors.error),
                );
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  String _gradeLetter(num skor) {
    if (skor >= 85) return 'A';
    if (skor >= 75) return 'B';
    if (skor >= 65) return 'C';
    return 'D';
  }

  bool get _hasActiveFilters {
    final role = _resolveUserRole(context, listen: false);
    final isWali = role == AppConstants.roleWali || role == AppConstants.roleWaliSantri;
    return (!isWali && _selectedKelasId != null) ||
        _selectedSemester != 'all' ||
        _selectedTahunAjaran != 'all' ||
        _selectedMapelId != null ||
        _selectedGuruId != null ||
        _selectedKategori != 'all' ||
        _searchCtrl.text.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final role = _resolveUserRole(context);
    final isAdmin = role == AppConstants.roleAdmin;
    final isGuru = role == AppConstants.roleGuru;
    final isSantri = role == AppConstants.roleSantri;
    final isWali = role == AppConstants.roleWali || role == AppConstants.roleWaliSantri;

    String pageTitle = 'Nilai Akademik & Ujian';
    if (isSantri) pageTitle = 'Rekap & Laporan Nilai';
    if (isWali) pageTitle = 'Rekap Nilai Ananda';

    final int? safeKelasId = _kelasList.any((k) => (k['id'] as num?)?.toInt() == _selectedKelasId)
        ? _selectedKelasId
        : null;
    final int? safeMapelId = _mapelList.any((m) => (m['id'] as num?)?.toInt() == _selectedMapelId)
        ? _selectedMapelId
        : null;
    final int? safeGuruId = _guruList.any((g) => (g['id'] as num?)?.toInt() == _selectedGuruId)
        ? _selectedGuruId
        : null;
    final String safeAy = _tahunAjaranOptions.contains(_selectedTahunAjaran) ? _selectedTahunAjaran : 'all';

    final totalCount = ((_summary['total_catatan'] ?? _summary['total'] ?? _grades.length) as num).toInt();
    final avgScore = (_summary['rata_rata'] ?? 0).toString();
    final maxScore = (_summary['tertinggi'] ?? 0).toString();
    final minScore = (_summary['terendah'] ?? 0).toString();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        showBackButton: widget.showBackButton ?? Navigator.of(context).canPop(),
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        title: pageTitle,
        subtitle: 'Parameter Laporan & Ekspor PDF / CSV',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _fetchGrades,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border.withValues(alpha: 0.9))),
          boxShadow: const [
            BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, -3)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    key: const ValueKey('academic_export_pdf_btn'),
                    onPressed: _isLoading ? null : () => _exportGrades('pdf'),
                    icon: const Icon(Icons.picture_as_pdf, color: Colors.white, size: 18),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFB91C1C),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Ekspor & Cetak PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    key: const ValueKey('academic_export_csv_btn'),
                    onPressed: _isLoading ? null : () => _exportGrades('csv'),
                    icon: const Icon(Icons.table_view, color: Colors.white, size: 18),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Ekspor CSV Riil', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isAdmin)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Color(0xFFB45309), size: 19),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Mode Admin: Read-Only & Cetak Laporan Resmi. Input nilai dipegang Guru Pengampu.',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),

            if (isGuru)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('academic_add_grade_btn'),
                    onPressed: () => _showAddEditNilaiDialog(),
                    icon: const Icon(Icons.add_circle_outline, size: 19, color: AppColors.gold400),
                    label: const Text(
                      'Input Nilai Akademik Santri',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald800,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),

            // ── Emerald Gradient Summary KPI Card ──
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
                          'Ringkasan Nilai Akademik',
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
                          '$totalCount Catatan',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildKpiMini('Rata-rata', avgScore, const Color(0xFF4ADE80))),
                      Expanded(child: _buildKpiMini('Tertinggi', maxScore, const Color(0xFF93C5FD))),
                      Expanded(child: _buildKpiMini('Terendah', minScore, const Color(0xFFFBBF24))),
                      Expanded(child: _buildKpiMini('Total', '$totalCount', Colors.white)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── Parameter Laporan Card ──
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.tune, size: 17, color: AppColors.emerald700),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Parameter Laporan',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_hasActiveFilters)
                          TextButton.icon(
                            key: const ValueKey('academic_reset_filter_btn'),
                            onPressed: _resetFilters,
                            icon: const Icon(Icons.restart_alt, size: 15),
                            label: const Text('Reset', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Kelas: Teks statis untuk Wali, Terkunci untuk Santri, Dropdown untuk Admin/Guru
                    if (isWali) ...[
                      Container(
                        key: const ValueKey('academic_kelas_wali_static'),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.school, size: 16, color: AppColors.emerald700),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (_metadata['kelas_nama'] != null && _metadata['kelas_nama'] != 'Semua Kelas')
                                    ? 'Kelas: ${_metadata['kelas_nama']}'
                                    : (_grades.isNotEmpty && _grades[0]['kelas_nama'] != null
                                        ? 'Kelas: ${_grades[0]['kelas_nama']}'
                                        : 'Kelas Ananda'),
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.textMain),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ] else ...[
                      if (isSantri)
                        Container(
                          key: const ValueKey('academic_kelas_locked'),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.school, size: 16, color: AppColors.emerald700),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  (_metadata['kelas_nama'] != null && _metadata['kelas_nama'] != 'Semua Kelas')
                                      ? 'Kelas: ${_metadata['kelas_nama']}'
                                      : (_grades.isNotEmpty && _grades[0]['kelas_nama'] != null
                                          ? 'Kelas: ${_grades[0]['kelas_nama']}'
                                          : 'Kelas Anda (Terkunci)'),
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.textMain),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.emerald50,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: AppColors.emerald500.withValues(alpha: 0.3)),
                                ),
                                child: const Text(
                                  'Terkunci',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.emerald800),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        KeyedSubtree(
                          key: const ValueKey('academic_kelas_dropdown'),
                          child: DropdownButtonFormField<int?>(
                            key: ValueKey('acad_kelas_${safeKelasId ?? "all"}_${_kelasList.length}'),
                            initialValue: safeKelasId,
                            isExpanded: true,
                            isDense: true,
                            decoration: const InputDecoration(
                              labelText: 'Kelas / Rombel',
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
                              _fetchGrades();
                            },
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],

                    // Nama Guru Dropdown
                    KeyedSubtree(
                      key: const ValueKey('academic_guru_dropdown'),
                      child: DropdownButtonFormField<int?>(
                        key: ValueKey('acad_guru_${safeGuruId ?? "all"}_${_guruList.length}'),
                        initialValue: safeGuruId,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Nama Guru',
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Semua Guru', overflow: TextOverflow.ellipsis, maxLines: 1),
                          ),
                          ..._guruList.map(
                            (g) => DropdownMenuItem<int?>(
                              value: (g['id'] as num?)?.toInt(),
                              child: Text(
                                (g['nama_lengkap'] ?? g['nama'] ?? 'Guru #${g['id']}').toString(),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedGuruId = val);
                          _fetchGrades();
                        },
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Row: Semester & Tahun Ajaran
                    Row(
                      children: [
                        Expanded(
                          child: KeyedSubtree(
                            key: const ValueKey('academic_semester_dropdown'),
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('acad_sem_$_selectedSemester'),
                              initialValue: _selectedSemester,
                              isExpanded: true,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Semester',
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text('Semua Semester', overflow: TextOverflow.ellipsis, maxLines: 1),
                                ),
                                DropdownMenuItem(
                                  value: 'ganjil',
                                  child: Text('Ganjil', overflow: TextOverflow.ellipsis, maxLines: 1),
                                ),
                                DropdownMenuItem(
                                  value: 'genap',
                                  child: Text('Genap', overflow: TextOverflow.ellipsis, maxLines: 1),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedSemester = val);
                                  _fetchGrades();
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: KeyedSubtree(
                            key: const ValueKey('academic_tahun_ajaran_dropdown'),
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('acad_ay_${safeAy}_${_tahunAjaranOptions.length}'),
                              initialValue: safeAy,
                              isExpanded: true,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Tahun Ajaran',
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: 'all',
                                  child: Text('Semua TA', overflow: TextOverflow.ellipsis, maxLines: 1),
                                ),
                                ..._tahunAjaranOptions.map(
                                  (ay) => DropdownMenuItem(
                                    value: ay,
                                    child: Text(ay, overflow: TextOverflow.ellipsis, maxLines: 1),
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedTahunAjaran = val);
                                  _fetchGrades();
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Mata Pelajaran Dropdown
                    KeyedSubtree(
                      key: const ValueKey('academic_mapel_dropdown'),
                      child: DropdownButtonFormField<int?>(
                        key: ValueKey('acad_mapel_${safeMapelId ?? "all"}_${_mapelList.length}'),
                        initialValue: safeMapelId,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Mata Pelajaran',
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Semua Mata Pelajaran', overflow: TextOverflow.ellipsis, maxLines: 1),
                          ),
                          ..._mapelList.map(
                            (m) => DropdownMenuItem<int?>(
                              value: (m['id'] as num?)?.toInt(),
                              child: Text(
                                (m['nama'] ?? m['nama_pelajaran'] ?? 'Mapel #${m['id']}').toString(),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedMapelId = val);
                          _fetchGrades();
                        },
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Kategori Penilaian Dropdown
                    KeyedSubtree(
                      key: const ValueKey('academic_kategori_dropdown'),
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('acad_kat_$_selectedKategori'),
                        initialValue: _selectedKategori,
                        isExpanded: true,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: isWali ? 'Jenis Ujian' : 'Kategori Penilaian',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(isWali ? 'Semua Jenis Ujian' : 'Semua Kategori Nilai', overflow: TextOverflow.ellipsis, maxLines: 1),
                          ),
                          ..._kategoriOptions.map(
                            (kat) => DropdownMenuItem(
                              value: kat,
                              child: Text(kat, overflow: TextOverflow.ellipsis, maxLines: 1),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedKategori = val);
                            _fetchGrades();
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Pencarian Santri / Guru / Mapel (Khusus Non-Santri)
                    if (!isSantri)
                      TextField(
                        key: const ValueKey('academic_search_input'),
                        controller: _searchCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _fetchGrades(),
                        decoration: InputDecoration(
                          hintText: isWali ? 'Cari mapel atau guru...' : 'Cari nama siswa, guru, atau mapel...',
                          hintStyle: const TextStyle(fontSize: 12),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.textSec),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.arrow_forward, size: 18, color: AppColors.emerald700),
                            tooltip: 'Terapkan Pencarian',
                            onPressed: _fetchGrades,
                          ),
                        ),
                      ),
                    if (isSantri)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.emerald50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.emerald700.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.emerald700),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Rekapan Nilai Akademik Kelas (${_grades.length} Nilai)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.emerald900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // ── Active Scope Summary Pill ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.emerald50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.emerald700.withValues(alpha: 0.25)),
              ),
              child: Text(
                isWali
                    ? '${(_metadata['kelas_nama'] != null && _metadata['kelas_nama'] != 'Semua Kelas') ? '${_metadata['kelas_nama']} • ' : ''}${_metadata['semester_label'] ?? 'Semua Semester'} • ${_metadata['tahun_ajaran_label'] ?? 'Semua TA'} • ${_metadata['mata_pelajaran_nama'] ?? 'Semua Mapel'}'
                    : '${_metadata['kelas_nama'] ?? 'Semua Kelas'} • ${_metadata['semester_label'] ?? 'Semua Semester'} • ${_metadata['tahun_ajaran_label'] ?? 'Semua TA'} • ${_metadata['mata_pelajaran_nama'] ?? 'Semua Mapel'}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emerald800),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 12),

            // ── Content List / Loading / Error ──
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: AppColors.emerald700)),
              )
            else if (_error != null)
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline, color: AppColors.error, size: 32),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.error),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _fetchGrades,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_grades.isEmpty)
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.assignment_outlined, size: 46, color: AppColors.textSec.withValues(alpha: 0.5)),
                        const SizedBox(height: 10),
                        const Text(
                          'Belum ada data nilai akademik',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isWali
                              ? 'Sesuaikan Parameter Laporan (Semester, Tahun Ajaran, atau Mapel) untuk melihat data lain.'
                              : 'Sesuaikan Parameter Laporan (Kelas, Semester, Tahun Ajaran, atau Mapel) untuk melihat data lain.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _grades.length,
                itemBuilder: (ctx, i) {
                  final item = _grades[i];
                  final skor = (item['skor_nilai'] ?? item['nilai_angka'] ?? 0) as num;
                  final huruf = (item['nilai_huruf']?.toString().isNotEmpty == true)
                      ? item['nilai_huruf'].toString()
                      : _gradeLetter(skor);
                  final nilaiDisplay = item['nilai_display']?.toString() ?? '$skor ($huruf)';

                  final namaSiswa = (item['nama_siswa'] ?? item['santri_nama'] ?? '-').toString();
                  final nis = (item['santri_nis'] ?? '-').toString();
                  final kelasNama = (item['kelas_nama'] ?? '-').toString();
                  final namaGuru = (item['nama_guru'] ?? item['guru_nama'] ?? '-').toString();
                  final namaMapel =
                      (item['mata_pelajaran'] ?? item['mapel_nama'] ?? item['mata_pelajaran_nama'] ?? '-').toString();
                  final semesterStr = (item['semester'] ?? '-').toString();
                  final tahunAjaranStr = (item['tahun_ajaran'] ?? '-').toString();
                  final kategoriStr = (item['kategori_nilai'] ?? '-').toString();
                  final tanggalStr = (item['tanggal'] ?? '-').toString();
                  final keteranganStr = (item['keterangan'] ?? '').toString();

                  Color badgeColor = AppColors.emerald700;
                  Color badgeBg = AppColors.emerald50;
                  if (skor < 65) {
                    badgeColor = AppColors.error;
                    badgeBg = const Color(0xFFFEF2F2);
                  } else if (skor < 75) {
                    badgeColor = AppColors.gold700;
                    badgeBg = AppColors.gold50;
                  }

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(Icons.menu_book_outlined, color: badgeColor, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      namaSiswa,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                        color: AppColors.textMain,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'NIS: $nis • $kelasNama',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                                ),
                                child: Text(
                                  nilaiDisplay,
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: badgeColor),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          Text(
                            'Mapel: $namaMapel',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMain),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Guru Pengampu: $namaGuru',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.emerald800, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _buildMetaChip(kategoriStr, const Color(0xFFEFF6FF), const Color(0xFF1D4ED8)),
                              _buildMetaChip('Sem $semesterStr', AppColors.emerald50, AppColors.emerald800),
                              _buildMetaChip(tahunAjaranStr, const Color(0xFFF1F5F9), AppColors.textSec),
                              _buildMetaChip(tanggalStr, const Color(0xFFF8FAFC), AppColors.textMuted),
                            ],
                          ),
                          if (keteranganStr.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.bgApp,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Catatan: $keteranganStr',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                  color: AppColors.textSec,
                                ),
                              ),
                            ),
                          ],
                          if (isGuru) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSec),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  tooltip: 'Edit Nilai',
                                  onPressed: () => _showAddEditNilaiDialog(item),
                                ),
                                const SizedBox(width: 14),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  tooltip: 'Hapus Nilai',
                                  onPressed: () => _confirmDeleteNilai(item),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaChip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: fg),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildKpiMini(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: TextStyle(color: color, fontSize: 16.5, fontWeight: FontWeight.bold)),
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


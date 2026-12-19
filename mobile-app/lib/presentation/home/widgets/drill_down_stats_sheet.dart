// lib/presentation/home/widgets/drill_down_stats_sheet.dart
// Modal Bottom Sheet Interaktif untuk Rincian Detail Statistik (Drill-Down) & Rekap Absensi Dinamis

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/presensi_repository.dart';

enum DrillDownType {
  santriHadir,
  guruHadir,
  kameraAktif,
  izinPending,
  rekapHadir,
  rekapIzin,
  rekapAlfa,
  rekapSakit,
}

class DrillDownStatsSheet extends StatefulWidget {
  final DrillDownType type;
  final String period;
  final String? date;
  final int? month;
  final int? year;
  final String? semester;
  final String? academicYear;

  const DrillDownStatsSheet({
    super.key,
    required this.type,
    this.period = 'monthly',
    this.date,
    this.month,
    this.year,
    this.semester,
    this.academicYear,
  });

  static Future<void> show(
    BuildContext context,
    DrillDownType type, {
    String? period,
    String? date,
    int? month,
    int? year,
    String? semester,
    String? academicYear,
  }) {
    String resolvedPeriod = period ?? 'monthly';
    String? resolvedDate = date;
    int? resolvedMonth = month;
    int? resolvedYear = year;
    String? resolvedSemester = semester;
    String? resolvedAcademicYear = academicYear;

    try {
      final prov = Provider.of<PresensiProvider>(context, listen: false);
      resolvedPeriod = period ?? prov.selectedRecapPeriod;
      resolvedDate = date ?? prov.selectedRecapDate;
      resolvedMonth = month ?? prov.selectedRecapMonth;
      resolvedYear = year ?? prov.selectedRecapYear;
      resolvedSemester = semester ?? prov.selectedRecapSemester;
      resolvedAcademicYear = academicYear ?? prov.selectedRecapAcademicYear;
    } catch (_) {}

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DrillDownStatsSheet(
        type: type,
        period: resolvedPeriod,
        date: resolvedDate,
        month: resolvedMonth,
        year: resolvedYear,
        semester: resolvedSemester,
        academicYear: resolvedAcademicYear,
      ),
    );
  }

  @override
  State<DrillDownStatsSheet> createState() => _DrillDownStatsSheetState();
}

class _DrillDownStatsSheetState extends State<DrillDownStatsSheet> {
  String _searchQuery = '';
  bool _isLoading = false;
  String? _errorMsg;

  List<Map<String, dynamic>> _santriHadirList = [];
  List<Map<String, dynamic>> _guruHadirList = [];
  List<Map<String, dynamic>> _kameraList = [];
  List<Map<String, dynamic>> _izinPendingList = [];
  List<Map<String, dynamic>> _rekapDetailsList = [];

  String _periodLabel = '';
  String _startDate = '';
  String _endDate = '';
  String _bulanMeta = '';
  String _tahunMeta = '';
  String _semesterMeta = '';
  int _totalRecords = 0;
  int _uniqueSantri = 0;

  bool get _isRekapType =>
      widget.type == DrillDownType.rekapHadir ||
      widget.type == DrillDownType.rekapIzin ||
      widget.type == DrillDownType.rekapAlfa ||
      widget.type == DrillDownType.rekapSakit;

  String _rekapCategoryKey() {
    switch (widget.type) {
      case DrillDownType.rekapHadir:
        return 'hadir';
      case DrillDownType.rekapIzin:
        return 'izin';
      case DrillDownType.rekapAlfa:
        return 'alfa';
      case DrillDownType.rekapSakit:
        return 'sakit';
      default:
        return 'hadir';
    }
  }

  String _rekapCategoryLabel() {
    switch (widget.type) {
      case DrillDownType.rekapHadir:
        return 'Hadir';
      case DrillDownType.rekapIzin:
        return 'Izin';
      case DrillDownType.rekapAlfa:
        return 'Alfa';
      case DrillDownType.rekapSakit:
        return 'Sakit';
      default:
        return 'Absensi';
    }
  }

  static String _formatPeriodName(String key) {
    switch (key.toLowerCase()) {
      case 'daily':
      case 'harian':
        return 'Harian';
      case 'weekly':
      case 'mingguan':
        return 'Mingguan';
      case 'yearly':
      case 'tahunan':
        return 'Tahunan';
      default:
        return 'Bulanan';
    }
  }

  @override
  void initState() {
    super.initState();
    _periodLabel = _formatPeriodName(widget.period);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchDrillDownData();
    });
  }

  Future<void> _fetchDrillDownData() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      if (_isRekapType) {
        Map<String, dynamic>? res;
        try {
          res = await context.read<PresensiProvider>().fetchAttendanceDetails(
                category: _rekapCategoryKey(),
                period: widget.period,
                date: widget.date,
                month: widget.month,
                year: widget.year,
                semester: widget.semester,
                academicYear: widget.academicYear,
              );
        } catch (_) {
          res = await PresensiRepository().getDashboardAttendanceDetails(
            category: _rekapCategoryKey(),
            period: widget.period,
            date: widget.date,
            month: widget.month,
            year: widget.year,
            semester: widget.semester,
            academicYear: widget.academicYear,
          );
        }

        if (mounted && res != null) {
          final rawData = res['data'] is List ? (res['data'] as List) : <dynamic>[];
          setState(() {
            _periodLabel = (res!['period_label'] ?? _formatPeriodName(widget.period)).toString();
            _startDate = (res['start_date'] ?? '').toString();
            _endDate = (res['end_date'] ?? '').toString();
            _bulanMeta = (res['bulan'] ?? '-').toString();
            _tahunMeta = (res['tahun'] ?? '-').toString();
            _semesterMeta = (res['semester'] ?? '-').toString();
            _totalRecords = (res['total'] is num) ? (res['total'] as num).toInt() : rawData.length;
            _uniqueSantri = (res['unique_santri'] is num) ? (res['unique_santri'] as num).toInt() : rawData.length;
            _rekapDetailsList = rawData
                .whereType<Map>()
                .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
                .toList();
          });
        } else if (mounted) {
          setState(() {
            _errorMsg = 'Gagal memuat rincian absensi dari server.';
          });
        }
        return;
      }

      final dio = DioClient();
      final nowStr = DateTime.now().toIso8601String().substring(0, 10);
      if (widget.type == DrillDownType.santriHadir) {
        final res = await dio.get('/presensi-santri/?tanggal=$nowStr');
        final raw = res.data is Map ? (res.data['data'] ?? res.data['items'] ?? []) : (res.data is List ? res.data : []);
        if (mounted && raw is List) {
          final hadirOnly = raw.where((e) {
            final st = (e['status'] ?? '').toString().toLowerCase();
            return st == 'hadir' || st == 'terlambat';
          }).toList();
          setState(() {
            _santriHadirList = hadirOnly.map<Map<String, dynamic>>((e) {
              final waktuRaw = (e['waktu_masuk'] ?? e['waktu'] ?? '').toString();
              final waktuPart = waktuRaw.contains('T') ? waktuRaw.split('T').last : waktuRaw;
              final jamMasuk = waktuPart.length >= 5 ? waktuPart.substring(0, 5) : (waktuPart.isNotEmpty ? waktuPart : '-');
              return {
                'nama': e['santri_nama'] ?? e['nama_santri'] ?? e['nama_lengkap'] ?? e['nama'] ?? 'Santri',
                'nis': e['santri_nis'] ?? e['nisn'] ?? e['nis'] ?? '-',
                'kelas': e['kelas_nama'] ?? e['kelas'] ?? '-',
                'jam': jamMasuk,
                'status': (e['status'] ?? 'hadir').toString().toUpperCase(),
                'kamera': e['lokasi_kamera'] ?? e['catatan'] ?? 'Kamera AI',
              };
            }).toList();
          });
        }
      } else if (widget.type == DrillDownType.guruHadir) {
        final res = await dio.get('/presensi-guru/?tanggal=$nowStr');
        final raw = res.data is Map ? (res.data['data'] ?? res.data['items'] ?? []) : (res.data is List ? res.data : []);
        if (mounted && raw is List) {
          final hadirOnly = raw.where((e) {
            final st = (e['status'] ?? '').toString().toLowerCase();
            return st == 'hadir' || st == 'terlambat';
          }).toList();
          setState(() {
            _guruHadirList = hadirOnly.map<Map<String, dynamic>>((e) {
              final waktuRaw = (e['waktu'] ?? e['jam_masuk'] ?? '').toString();
              final waktuPart = waktuRaw.contains('T') ? waktuRaw.split('T').last : waktuRaw;
              final jamMasuk = waktuPart.length >= 5 ? waktuPart.substring(0, 5) : (waktuPart.isNotEmpty ? waktuPart : '-');
              return {
                'nama': e['guru_nama'] ?? e['nama_lengkap'] ?? e['nama'] ?? 'Dewan Guru',
                'nip': e['nip'] ?? '-',
                'mapel': e['catatan'] ?? 'Tepat Waktu',
                'jam': jamMasuk,
                'status': (e['status'] ?? 'hadir').toString().toUpperCase(),
              };
            }).toList();
          });
        }
      } else if (widget.type == DrillDownType.kameraAktif) {
        final res = await dio.get('/kamera/?status=active');
        final raw = res.data is Map ? (res.data['data'] ?? res.data['items'] ?? []) : (res.data is List ? res.data : []);
        if (mounted && raw is List) {
          final activeOnly = raw.where((e) => (e['status'] ?? '').toString().toLowerCase() == 'active').toList();
          setState(() {
            _kameraList = activeOnly.map<Map<String, dynamic>>((e) => {
              'nama': e['nama'] ?? 'Kamera AI',
              'lokasi': e['lokasi'] ?? '-',
              'ip': e['stream_url'] ?? '-',
              'status': 'Online (${e['fps'] ?? 25} FPS)',
              'isOnline': true,
            }).toList();
          });
        }
      } else if (widget.type == DrillDownType.izinPending) {
        final res = await dio.get('/perizinan/?status=pending');
        final raw = res.data is Map ? (res.data['data'] ?? res.data['items'] ?? []) : (res.data is List ? res.data : []);
        if (mounted && raw is List) {
          setState(() {
            _izinPendingList = raw.map<Map<String, dynamic>>((e) => {
              'id': e['id'] ?? 0,
              'nama': e['santri_nama'] ?? e['nama_lengkap'] ?? 'Pemohon Izin',
              'peran': e['kelas_nama'] ?? 'Santri',
              'jenis': e['tipe'] ?? 'Izin',
              'alasan': e['alasan'] ?? '-',
              'tanggal': e['tanggal_mulai'] ?? '-',
              'status': (e['status'] ?? 'pending').toString().toUpperCase(),
            }).toList();
          });
        }
      }
    } catch (_) {
      if (mounted && _isRekapType) {
        setState(() => _errorMsg = 'Gagal memuat rincian absensi dari server.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getTitle() {
    switch (widget.type) {
      case DrillDownType.santriHadir:
        return 'Daftar Santri Hadir Hari Ini';
      case DrillDownType.guruHadir:
        return 'Daftar Dewan Guru Hadir';
      case DrillDownType.kameraAktif:
        return 'Status Kamera AI Aktif';
      case DrillDownType.izinPending:
        return 'Pengajuan Perizinan Menunggu Persetujuan';
      case DrillDownType.rekapHadir:
        return 'Rincian Santri Hadir ($_periodLabel)';
      case DrillDownType.rekapIzin:
        return 'Rincian Santri Izin ($_periodLabel)';
      case DrillDownType.rekapAlfa:
        return 'Rincian Santri Alfa ($_periodLabel)';
      case DrillDownType.rekapSakit:
        return 'Rincian Santri Sakit ($_periodLabel)';
    }
  }

  IconData _getIcon() {
    switch (widget.type) {
      case DrillDownType.santriHadir:
        return Icons.people_alt_outlined;
      case DrillDownType.guruHadir:
        return Icons.school_outlined;
      case DrillDownType.kameraAktif:
        return Icons.videocam_outlined;
      case DrillDownType.izinPending:
        return Icons.rule_folder_outlined;
      case DrillDownType.rekapHadir:
        return Icons.check_circle_outline;
      case DrillDownType.rekapIzin:
        return Icons.note_alt_outlined;
      case DrillDownType.rekapAlfa:
        return Icons.warning_amber_rounded;
      case DrillDownType.rekapSakit:
        return Icons.healing_outlined;
    }
  }

  Color _getColor() {
    switch (widget.type) {
      case DrillDownType.santriHadir:
      case DrillDownType.rekapHadir:
        return const Color(0xFF16A34A);
      case DrillDownType.guruHadir:
      case DrillDownType.rekapSakit:
        return const Color(0xFF2563EB);
      case DrillDownType.kameraAktif:
        return AppColors.gold700;
      case DrillDownType.izinPending:
      case DrillDownType.rekapIzin:
        return const Color(0xFFD97706);
      case DrillDownType.rekapAlfa:
        return const Color(0xFFDC2626);
    }
  }

  Future<void> _handleApproval(int id, bool isApprove) async {
    try {
      final dio = DioClient();
      await dio.patch('/perizinan/$id/approve', data: {
        'status': isApprove ? 'disetujui' : 'ditolak',
        'catatan_petugas': isApprove ? 'Disetujui oleh Admin' : 'Ditolak oleh Admin',
      });
      if (mounted) {
        setState(() {
          _izinPendingList.removeWhere((item) => item['id'] == id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isApprove ? 'Pengajuan izin telah DISETUJUI' : 'Pengajuan izin telah DITOLAK',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: isApprove ? AppColors.emerald700 : AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses perizinan: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _getTitle();
    final icon = _getIcon();
    final themeColor = _getColor();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 14),

          // Header Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: themeColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isRekapType
                            ? 'Rincian Tanggal, Bulan, Tahun & Semester ($_periodLabel)'
                            : 'Pembaruan real-time AI Presensi',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSec,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textSec),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Academic Period Summary Strip (Only for Rekap Drill-Downs)
          if (_isRekapType) ...[
            const SizedBox(height: 10),
            _buildAcademicSummaryBanner(themeColor),
          ],

          const SizedBox(height: 10),

          // Search Box
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 18, color: AppColors.textSec),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: _isRekapType
                            ? 'Cari nama santri, NIS, kelas, tanggal, bulan, semester...'
                            : 'Cari nama atau status...',
                        hintStyle: const TextStyle(fontSize: 12, color: AppColors.textSec),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          Expanded(
            child: _buildContentList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAcademicSummaryBanner(Color themeColor) {
    final rangeStr = _startDate.isEmpty
        ? '-'
        : (_startDate == _endDate ? _startDate : '$_startDate s/d $_endDate');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildSummaryTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'Rentang Tanggal',
                    value: rangeStr,
                    color: themeColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSummaryTile(
                    icon: Icons.date_range_outlined,
                    label: 'Bulan & Tahun',
                    value: _bulanMeta.isEmpty ? '-' : '$_bulanMeta $_tahunMeta',
                    color: themeColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildSummaryTile(
                    icon: Icons.school_outlined,
                    label: 'Semester',
                    value: _semesterMeta.isEmpty ? '-' : _semesterMeta,
                    color: AppColors.emerald700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSummaryTile(
                    icon: Icons.analytics_outlined,
                    label: 'Total (${_rekapCategoryLabel()})',
                    value: '$_totalRecords Data • $_uniqueSantri Santri',
                    color: AppColors.textMain,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 11, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSec,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.textMain,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildContentList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.emerald700));
    }

    if (_errorMsg != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 42),
              const SizedBox(height: 10),
              Text(
                _errorMsg!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMain),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _fetchDrillDownData,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_isRekapType) {
      return _buildRekapDetailsList();
    }

    switch (widget.type) {
      case DrillDownType.santriHadir:
        final filtered = _santriHadirList.where((item) {
          final n = item['nama'].toString().toLowerCase();
          final c = item['kelas'].toString().toLowerCase();
          return n.contains(_searchQuery) || c.contains(_searchQuery);
        }).toList();

        if (filtered.isEmpty) return _buildEmpty();

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final s = filtered[i];
            final namaStr = (s['nama'] ?? 'Santri').toString();
            final initial = namaStr.isNotEmpty ? namaStr[0].toUpperCase() : 'S';
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.emerald50,
                    child: Text(
                      initial,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.emerald800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          namaStr,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${s['nis']} • ${s['kelas']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          s['jam'].toString(),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s['kamera'].toString(),
                        style: const TextStyle(fontSize: 9.5, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );

      case DrillDownType.guruHadir:
        final filtered = _guruHadirList.where((item) {
          final n = item['nama'].toString().toLowerCase();
          final m = item['mapel'].toString().toLowerCase();
          return n.contains(_searchQuery) || m.contains(_searchQuery);
        }).toList();

        if (filtered.isEmpty) return _buildEmpty();

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final g = filtered[i];
            final namaStr = (g['nama'] ?? 'Guru').toString();
            final initial = namaStr.isNotEmpty ? namaStr[0].toUpperCase() : 'G';
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: const Color(0xFFEFF6FF),
                    child: Text(
                      initial,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          namaStr,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${g['nip']} • ${g['mapel']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      g['jam'].toString(),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8)),
                    ),
                  ),
                ],
              ),
            );
          },
        );

      case DrillDownType.kameraAktif:
        final filtered = _kameraList.where((item) {
          final n = item['nama'].toString().toLowerCase();
          final l = item['lokasi'].toString().toLowerCase();
          return n.contains(_searchQuery) || l.contains(_searchQuery);
        }).toList();

        if (filtered.isEmpty) return _buildEmpty();

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final k = filtered[i];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.videocam, color: Color(0xFFB45309), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          k['nama'].toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${k['lokasi']} • ${k['ip']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 6, height: 6, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF16A34A))),
                        const SizedBox(width: 5),
                        Text(
                          k['status'].toString(),
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );

      case DrillDownType.izinPending:
        final filtered = _izinPendingList.where((item) {
          final n = item['nama'].toString().toLowerCase();
          final a = item['alasan'].toString().toLowerCase();
          return n.contains(_searchQuery) || a.contains(_searchQuery);
        }).toList();

        if (filtered.isEmpty) {
          return _buildEmpty();
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final iz = filtered[i];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(color: Color(0x06000000), blurRadius: 6, offset: Offset(0, 2)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          iz['nama'].toString(),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          iz['jenis'].toString(),
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${iz['peran']} • Tanggal: ${iz['tanggal']}',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Alasan: "${iz['alasan']}"',
                      style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: Color(0xFF334155)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _handleApproval(iz['id'] as int, false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          child: const Text('Tolak', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _handleApproval(iz['id'] as int, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.emerald700,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            elevation: 0,
                          ),
                          child: const Text('Setujui', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );

      default:
        return _buildRekapDetailsList();
    }
  }

  Widget _buildRekapDetailsList() {
    final themeColor = _getColor();
    final filtered = _rekapDetailsList.where((item) {
      if (_searchQuery.isEmpty) return true;
      final nama = (item['santri_nama'] ?? '').toString().toLowerCase();
      final nis = (item['santri_nis'] ?? '').toString().toLowerCase();
      final kelas = (item['kelas_nama'] ?? '').toString().toLowerCase();
      final tgl = (item['tanggal_formatted'] ?? item['tanggal'] ?? '').toString().toLowerCase();
      final bulan = (item['bulan'] ?? '').toString().toLowerCase();
      final tahun = (item['tahun'] ?? '').toString().toLowerCase();
      final sem = (item['semester'] ?? '').toString().toLowerCase();
      final status = (item['status_label'] ?? '').toString().toLowerCase();
      return nama.contains(_searchQuery) ||
          nis.contains(_searchQuery) ||
          kelas.contains(_searchQuery) ||
          tgl.contains(_searchQuery) ||
          bulan.contains(_searchQuery) ||
          tahun.contains(_searchQuery) ||
          sem.contains(_searchQuery) ||
          status.contains(_searchQuery);
    }).toList();

    if (filtered.isEmpty) {
      return _buildEmpty(
        titleOverride: 'Belum ada data ${_rekapCategoryLabel()} pada periode $_periodLabel',
        subtitleOverride:
            'Periode: ${_startDate.isEmpty ? '-' : '$_startDate s/d $_endDate'}\n$_bulanMeta $_tahunMeta • $_semesterMeta',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = filtered[i];
        final nama = (item['santri_nama'] ?? 'Santri').toString();
        final nis = (item['santri_nis'] ?? '-').toString();
        final kelas = (item['kelas_nama'] ?? '-').toString();
        final hari = (item['hari'] ?? '-').toString();
        final tglFormatted = (item['tanggal_formatted'] ?? item['tanggal'] ?? '-').toString();
        final bulan = (item['bulan'] ?? '-').toString();
        final tahun = (item['tahun'] ?? '-').toString();
        final semester = (item['semester'] ?? '-').toString();
        final statusLabel = (item['status_label'] ?? _rekapCategoryLabel()).toString();
        final waktuMasuk = item['waktu_masuk']?.toString();
        final lokasi = item['lokasi_kamera']?.toString();
        final catatan = item['catatan']?.toString();

        final initial = nama.isNotEmpty ? nama[0].toUpperCase() : 'S';

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(color: Color(0x05000000), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Santri identity & Status badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: themeColor.withValues(alpha: 0.12),
                    child: Text(
                      initial,
                      style: TextStyle(fontWeight: FontWeight.w800, color: themeColor),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nama,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: AppColors.textMain,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'NIS: $nis • $kelas',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: themeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: themeColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: themeColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Academic Info Grid: Tanggal, Bulan, Tahun, Semester (No RenderFlex Overflow)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _detailMetaRow(
                            Icons.calendar_today_outlined,
                            'Tanggal',
                            '$hari, $tglFormatted',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _detailMetaRow(
                            Icons.date_range_outlined,
                            'Bulan',
                            bulan,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _detailMetaRow(
                            Icons.event_outlined,
                            'Tahun',
                            tahun,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _detailMetaRow(
                            Icons.school_outlined,
                            'Semester',
                            semester,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if ((waktuMasuk != null && waktuMasuk.isNotEmpty) ||
                  (lokasi != null && lokasi.isNotEmpty) ||
                  (catatan != null && catatan.isNotEmpty)) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if (waktuMasuk != null && waktuMasuk.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.access_time, size: 12, color: AppColors.textSec),
                          const SizedBox(width: 4),
                          Text(
                            '$waktuMasuk WIB',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSec, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    if (lokasi != null && lokasi.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on_outlined, size: 12, color: AppColors.textSec),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              lokasi,
                              style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    if (catatan != null && catatan.isNotEmpty)
                      Text(
                        'Catatan: $catatan',
                        style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.textSec),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _detailMetaRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 12, color: AppColors.emerald700),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: AppColors.textSec),
              ),
              Text(
                value,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMain),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty({String? titleOverride, String? subtitleOverride}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              alignment: Alignment.center,
              child: const Text(
                '0',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textSec,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              titleOverride ?? 'Belum ada data hari ini',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppColors.textMain,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitleOverride ?? 'Data kosong',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSec,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

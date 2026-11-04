// lib/presentation/home/widgets/drill_down_stats_sheet.dart
// Modal Bottom Sheet Interaktif untuk Rincian Detail Statistik (Drill-Down)

import 'package:flutter/material.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';

enum DrillDownType {
  santriHadir,
  guruHadir,
  kameraAktif,
  izinPending,
  rekapHadir,
  rekapIzin,
  rekapAlfa,
}

class DrillDownStatsSheet extends StatefulWidget {
  final DrillDownType type;

  const DrillDownStatsSheet({
    super.key,
    required this.type,
  });

  static Future<void> show(BuildContext context, DrillDownType type) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DrillDownStatsSheet(type: type),
    );
  }

  @override
  State<DrillDownStatsSheet> createState() => _DrillDownStatsSheetState();
}

class _DrillDownStatsSheetState extends State<DrillDownStatsSheet> {
  String _searchQuery = '';
  bool _isLoading = false;

  List<Map<String, dynamic>> _santriHadirList = [];
  List<Map<String, dynamic>> _guruHadirList = [];
  List<Map<String, dynamic>> _kameraList = [];
  List<Map<String, dynamic>> _izinPendingList = [];

  @override
  void initState() {
    super.initState();
    _fetchDrillDownData();
  }

  Future<void> _fetchDrillDownData() async {
    setState(() => _isLoading = true);
    try {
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
              final jamMasuk = e['waktu_masuk'] != null
                  ? e['waktu_masuk'].toString().split('T').last.substring(0, 5)
                  : (e['waktu'] != null ? e['waktu'].toString().split('T').last.substring(0, 5) : '-');
              return {
                'nama': e['santri_nama'] ?? e['nama_santri'] ?? e['nama_lengkap'] ?? e['nama'] ?? 'Santri',
                'nis': e['santri_nis'] ?? e['nisn'] ?? e['nis'] ?? '-',
                'kelas': e['kelas_nama'] ?? e['kelas'] ?? '-',
                'jam': jamMasuk,
                'status': (e['status'] ?? 'hadir').toString().toUpperCase(),
                'kamera': e['lokasi_kamera'] ?? e['catatan'] ?? 'AI CCTV',
              };
            }).toList();
          });
        }
      } else if (widget.type == DrillDownType.rekapHadir) {
        final res = await dio.get('/presensi-santri/');
        final raw = res.data is Map ? (res.data['data'] ?? res.data['items'] ?? []) : (res.data is List ? res.data : []);
        if (mounted && raw is List) {
          final hadirOnly = raw.where((e) {
            final st = (e['status'] ?? '').toString().toLowerCase();
            return st == 'hadir' || st == 'terlambat';
          }).toList();
          setState(() {
            _santriHadirList = hadirOnly.map<Map<String, dynamic>>((e) {
              final jamMasuk = e['waktu_masuk'] != null
                  ? e['waktu_masuk'].toString().split('T').last.substring(0, 5)
                  : (e['waktu'] != null ? e['waktu'].toString().split('T').last.substring(0, 5) : '-');
              return {
                'nama': e['santri_nama'] ?? e['nama_santri'] ?? e['nama_lengkap'] ?? e['nama'] ?? 'Santri',
                'nis': e['santri_nis'] ?? e['nisn'] ?? e['nis'] ?? '-',
                'kelas': e['kelas_nama'] ?? e['kelas'] ?? '-',
                'jam': jamMasuk,
                'status': (e['status'] ?? 'hadir').toString().toUpperCase(),
                'kamera': e['lokasi_kamera'] ?? e['catatan'] ?? 'AI CCTV',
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
              final jamMasuk = e['waktu'] != null
                  ? e['waktu'].toString().split('T').last.substring(0, 5)
                  : (e['jam_masuk'] ?? '-');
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
              'nama': e['nama'] ?? 'Kamera CCTV',
              'lokasi': e['lokasi'] ?? '-',
              'ip': e['stream_url'] ?? '-',
              'status': 'Online (${e['fps'] ?? 25} FPS)',
              'isOnline': true,
            }).toList();
          });
        }
      } else if (widget.type == DrillDownType.izinPending || widget.type == DrillDownType.rekapIzin || widget.type == DrillDownType.rekapAlfa) {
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
      // Jika kosong / error, biarkan list tetap kosong (0 records)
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
        return 'Status Kamera AI CCTV Aktif';
      case DrillDownType.izinPending:
        return 'Pengajuan Perizinan Menunggu Persetujuan';
      case DrillDownType.rekapHadir:
        return 'Log Kehadiran Bulan Ini';
      case DrillDownType.rekapIzin:
        return 'Log Rekap Izin Bulan Ini';
      case DrillDownType.rekapAlfa:
        return 'Log Rekap Sakit & Dispensasi';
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
        return Icons.healing_outlined;
    }
  }

  Color _getColor() {
    switch (widget.type) {
      case DrillDownType.santriHadir:
      case DrillDownType.rekapHadir:
        return AppColors.emerald700;
      case DrillDownType.guruHadir:
        return const Color(0xFF2563EB);
      case DrillDownType.kameraAktif:
        return AppColors.gold700;
      case DrillDownType.izinPending:
      case DrillDownType.rekapIzin:
        return const Color(0xFFD97706);
      case DrillDownType.rekapAlfa:
        return AppColors.error;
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
        maxHeight: MediaQuery.of(context).size.height * 0.85,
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
          // Drag Handle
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
                    color: themeColor.withOpacity(0.12),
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
                      const Text(
                        'Pembaruan real-time AI Presensi',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSec,
                        ),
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

          const SizedBox(height: 12),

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
                      decoration: const InputDecoration(
                        hintText: 'Cari nama atau status...',
                        hintStyle: TextStyle(fontSize: 12, color: AppColors.textSec),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Body List
          Expanded(
            child: _buildContentList(),
          ),
        ],
      ),
    );
  }

  Widget _buildContentList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.emerald700));
    }
    switch (widget.type) {
      case DrillDownType.santriHadir:
      case DrillDownType.rekapHadir:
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
                      s['nama'][0],
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.emerald800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s['nama'],
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${s['nis']} • ${s['kelas']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  ),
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
                          s['jam'],
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s['kamera'],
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
                      g['nama'][0],
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g['nama'],
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${g['nip']} • ${g['mapel']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      g['jam'],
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
                          k['nama'],
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${k['lokasi']} • ${k['ip']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  ),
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
                          k['status'],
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
      case DrillDownType.rekapIzin:
      case DrillDownType.rekapAlfa:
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
                          iz['nama'],
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          iz['jenis'],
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
                          onPressed: () => _handleApproval(iz['id'], false),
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
                          onPressed: () => _handleApproval(iz['id'], true),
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
    }
  }

  Widget _buildEmpty() {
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
            const Text(
              'Belum ada data hari ini',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppColors.textMain,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              'Data kosong',
              style: TextStyle(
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

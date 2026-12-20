// lib/presentation/guru/jadwal_page.dart
// Halaman jadwal pelajaran KBM lengkap dengan live status & fitur CRUD Admin (Create, Read, Update, Delete)

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/presensi_model.dart';
import '../widgets/common/pesantren_app_bar.dart';

class JadwalPage extends StatefulWidget {
  final ValueChanged<String>? onSelectKelasForAttendance;
  final bool? showBackButton;
  final VoidCallback? onBack;
  final String? title;
  final String? subtitle;

  const JadwalPage({
    super.key,
    this.onSelectKelasForAttendance,
    this.showBackButton,
    this.onBack,
    this.title,
    this.subtitle,
  });

  @override
  State<JadwalPage> createState() => _JadwalPageState();
}

class _JadwalPageState extends State<JadwalPage> {
  String _selectedDay = 'Semua';
  final List<String> _days = ['Semua', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

  // Admin state
  List<dynamic> _adminJadwalList = [];
  List<dynamic> _guruList = [];
  List<dynamic> _kelasList = [];
  List<dynamic> _mapelList = [];
  bool _isLoadingAdmin = false;

  final DioClient _dio = DioClient();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      if (auth.currentUser?.role == 'admin') {
        _fetchAdminData();
        _fetchDropdownData();
      } else {
        context.read<PresensiProvider>().fetchJadwalGuru();
      }
    });
  }

  Future<void> _fetchAdminData([String? hari]) async {
    setState(() => _isLoadingAdmin = true);
    try {
      final Map<String, dynamic> params = {'per_page': 100};
      final targetHari = hari ?? _selectedDay;
      if (targetHari != 'Semua') {
        params['hari'] = targetHari.toLowerCase();
      }
      final res = await _dio.get('/jadwal/', queryParameters: params);
      if (mounted) {
        setState(() {
          _adminJadwalList = res.data['data'] ?? [];
          _isLoadingAdmin = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingAdmin = false);
    }
  }

  Future<void> _fetchDropdownData() async {
    try {
      final results = await Future.wait([
        _dio.get('/guru/', queryParameters: {'per_page': 100}),
        _dio.get('/kelas/', queryParameters: {'per_page': 100}),
        _dio.get('/mata-pelajaran/', queryParameters: {'per_page': 100}),
      ]);

      if (mounted) {
        setState(() {
          _guruList = results[0].data['data'] ?? [];
          _kelasList = results[1].data['data'] ?? [];
          _mapelList = results[2].data['data'] ?? [];
        });
      }
    } catch (_) {}
  }

  Future<void> _deleteJadwal(int id, String mapelNama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jadwal KBM?'),
        content: Text('Yakin ingin menghapus jadwal mata pelajaran "$mapelNama"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _dio.delete('/jadwal/$id');
      if (mounted) {
        setState(() {
          _adminJadwalList.removeWhere((j) => j['id'] == id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Jadwal $mapelNama berhasil dihapus'), backgroundColor: AppColors.emerald700),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus jadwal: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showFormJadwal({Map<String, dynamic>? item}) {
    final isEdit = item != null;
    final id = item?['id'];

    int? selectedGuruId = item?['guru_id'];
    int? selectedKelasId = item?['kelas_id'];
    int? selectedMapelId = item?['mata_pelajaran_id'];
    String selectedHari = (item?['hari'] ?? 'senin').toString().toLowerCase();

    // Pastikan nilai awal dropdown valid
    if (selectedGuruId == null && _guruList.isNotEmpty) selectedGuruId = _guruList.first['id'];
    if (selectedKelasId == null && _kelasList.isNotEmpty) selectedKelasId = _kelasList.first['id'];
    if (selectedMapelId == null && _mapelList.isNotEmpty) selectedMapelId = _mapelList.first['id'];

    final jamMulaiC = TextEditingController(text: item?['jam_mulai'] ?? '07:30');
    final jamSelesaiC = TextEditingController(text: item?['jam_selesai'] ?? '09:00');
    final ruanganC = TextEditingController(text: item?['ruangan'] ?? 'Ruang Kelas 101');

    final hariList = ['senin', 'selasa', 'rabu', 'kamis', 'jumat', 'sabtu', 'minggu'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEdit ? 'Edit Jadwal KBM' : 'Tambah Jadwal Pelajaran Baru',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 4),
                  const Text('Jadwal tersimpan di PostgreSQL dengan deteksi tabrakan otomatis', style: TextStyle(color: AppColors.textSec, fontSize: 12)),
                  const SizedBox(height: 16),

                  // Hari
                  DropdownButtonFormField<String>(
                    value: hariList.contains(selectedHari) ? selectedHari : 'senin',
                    decoration: const InputDecoration(labelText: 'Hari KBM *', prefixIcon: Icon(Icons.calendar_today)),
                    items: hariList.map((h) => DropdownMenuItem(value: h, child: Text(h.toUpperCase()))).toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedHari = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  // Mapel
                  DropdownButtonFormField<int>(
                    value: selectedMapelId,
                    decoration: const InputDecoration(labelText: 'Mata Pelajaran *', prefixIcon: Icon(Icons.menu_book)),
                    items: _mapelList.map<DropdownMenuItem<int>>((m) {
                      return DropdownMenuItem<int>(
                        value: m['id'],
                        child: Text('${m['nama']} (${m['kode']})', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedMapelId = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  // Kelas
                  DropdownButtonFormField<int>(
                    value: selectedKelasId,
                    decoration: const InputDecoration(labelText: 'Rombel Kelas *', prefixIcon: Icon(Icons.meeting_room)),
                    items: _kelasList.map<DropdownMenuItem<int>>((k) {
                      return DropdownMenuItem<int>(
                        value: k['id'],
                        child: Text('${k['nama_kelas']} (${k['tingkat']})', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedKelasId = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  // Guru Pengampu
                  DropdownButtonFormField<int>(
                    value: selectedGuruId,
                    decoration: const InputDecoration(labelText: 'Guru / Asatidz Pengampu *', prefixIcon: Icon(Icons.person)),
                    items: _guruList.map<DropdownMenuItem<int>>((g) {
                      return DropdownMenuItem<int>(
                        value: g['id'],
                        child: Text(g['nama_lengkap'] ?? 'Guru #${g['id']}', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedGuruId = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  // Jam Mulai & Jam Selesai
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: jamMulaiC,
                          decoration: const InputDecoration(labelText: 'Jam Mulai (HH:MM)', hintText: '07:30', prefixIcon: Icon(Icons.access_time)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: jamSelesaiC,
                          decoration: const InputDecoration(labelText: 'Jam Selesai (HH:MM)', hintText: '09:00', prefixIcon: Icon(Icons.access_time_filled)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Ruangan
                  TextField(
                    controller: ruanganC,
                    decoration: const InputDecoration(labelText: 'Ruangan Kelas / Gedung *', hintText: 'Ruang Kelas 101', prefixIcon: Icon(Icons.room)),
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        if (selectedGuruId == null || selectedKelasId == null || selectedMapelId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Guru, Kelas, dan Mapel wajib dipilih!'), backgroundColor: AppColors.error),
                          );
                          return;
                        }

                        Navigator.pop(ctx);
                        final payload = {
                          'guru_id': selectedGuruId,
                          'kelas_id': selectedKelasId,
                          'mata_pelajaran_id': selectedMapelId,
                          'hari': selectedHari,
                          'jam_mulai': jamMulaiC.text.trim().length == 5 ? '${jamMulaiC.text.trim()}:00' : jamMulaiC.text.trim(),
                          'jam_selesai': jamSelesaiC.text.trim().length == 5 ? '${jamSelesaiC.text.trim()}:00' : jamSelesaiC.text.trim(),
                          'ruangan': ruanganC.text.trim(),
                        };

                        try {
                          if (isEdit) {
                            await _dio.put('/jadwal/$id', data: payload);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Jadwal berhasil diperbarui'), backgroundColor: AppColors.emerald700),
                            );
                          } else {
                            await _dio.post('/jadwal/', data: payload);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Jadwal baru berhasil disimpan ke database!'), backgroundColor: AppColors.emerald700),
                            );
                          }
                          _fetchAdminData();
                        } catch (e) {
                          String errorMsg = 'Gagal menyimpan jadwal: $e';
                          if (e is DioException && e.response?.data != null) {
                            final detail = e.response?.data['detail'];
                            if (detail != null) errorMsg = detail.toString();
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(errorMsg), backgroundColor: AppColors.error),
                          );
                        }
                      },
                      child: Text(isEdit ? 'Simpan Perubahan' : 'Tambahkan Jadwal', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _getClassStatus(dynamic j) {
    try {
      final now = DateTime.now();
      final jamMulai = (j is JadwalModel ? j.jamMulai : (j['jam_mulai'] ?? '00:00')).toString();
      final jamSelesai = (j is JadwalModel ? j.jamSelesai : (j['jam_selesai'] ?? '00:00')).toString();
      final startParts = jamMulai.split(':');
      final endParts = jamSelesai.split(':');

      final startMin = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
      final endMin = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);
      final nowMin = now.hour * 60 + now.minute;

      if (nowMin >= startMin && nowMin <= endMin) {
        return 'SEDANG BERLANGSUNG';
      } else if (nowMin < startMin) {
        return 'MENDATANG';
      } else {
        return 'SELESAI';
      }
    } catch (_) {
      return 'TERJADWAL';
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final userRole = (auth.currentUser?.role ?? '').toLowerCase();
    final isAdmin = userRole == 'admin';
    final isSantri = userRole.contains('santri');
    final provider = context.watch<PresensiProvider>();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: widget.title ?? (isAdmin ? 'Manajemen Jadwal KBM' : (isSantri ? 'Jadwal Pelajaran KBM' : 'Jadwal Mengajar KBM')),
        subtitle: widget.subtitle ?? (isAdmin ? 'Kelola Jadwal & Deteksi Tabrakan Jam' : (isSantri ? 'Jadwal Pelajaran Kelas Anda' : 'Jadwal Mingguan Pembelajaran Santri')),
        showBackButton: widget.showBackButton ?? true,
        onBack: widget.onBack ?? () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showFormJadwal(),
              backgroundColor: AppColors.emerald700,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Jadwal', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      body: Column(
        children: [
          // Banner Kunci Kelas Khusus Role Santri
          if (isSantri)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      provider.jadwalGuru.isNotEmpty && (provider.jadwalGuru.first.kelasNama?.isNotEmpty ?? false)
                          ? 'Kelas: ${provider.jadwalGuru.first.kelasNama}'
                          : 'Kelas Anda (Terkunci Otomatis)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMain),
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
            ),

          // Filter Hari
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: _days.map((day) {
                  final isSelected = day == _selectedDay;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(day),
                      selected: isSelected,
                      selectedColor: AppColors.emerald700,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppColors.textSec,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                      backgroundColor: const Color(0xFFF1F5F9),
                      side: BorderSide(
                        color: isSelected ? AppColors.emerald700 : Colors.transparent,
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedDay = day);
                          if (isAdmin) {
                            _fetchAdminData(day);
                          }
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // Schedule List Content
          Expanded(
            child: isAdmin
                ? _buildAdminScheduleList()
                : _buildGuruScheduleList(provider),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminScheduleList() {
    if (_isLoadingAdmin) {
      return const Center(child: CircularProgressIndicator(color: AppColors.emerald700));
    }

    if (_adminJadwalList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy_outlined, size: 48, color: AppColors.textMuted.withAlpha(128)),
            const SizedBox(height: 12),
            Text(
              'Tidak ada jadwal pada filter hari $_selectedDay',
              style: const TextStyle(fontSize: 13, color: AppColors.textSec),
            ),
            const SizedBox(height: 8),
            const Text(
              'Gunakan tombol + Tambah Jadwal di bawah',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _fetchAdminData(),
      color: AppColors.emerald700,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _adminJadwalList.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = _adminJadwalList[index];
          final id = item['id'];
          final mapelNama = item['mata_pelajaran_nama'] ?? (item['mata_pelajaran'] != null ? item['mata_pelajaran']['nama'] : null) ?? 'Mata Pelajaran';
          final kelasNama = item['kelas_nama'] ?? (item['kelas'] != null ? item['kelas']['nama_kelas'] : null) ?? 'Kelas';
          final guruNama = item['guru_nama'] ?? (item['guru'] != null ? item['guru']['nama_lengkap'] : null) ?? 'Guru Pengampu';
          final hari = (item['hari'] ?? '').toString().toUpperCase();
          final jamMulai = (item['jam_mulai'] ?? '').toString().substring(0, 5);
          final jamSelesai = (item['jam_selesai'] ?? '').toString().substring(0, 5);
          final rentang = '$jamMulai - $jamSelesai';
          final ruangan = item['ruangan'] ?? 'Ruang KBM';
          final status = _getClassStatus(item);
          final isOngoing = status == 'SEDANG BERLANGSUNG';

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isOngoing ? AppColors.emerald500 : AppColors.border,
                width: isOngoing ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isOngoing ? AppColors.emerald700.withAlpha(20) : const Color(0x06000000),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOngoing ? AppColors.emerald50 : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$hari • $status',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isOngoing ? AppColors.emerald700 : AppColors.textSec,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          rentang,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald800),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.emerald700),
                          onPressed: () => _showFormJadwal(item: item),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(4),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                          onPressed: () => _deleteJadwal(id, mapelNama),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(4),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  mapelNama,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textMain),
                ),
                const SizedBox(height: 4),
                Text(
                  '$hari | $rentang | $mapelNama | $ruangan | Pengajar: $guruNama',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.emerald800, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.school_outlined, size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(kelasNama, style: const TextStyle(fontSize: 12, color: AppColors.textSec)),
                    const SizedBox(width: 12),
                    const Icon(Icons.room_outlined, size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(ruangan, style: const TextStyle(fontSize: 12, color: AppColors.textSec)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGuruScheduleList(PresensiProvider provider) {
    final filteredJadwal = provider.jadwalGuru.where((j) {
      if (_selectedDay == 'Semua') return true;
      return j.hari.toLowerCase() == _selectedDay.toLowerCase();
    }).toList();

    if (provider.isLoadingGuru) {
      return const Center(child: CircularProgressIndicator(color: AppColors.emerald700));
    }

    if (filteredJadwal.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy_outlined, size: 48, color: AppColors.textMuted.withAlpha(128)),
            const SizedBox(height: 12),
            Text(
              'Tidak ada jadwal mengajar pada hari $_selectedDay',
              style: const TextStyle(fontSize: 13, color: AppColors.textSec),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.fetchJadwalGuru(),
      color: AppColors.emerald700,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: filteredJadwal.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = filteredJadwal[index];
          final status = _getClassStatus(item);
          final isOngoing = status == 'SEDANG BERLANGSUNG';

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isOngoing ? AppColors.emerald500 : AppColors.border,
                width: isOngoing ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isOngoing ? AppColors.emerald700.withAlpha(20) : const Color(0x06000000),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOngoing ? AppColors.emerald50 : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isOngoing ? AppColors.emerald700 : AppColors.textSec,
                        ),
                      ),
                    ),
                    Text(
                      item.rentangWaktu,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald800),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item.mapelNama ?? 'Mata Pelajaran',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textMain),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.hari} | ${item.rentangWaktu} | ${item.mapelNama ?? 'Mapel'} | ${item.ruangan ?? 'Ruangan'} | Pengajar: ${item.guruNama ?? 'Ustadz Pengampu'}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.emerald800, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.school_outlined, size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(item.kelasNama ?? 'Semua Kelas', style: const TextStyle(fontSize: 12, color: AppColors.textSec)),
                    if (item.ruangan != null) ...[
                      const SizedBox(width: 10),
                      const Icon(Icons.room_outlined, size: 14, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(item.ruangan!, style: const TextStyle(fontSize: 12, color: AppColors.textSec)),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

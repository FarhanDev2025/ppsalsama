// lib/presentation/prestasi/prestasi_poin_page.dart
// Modul Nilai Akademik & Rekapan Ujian Santri di Mobile (5 Kategori: Mingguan, Bulanan, Tahunan, Semester 1, Semester 2)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class PrestasiPoinPage extends StatefulWidget {
  final bool? showBackButton;

  const PrestasiPoinPage({super.key, this.showBackButton});

  @override
  State<PrestasiPoinPage> createState() => _PrestasiPoinPageState();
}

class _PrestasiPoinPageState extends State<PrestasiPoinPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _kategoriList = ['Mingguan', 'Bulanan', 'Tahunan', 'Semester 1', 'Semester 2'];

  List<dynamic> _allNilaiList = [];
  Map<String, dynamic> _summary = {};
  List<dynamic> _santriList = [];
  List<dynamic> _kelasList = [];
  List<dynamic> _mapelList = [];

  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _kategoriList.length, vsync: this);
    _fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final dio = DioClient();
      dynamic res;
      try {
        res = await dio.get('/nilai/');
      } catch (_) {
        res = await dio.get('/prestasi/');
      }

      dynamic santriRes;
      try {
        santriRes = await dio.get('/santri/', queryParameters: {'per_page': 100});
      } catch (_) {}

      dynamic kelasRes;
      try {
        kelasRes = await dio.get('/kelas/', queryParameters: {'per_page': 100});
      } catch (_) {}

      dynamic mapelRes;
      try {
        mapelRes = await dio.get('/mata-pelajaran/', queryParameters: {'per_page': 100});
      } catch (_) {}

      if (mounted) {
        setState(() {
          _allNilaiList = res?.data['data'] ?? [];
          _summary = res?.data['summary'] ?? {};
          if (santriRes?.data != null) _santriList = santriRes.data['data'] ?? [];
          if (kelasRes?.data != null) _kelasList = kelasRes.data['data'] ?? [];
          if (mapelRes?.data != null) _mapelList = mapelRes.data['data'] ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat rekapan nilai: $e';
          _isLoading = false;
        });
      }
    }
  }

  void _showAddEditNilaiDialog([dynamic existingItem]) {
    final isEdit = existingItem != null;
    int? selectedSantriId = isEdit ? existingItem['santri_id'] : (_santriList.isNotEmpty ? _santriList[0]['id'] : null);
    int? selectedKelasId = isEdit ? existingItem['kelas_id'] : (_kelasList.isNotEmpty ? _kelasList[0]['id'] : null);
    int? selectedMapelId = isEdit ? existingItem['mata_pelajaran_id'] : (_mapelList.isNotEmpty ? _mapelList[0]['id'] : null);
    String selectedKategori = isEdit ? (existingItem['kategori_nilai'] ?? 'Mingguan') : _kategoriList[_tabController.index];
    final skorCtrl = TextEditingController(text: isEdit ? '${existingItem['skor_nilai'] ?? 80}' : '85');
    final ketCtrl = TextEditingController(text: isEdit ? (existingItem['keterangan'] ?? '') : '');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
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
                  // Santri Selector
                  DropdownButtonFormField<int>(
                    value: selectedSantriId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Pilih Santri*'),
                    items: _santriList.map<DropdownMenuItem<int>>((s) {
                      return DropdownMenuItem<int>(
                        value: s['id'],
                        child: Text('${s['nama_lengkap']} (${s['nis'] ?? '-'})', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setDialogState(() {
                        selectedSantriId = val;
                        // Auto match kelas if santri has kelas_id
                        final matched = _santriList.firstWhere((element) => element['id'] == val, orElse: () => null);
                        if (matched != null && matched['kelas_id'] != null) {
                          selectedKelasId = matched['kelas_id'];
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  // Kelas Selector
                  DropdownButtonFormField<int>(
                    value: selectedKelasId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Rombel Kelas*'),
                    items: _kelasList.map<DropdownMenuItem<int>>((k) {
                      return DropdownMenuItem<int>(
                        value: k['id'],
                        child: Text('${k['nama_kelas']}', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedKelasId = val),
                  ),
                  const SizedBox(height: 12),

                  // Mapel Selector
                  DropdownButtonFormField<int>(
                    value: selectedMapelId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Mata Pelajaran*'),
                    items: _mapelList.map<DropdownMenuItem<int>>((m) {
                      return DropdownMenuItem<int>(
                        value: m['id'],
                        child: Text('${m['nama_pelajaran']}', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedMapelId = val),
                  ),
                  const SizedBox(height: 12),

                  // Kategori Nilai
                  DropdownButtonFormField<String>(
                    value: selectedKategori,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori Penilaian*'),
                    items: _kategoriList.map<DropdownMenuItem<String>>((kat) {
                      return DropdownMenuItem<String>(
                        value: kat,
                        child: Text(kat),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedKategori = val ?? 'Mingguan'),
                  ),
                  const SizedBox(height: 12),

                  // Skor Nilai
                  TextField(
                    controller: skorCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Skor Nilai (0 - 100)*',
                      hintText: 'Contoh: 88.5',
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Keterangan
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
                  if (selectedSantriId == null || selectedKelasId == null || selectedMapelId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Lengkapi santri, kelas, dan mapel terlebih dahulu.')),
                    );
                    return;
                  }

                  final payload = {
                    'santri_id': selectedSantriId,
                    'kelas_id': selectedKelasId,
                    'mata_pelajaran_id': selectedMapelId,
                    'kategori_nilai': selectedKategori,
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
                    if (mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isEdit ? 'Nilai berhasil diperbarui' : 'Nilai santri berhasil disimpan'),
                          backgroundColor: AppColors.emerald700,
                        ),
                      );
                      _fetchData();
                    }
                  } catch (e) {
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

  void _confirmDeleteNilai(dynamic item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Catatan Nilai', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text('Yakin ingin menghapus nilai mata pelajaran ${item['mata_pelajaran_nama'] ?? 'ini'}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                final dio = DioClient();
                await dio.delete('/nilai/${item['id']}');
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Nilai berhasil dihapus'), backgroundColor: AppColors.emerald700),
                );
                _fetchData();
              } catch (e) {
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

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final role = AppConstants.normalizeRole(user?.role);
    final isAdmin = role == AppConstants.roleAdmin;
    final isGuru = role == AppConstants.roleGuru;
    final isSantri = role == AppConstants.roleSantri;
    final isWali = role == AppConstants.roleWali;
    // Otorisasi Eksklusif Guru Pengampu: Admin Read-Only
    final canAdd = isGuru;

    String pageTitle = 'Nilai Akademik & Ujian';
    if (isSantri) pageTitle = 'Rekapan Nilai & Ujian';
    if (isWali) pageTitle = 'Rekapan Nilai & Ujian Ananda';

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
        subtitle: 'Hasil Belajar & Rekapitulasi Evaluasi KBM',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _fetchData,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.gold400,
          indicatorWeight: 3,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: _kategoriList.map((kat) {
            final count = _allNilaiList.where((x) => (x['kategori_nilai'] ?? '').toString().toLowerCase() == kat.toLowerCase()).length;
            return Tab(text: '$kat ($count)');
          }).toList(),
        ),
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _showAddEditNilaiDialog(),
              backgroundColor: AppColors.emerald700,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: AppColors.gold400),
              label: const Text('Input Nilai Santri', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : _error != null
              ? Center(child: Text(_error!))
              : Column(
                  children: [
                    if (isAdmin)
                      Container(
                        margin: const EdgeInsets.only(left: 16, right: 16, top: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.info_outline, color: Color(0xFFB45309), size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Mode Admin: Read-Only. Wewenang input & koreksi nilai dipegang penuh oleh Guru Pengampu kelas.',
                                style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Summary Banner KPI
                    Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                        boxShadow: const [
                          BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildSummaryItem(
                            'Rata-rata Nilai',
                            '${_summary['rata_rata'] ?? 0}',
                            AppColors.emerald700,
                          ),
                          Container(width: 1, height: 36, color: AppColors.border),
                          _buildSummaryItem(
                            'Tertinggi',
                            '${_summary['tertinggi'] ?? 0}',
                            const Color(0xFF2563EB),
                          ),
                          Container(width: 1, height: 36, color: AppColors.border),
                          _buildSummaryItem(
                            'Total Catatan',
                            '${_summary['total_catatan'] ?? _allNilaiList.length}',
                            AppColors.gold700,
                          ),
                        ],
                      ),
                    ),

                    // Tab View for 5 Categories
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: _kategoriList.map((kat) {
                          final filtered = _allNilaiList
                              .where((x) => (x['kategori_nilai'] ?? '').toString().toLowerCase() == kat.toLowerCase())
                              .toList();
                          return _buildCategoryList(filtered, kat, isAdmin, isGuru);
                        }).toList(),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSec, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildCategoryList(List<dynamic> list, String kategoriName, bool isAdmin, bool isGuru) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.assignment_outlined, size: 48, color: AppColors.textSec.withOpacity(0.5)),
              const SizedBox(height: 12),
              const Text(
                'Belum ada data',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
              ),
              const SizedBox(height: 4),
              Text(
                'Belum ada catatan nilai untuk kategori $kategoriName.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.textSec),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final item = list[i];
        final skor = (item['skor_nilai'] ?? 0) as num;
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
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Icon
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.menu_book_outlined, color: badgeColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['mata_pelajaran_nama'] ?? 'Mata Pelajaran',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Santri: ${item['santri_nama'] ?? '-'} (${item['santri_nis'] ?? '-'}) • ${item['kelas_nama'] ?? '-'}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pengajar: ${item['guru_nama'] ?? 'Ustadz Pengampu'}',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.emerald800, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: badgeColor.withOpacity(0.3)),
                      ),
                      child: Text(
                        '$skor',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: badgeColor),
                      ),
                    ),
                  ],
                ),
                if ((item['keterangan'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.bgApp,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Catatan: ${item['keterangan']}',
                      style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: AppColors.textSec),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Periode/Tanggal: ${item['tanggal'] ?? '-'}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    if (isGuru) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSec),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Edit Nilai',
                            onPressed: () => _showAddEditNilaiDialog(item),
                          ),
                          const SizedBox(width: 12),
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
              ],
            ),
          ),
        );
      },
    );
  }
}

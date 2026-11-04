// lib/presentation/admin/admin_monitoring_presensi_page.dart
// Halaman Monitoring Presensi Santri & Guru dengan Fitur Koreksi Manual Ber-Audit Trail di Mobile

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';
import 'admin_audit_log_page.dart';

class AdminMonitoringPresensiPage extends StatefulWidget {
  final bool? showBackButton;

  const AdminMonitoringPresensiPage({super.key, this.showBackButton});

  @override
  State<AdminMonitoringPresensiPage> createState() => _AdminMonitoringPresensiPageState();
}

class _AdminMonitoringPresensiPageState extends State<AdminMonitoringPresensiPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Santri state
  List<dynamic> _santriPresensi = [];
  List<dynamic> _santriList = [];
  List<dynamic> _kelasList = [];
  bool _isLoadingSantri = true;
  String _filterStatusSantri = 'all';
  String _searchSantri = '';
  int? _filterKelasId;

  // Guru state
  List<dynamic> _guruPresensi = [];
  List<dynamic> _guruList = [];
  bool _isLoadingGuru = true;
  String _filterStatusGuru = 'all';
  String _searchGuru = '';

  final DioClient _dio = DioClient();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _fetchAuxiliary();
    _fetchSantriPresensi();
    _fetchGuruPresensi();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchAuxiliary() async {
    try {
      final resK = await _dio.get('/kelas/', queryParameters: {'per_page': 100});
      final resS = await _dio.get('/santri/', queryParameters: {'per_page': 100});
      final resG = await _dio.get('/guru/', queryParameters: {'per_page': 100});
      if (mounted) {
        setState(() {
          _kelasList = resK.data['data'] ?? [];
          _santriList = resS.data['data'] ?? [];
          _guruList = resG.data['data'] ?? [];
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchSantriPresensi() async {
    setState(() => _isLoadingSantri = true);
    try {
      final Map<String, dynamic> params = {'per_page': 100};
      if (_filterStatusSantri != 'all') params['status'] = _filterStatusSantri;
      if (_filterKelasId != null) params['kelas_id'] = _filterKelasId;
      final res = await _dio.get('/presensi-santri/', queryParameters: params);
      if (mounted) {
        setState(() {
          _santriPresensi = res.data['data'] ?? [];
          _isLoadingSantri = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingSantri = false);
    }
  }

  Future<void> _fetchGuruPresensi() async {
    setState(() => _isLoadingGuru = true);
    try {
      final Map<String, dynamic> params = {'per_page': 100};
      if (_filterStatusGuru != 'all') params['status'] = _filterStatusGuru;
      final res = await _dio.get('/presensi-guru/', queryParameters: params);
      if (mounted) {
        setState(() {
          _guruPresensi = res.data['data'] ?? [];
          _isLoadingGuru = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingGuru = false);
    }
  }

  void _openCorrectionModal({
    required bool isSantri,
    required dynamic record,
  }) {
    String selectedStatus = (record['status'] ?? 'hadir').toString().toLowerCase();
    final reasonController = TextEditingController(
      text: record['catatan'] ?? 'Koreksi manual presensi oleh Administrator',
    );
    final targetName = isSantri
        ? (record['santri_nama'] ?? (record['santri'] != null ? record['santri']['nama_lengkap'] : null) ?? 'Santri')
        : (record['guru_nama'] ?? (record['guru'] != null ? record['guru']['nama_lengkap'] : null) ?? 'Guru');

    final statusList = ['hadir', 'terlambat', 'izin', 'sakit', 'alpa'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                      child: const Icon(Icons.edit_calendar, color: AppColors.emerald700, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Koreksi Presensi Manual', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(targetName, style: const TextStyle(fontSize: 13, color: AppColors.emerald800, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),

                const Text('Pilih Status Baru:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: statusList.map((s) {
                    final isSel = selectedStatus == s;
                    return ChoiceChip(
                      label: Text(s.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: isSel ? Colors.white : AppColors.textMain)),
                      selected: isSel,
                      selectedColor: _getStatusColor(s),
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (val) {
                        if (val) setModalState(() => selectedStatus = s);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: reasonController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Alasan Koreksi (Audit Trail Wajib) *',
                    hintText: 'Contoh: Izin terlambat karena ada urusan keluarga mendesak',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final reason = reasonController.text.trim();
                          if (reason.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Alasan koreksi audit trail wajib diisi!'), backgroundColor: AppColors.error),
                            );
                            return;
                          }

                          Navigator.pop(ctx);

                          try {
                            if (isSantri) {
                              final santriId = record['santri_id'] ?? record['id'];
                              final tanggal = record['tanggal'] ?? DateTime.now().toIso8601String().split('T').first;
                              await _dio.post('/presensi-santri/manual', data: {
                                'santri_id': santriId,
                                'tanggal': tanggal,
                                'status': selectedStatus,
                                'catatan': reason,
                              });
                              _fetchSantriPresensi();
                            } else {
                              final guruId = record['guru_id'] ?? record['id'];
                              final tanggal = record['tanggal'] ?? DateTime.now().toIso8601String().split('T').first;
                              await _dio.post('/presensi-guru/manual', data: {
                                'guru_id': guruId,
                                'tanggal': tanggal,
                                'status': selectedStatus,
                                'catatan': reason,
                              });
                              _fetchGuruPresensi();
                            }

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Presensi $targetName berhasil dikoreksi menjadi ${selectedStatus.toUpperCase()} (Audit Log Tercatat)'),
                                backgroundColor: AppColors.emerald700,
                              ),
                            );
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Gagal menyimpan koreksi: $e'), backgroundColor: AppColors.error),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Simpan & Catat Log', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openNewManualModal() {
    int? selectedSantriId = _santriList.isNotEmpty ? _santriList.first['id'] : null;
    String selectedStatus = 'hadir';
    final reasonController = TextEditingController(text: 'Presensi manual langsung oleh Admin');
    final statusList = ['hadir', 'terlambat', 'izin', 'sakit', 'alpa'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const Row(
                  children: [
                    Icon(Icons.add_task, color: AppColors.emerald700, size: 24),
                    SizedBox(width: 12),
                    Text('Input Presensi Manual Baru', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),

                // Santri Picker
                DropdownButtonFormField<int>(
                  value: selectedSantriId,
                  decoration: InputDecoration(
                    labelText: 'Pilih Santri *',
                    prefixIcon: const Icon(Icons.school_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _santriList.map<DropdownMenuItem<int>>((s) {
                    final nama = s['nama_lengkap'] ?? 'Santri #${s['id']}';
                    final nis = s['nis'] != null ? ' (${s['nis']})' : '';
                    return DropdownMenuItem<int>(
                      value: s['id'],
                      child: Text('$nama$nis', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setModalState(() => selectedSantriId = val);
                  },
                ),
                const SizedBox(height: 14),

                const Text('Pilih Status Kehadiran:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: statusList.map((s) {
                    final isSel = selectedStatus == s;
                    return ChoiceChip(
                      label: Text(s.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: isSel ? Colors.white : AppColors.textMain)),
                      selected: isSel,
                      selectedColor: _getStatusColor(s),
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (val) {
                        if (val) setModalState(() => selectedStatus = s);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Catatan / Alasan Manual (Audit Trail)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          if (selectedSantriId == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Pilih santri terlebih dahulu!'), backgroundColor: AppColors.error),
                            );
                            return;
                          }

                          Navigator.pop(ctx);

                          try {
                            await _dio.post('/presensi-santri/manual', data: {
                              'santri_id': selectedSantriId,
                              'status': selectedStatus,
                              'catatan': reasonController.text.trim(),
                            });
                            _fetchSantriPresensi();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Presensi santri manual berhasil disimpan ke database!'), backgroundColor: AppColors.emerald700),
                            );
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Gagal menyimpan presensi manual: $e'), backgroundColor: AppColors.error),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Kirim Presensi', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'hadir':
        return const Color(0xFF16A34A);
      case 'terlambat':
        return const Color(0xFFD97706);
      case 'izin':
        return const Color(0xFF2563EB);
      case 'sakit':
        return const Color(0xFF7C3AED);
      case 'alpa':
        return const Color(0xFFDC2626);
      default:
        return AppColors.emerald700;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Monitoring Presensi',
        subtitle: 'Koreksi Manual Santri & Guru Ber-Audit Trail',
        showBackButton: widget.showBackButton ?? true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Segarkan',
            onPressed: () {
              _fetchSantriPresensi();
              _fetchGuruPresensi();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openNewManualModal(),
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.post_add),
        label: const Text('+ Input Presensi Manual', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // TabBar
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.emerald700,
              unselectedLabelColor: Colors.grey.shade600,
              indicatorColor: AppColors.emerald700,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              tabs: const [
                Tab(icon: Icon(Icons.people_outline), text: 'Presensi Santri'),
                Tab(icon: Icon(Icons.badge_outlined), text: 'Presensi Guru'),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // ── TAB 1: SANTRI ──
                _buildSantriTab(),
                // ── TAB 2: GURU ──
                _buildGuruTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSantriTab() {
    final filtered = _santriPresensi.where((item) {
      if (_searchSantri.isEmpty) return true;
      final nama = (item['santri_nama'] ?? (item['santri'] != null ? item['santri']['nama_lengkap'] : null) ?? '').toString().toLowerCase();
      return nama.contains(_searchSantri.toLowerCase());
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _fetchSantriPresensi(),
      child: Column(
        children: [
          // Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Cari nama santri...',
                    prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.emerald700),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  onChanged: (val) => setState(() => _searchSantri = val),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['all', 'hadir', 'terlambat', 'izin', 'sakit', 'alpa'].map((st) {
                      final isSel = _filterStatusSantri == st;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(st == 'all' ? 'Semua' : st.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isSel ? Colors.white : AppColors.textMain)),
                          selected: isSel,
                          selectedColor: AppColors.emerald700,
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (val) {
                            if (val) {
                              setState(() => _filterStatusSantri = st);
                              _fetchSantriPresensi();
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: _isLoadingSantri
                ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                : filtered.isEmpty
                    ? const Center(child: Text('Tidak ada catatan presensi santri'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final item = filtered[i];
                          final nama = item['santri_nama'] ?? (item['santri'] != null ? item['santri']['nama_lengkap'] : null) ?? 'Santri';
                          final status = (item['status'] ?? 'hadir').toString().toLowerCase();
                          final waktu = item['waktu_masuk'] ?? item['waktu'] ?? item['created_at'] ?? '-';
                          final metode = item['metode'] ?? 'manual';
                          final kelasNama = item['kelas_nama'] ?? '-';
                          final catatan = item['catatan'] ?? '';

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [BoxStyle.subtle()],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        nama,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _getStatusColor(status).withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: _getStatusColor(status).withOpacity(0.4)),
                                      ),
                                      child: Text(
                                        status.toUpperCase(),
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: _getStatusColor(status)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 13, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Text('$waktu • Kelas $kelasNama', style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4)),
                                      child: Text(metode, style: const TextStyle(fontSize: 10, color: Colors.blueGrey)),
                                    ),
                                  ],
                                ),
                                if (catatan.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text('Catatan: $catatan', style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey)),
                                ],
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => _openCorrectionModal(isSantri: true, record: item),
                                    icon: const Icon(Icons.edit_note, size: 16, color: AppColors.emerald700),
                                    label: const Text('Koreksi Manual', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald700)),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuruTab() {
    final filtered = _guruPresensi.where((item) {
      if (_searchGuru.isEmpty) return true;
      final nama = (item['guru_nama'] ?? (item['guru'] != null ? item['guru']['nama_lengkap'] : null) ?? '').toString().toLowerCase();
      return nama.contains(_searchGuru.toLowerCase());
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _fetchGuruPresensi(),
      child: Column(
        children: [
          // Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Cari nama dewan guru...',
                    prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.emerald700),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  onChanged: (val) => setState(() => _searchGuru = val),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['all', 'hadir', 'terlambat', 'izin', 'sakit', 'alpa'].map((st) {
                      final isSel = _filterStatusGuru == st;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(st == 'all' ? 'Semua' : st.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isSel ? Colors.white : AppColors.textMain)),
                          selected: isSel,
                          selectedColor: AppColors.emerald700,
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (val) {
                            if (val) {
                              setState(() => _filterStatusGuru = st);
                              _fetchGuruPresensi();
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: _isLoadingGuru
                ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                : filtered.isEmpty
                    ? const Center(child: Text('Tidak ada catatan presensi guru'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final item = filtered[i];
                          final nama = item['guru_nama'] ?? (item['guru'] != null ? item['guru']['nama_lengkap'] : null) ?? 'Dewan Guru';
                          final status = (item['status'] ?? 'hadir').toString().toLowerCase();
                          final waktu = item['waktu_masuk'] ?? item['waktu'] ?? item['created_at'] ?? '-';
                          final metode = item['metode'] ?? 'gps_selfie';
                          final catatan = item['catatan'] ?? '';

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [BoxStyle.subtle()],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        nama,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _getStatusColor(status).withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: _getStatusColor(status).withOpacity(0.4)),
                                      ),
                                      child: Text(
                                        status.toUpperCase(),
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: _getStatusColor(status)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 13, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Text(waktu.toString(), style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4)),
                                      child: Text(metode, style: const TextStyle(fontSize: 10, color: Colors.blueGrey)),
                                    ),
                                  ],
                                ),
                                if (catatan.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text('Catatan: $catatan', style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey)),
                                ],
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => _openCorrectionModal(isSantri: false, record: item),
                                    icon: const Icon(Icons.edit_note, size: 16, color: AppColors.emerald700),
                                    label: const Text('Koreksi Manual', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald700)),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

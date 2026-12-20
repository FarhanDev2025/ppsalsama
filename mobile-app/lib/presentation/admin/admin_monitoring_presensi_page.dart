// lib/presentation/admin/admin_monitoring_presensi_page.dart
// Halaman Monitoring Presensi Santri & Guru dengan Filter Rentang Waktu & Koreksi Manual Ber-Audit Trail di Mobile

import 'package:flutter/material.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class _MonitoringPeriodOption {
  final String key;
  final String label;

  const _MonitoringPeriodOption(this.key, this.label);
}

class _MonitoringStatusOption {
  final String key;
  final String label;

  const _MonitoringStatusOption(this.key, this.label);
}

class AdminMonitoringPresensiPage extends StatefulWidget {
  final bool? showBackButton;
  final int initialTabIndex;
  final Future<dynamic> Function(String path, Map<String, dynamic> params)? fetchHandler;

  const AdminMonitoringPresensiPage({
    super.key,
    this.showBackButton,
    this.initialTabIndex = 0,
    this.fetchHandler,
  });

  @override
  State<AdminMonitoringPresensiPage> createState() => _AdminMonitoringPresensiPageState();
}

class _AdminMonitoringPresensiPageState extends State<AdminMonitoringPresensiPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const List<_MonitoringPeriodOption> _periodOptions = [
    _MonitoringPeriodOption('all', 'Semua'),
    _MonitoringPeriodOption('today', 'Hari Ini'),
    _MonitoringPeriodOption('this_week', 'Minggu Ini'),
    _MonitoringPeriodOption('this_month', 'Bulan Ini'),
    _MonitoringPeriodOption('this_year', 'Tahun Ini'),
  ];

  static const List<_MonitoringStatusOption> _statusOptions = [
    _MonitoringStatusOption('all', 'Semua'),
    _MonitoringStatusOption('hadir', 'HADIR'),
    _MonitoringStatusOption('terlambat', 'TERLAMBAT'),
    _MonitoringStatusOption('izin', 'IZIN'),
    _MonitoringStatusOption('sakit', 'SAKIT'),
    _MonitoringStatusOption('tidak_hadir', 'ALFA'),
  ];

  static const List<_MonitoringStatusOption> _manualStatusOptions = [
    _MonitoringStatusOption('hadir', 'HADIR'),
    _MonitoringStatusOption('terlambat', 'TERLAMBAT'),
    _MonitoringStatusOption('izin', 'IZIN'),
    _MonitoringStatusOption('sakit', 'SAKIT'),
    _MonitoringStatusOption('tidak_hadir', 'ALFA'),
  ];

  // Santri state
  List<dynamic> _santriPresensi = [];
  List<dynamic> _santriList = [];
  List<dynamic> _kelasList = [];
  bool _isLoadingSantri = true;
  String _filterPeriodSantri = 'all';
  String? _filterDateSantri;
  String _filterStatusSantri = 'all';
  String _searchSantri = '';
  int? _filterKelasId;

  // Guru state
  List<dynamic> _guruPresensi = [];
  bool _isLoadingGuru = true;
  String _filterPeriodGuru = 'all';
  String? _filterDateGuru;
  String _filterStatusGuru = 'all';
  String _searchGuru = '';

  final DioClient _dio = DioClient();

  @override
  void initState() {
    super.initState();
    final safeIdx = widget.initialTabIndex == 1 ? 1 : 0;
    _tabController = TabController(length: 2, vsync: this, initialIndex: safeIdx);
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

  Future<dynamic> _getData(String path, Map<String, dynamic> params) async {
    if (widget.fetchHandler != null) {
      return await widget.fetchHandler!(path, params);
    }
    final res = await _dio.get(path, queryParameters: params);
    return res.data;
  }

  Future<void> _fetchAuxiliary() async {
    try {
      final resK = await _getData('/kelas/', {'per_page': 100});
      final resS = await _getData('/santri/', {'per_page': 100});
      if (mounted) {
        setState(() {
          _kelasList = resK is Map ? (resK['data'] ?? []) : [];
          _santriList = resS is Map ? (resS['data'] ?? []) : [];
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchSantriPresensi() async {
    setState(() => _isLoadingSantri = true);
    try {
      final Map<String, dynamic> params = {'per_page': 100};
      if (_filterDateSantri != null && _filterDateSantri!.isNotEmpty) {
        params['tanggal'] = _filterDateSantri;
      } else {
        params['period'] = _filterPeriodSantri;
      }
      if (_filterStatusSantri != 'all') params['status'] = _filterStatusSantri;
      if (_filterKelasId != null) params['kelas_id'] = _filterKelasId;
      final res = await _getData('/presensi-santri/', params);
      if (mounted) {
        setState(() {
          _santriPresensi = res is Map ? (res['data'] ?? []) : [];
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
      if (_filterDateGuru != null && _filterDateGuru!.isNotEmpty) {
        params['tanggal'] = _filterDateGuru;
      } else {
        params['period'] = _filterPeriodGuru;
      }
      if (_filterStatusGuru != 'all') params['status'] = _filterStatusGuru;
      final res = await _getData('/presensi-guru/', params);
      if (mounted) {
        setState(() {
          _guruPresensi = res is Map ? (res['data'] ?? []) : [];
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
    if (selectedStatus == 'alpa' || selectedStatus == 'alfa') {
      selectedStatus = 'tidak_hadir';
    }
    final reasonController = TextEditingController(
      text: record['catatan'] ?? 'Koreksi manual presensi oleh Administrator',
    );
    final targetName = isSantri
        ? (record['santri_nama'] ?? (record['santri'] != null ? record['santri']['nama_lengkap'] : null) ?? 'Santri')
        : (record['guru_nama'] ?? (record['guru'] != null ? record['guru']['nama_lengkap'] : null) ?? 'Guru');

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
                  children: _manualStatusOptions.map((opt) {
                    final isSel = selectedStatus == opt.key;
                    return ChoiceChip(
                      label: Text(
                        opt.label,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: isSel ? Colors.white : AppColors.textMain,
                        ),
                      ),
                      selected: isSel,
                      selectedColor: _getStatusColor(opt.key),
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (val) {
                        if (val) setModalState(() => selectedStatus = opt.key);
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

                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Presensi $targetName berhasil dikoreksi menjadi ${_statusBadgeLabel(selectedStatus)} (Audit Log Tercatat)'),
                                backgroundColor: AppColors.emerald700,
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;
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
                  initialValue: selectedSantriId,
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
                  children: _manualStatusOptions.map((opt) {
                    final isSel = selectedStatus == opt.key;
                    return ChoiceChip(
                      label: Text(
                        opt.label,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: isSel ? Colors.white : AppColors.textMain,
                        ),
                      ),
                      selected: isSel,
                      selectedColor: _getStatusColor(opt.key),
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (val) {
                        if (val) setModalState(() => selectedStatus = opt.key);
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
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Presensi santri manual berhasil disimpan ke database!'), backgroundColor: AppColors.emerald700),
                            );
                          } catch (e) {
                            if (!mounted) return;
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
      case 'tidak_hadir':
      case 'alpa':
      case 'alfa':
        return const Color(0xFFDC2626);
      default:
        return AppColors.emerald700;
    }
  }

  String _statusBadgeLabel(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'tidak_hadir' || s == 'alpa' || s == 'alfa') return 'ALFA';
    return s.isEmpty ? 'HADIR' : s.toUpperCase();
  }

  String _formatClockWib(dynamic rawTime) {
    final s = rawTime?.toString().trim() ?? '';
    if (s.isEmpty) return 'Input Manual';
    if (s.contains('T')) {
      final parsed = DateTime.tryParse(s);
      if (parsed != null) {
        final hh = parsed.hour.toString().padLeft(2, '0');
        final mm = parsed.minute.toString().padLeft(2, '0');
        final ss = parsed.second.toString().padLeft(2, '0');
        return '$hh:$mm:$ss WIB';
      }
      final parts = s.split('T');
      if (parts.length > 1 && parts[1].length >= 5) {
        final clock = parts[1].length >= 8 ? parts[1].substring(0, 8) : parts[1].substring(0, 5);
        return '$clock WIB';
      }
    }
    return s.toUpperCase().contains('WIB') ? s : '$s WIB';
  }

  Future<void> _pickFilterDate({required bool isSantri}) async {
    final currentStr = isSantri ? _filterDateSantri : _filterDateGuru;
    DateTime initial = DateTime.now();
    if (currentStr != null && currentStr.isNotEmpty) {
      final parsed = DateTime.tryParse(currentStr);
      if (parsed != null) initial = parsed;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: isSantri ? 'Pilih Tanggal Presensi Santri' : 'Pilih Tanggal Presensi Guru',
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (isSantri) {
        _filterDateSantri = formatted;
      } else {
        _filterDateGuru = formatted;
      }
    });
    if (isSantri) {
      _fetchSantriPresensi();
    } else {
      _fetchGuruPresensi();
    }
  }

  Widget _buildPeriodFilterRow({required bool isSantri}) {
    final activePeriod = isSantri ? _filterPeriodSantri : _filterPeriodGuru;
    final activeDate = isSantri ? _filterDateSantri : _filterDateGuru;
    final hasCustomDate = activeDate != null && activeDate.isNotEmpty;
    final prefix = isSantri ? 'santri' : 'guru';

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: hasCustomDate ? AppColors.emerald50 : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: hasCustomDate ? AppColors.emerald700 : const Color(0xFFCBD5E1),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  key: Key('${prefix}_date_picker_btn'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _pickFilterDate(isSantri: isSantri),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: hasCustomDate ? AppColors.emerald700 : AppColors.textSec,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          hasCustomDate ? activeDate : 'Pilih Tgl',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: hasCustomDate ? AppColors.emerald700 : AppColors.textMain,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (hasCustomDate)
                  InkWell(
                    key: Key('${prefix}_date_clear_btn'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() {
                        if (isSantri) {
                          _filterDateSantri = null;
                        } else {
                          _filterDateGuru = null;
                        }
                      });
                      if (isSantri) {
                        _fetchSantriPresensi();
                      } else {
                        _fetchGuruPresensi();
                      }
                    },
                    child: const Padding(
                      padding: EdgeInsets.only(right: 8, top: 4, bottom: 4),
                      child: Icon(Icons.close, size: 14, color: AppColors.emerald700),
                    ),
                  ),
              ],
            ),
          ),
          ..._periodOptions.map((opt) {
            final isSel = !hasCustomDate && activePeriod == opt.key;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                key: Key('${prefix}_period_${opt.key}'),
                label: Text(
                  opt.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isSel ? Colors.white : AppColors.textMain,
                  ),
                ),
                selected: isSel,
                selectedColor: AppColors.emerald700,
                backgroundColor: const Color(0xFFF1F5F9),
                visualDensity: VisualDensity.compact,
                onSelected: (val) {
                  if (!val) return;
                  setState(() {
                    if (isSantri) {
                      _filterDateSantri = null;
                      _filterPeriodSantri = opt.key;
                    } else {
                      _filterDateGuru = null;
                      _filterPeriodGuru = opt.key;
                    }
                  });
                  if (isSantri) {
                    _fetchSantriPresensi();
                  } else {
                    _fetchGuruPresensi();
                  }
                },
              ),
            );
          }),
        ],
      ),
    );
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
      final q = _searchSantri.toLowerCase();
      final nama = (item['santri_nama'] ?? (item['santri'] != null ? item['santri']['nama_lengkap'] : null) ?? '').toString().toLowerCase();
      final nis = (item['santri_nis'] ?? (item['santri'] != null ? item['santri']['nis'] : null) ?? '').toString().toLowerCase();
      final kelas = (item['kelas_nama'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nis.contains(q) || kelas.contains(q);
    }).toList();

    final hasActiveSantriFilters = _filterPeriodSantri != 'all' ||
        (_filterDateSantri != null && _filterDateSantri!.isNotEmpty) ||
        _filterKelasId != null ||
        _filterStatusSantri != 'all' ||
        _searchSantri.isNotEmpty;

    final int? effectiveKelasId = _kelasList.any((k) => int.tryParse(k['id']?.toString() ?? '') == _filterKelasId)
        ? _filterKelasId
        : null;

    return RefreshIndicator(
      onRefresh: () => _fetchSantriPresensi(),
      child: Column(
        children: [
          // Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Cari nama, NIS santri...',
                          prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.emerald700),
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        onChanged: (val) => setState(() => _searchSantri = val),
                      ),
                    ),
                    if (_kelasList.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int?>(
                              key: const Key('santri_kelas_dropdown'),
                              value: effectiveKelasId,
                              isExpanded: true,
                              icon: const Icon(Icons.expand_more, size: 18, color: AppColors.emerald700),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMain),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('Semua Kelas', overflow: TextOverflow.ellipsis),
                                ),
                                ..._kelasList.map((k) {
                                  final kId = int.tryParse(k['id']?.toString() ?? '');
                                  final kNama = (k['nama_kelas'] ?? 'Kelas #${k['id']}').toString();
                                  return DropdownMenuItem<int?>(
                                    value: kId,
                                    child: Text(kNama, overflow: TextOverflow.ellipsis),
                                  );
                                }),
                              ],
                              onChanged: (val) {
                                setState(() => _filterKelasId = val);
                                _fetchSantriPresensi();
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                _buildPeriodFilterRow(isSantri: true),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ..._statusOptions.map((opt) {
                        final isSel = _filterStatusSantri == opt.key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            key: Key('santri_status_${opt.key}'),
                            label: Text(
                              opt.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSel ? Colors.white : AppColors.textMain,
                              ),
                            ),
                            selected: isSel,
                            selectedColor: opt.key == 'all' ? AppColors.emerald700 : _getStatusColor(opt.key),
                            backgroundColor: const Color(0xFFF1F5F9),
                            visualDensity: VisualDensity.compact,
                            onSelected: (val) {
                              if (val) {
                                setState(() => _filterStatusSantri = opt.key);
                                _fetchSantriPresensi();
                              }
                            },
                          ),
                        );
                      }),
                      if (hasActiveSantriFilters)
                        ActionChip(
                          key: const Key('santri_reset_filter_btn'),
                          avatar: const Icon(Icons.rotate_left, size: 14, color: AppColors.emerald700),
                          label: const Text(
                            'Reset',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.emerald700),
                          ),
                          backgroundColor: AppColors.emerald50,
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            setState(() {
                              _filterPeriodSantri = 'all';
                              _filterDateSantri = null;
                              _filterKelasId = null;
                              _filterStatusSantri = 'all';
                              _searchSantri = '';
                            });
                            _fetchSantriPresensi();
                          },
                        ),
                    ],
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
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 96),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                'Tidak ada catatan presensi santri pada rentang filter ini',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSec),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final item = filtered[i];
                          final nama = (item['santri_nama'] ?? (item['santri'] != null ? item['santri']['nama_lengkap'] : null) ?? 'Santri').toString();
                          final status = (item['status'] ?? 'hadir').toString().toLowerCase();
                          final tanggal = (item['tanggal'] ?? '-').toString();
                          final clockStr = _formatClockWib(item['waktu_masuk'] ?? item['waktu'] ?? item['created_at']);
                          final metode = (item['metode'] ?? 'manual').toString();
                          final kelasNama = (item['kelas_nama'] ?? '-').toString();
                          final catatan = (item['catatan'] ?? '').toString();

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
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _getStatusColor(status).withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: _getStatusColor(status).withValues(alpha: 0.4)),
                                      ),
                                      child: Text(
                                        _statusBadgeLabel(status),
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
                                    Expanded(
                                      child: Text(
                                        '$tanggal • $clockStr • Kelas $kelasNama',
                                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
      final q = _searchGuru.toLowerCase();
      final nama = (item['guru_nama'] ?? (item['guru'] != null ? item['guru']['nama_lengkap'] : null) ?? '').toString().toLowerCase();
      final nip = (item['guru_nip'] ?? item['nip'] ?? '').toString().toLowerCase();
      final bidang = (item['bidang_studi'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nip.contains(q) || bidang.contains(q);
    }).toList();

    final hasActiveGuruFilters = _filterPeriodGuru != 'all' ||
        (_filterDateGuru != null && _filterDateGuru!.isNotEmpty) ||
        _filterStatusGuru != 'all' ||
        _searchGuru.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () => _fetchGuruPresensi(),
      child: Column(
        children: [
          // Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Cari nama, NIP dewan guru...',
                    prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.emerald700),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  onChanged: (val) => setState(() => _searchGuru = val),
                ),
                const SizedBox(height: 8),
                _buildPeriodFilterRow(isSantri: false),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ..._statusOptions.map((opt) {
                        final isSel = _filterStatusGuru == opt.key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            key: Key('guru_status_${opt.key}'),
                            label: Text(
                              opt.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSel ? Colors.white : AppColors.textMain,
                              ),
                            ),
                            selected: isSel,
                            selectedColor: opt.key == 'all' ? AppColors.emerald700 : _getStatusColor(opt.key),
                            backgroundColor: const Color(0xFFF1F5F9),
                            visualDensity: VisualDensity.compact,
                            onSelected: (val) {
                              if (val) {
                                setState(() => _filterStatusGuru = opt.key);
                                _fetchGuruPresensi();
                              }
                            },
                          ),
                        );
                      }),
                      if (hasActiveGuruFilters)
                        ActionChip(
                          key: const Key('guru_reset_filter_btn'),
                          avatar: const Icon(Icons.rotate_left, size: 14, color: AppColors.emerald700),
                          label: const Text(
                            'Reset',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.emerald700),
                          ),
                          backgroundColor: AppColors.emerald50,
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            setState(() {
                              _filterPeriodGuru = 'all';
                              _filterDateGuru = null;
                              _filterStatusGuru = 'all';
                              _searchGuru = '';
                            });
                            _fetchGuruPresensi();
                          },
                        ),
                    ],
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
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 96),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                'Tidak ada catatan presensi guru pada rentang filter ini',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSec),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final item = filtered[i];
                          final nama = (item['guru_nama'] ?? (item['guru'] != null ? item['guru']['nama_lengkap'] : null) ?? 'Dewan Guru').toString();
                          final status = (item['status'] ?? 'hadir').toString().toLowerCase();
                          final tanggal = (item['tanggal'] ?? '-').toString();
                          final clockStr = _formatClockWib(item['waktu'] ?? item['waktu_masuk'] ?? item['created_at']);
                          final bidang = (item['bidang_studi'] ?? '').toString().trim();
                          final metode = (item['metode'] ?? 'gps_selfie').toString();
                          final catatan = (item['catatan'] ?? '').toString();
                          final metaText = bidang.isNotEmpty ? '$tanggal • $clockStr • $bidang' : '$tanggal • $clockStr';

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
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _getStatusColor(status).withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: _getStatusColor(status).withValues(alpha: 0.4)),
                                      ),
                                      child: Text(
                                        _statusBadgeLabel(status),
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
                                    Expanded(
                                      child: Text(
                                        metaText,
                                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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

// lib/presentation/guru/rekap_santri_page.dart
// Rekap kehadiran santri dengan filter kelas, pencarian, & koreksi izin santri manual

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/status_badge.dart';
import '../widgets/santri/koreksi_presensi_modal.dart';
import '../widgets/common/pesantren_app_bar.dart';

class RekapSantriPage extends StatefulWidget {
  final String? initialKelas;
  final bool? showBackButton;
  final VoidCallback? onBack;

  const RekapSantriPage({super.key, this.initialKelas, this.showBackButton, this.onBack});

  @override
  State<RekapSantriPage> createState() => _RekapSantriPageState();
}

class _RekapSantriPageState extends State<RekapSantriPage> {
  String _filterStatus = 'Semua';
  String _selectedKelas = 'Semua Kelas';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialKelas != null && widget.initialKelas!.isNotEmpty) {
      _selectedKelas = widget.initialKelas!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().fetchSantriClassAttendance();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final list = provider.santriClassAttendance;
    final query = _searchController.text.toLowerCase().trim();

    final filtered = list.where((s) {
      final matchesStatus = _filterStatus == 'Semua' || s.status.toLowerCase() == _filterStatus.toLowerCase();
      final matchesKelas = _selectedKelas == 'Semua Kelas' || (s.kelas != null && s.kelas!.toLowerCase().contains(_selectedKelas.toLowerCase()));
      final matchesQuery = query.isEmpty || s.namaSantri.toLowerCase().contains(query) || (s.nisn != null && s.nisn!.contains(query));
      return matchesStatus && matchesKelas && matchesQuery;
    }).toList();

    final canPop = Navigator.of(context).canPop();
    final showBack = widget.showBackButton ?? canPop;

    final dynamicKelasList = [
      'Semua Kelas',
      ...list.map((e) => e.kelas ?? '').where((k) => k.isNotEmpty).toSet(),
    ];
    final selectedKelasValue = dynamicKelasList.contains(_selectedKelas) ? _selectedKelas : 'Semua Kelas';

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Presensi Kelas yang Diampu',
        subtitle: 'Kehadiran Santri Kamera AI & Koreksi Manual',
        showBackButton: showBack,
        onBack: widget.onBack ?? () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Segarkan Presensi',
            onPressed: () => provider.fetchSantriClassAttendance(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // ── Banner Info Kelas yang Diampu (Aman dari Notch & Terpotong)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.emerald700, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Presensi otomatis via Kamera ArcFace. Anda hanya dapat mengabsen & mengoreksi kelas yang Anda ampu.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.emerald800,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Modern Filter Presensi Panel (Search Bar, Dropdown Semua Kelas, Chip Status)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Search Bar & Tombol Dropdown "Semua Kelas"
                  Row(
                    children: [
                      // Search Bar
                      Expanded(
                        flex: 3,
                        child: SizedBox(
                          height: 42,
                          child: TextField(
                            controller: _searchController,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Cari nama atau NISN...',
                              hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.emerald700),
                              suffixIcon: query.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      onPressed: () => setState(() => _searchController.clear()),
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: AppColors.emerald700, width: 1.5),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Tombol Dropdown "Semua Kelas"
                      Expanded(
                        flex: 2,
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selectedKelasValue != 'Semua Kelas'
                                  ? AppColors.emerald700
                                  : const Color(0xFFE2E8F0),
                              width: selectedKelasValue != 'Semua Kelas' ? 1.5 : 1,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedKelasValue,
                              isExpanded: true,
                              icon: const Icon(Icons.arrow_drop_down, color: AppColors.emerald700, size: 20),
                              style: TextStyle(
                                fontSize: 12,
                                color: selectedKelasValue != 'Semua Kelas' ? AppColors.emerald800 : AppColors.textMain,
                                fontWeight: FontWeight.w600,
                              ),
                              dropdownColor: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              items: dynamicKelasList.map((k) {
                                return DropdownMenuItem<String>(
                                  value: k,
                                  child: Text(
                                    k,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedKelas = val);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Row 2: Deretan Tombol Status Filter Chips Berjajar Rapi
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['Semua', 'Hadir', 'Terlambat', 'Izin', 'Sakit', 'Alpa'].map((st) {
                        final isSelected = _filterStatus == st;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(st),
                            selected: isSelected,
                            selectedColor: AppColors.emerald700,
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : AppColors.textSec,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 11.5,
                            ),
                            backgroundColor: const Color(0xFFF1F5F9),
                            side: BorderSide(
                              color: isSelected ? AppColors.emerald700 : const Color(0xFFE2E8F0),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                            onSelected: (val) {
                              if (val) setState(() => _filterStatus = st);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

          // ── Santri List
          Expanded(
            child: provider.isLoadingSantriClass
                ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                : filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_search_outlined, size: 48, color: AppColors.textMuted.withAlpha(128)),
                            const SizedBox(height: 12),
                            const Text('Tidak ada santri yang sesuai filter', style: TextStyle(fontSize: 13, color: AppColors.textSec)),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => provider.fetchSantriClassAttendance(),
                        color: AppColors.emerald700,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            return InkWell(
                              onTap: () async {
                                final res = await KoreksiPresensiModal.show(context, item);
                                if (res == true && context.mounted) {
                                  provider.fetchSantriClassAttendance();
                                }
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.border),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x06000000),
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: AppColors.emerald50,
                                      child: Text(
                                        item.namaSantri.isNotEmpty ? item.namaSantri[0] : 'S',
                                        style: const TextStyle(
                                          color: AppColors.emerald700,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.namaSantri,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textMain,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${item.kelas ?? 'Kelas'} • NISN: ${item.nisn ?? '-'}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                          ),
                                          if (item.catatan != null) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              item.catatan!,
                                              style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        StatusBadge(status: item.status),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              item.waktu,
                                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(Icons.edit_note, size: 16, color: AppColors.emerald700),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    ),
  );
}
}

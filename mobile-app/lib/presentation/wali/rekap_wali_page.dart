// lib/presentation/wali/rekap_wali_page.dart
// Rekapitulasi bulanan riwayat kehadiran santri & jadwal pelajaran anak untuk wali

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/cards/jadwal_card.dart';
import '../widgets/cards/kpi_card.dart';
import '../widgets/common/status_badge.dart';

class RekapWaliPage extends StatefulWidget {
  const RekapWaliPage({super.key});

  @override
  State<RekapWaliPage> createState() => _RekapWaliPageState();
}

class _RekapWaliPageState extends State<RekapWaliPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedJadwalDay = 'Senin';
  String _selectedBulan = 'Oktober 2026';

  final List<String> _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];
  final List<String> _bulanList = ['Oktober 2026', 'September 2026', 'Agustus 2026'];

  final List<Map<String, String>> _history = [
    {'tanggal': 'Kamis, 22 Okt 2026', 'jam': '06:48 WIB', 'status': 'hadir', 'lokasi': 'Kamera 01 — Gerbang Utama', 'metode': 'AI ArcFace (94.8%)'},
    {'tanggal': 'Rabu, 21 Okt 2026', 'jam': '06:52 WIB', 'status': 'hadir', 'lokasi': 'Kamera 01 — Gerbang Utama', 'metode': 'AI ArcFace (93.5%)'},
    {'tanggal': 'Selasa, 20 Okt 2026', 'jam': '07:15 WIB', 'status': 'terlambat', 'lokasi': 'Kamera 03 — Gedung Belajar Ali', 'metode': 'AI ArcFace (91.0%)'},
    {'tanggal': 'Senin, 19 Okt 2026', 'jam': '06:40 WIB', 'status': 'hadir', 'lokasi': 'Kamera 01 — Gerbang Utama', 'metode': 'AI ArcFace (95.2%)'},
    {'tanggal': 'Ahad, 18 Okt 2026', 'jam': '-', 'status': 'izin', 'lokasi': 'Izin Keperluan Keluarga (Wali)', 'metode': 'Surat Wali Santri'},
    {'tanggal': 'Sabtu, 17 Okt 2026', 'jam': '06:45 WIB', 'status': 'hadir', 'lokasi': 'Kamera 01 — Gerbang Utama', 'metode': 'AI ArcFace (94.0%)'},
    {'tanggal': 'Jumat, 16 Okt 2026', 'jam': '06:38 WIB', 'status': 'hadir', 'lokasi': 'Kamera 02 — Selasar Masjid Jami', 'metode': 'AI ArcFace (96.1%)'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selectedAnak = context.read<PresensiProvider>().selectedAnak;
      context.read<PresensiProvider>().fetchJadwalAnak(kelasNama: selectedAnak?.kelasNama);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final jadwalAnakList = provider.jadwalAnakList;
    final selectedAnak = provider.selectedAnak;

    final filteredJadwal = jadwalAnakList.where((j) {
      return j.hari.toLowerCase() == _selectedJadwalDay.toLowerCase();
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.emerald700,
            unselectedLabelColor: AppColors.textMuted,
            indicatorColor: AppColors.emerald700,
            indicatorWeight: 3,
            tabs: const [
              Tab(text: 'Rekap Kehadiran'),
              Tab(text: 'Jadwal Pelajaran Anak'),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ══════════════════════════════════════════════
          // TAB 1: REKAP KEHADIRAN BULANAN
          // ══════════════════════════════════════════════
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Filter Bulan Dropdown / Selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Periode: $_selectedBulan',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
                    ),
                    PopupMenuButton<String>(
                      initialValue: _selectedBulan,
                      onSelected: (val) => setState(() => _selectedBulan = val),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Text(_selectedBulan, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emerald700)),
                            const Icon(Icons.arrow_drop_down, size: 16, color: AppColors.emerald700),
                          ],
                        ),
                      ),
                      itemBuilder: (ctx) => _bulanList.map((b) => PopupMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 12)))).toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // KPI Summary Cards
                const Row(
                  children: [
                    Expanded(
                      child: KpiCard(
                        title: 'Hadir',
                        value: '22',
                        subtitle: 'Disiplin 95.8%',
                        icon: Icons.check_circle_outline,
                        color: AppColors.emerald700,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: KpiCard(
                        title: 'Terlambat',
                        value: '1',
                        subtitle: 'Toleransi 15 mnt',
                        icon: Icons.access_time,
                        color: AppColors.gold600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Row(
                  children: [
                    Expanded(
                      child: KpiCard(
                        title: 'Izin / Sakit',
                        value: '1',
                        subtitle: 'Surat Terverifikasi',
                        icon: Icons.info_outline,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: KpiCard(
                        title: 'Alpa',
                        value: '0',
                        subtitle: 'Nihil Pelanggaran',
                        icon: Icons.cancel_outlined,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // Log Riwayat Harian
                const Text(
                  'Riwayat Kehadiran Harian',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMain,
                  ),
                ),
                const SizedBox(height: 12),

                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = _history[index];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.emerald50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.event_available, color: AppColors.emerald700, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['tanggal']!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textMain,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item['lokasi']} • ${item['jam']}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Metode: ${item['metode']}',
                                  style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(status: item['status']!),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // ══════════════════════════════════════════════
          // TAB 2: JADWAL PELAJARAN ANAK
          // ══════════════════════════════════════════════
          Column(
            children: [
              // Hari selector
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                color: Colors.white,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: _days.map((day) {
                      final isSelected = day == _selectedJadwalDay;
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
                          onSelected: (val) {
                            if (val) setState(() => _selectedJadwalDay = day);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Daftar Pelajaran
              Expanded(
                child: provider.isLoadingJadwalAnak
                    ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                    : filteredJadwal.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.event_busy_outlined, size: 40, color: AppColors.textMuted.withAlpha(128)),
                                const SizedBox(height: 10),
                                Text(
                                  'Tidak ada kegiatan belajar pada hari $_selectedJadwalDay',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => provider.fetchJadwalAnak(kelasNama: selectedAnak?.kelasNama),
                            color: AppColors.emerald700,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: filteredJadwal.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                return JadwalCard(jadwal: filteredJadwal[index]);
                              },
                            ),
                          ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

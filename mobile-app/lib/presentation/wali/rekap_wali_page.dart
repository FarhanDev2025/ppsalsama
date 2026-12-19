// lib/presentation/wali/rekap_wali_page.dart
// Rekapitulasi bulanan riwayat kehadiran santri untuk wali santri

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/cards/kpi_card.dart';
import '../widgets/common/status_badge.dart';

class RekapWaliPage extends StatefulWidget {
  const RekapWaliPage({super.key});

  @override
  State<RekapWaliPage> createState() => _RekapWaliPageState();
}

class _RekapWaliPageState extends State<RekapWaliPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    final provider = context.read<PresensiProvider>();
    await provider.fetchAnakWali();
    final anak = provider.selectedAnak;
    if (anak != null) {
      await provider.fetchRiwayatSantri(anak.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final selectedAnak = provider.selectedAnak;
    final riwayat = provider.riwayatPresensiSantri;

    // Kalkulasi KPI Presensi Dinamis Murni dari Backend
    final hadirCount = riwayat.where((r) => r.isHadir).length;
    final terlambatCount = riwayat.where((r) => r.isTerlambat).length;
    final izinCount = riwayat.where((r) => r.isIzin).length;
    final alpaCount = riwayat.where((r) => r.isAlpa).length;
    final totalCount = riwayat.length;
    final persentase = totalCount > 0
        ? ((hadirCount + terlambatCount) / totalCount * 100).toStringAsFixed(1)
        : '100.0';

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: AppBar(
        backgroundColor: AppColors.emerald900,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'Pantauan Presensi Santri',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.emerald700,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kartu Identitas Anak Terpantau
              if (selectedAnak != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F2F1D), Color(0xFF1B4D30)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.gold500.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.gold500.withValues(alpha: 0.2),
                        child: Text(
                          (selectedAnak.namaLengkap.isNotEmpty ? selectedAnak.namaLengkap[0] : 'S').toUpperCase(),
                          style: const TextStyle(color: AppColors.gold500, fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedAnak.namaLengkap,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'NIS: ${selectedAnak.nisn} • Kelas: ${selectedAnak.kelasNama ?? 'Kelas Pondok'}',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.gold500.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.gold500.withValues(alpha: 0.5)),
                        ),
                        child: const Text(
                          'Aktif',
                          style: TextStyle(color: AppColors.gold500, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),

              // KPI Summary Cards
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      title: 'Hadir',
                      value: '$hadirCount',
                      subtitle: 'Disiplin $persentase%',
                      icon: Icons.check_circle_outline,
                      color: AppColors.emerald700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiCard(
                      title: 'Terlambat',
                      value: '$terlambatCount',
                      subtitle: 'Toleransi 15 mnt',
                      icon: Icons.access_time,
                      color: AppColors.gold600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      title: 'Izin / Sakit',
                      value: '$izinCount',
                      subtitle: 'Surat Terverifikasi',
                      icon: Icons.info_outline,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiCard(
                      title: 'Alpa',
                      value: '$alpaCount',
                      subtitle: 'Nihil Pelanggaran',
                      icon: Icons.cancel_outlined,
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Log Riwayat Harian
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Riwayat Kehadiran Harian',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMain,
                    ),
                  ),
                  Text(
                    '$totalCount Catatan',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSec, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (provider.isLoadingWali)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.emerald700),
                  ),
                )
              else if (riwayat.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.event_busy_outlined, size: 44, color: AppColors.textMuted.withValues(alpha: 0.6)),
                      const SizedBox(height: 12),
                      const Text(
                        'Belum ada data kehadiran santri',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMain),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Data presensi ananda akan otomatis tercatat saat terdeteksi kamera gerbang/pondok.',
                        style: TextStyle(fontSize: 11, color: AppColors.textSec),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: riwayat.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = riwayat[index];
                    String waktuStr = item.waktu;
                    if (waktuStr.contains('T')) {
                      try {
                        final dt = DateTime.parse(waktuStr);
                        waktuStr = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WIB';
                      } catch (_) {}
                    } else if (waktuStr.isNotEmpty && !waktuStr.contains('WIB')) {
                      waktuStr = '$waktuStr WIB';
                    }
                    if (waktuStr.isEmpty) waktuStr = '-';

                    final confStr = item.confidence != null
                        ? ' (Kecocokan: ${(item.confidence! * 100).toStringAsFixed(1)}%)'
                        : '';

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
                                  item.tanggal.isNotEmpty ? item.tanggal : 'Hari ini',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textMain,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.metode} • $waktuStr',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                ),
                                if (confStr.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Metode: AI Face Recognition$confStr',
                                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          StatusBadge(status: item.status),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

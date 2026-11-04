// lib/presentation/home/views/guru_beranda_view.dart
// Beranda Khusus Dewan Guru: Jam Digital, Jam Mengajar, Rekap Kehadiran Guru, 8 Grid Menu, & Drill-Down Stats

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/hijri_date_helper.dart';
import '../../ai_assistant/ai_assistant_page.dart';
import '../../auth/login_page.dart';
import '../../crud/santri_crud_page.dart';
import '../../guru/jadwal_page.dart';
import '../../guru/rekap_santri_page.dart';
import '../../laporan/laporan_page.dart';
import '../../notifikasi/notifikasi_page.dart';
import '../../guru/presensi_guru_page.dart';
import '../../perizinan/perizinan_page.dart';
import '../../prestasi/prestasi_poin_page.dart';
import '../../profile/account_settings_page.dart';
import '../widgets/drill_down_stats_sheet.dart';

class GuruBerandaView extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final VoidCallback? onOpenPresensiTab;
  final VoidCallback? onOpenJadwalTab;
  final VoidCallback? onOpenIzinTab;

  const GuruBerandaView({
    super.key,
    this.onOpenDrawer,
    this.onOpenPresensiTab,
    this.onOpenJadwalTab,
    this.onOpenIzinTab,
  });

  @override
  State<GuruBerandaView> createState() => _GuruBerandaViewState();
}

class _GuruBerandaViewState extends State<GuruBerandaView> {
  late Timer _clockTimer;
  DateTime _now = DateTime.now();
  int _hadirBulanIni = 0;
  int _izinBulanIni = 0;
  int _sisaCuti = 0;
  double _persenHadir = 0.0;
  double _persenIzin = 0.0;
  double _persenCuti = 0.0;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _now = DateTime.now();
        });
      }
    });

    _fetchStats();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final guruId = auth.currentUser?.id;
      if (guruId != null) {
        final p = context.read<PresensiProvider>();
        p.fetchJadwalGuru(guruId: guruId);
        p.fetchRiwayatGuru(guruId);
        p.checkTodayGuruStatus(guruId);
      }
    });
  }

  Future<void> _fetchStats() async {
    try {
      final dio = DioClient();
      final res = await dio.get('/dashboard/stats');
      if (res.data != null && mounted) {
        final d = res.data;
        final totalGuru = ((d['total_guru'] ?? 0) as num).toInt();
        final hadir = ((d['guru_hadir_hari_ini'] ?? d['guru_hadir'] ?? 0) as num).toInt();
        final izin = ((d['izin_pending'] ?? 0) as num).toInt();
        setState(() {
          _hadirBulanIni = hadir;
          _izinBulanIni = izin;
          _persenHadir = totalGuru > 0 ? (hadir / totalGuru).clamp(0.0, 1.0) : 0.0;
          _persenIzin = totalGuru > 0 ? (izin / totalGuru).clamp(0.0, 1.0) : 0.0;
        });
      }
    } catch (_) {
      // Default tetap 0 jika belum ada data di database
    }
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: const [
            Icon(Icons.logout_rounded, color: AppColors.error),
            SizedBox(width: 8),
            Text('Keluar Akun', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari sesi Dewan Guru?',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AuthProvider>().logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (route) => false,
                );
              }
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final presensiProvider = context.watch<PresensiProvider>();
    final user = authProvider.currentUser;
    final userName = user?.displayName ?? 'Ustadz Pengampu';
    final todayStatus = presensiProvider.guruTodayAttendance;
    final jamMasukStr = todayStatus != null && todayStatus.jamMasuk.isNotEmpty
        ? todayStatus.jamMasuk
        : '-';

    final timeStr = DateFormat('HH.mm.ss').format(_now);
    final fullDateStr = HijriDateHelper.formatFullHeader(_now);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          // ── Header Jam Digital Real-time & Floating Pill Card ──
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top > 0
                      ? MediaQuery.of(context).padding.top + 16
                      : 48,
                  bottom: 44,
                  left: 20,
                  right: 20,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF041C10),
                      Color(0xFF0B3B24),
                      Color(0xFF062817),
                    ],
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(32),
                    bottomRight: Radius.circular(32),
                  ),
                ),
                child: Column(
                  children: [
                    // Top User Bar: Avatar (Clickable) + Name + Role & Logout Button
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const AccountSettingsPage()),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFD4AF37), width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFD4AF37).withOpacity(0.3),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.emerald800,
                              backgroundImage: user?.fotoUrl != null && user!.fotoUrl!.startsWith('http')
                                  ? NetworkImage(user.fotoUrl!) as ImageProvider
                                  : null,
                              child: (user?.fotoUrl == null || !user!.fotoUrl!.startsWith('http'))
                                  ? Text(
                                      userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                                      style: const TextStyle(
                                        color: Color(0xFFFDE68A),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const AccountSettingsPage()),
                              );
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  userName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFD4AF37).withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.5)),
                                      ),
                                      child: const Text(
                                        'Dewan Guru / Pengampu',
                                        style: TextStyle(
                                          color: Color(0xFFFDE68A),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Notification Bell with Badge
                        Consumer<PresensiProvider>(
                          builder: (context, presensiProvider, _) {
                            final notifCount = presensiProvider.notifikasiCount;
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 24),
                                  tooltip: 'Pusat Pengumuman & Notifikasi',
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => const NotifikasiPage(canBroadcast: false)),
                                    );
                                  },
                                ),
                                if (notifCount > 0)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.error,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.white, width: 1.5),
                                      ),
                                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                      child: Text(
                                        '$notifCount',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        // Logout Button Merah Jelas
                        IconButton(
                          icon: const Icon(Icons.logout_rounded, color: Color(0xFFFCA5A5), size: 22),
                          tooltip: 'Keluar Akun',
                          onPressed: _confirmLogout,
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // Jam Digital Real-time Emas Sesuai Gambar Referensi
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        timeStr,
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF5E6B3),
                          letterSpacing: 2.5,
                          shadows: [
                            Shadow(color: Color(0xFFD4AF37), blurRadius: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Tanggal Masehi + Hijriah
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        fullDateStr,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),

              // ── Floating Pill Card (Interaktif / Bisa Diklik Drill-Down) ──
              Positioned(
                bottom: -28,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x18000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // Jam Masuk (Clickable)
                      Expanded(
                        child: InkWell(
                          onTap: () => DrillDownStatsSheet.show(context, DrillDownType.guruHadir),
                          borderRadius: BorderRadius.circular(12),
                          child: _buildFloatingStatItem(
                            icon: Icons.login_rounded,
                            iconColor: const Color(0xFF16A34A),
                            label: 'Jam Masuk',
                            value: jamMasukStr,
                          ),
                        ),
                      ),
                      Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
                      // Total Jam
                      Expanded(
                        child: InkWell(
                          onTap: () => DrillDownStatsSheet.show(context, DrillDownType.guruHadir),
                          borderRadius: BorderRadius.circular(12),
                          child: _buildFloatingCenterStat(
                            'Total Jam',
                            todayStatus != null ? '01' : '00',
                            'JAM',
                            todayStatus != null ? '10' : '00',
                            'MENIT',
                          ),
                        ),
                      ),
                      Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
                      // Jam Pulang
                      Expanded(
                        child: InkWell(
                          onTap: () => DrillDownStatsSheet.show(context, DrillDownType.guruHadir),
                          borderRadius: BorderRadius.circular(12),
                          child: _buildFloatingStatItem(
                            icon: Icons.logout_rounded,
                            iconColor: const Color(0xFFDC2626),
                            label: 'Jam Pulang',
                            value: '-',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 44),

          // ── Kartu Rekap Kehadiran Bulan Ini (3 Lingkaran Progress Interaktif) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(color: Color(0x06000000), blurRadius: 12, offset: Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  const Text(
                    'Rekap Absensi Bulan Ini',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textMain),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // Hadir (Clickable)
                      InkWell(
                        onTap: () => DrillDownStatsSheet.show(context, DrillDownType.rekapHadir),
                        borderRadius: BorderRadius.circular(50),
                        child: _buildProgressRing('HADIR', '$_hadirBulanIni', _persenHadir, const Color(0xFF16A34A)),
                      ),
                      // Izin (Clickable)
                      InkWell(
                        onTap: () => DrillDownStatsSheet.show(context, DrillDownType.rekapIzin),
                        borderRadius: BorderRadius.circular(50),
                        child: _buildProgressRing('IZIN', '$_izinBulanIni', _persenIzin, const Color(0xFFD97706)),
                      ),
                      // Sisa Cuti / Alfa (Clickable)
                      InkWell(
                        onTap: () => DrillDownStatsSheet.show(context, DrillDownType.rekapAlfa),
                        borderRadius: BorderRadius.circular(50),
                        child: _buildProgressRing('SISA CUTI', '$_sisaCuti', _persenCuti, const Color(0xFF3B82F6)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ── Judul Menu Sesuai Referensi ──
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.center,
              child: Text(
                'Menu',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textMain),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ── 8 Grid Menu Sesuai Aturan Spesifik Sistem Absensi Pesantren ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisExtent: 104,
                mainAxisSpacing: 12,
                crossAxisSpacing: 8,
              ),
              children: [
                // 1. Jadwal Mengajar Guru
                _buildGridMenuItem(
                  icon: Icons.calendar_month_outlined,
                  label: 'Jadwal\nMengajar',
                  onTap: () {
                    if (widget.onOpenJadwalTab != null) {
                      widget.onOpenJadwalTab!();
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const JadwalPage(showBackButton: true)),
                      );
                    }
                  },
                ),
                // 2. Presensi Kelas yang Diampu
                _buildGridMenuItem(
                  icon: Icons.fact_check_outlined,
                  label: 'Presensi Kelas\nDiampu',
                  onTap: () {
                    if (widget.onOpenPresensiTab != null) {
                      widget.onOpenPresensiTab!();
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RekapSantriPage()),
                      );
                    }
                  },
                ),
                // 3. Nilai Akademik & Ujian
                _buildGridMenuItem(
                  icon: Icons.menu_book_outlined,
                  label: 'Nilai Akademik\n& Ujian',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PrestasiPoinPage(showBackButton: true)),
                    );
                  },
                ),
                // 4. Data Santri Binaan (per Jenjang)
                _buildGridMenuItem(
                  icon: Icons.school_outlined,
                  label: 'Data Santri\nBinaan',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SantriCrudPage(showBackButton: true)),
                    );
                  },
                ),
                // 5. Perizinan Guru
                _buildGridMenuItem(
                  icon: Icons.assignment_outlined,
                  label: 'Perizinan\nGuru',
                  onTap: () {
                    if (widget.onOpenIzinTab != null) {
                      widget.onOpenIzinTab!();
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PerizinanPage(showBackButton: true)),
                      );
                    }
                  },
                ),
                // 6. Rekap & Laporan KBM
                _buildGridMenuItem(
                  icon: Icons.description_outlined,
                  label: 'Rekap &\nLaporan KBM',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LaporanPage(showBackButton: true)),
                    );
                  },
                ),
                // 7. Presensi Mandiri Guru (GPS & Selfie)
                _buildGridMenuItem(
                  icon: Icons.location_on_outlined,
                  label: 'Presensi\nMandiri',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PresensiGuruPage()),
                    );
                  },
                ),
                // 8. Asisten AI Akademik Guru
                _buildGridMenuItem(
                  icon: Icons.auto_awesome,
                  label: 'Asisten AI\nAkademik',
                  isGlow: true,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AIAssistantPage()),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ── Stat Item Widget Helper ──
  Widget _buildFloatingStatItem({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 14),
            ),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSec, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.textMain),
          ),
        ),
      ],
    );
  }

  Widget _buildFloatingCenterStat(String title, String val1, String unit1, String val2, String unit2) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: const TextStyle(fontSize: 10, color: AppColors.textSec, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(val1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.textMain)),
              const SizedBox(width: 2),
              Text(unit1, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.textSec)),
              const SizedBox(width: 4),
              Text(val2, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.textMain)),
              const SizedBox(width: 2),
              Text(unit2, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.textSec)),
            ],
          ),
        ),
      ],
    );
  }

  // ── Circular Progress Ring Sesuai Gambar Referensi ──
  Widget _buildProgressRing(String label, String count, double percent, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textMain),
        ),
        const SizedBox(height: 8),
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 60,
              height: 60,
              child: CircularProgressIndicator(
                value: percent,
                strokeWidth: 4.5,
                backgroundColor: color.withOpacity(0.12),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            Text(
              count,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color),
            ),
          ],
        ),
      ],
    );
  }

  // ── 8 Grid Menu Item Sesuai Visual Referensi ──
  Widget _buildGridMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isGlow = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isGlow ? const Color(0xFF0B3B24) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isGlow ? const Color(0xFFD4AF37) : const Color(0xFFE2E8F0),
                width: isGlow ? 1.5 : 1,
              ),
              boxShadow: isGlow
                  ? [
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withOpacity(0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [
                      const BoxShadow(
                        color: Color(0x06000000),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
            ),
            child: Icon(
              icon,
              size: 22,
              color: isGlow ? const Color(0xFFFDE68A) : AppColors.emerald700,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMain,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

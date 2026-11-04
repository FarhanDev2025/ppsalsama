// lib/presentation/home/views/admin_beranda_view.dart
// Beranda Khusus Administrator: Metrik Pondok, Jam Digital Emas, Tanggal Hijriah, Drill-Down Stats, & 8 Grid Menu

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
import '../../crud/guru_crud_page.dart';
import '../../crud/kelas_crud_page.dart';
import '../../crud/santri_crud_page.dart';
import '../../guru/jadwal_page.dart';
import '../../laporan/laporan_page.dart';
import '../../perizinan/perizinan_page.dart';
import '../../prestasi/prestasi_poin_page.dart';
import '../../profile/account_settings_page.dart';
import '../../notifikasi/notifikasi_page.dart';
import '../../admin/admin_user_manajemen_page.dart';
import '../../crud/wali_crud_page.dart';
import '../../admin/admin_monitoring_presensi_page.dart';
import '../widgets/drill_down_stats_sheet.dart';

class AdminBerandaView extends StatefulWidget {
  const AdminBerandaView({super.key});

  static VoidCallback? onRefreshRequested;
  static void refresh() {
    onRefreshRequested?.call();
  }

  @override
  State<AdminBerandaView> createState() => _AdminBerandaViewState();
}

class _AdminBerandaViewState extends State<AdminBerandaView> {
  late Timer _clockTimer;
  DateTime _now = DateTime.now();

  int _totalSantriHadir = 0;
  int _totalSantri = 0;
  int _totalGuruHadir = 0;
  int _totalGuru = 0;
  int _kameraAktif = 0;
  int _izinPending = 0;
  double _persenHadir = 0.0;
  double _persenIzin = 0.0;
  double _persenAlfa = 0.0;

  @override
  void initState() {
    super.initState();
    AdminBerandaView.onRefreshRequested = () {
      if (mounted) _fetchStats();
    };
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _fetchStats();
  }

  @override
  void dispose() {
    if (AdminBerandaView.onRefreshRequested != null) {
      AdminBerandaView.onRefreshRequested = null;
    }
    _clockTimer.cancel();
    super.dispose();
  }

  Future<void> _fetchStats() async {
    try {
      final dio = DioClient();
      final res = await dio.get('/dashboard/stats');
      if (res.data != null && mounted) {
        final data = res.data is Map<String, dynamic> ? res.data : <String, dynamic>{};
        setState(() {
          _totalSantriHadir = data['santri_hadir'] ?? data['santri_hadir_hari_ini'] ?? 0;
          _totalSantri = data['total_santri'] ?? 0;
          _totalGuruHadir = data['guru_hadir'] ?? data['guru_hadir_hari_ini'] ?? 0;
          _totalGuru = data['total_guru'] ?? 0;
          _kameraAktif = data['kamera_aktif'] ?? 0;
          _izinPending = data['izin_pending'] ?? 0;
          _persenHadir = (data['persen_hadir'] != null) ? (data['persen_hadir'] as num).toDouble() : 0.0;
          _persenIzin = (data['persen_izin'] != null) ? (data['persen_izin'] as num).toDouble() : 0.0;
          _persenAlfa = (data['persen_alfa'] != null) ? (data['persen_alfa'] as num).toDouble() : 0.0;
        });
      }
    } catch (_) {}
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
            Text('Keluar Akun Admin', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun Administrator?',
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
    final user = context.watch<AuthProvider>().currentUser;
    final adminName = user?.displayName ?? 'Administrator Utama';
    final timeStr = DateFormat('HH.mm.ss').format(_now);
    final fullDateStr = HijriDateHelper.formatFullHeader(_now);

    return RefreshIndicator(
      onRefresh: _fetchStats,
      color: AppColors.emerald700,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
        children: [
          // ── Header Jam Digital & Metrik Eksekutif Pondok ──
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
                    // Top User Bar: Avatar (Clickable) + Name + Admin Badge & Logout Button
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
                                  color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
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
                                      adminName.isNotEmpty ? adminName[0].toUpperCase() : 'A',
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
                                  adminName,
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
                                        color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
                                      ),
                                      child: const Text(
                                        'Administrator Sistem (Full Access)',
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
                                  tooltip: 'Pusat Notifikasi',
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => const NotifikasiPage(canBroadcast: true)),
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
                                      constraints: const BoxConstraints(
                                        minWidth: 16,
                                        minHeight: 16,
                                      ),
                                      child: Text(
                                        '$notifCount',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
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
                          tooltip: 'Keluar Akun Admin',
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
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),

              // ── Floating Pill Card Metrik Eksekutif (Clickable Drill-Down) ──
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
                      // Santri Hadir (Clickable)
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            await DrillDownStatsSheet.show(context, DrillDownType.santriHadir);
                            if (mounted) _fetchStats();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: _buildFloatingStatItem(
                            icon: Icons.people_alt,
                            iconColor: const Color(0xFF16A34A),
                            label: 'Santri Hadir',
                            value: '$_totalSantriHadir/$_totalSantri Santri',
                          ),
                        ),
                      ),
                      Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
                      // Guru Hadir (Clickable)
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            await DrillDownStatsSheet.show(context, DrillDownType.guruHadir);
                            if (mounted) _fetchStats();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: _buildFloatingStatItem(
                            icon: Icons.school,
                            iconColor: const Color(0xFF2563EB),
                            label: 'Guru Hadir',
                            value: '$_totalGuruHadir/$_totalGuru Guru',
                          ),
                        ),
                      ),
                      Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
                      // Kamera AI Aktif (Clickable)
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            await DrillDownStatsSheet.show(context, DrillDownType.kameraAktif);
                            if (mounted) _fetchStats();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: _buildFloatingStatItem(
                            icon: Icons.videocam,
                            iconColor: const Color(0xFFD97706),
                            label: 'Kamera AI',
                            value: '$_kameraAktif Online',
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

          // ── Kartu Rekap Kehadiran Global Bulan Ini (3 Lingkaran Progress Interaktif) ──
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Rekap Absensi Global Bulan Ini',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.textMain),
                      ),
                      // Izin Pending Badge (Clickable)
                      InkWell(
                        onTap: () async {
                          await DrillDownStatsSheet.show(context, DrillDownType.izinPending);
                          if (mounted) _fetchStats();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.pending_actions, size: 12, color: Color(0xFFB45309)),
                              const SizedBox(width: 4),
                              Text(
                                '$_izinPending Izin Pending',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // Hadir (Clickable)
                      InkWell(
                        onTap: () async {
                          await DrillDownStatsSheet.show(context, DrillDownType.rekapHadir);
                          if (mounted) _fetchStats();
                        },
                        borderRadius: BorderRadius.circular(50),
                        child: _buildProgressRing(
                          'HADIR',
                          '${_persenHadir.toStringAsFixed(_persenHadir.truncateToDouble() == _persenHadir ? 0 : 1)}%',
                          _persenHadir > 0 ? (_persenHadir / 100.0).clamp(0.0, 1.0) : 0.0,
                          const Color(0xFF16A34A),
                        ),
                      ),
                      // Izin (Clickable)
                      InkWell(
                        onTap: () async {
                          await DrillDownStatsSheet.show(context, DrillDownType.rekapIzin);
                          if (mounted) _fetchStats();
                        },
                        borderRadius: BorderRadius.circular(50),
                        child: _buildProgressRing(
                          'IZIN',
                          '${_persenIzin.toStringAsFixed(_persenIzin.truncateToDouble() == _persenIzin ? 0 : 1)}%',
                          _persenIzin > 0 ? (_persenIzin / 100.0).clamp(0.0, 1.0) : 0.0,
                          const Color(0xFFD97706),
                        ),
                      ),
                      // Alfa / Sakit (Clickable)
                      InkWell(
                        onTap: () async {
                          await DrillDownStatsSheet.show(context, DrillDownType.rekapAlfa);
                          if (mounted) _fetchStats();
                        },
                        borderRadius: BorderRadius.circular(50),
                        child: _buildProgressRing(
                          'ALFA/SAKIT',
                          '${_persenAlfa.toStringAsFixed(_persenAlfa.truncateToDouble() == _persenAlfa ? 0 : 1)}%',
                          _persenAlfa > 0 ? (_persenAlfa / 100.0).clamp(0.0, 1.0) : 0.0,
                          const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ── Quick Action: Tambah Admin Baru & Manajemen User ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminUserManajemenPage(showBackButton: true)),
                );
                if (mounted) _fetchStats();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064E3B), Color(0xFF042F24)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.admin_panel_settings, color: AppColors.gold400, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Manajemen User & Admin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                          Text('Kelola seluruh akun & tambah admin baru', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold500,
                        foregroundColor: AppColors.emerald900,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _showTambahAdminDialog(context),
                      icon: const Icon(Icons.person_add_alt_1, size: 16),
                      label: const Text('Tambah Admin', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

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

          // ── 8 Grid Menu Sesuai Aturan Spesifik Sistem Absensi Pesantren (Tanpa SPP / Kamar) ──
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
                // 1. Data Santri
                _buildGridMenuItem(
                  icon: Icons.people_alt_outlined,
                  label: 'Data Santri\n& Siswa',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SantriCrudPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 2. Data Dewan Guru
                _buildGridMenuItem(
                  icon: Icons.person_outline,
                  label: 'Data Dewan\nGuru',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const GuruCrudPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 3. Data Wali Santri
                _buildGridMenuItem(
                  icon: Icons.family_restroom_outlined,
                  label: 'Data Wali\nSantri',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const WaliCrudPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 4. Data Rombel & Kelas
                _buildGridMenuItem(
                  icon: Icons.meeting_room_outlined,
                  label: 'Data Rombel\n& Kelas',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const KelasCrudPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 5. Jadwal KBM Kelas
                _buildGridMenuItem(
                  icon: Icons.calendar_month_outlined,
                  label: 'Jadwal KBM\nKelas',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const JadwalPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 6. Monitoring & Koreksi Presensi
                _buildGridMenuItem(
                  icon: Icons.fact_check_outlined,
                  label: 'Monitoring\nPresensi',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminMonitoringPresensiPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 7. Rekap & Laporan
                _buildGridMenuItem(
                  icon: Icons.description_outlined,
                  label: 'Rekap &\nLaporan',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LaporanPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 8. Perizinan Santri
                _buildGridMenuItem(
                  icon: Icons.assignment_outlined,
                  label: 'Perizinan\nSantri',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PerizinanPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 9. Nilai Akademik & Ujian
                _buildGridMenuItem(
                  icon: Icons.menu_book_outlined,
                  label: 'Nilai Akademik\n& Ujian',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PrestasiPoinPage(showBackButton: true)),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
                // 10. Asisten AI Admin
                _buildGridMenuItem(
                  icon: Icons.auto_awesome,
                  label: 'Asisten AI\n(Full Access)',
                  isGlow: true,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AIAssistantPage()),
                    );
                    if (mounted) _fetchStats();
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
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
                color: iconColor.withValues(alpha: 0.12),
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
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.textMain),
          ),
        ),
      ],
    );
  }

  // ── Circular Progress Ring ──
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
                backgroundColor: color.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            Text(
              count,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: color),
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
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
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

  void _showTambahAdminDialog(BuildContext context) {
    final namaCtrl = TextEditingController();
    final usernameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: const [
                Icon(Icons.admin_panel_settings, color: AppColors.emerald700),
                SizedBox(width: 8),
                Text('Tambah Admin Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: namaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap Administrator*',
                      hintText: 'Contoh: H. Ahmad Fauzi, S.Pd',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: usernameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Username*',
                      hintText: 'Contoh: admin2',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email / Gmail*',
                      hintText: 'admin2@gmail.com',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password*',
                      hintText: 'Minimal 6 karakter',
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
                onPressed: isLoading
                    ? null
                    : () async {
                        final nama = namaCtrl.text.trim();
                        final username = usernameCtrl.text.trim();
                        final email = emailCtrl.text.trim();
                        final password = passwordCtrl.text;

                        if (nama.isEmpty || username.isEmpty || email.isEmpty || password.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Semua bidang wajib diisi!')),
                          );
                          return;
                        }

                        setDialogState(() => isLoading = true);
                        try {
                          final dio = DioClient();
                          await dio.post('/users/admin', data: {
                            'nama_lengkap': nama,
                            'username': username,
                            'email': email,
                            'password': password,
                          });
                          if (mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Akun Admin Baru berhasil didaftarkan dan langsung aktif.'),
                                backgroundColor: AppColors.emerald700,
                              ),
                            );
                            _fetchStats();
                          }
                        } catch (e) {
                          if (mounted) {
                            setDialogState(() => isLoading = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal menambah admin: $e'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          }
                        }
                      },
                child: isLoading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Simpan Admin'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// lib/presentation/home/mobile_main_shell.dart
// Shell Utama Mobile App Sesuai Standar UI/UX Mewah & Pemisahan Peran 100% Selaras Web

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../admin/admin_approval_page.dart';
import '../admin/admin_audit_log_page.dart';
import '../admin/admin_camera_page.dart';
import '../face/face_enrollment_mobile_page.dart';
import '../guru/jadwal_page.dart';
import '../guru/rekap_santri_page.dart';
import '../perizinan/perizinan_page.dart';
import '../wali/rekap_wali_page.dart';
import 'views/admin_beranda_view.dart';
import 'views/guru_beranda_view.dart';
import 'views/santri_beranda_view.dart';
import 'views/wali_beranda_view.dart';

class MobileMainShell extends StatefulWidget {
  final int initialIndex;
  final String? forcedRole;

  const MobileMainShell({
    super.key,
    this.initialIndex = 0,
    this.forcedRole,
  });

  @override
  State<MobileMainShell> createState() => _MobileMainShellState();
}

class _MobileMainShellState extends State<MobileMainShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  String _getActiveRole(AuthProvider authProvider) {
    if (widget.forcedRole != null && widget.forcedRole!.isNotEmpty) {
      return AppConstants.normalizeRole(widget.forcedRole);
    }
    return AppConstants.normalizeRole(authProvider.currentUser?.role);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final role = _getActiveRole(authProvider);

    // Dapatkan daftar halaman & bottom navigation bar khusus per peran
    final List<Widget> pages = _buildRolePages(role);
    final int safeIndex = _currentIndex < pages.length ? _currentIndex : 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
          return;
        }

        // Jika sudah di Tab Beranda (index 0), konfirmasi keluar aplikasi agar tidak layar hitam
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.exit_to_app, color: AppColors.emerald700),
                SizedBox(width: 8),
                Text('Keluar Aplikasi', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            content: const Text('Apakah Anda yakin ingin menutup aplikasi Pesantren AI?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Keluar'),
              ),
            ],
          ),
        );

        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bgApp,
        body: IndexedStack(
          index: safeIndex,
          children: pages,
        ),
        bottomNavigationBar: _buildRoleBottomNavBar(role, safeIndex),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // ROLE-SPECIFIC PAGES / TABS
  // ══════════════════════════════════════════════════════════════════

  List<Widget> _buildRolePages(String role) {
    if (role == AppConstants.roleAdmin) {
      // ── Dashboard Admin (5 Standard Tabs Sesuai Web Dashboard)
      return [
        const AdminBerandaView(),
        AdminCameraPage(onBack: () => setState(() => _currentIndex = 0)),
        FaceEnrollmentMobilePage(onBack: () => setState(() => _currentIndex = 0)),
        AdminApprovalPage(onBack: () => setState(() => _currentIndex = 0)),
        AdminAuditLogPage(onBack: () => setState(() => _currentIndex = 0)),
      ];
    } else if (role == AppConstants.roleSantri) {
      // ── Dashboard Santri (4 Standard Tabs KBM: Beranda, Presensi, Jadwal, Surat Izin)
      return [
        SantriBerandaView(
          onOpenPresensiTab: () => setState(() => _currentIndex = 1),
          onOpenJadwalTab: () => setState(() => _currentIndex = 2),
          onOpenIzinTab: () => setState(() => _currentIndex = 3),
        ),
        _buildSantriPresensiLogPage(),
        JadwalPage(showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
        PerizinanPage(initialShowForm: false, showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
      ];
    } else if (role == AppConstants.roleWaliSantri || role == AppConstants.roleWali) {
      // ── Dashboard Wali Santri (4 Standard Tabs: Beranda, Pantau, Jadwal, Izin Anak)
      return [
        WaliBerandaView(
          onOpenPantauTab: () => setState(() => _currentIndex = 1),
          onOpenJadwalTab: () => setState(() => _currentIndex = 2),
          onOpenIzinTab: () => setState(() => _currentIndex = 3),
        ),
        const RekapWaliPage(),
        JadwalPage(showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
        PerizinanPage(initialShowForm: false, showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
      ];
    }

    // ── Default: Dashboard Dewan Guru (4 Standard Tabs: Beranda, Presensi, Jadwal, Surat Izin)
    return [
      GuruBerandaView(
        onOpenPresensiTab: () => setState(() => _currentIndex = 1),
        onOpenJadwalTab: () => setState(() => _currentIndex = 2),
        onOpenIzinTab: () => setState(() => _currentIndex = 3),
      ),
      RekapSantriPage(showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
      JadwalPage(showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
      PerizinanPage(initialShowForm: false, showBackButton: false, onBack: () => setState(() => _currentIndex = 0)),
    ];
  }

  // ══════════════════════════════════════════════════════════════════
  // ROLE-SPECIFIC BOTTOM NAVIGATION BAR
  // ══════════════════════════════════════════════════════════════════

  Widget _buildRoleBottomNavBar(String role, int activeIndex) {
    if (role == AppConstants.roleAdmin) {
      // ── Admin: Custom Prominent Center Button (Registrasi Wajah) Sesuai Mockup
      return _buildAdminBottomBarWithCenterRegistrasi(activeIndex);
    } else if (role == AppConstants.roleSantri) {
      // ── Santri: Navigasi Tab Standar KBM (Beranda, Presensi, Jadwal, Surat Izin)
      return _buildStandardBottomBar([
        _NavBarItem(0, Icons.home_outlined, Icons.home, 'Beranda'),
        _NavBarItem(1, Icons.history_edu_outlined, Icons.history_edu, 'Presensi'),
        _NavBarItem(2, Icons.calendar_month_outlined, Icons.calendar_month, 'Jadwal'),
        _NavBarItem(3, Icons.note_alt_outlined, Icons.note_alt, 'Surat Izin'),
      ], activeIndex);
    } else if (role == AppConstants.roleWaliSantri || role == AppConstants.roleWali) {
      // ── Wali Santri: Navigasi Tab Standar (Beranda, Pantau, Jadwal, Izin Anak)
      return _buildStandardBottomBar([
        _NavBarItem(0, Icons.home_outlined, Icons.home, 'Beranda'),
        _NavBarItem(1, Icons.fact_check_outlined, Icons.fact_check, 'Pantau'),
        _NavBarItem(2, Icons.calendar_month_outlined, Icons.calendar_month, 'Jadwal'),
        _NavBarItem(3, Icons.note_alt_outlined, Icons.note_alt, 'Izin Anak'),
      ], activeIndex);
    }

    // ── Dewan Guru: Navigasi Tab Standar (Beranda, Presensi, Jadwal, Surat Izin)
    return _buildStandardBottomBar([
      _NavBarItem(0, Icons.home_outlined, Icons.home, 'Beranda'),
      _NavBarItem(1, Icons.fact_check_outlined, Icons.fact_check, 'Presensi'),
      _NavBarItem(2, Icons.calendar_month_outlined, Icons.calendar_month, 'Jadwal'),
      _NavBarItem(3, Icons.note_alt_outlined, Icons.note_alt, 'Surat Izin'),
    ], activeIndex);
  }

  // ── Bottom Navigation Bar KHUSUS Admin dengan Tombol Tengah Menonjol REGISTRASI WAJAH Sesuai Mockup
  Widget _buildAdminBottomBarWithCenterRegistrasi(int activeIndex) {
    final isCenterSelected = activeIndex == 2;

    return Container(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 94,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // White Bottom Bar (Docking Area)
              Container(
                height: 68,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x10000000),
                      blurRadius: 16,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildAdminNavItem(
                        0,
                        Icons.grid_view_rounded,
                        Icons.grid_view_rounded,
                        'Beranda',
                        activeIndex,
                      ),
                    ),
                    Expanded(
                      child: _buildAdminNavItem(
                        1,
                        Icons.videocam_outlined,
                        Icons.videocam,
                        'Kamera AI',
                        activeIndex,
                      ),
                    ),
                    // Ruang kosong penyeimbang di tengah untuk tombol lingkaran & teks
                    const SizedBox(width: 96),
                    Expanded(
                      child: _buildAdminNavItem(
                        3,
                        Icons.how_to_reg_outlined,
                        Icons.how_to_reg,
                        'Approval',
                        activeIndex,
                      ),
                    ),
                    Expanded(
                      child: _buildAdminNavItem(
                        4,
                        Icons.receipt_long_outlined,
                        Icons.receipt_long,
                        'Audit Log',
                        activeIndex,
                      ),
                    ),
                  ],
                ),
              ),

              // Tombol Tengah Menonjol (Floating Face Scan & Teks REGISTRASI WAJAH yang Diangkat)
              Positioned(
                bottom: 12,
                child: GestureDetector(
                  onTap: () {
                    setState(() => _currentIndex = 2);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Lingkaran Sempurna Hijau Tua + Border Emas
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF041C10),
                              Color(0xFF0B3B24),
                              Color(0xFF062817),
                            ],
                          ),
                          border: Border.all(
                            color: const Color(0xFFD4AF37),
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                            BoxShadow(
                              color: const Color(0xFFD4AF37).withValues(alpha: isCenterSelected ? 0.45 : 0.2),
                              blurRadius: isCenterSelected ? 12 : 6,
                              spreadRadius: isCenterSelected ? 2 : 1,
                            ),
                          ],
                        ),
                        child: Center(
                          child: _buildFaceScanIcon(),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Teks REGISTRASI WAJAH dengan bottom padding aman dari batas layar
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Text(
                          'REGISTRASI WAJAH',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                            color: isCenterSelected ? AppColors.emerald800 : const Color(0xFF064E3B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminNavItem(
    int index,
    IconData outlineIcon,
    IconData filledIcon,
    String label,
    int activeIndex,
  ) {
    final isSelected = activeIndex == index;
    return InkWell(
      onTap: () {
        setState(() => _currentIndex = index);
        if (index == 0) {
          AdminBerandaView.refresh();
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? filledIcon : outlineIcon,
              size: 21,
              color: isSelected ? AppColors.emerald700 : AppColors.textSec,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppColors.emerald700 : AppColors.textSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFaceScanIcon() {
    return SizedBox(
      width: 36,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(
            Icons.crop_free_rounded,
            color: Color(0xFFD4AF37),
            size: 34,
          ),
          const Icon(
            Icons.face_outlined,
            color: Color(0xFFFDE68A),
            size: 20,
          ),
        ],
      ),
    );
  }

  // ── Standard Bottom Navigation Bar (4-5 Items untuk Admin, Santri, Wali)
  Widget _buildStandardBottomBar(List<_NavBarItem> items, int activeIndex) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Color(0x10000000), blurRadius: 16, offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: items.map((item) {
              final isSelected = activeIndex == item.index;
              return Expanded(
                child: InkWell(
                  onTap: () {
                    setState(() => _currentIndex = item.index);
                    if (item.index == 0) {
                      AdminBerandaView.refresh();
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isSelected ? item.filledIcon : item.outlineIcon,
                          size: 21,
                          color: isSelected ? AppColors.emerald700 : AppColors.textSec,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? AppColors.emerald700 : AppColors.textSec,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }



  // ── Tab Presensi Mandiri Santri (Riwayat KBM via CCTV AI)
  Widget _buildSantriPresensiLogPage() {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: AppBar(
        title: const Text(
          'Riwayat Presensi Mandiri',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: AppColors.emerald900,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatItem(label: 'Total Hadir', value: '0 Hari', color: AppColors.emerald700),
                _StatItem(label: 'Izin/Sakit', value: '0 Hari', color: AppColors.gold700),
                _StatItem(label: 'Alpha', value: '0 Hari', color: AppColors.error),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Catatan Presensi Kamera AI CCTV Terkini:',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
          ),
          const SizedBox(height: 14),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: const [
                  Icon(Icons.history_toggle_off, size: 40, color: AppColors.textSec),
                  SizedBox(height: 8),
                  Text('Belum ada data', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textMain)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

}

class _NavBarItem {
  final int index;
  final IconData outlineIcon;
  final IconData filledIcon;
  final String label;

  _NavBarItem(this.index, this.outlineIcon, this.filledIcon, this.label);
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatItem({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSec)),
      ],
    );
  }
}

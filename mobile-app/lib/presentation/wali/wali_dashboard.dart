// lib/presentation/wali/wali_dashboard.dart
// Dashboard utama Wali Santri dengan navigasi Beranda Anak, Notifikasi Realtime, Rekap & AI Assistant

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/ai_assistant/ai_chat_sheet.dart';
import '../widgets/common/pesantren_app_bar.dart';
import 'beranda_wali_page.dart';
import 'notifikasi_wali_page.dart';
import 'rekap_wali_page.dart';
import 'wali_profile_page.dart';

class WaliDashboard extends StatefulWidget {
  const WaliDashboard({super.key});

  @override
  State<WaliDashboard> createState() => _WaliDashboardState();
}

class _WaliDashboardState extends State<WaliDashboard> {
  int _currentIndex = 0;

  final List<String> _titles = [
    'Monitoring Kehadiran Anak',
    'Pusat Notifikasi & Alert',
    'Rekapitulasi Kehadiran',
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final unreadCount = context.watch<PresensiProvider>().unreadNotifCount;
    final userName = user?.displayName ?? 'Wali Santri';

    final pages = [
      BerandaWaliPage(
        onOpenJadwal: () {
          setState(() => _currentIndex = 2); // Switch to Rekap & Jadwal tab
        },
      ),
      const NotifikasiWaliPage(),
      const RekapWaliPage(),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: _titles[_currentIndex],
        subtitle: 'Wali Santri • $userName',
        actions: [
          // ── Notification Action
          IconButton(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              backgroundColor: AppColors.gold500,
              child: const Icon(Icons.notifications_none_outlined, color: Colors.white, size: 22),
            ),
            tooltip: 'Notifikasi Masuk',
            onPressed: () {
              setState(() => _currentIndex = 1);
            },
          ),

          // ── Profile Action
          IconButton(
            icon: const Icon(Icons.account_circle_outlined, color: Colors.white, size: 22),
            tooltip: 'Profil Wali',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WaliProfilePage()),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => AiChatSheet.show(context),
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.psychology, color: AppColors.gold400),
        label: const Text(
          'Tanya AI',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        indicatorColor: AppColors.emerald100,
        backgroundColor: Colors.white,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.emerald700),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              backgroundColor: AppColors.gold500,
              child: const Icon(Icons.notifications_none_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              backgroundColor: AppColors.gold500,
              child: const Icon(Icons.notifications, color: AppColors.emerald700),
            ),
            label: 'Notifikasi',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart, color: AppColors.emerald700),
            label: 'Rekap & Jadwal',
          ),
        ],
      ),
    );
  }
}

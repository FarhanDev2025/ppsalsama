// lib/presentation/guru/guru_dashboard.dart
// Dashboard utama Dewan Guru dengan navigasi Jadwal, Presensi GPS, Rekap Santri, & AI Assistant

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/ai_assistant/ai_chat_sheet.dart';
import '../widgets/common/pesantren_app_bar.dart';
import 'guru_notifikasi_page.dart';
import 'guru_profile_page.dart';
import 'jadwal_page.dart';
import 'presensi_guru_page.dart';
import 'rekap_santri_page.dart';

class GuruDashboard extends StatefulWidget {
  const GuruDashboard({super.key});

  @override
  State<GuruDashboard> createState() => _GuruDashboardState();
}

class _GuruDashboardState extends State<GuruDashboard> {
  int _currentIndex = 0;
  String? _selectedKelasForAttendance;

  final List<String> _titles = [
    'Jadwal Mengajar',
    'Presensi GPS & Selfie',
    'Rekap Kehadiran Santri',
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final unreadCount = context.watch<PresensiProvider>().unreadNotifCount;
    final userName = user?.displayName ?? 'Ustadz';

    final pages = [
      JadwalPage(
        onSelectKelasForAttendance: (kelas) {
          setState(() {
            _selectedKelasForAttendance = kelas;
            _currentIndex = 2; // Jump to Rekap Santri tab
          });
        },
      ),
      const PresensiGuruPage(),
      RekapSantriPage(initialKelas: _selectedKelasForAttendance),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: _titles[_currentIndex],
        subtitle: 'Dewan Asatidz • $userName',
        actions: [
          // ── Notification Badge Action
          IconButton(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              backgroundColor: AppColors.gold500,
              child: const Icon(Icons.notifications_none_outlined, color: Colors.white, size: 22),
            ),
            tooltip: 'Notifikasi',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GuruNotifikasiPage()),
              );
            },
          ),

          // ── Profile Avatar Action
          IconButton(
            icon: const Icon(Icons.account_circle_outlined, color: Colors.white, size: 22),
            tooltip: 'Profil Guru',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GuruProfilePage()),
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
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today, color: AppColors.emerald700),
            label: 'Jadwal',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_on_outlined),
            selectedIcon: Icon(Icons.location_on, color: AppColors.emerald700),
            label: 'Presensi',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people, color: AppColors.emerald700),
            label: 'Santri',
          ),
        ],
      ),
    );
  }
}

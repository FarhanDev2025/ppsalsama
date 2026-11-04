// lib/presentation/santri/santri_dashboard.dart
// Dashboard utama Santri dengan monitoring kehadiran sholat, jadwal kegiatan, dan status biometrik AI

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/ai_assistant/ai_chat_sheet.dart';
import '../widgets/common/pesantren_app_bar.dart';
import '../notifikasi/notifikasi_page.dart';

class SantriDashboard extends StatefulWidget {
  const SantriDashboard({super.key});

  @override
  State<SantriDashboard> createState() => _SantriDashboardState();
}

class _SantriDashboardState extends State<SantriDashboard> {
  int _currentIndex = 0;

  final List<String> _titles = [
    'Portal Santri Mandiri',
    'Riwayat Presensi KBM',
    'Jadwal Pembelajaran KBM',
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final unreadCount = context.watch<PresensiProvider>().unreadNotifCount;
    final userName = user?.displayName ?? 'Santriwan';

    final pages = [
      _buildBerandaSantri(context, user),
      _buildRiwayatPresensi(),
      _buildJadwalHarian(),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: _titles[_currentIndex],
        subtitle: 'Santri • $userName',
        actions: [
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
                MaterialPageRoute(builder: (_) => const NotifikasiPage(canBroadcast: false)),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.account_circle_outlined, color: Colors.white, size: 22),
            tooltip: 'Logout',
            onPressed: () => _confirmLogout(context),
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
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.emerald700),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history, color: AppColors.emerald700),
            label: 'Presensi',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today, color: AppColors.emerald700),
            label: 'Jadwal',
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text('Apakah Anda yakin ingin keluar dari akun santri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AuthProvider>().logout();
              if (context.mounted) {
                Navigator.of(context).pushReplacementNamed('/login');
              }
            },
            child: const Text('Keluar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildBerandaSantri(BuildContext context, dynamic user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Identity Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.gradientPrimary,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.gold500.withAlpha(51),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold400, width: 2),
                  ),
                  child: const Icon(Icons.badge, color: AppColors.gold400, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ?? user?.username ?? 'Santri',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ID: ${user?.username ?? "-"} • Santri',
                        style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(40),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.face_retouching_natural, color: AppColors.gold400, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Face Biometrik AI: Terverifikasi',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Presensi KBM Tracker
          const Text(
            'Status Presensi KBM Santri Hari Ini:',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textMain),
          ),
          const SizedBox(height: 10),

          _buildKbmStatusCard('Sesi Pagi (07:30 - 10:45)', 'KBM Kelas Reguler', 'Belum Terdeteksi CCTV', false),
          _buildKbmStatusCard('Sesi Siang (11:00 - 15:00)', 'KBM Madrasah Diniyah', 'Menunggu Jadwal', false),

          const SizedBox(height: 20),

          // ── Quick Info Card
          Container(
            padding: const EdgeInsets.all(16),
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
                  child: const Icon(Icons.camera_alt_outlined, color: AppColors.emerald700),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Deteksi Terakhir Kamera CCTV',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMain),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Belum ada deteksi kamera',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildKbmStatusCard(String time, String title, String status, bool isDone) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            isDone ? Icons.check_circle : Icons.schedule,
            color: isDone ? AppColors.emerald700 : AppColors.textMuted,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(time, style: const TextStyle(color: AppColors.textSec, fontSize: 11)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDone ? AppColors.emerald50 : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              status,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isDone ? AppColors.emerald700 : const Color(0xFF64748B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiwayatPresensi() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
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
          'Log Kehadiran Bulan Ini:',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
        ),
        const SizedBox(height: 12),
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
    );
  }

  Widget _buildJadwalHarian() {
    final schedules = [
      {'day': 'Senin', 'time': '07:30 - 09:00', 'title': 'Bahasa Arab', 'place': 'Ruang 101', 'teacher': 'Ust. Nofal'},
      {'day': 'Senin', 'time': '09:15 - 10:45', 'title': 'Fiqih & Ushul Fiqih', 'place': 'Ruang 101', 'teacher': 'Ust. Ahmad'},
      {'day': 'Senin', 'time': '11:00 - 12:30', 'title': 'Hadits Arbain', 'place': 'Ruang 101', 'teacher': 'Ust. Zulfikar'},
      {'day': 'Senin', 'time': '13:30 - 15:00', 'title': 'Nahwu & Shorof', 'place': 'Ruang 101', 'teacher': 'Ust. Ridwan'},
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: schedules.length,
      itemBuilder: (ctx, i) {
        final item = schedules[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.emerald50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${item['day']} | ${item['time']}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.emerald700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']!,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item['day']} | ${item['time']} | ${item['title']} | ${item['place']} | Pengajar: ${item['teacher']}',
                        style: const TextStyle(fontSize: 11, color: AppColors.emerald800, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 13, color: AppColors.textSec),
                          const SizedBox(width: 4),
                          Text(item['place']!, style: const TextStyle(fontSize: 11.5, color: AppColors.textSec)),
                          const SizedBox(width: 10),
                          const Icon(Icons.person_outline, size: 13, color: AppColors.textSec),
                          const SizedBox(width: 4),
                          Text('Pengajar: ${item['teacher']}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSec)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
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

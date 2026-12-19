// lib/presentation/admin/admin_dashboard.dart
// Executive Mobile Dashboard untuk Administrator Pesantren

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/admin/admin_broadcast_modal.dart';
import '../notifikasi/notifikasi_page.dart';
import '../home/widgets/recent_attendance_activity_card.dart';
import '../home/widgets/rekap_absensi_global_card.dart';
import '../guru/jadwal_page.dart';
import '../widgets/cards/kpi_card.dart';
import '../widgets/common/active_schedule_status_banner.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<PresensiProvider>();
      provider.fetchAdminSummary();
      provider.fetchRecentActivities();
      provider.fetchPendingUsers();
      provider.fetchCameras();
      provider.fetchActiveScheduleStatus();
      provider.fetchAuditLogs();
    });
  }

  Future<void> _refreshAll() async {
    final provider = context.read<PresensiProvider>();
    await Future.wait([
      provider.fetchAdminSummary(),
      provider.fetchRecentActivities(),
      provider.fetchPendingUsers(),
      provider.fetchCameras(),
      provider.fetchActiveScheduleStatus(),
      provider.fetchAuditLogs(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final presensiProvider = context.watch<PresensiProvider>();
    final summary = presensiProvider.adminSummary;
    final userName = authProvider.currentUser?.displayName ?? 'Admin';
    final pendingCount = presensiProvider.pendingUsersCount;
    final cameras = presensiProvider.cameraList;
    final recentLogs = presensiProvider.auditLogs.take(2).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Executive Mobile Dashboard',
        subtitle: 'Administrator • $userName',
        actions: [
          Consumer<PresensiProvider>(
            builder: (context, presensiProvider, _) {
              final notifCount = presensiProvider.notifikasiCount;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 22),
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
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
            tooltip: 'Segarkan Data',
            onPressed: _refreshAll,
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white, size: 20),
            tooltip: 'Keluar',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  title: const Text('Konfirmasi Keluar'),
                  content: const Text('Apakah Anda ingin keluar dari sesi Admin?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Batal'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Keluar'),
                    ),
                  ],
                ),
              );

              if (confirm == true && context.mounted) {
                await context.read<AuthProvider>().logout();
                if (context.mounted) {
                  Navigator.of(context).pushReplacementNamed('/login');
                }
              }
            },
          ),
        ],
      ),
      body: presensiProvider.isLoadingAdmin
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : RefreshIndicator(
              onRefresh: _refreshAll,
              color: AppColors.emerald700,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── AI System Status Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.gradientPrimary,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.emerald800.withAlpha(50),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.gold500.withAlpha(51),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.psychology,
                              color: AppColors.gold400,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'AI Engine YOLOv8 + ArcFace',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Akurasi Sistem: ${summary?['ai_accuracy'] ?? 0.0}% • Kamera: ${summary?['kamera_aktif'] ?? 0}/${summary?['total_kamera'] ?? 0} Online',
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(217),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    if (presensiProvider.activeScheduleStatus != null) ...[
                      ActiveScheduleStatusBanner(
                        scheduleStatus: presensiProvider.activeScheduleStatus,
                        onManageScheduleTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const JadwalPage(showBackButton: true)),
                          );
                          if (mounted) _refreshAll();
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // ── Menu Cepat Administrator Mobile (4 Actions)
                    const Text(
                      'Pusat Kendali Admin Mobile',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMain,
                      ),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: _buildQuickActionCard(
                            title: 'Quick Approval',
                            subtitle: 'Verifikasi Akun',
                            icon: Icons.how_to_reg_outlined,
                            badgeText: pendingCount > 0 ? '$pendingCount Pending' : null,
                            color: AppColors.emerald700,
                            onTap: () => Navigator.of(context).pushNamed('/admin/approval'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildQuickActionCard(
                            title: 'Broadcast Pesan',
                            subtitle: 'Kirim Notifikasi',
                            icon: Icons.campaign_outlined,
                            badgeText: 'Kirim Cepat',
                            color: AppColors.gold600,
                            onTap: () => AdminBroadcastModal.show(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildQuickActionCard(
                            title: 'Kamera AI',
                            subtitle: 'Probe & Status RTSP',
                            icon: Icons.videocam_outlined,
                            badgeText: '${cameras.where((c) => c.isOnline).length} Aktif',
                            color: const Color(0xFF7C3AED),
                            onTap: () => Navigator.of(context).pushNamed('/admin/kamera'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildQuickActionCard(
                            title: 'Audit Log Sistem',
                            subtitle: 'Transparansi Aktivitas',
                            icon: Icons.receipt_long_outlined,
                            badgeText: 'Log Realtime',
                            color: const Color(0xFF2563EB),
                            onTap: () => Navigator.of(context).pushNamed('/admin/audit-log'),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // ── Primary Executive KPI Cards
                    const Text(
                      'Ringkasan Eksekutif Kehadiran Real-time',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMain,
                      ),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: KpiCard(
                            title: 'Kehadiran Santri',
                            value: '${summary?['persentase_kehadiran'] ?? 0.0}%',
                            subtitle: '${summary?['santri_hadir_hari_ini'] ?? summary?['santri_hadir'] ?? 0} / ${summary?['total_santri'] ?? 0} santri',
                            icon: Icons.people_alt,
                            color: AppColors.emerald700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: KpiCard(
                            title: 'Kehadiran Guru',
                            value: '${summary?['guru_hadir_hari_ini'] ?? summary?['guru_hadir'] ?? 0} / ${summary?['total_guru'] ?? 0}',
                            subtitle: 'GPS Geofencing Valid',
                            icon: Icons.school,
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
                            title: 'Santri Izin',
                            value: '${summary?['santri_izin'] ?? summary?['rekap_izin'] ?? 0}',
                            subtitle: 'Dengan Izin Resmi',
                            icon: Icons.note_alt_outlined,
                            color: const Color(0xFFD97706),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: KpiCard(
                            title: 'Santri Sakit',
                            value: '${summary?['santri_sakit'] ?? summary?['rekap_sakit'] ?? 0}',
                            subtitle: 'Keterangan Sakit / UKS',
                            icon: Icons.healing,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: KpiCard(
                            title: 'Santri Alfa',
                            value: '${summary?['santri_alpa'] ?? summary?['rekap_alfa'] ?? 0}',
                            subtitle: 'Perlu Konfirmasi Wali',
                            icon: Icons.warning_amber_rounded,
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: KpiCard(
                            title: 'Izin Pending',
                            value: '${summary?['izin_pending'] ?? 0}',
                            subtitle: 'Menunggu Persetujuan',
                            icon: Icons.pending_actions,
                            color: AppColors.emerald700,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    RekapAbsensiGlobalCard(
                      title: 'Rekap Absensi Global',
                      showPendingIzinBadge: true,
                      outerPadding: EdgeInsets.zero,
                      onAfterDrillDown: _refreshAll,
                    ),

                    const SizedBox(height: 16),

                    RecentAttendanceActivityCard(
                      outerPadding: EdgeInsets.zero,
                      onAfterMonitoringReturn: _refreshAll,
                    ),

                    const SizedBox(height: 24),

                    // ── Kamera Gateway Preview Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Titik Pantau Kamera Gerbang AI',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pushNamed('/admin/kamera'),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(50, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Kelola Kamera →',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.emerald700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (cameras.isNotEmpty)
                      ...cameras.take(2).map((c) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildCameraPreviewTile(c.nama, '${c.lokasi} • ${c.fps} FPS', c.isOnline),
                          ))
                    else ...[
                      _buildCameraPreviewTile('Kamera 01 — Gerbang Utama', 'Gerbang Utama • 25 FPS', true),
                      const SizedBox(height: 8),
                      _buildCameraPreviewTile('Kamera 02 — Selasar Masjid Jami', 'Masjid Jami Lt. 1 • 25 FPS', true),
                    ],

                    const SizedBox(height: 20),

                    // ── Aktivitas Audit Log Terkini Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Aktivitas Sistem Terkini',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pushNamed('/admin/audit-log'),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(50, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Lihat Semua →',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.emerald700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (recentLogs.isNotEmpty)
                      ...recentLogs.map((log) => _buildRecentLogTile(log))
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Text(
                          'Tidak ada catatan aktivitas sistem.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSec),
                        ),
                      ),

                    const SizedBox(height: 72),
                  ],
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).pushNamed('/ai-assistant'),
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.psychology, color: AppColors.gold400),
        label: const Text(
          'Tanya AI',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? badgeText,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(5),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withAlpha(25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                if (badgeText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withAlpha(20),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textMain,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10, color: AppColors.textSec),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreviewTile(String name, String details, bool isOnline) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isOnline ? AppColors.emerald50 : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.videocam_outlined,
              size: 20,
              color: isOnline ? AppColors.emerald700 : AppColors.error,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMain,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isOnline ? AppColors.emerald50 : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              isOnline ? 'ONLINE' : 'OFFLINE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isOnline ? AppColors.emerald700 : AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentLogTile(dynamic log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline, size: 16, color: AppColors.emerald700),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.detail,
                  style: const TextStyle(fontSize: 11, color: AppColors.textMain),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  log.createdAt,
                  style: const TextStyle(fontSize: 10, color: AppColors.textSec),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

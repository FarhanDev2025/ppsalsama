// lib/presentation/home/widgets/recent_attendance_activity_card.dart
// Widget "Aktivitas Presensi Terkini" (Hanya Hari Ini secara default + Toggle Santri / Guru + Lihat Rekap)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin/admin_monitoring_presensi_page.dart';

class RecentAttendanceActivityCard extends StatelessWidget {
  final EdgeInsetsGeometry outerPadding;
  final int maxItems;
  final VoidCallback? onAfterMonitoringReturn;
  final void Function(String role)? onOpenMonitoring;

  const RecentAttendanceActivityCard({
    super.key,
    this.outerPadding = const EdgeInsets.symmetric(horizontal: 16),
    this.maxItems = 5,
    this.onAfterMonitoringReturn,
    this.onOpenMonitoring,
  });

  static String formatTimeWib(dynamic rawTime, [dynamic rawDate]) {
    final s = rawTime?.toString().trim() ?? '';
    if (s.isNotEmpty) {
      if (s.contains('T')) {
        final parsed = DateTime.tryParse(s);
        if (parsed != null) {
          final hh = parsed.hour.toString().padLeft(2, '0');
          final mm = parsed.minute.toString().padLeft(2, '0');
          final ss = parsed.second.toString().padLeft(2, '0');
          return '$hh:$mm:$ss WIB';
        }
        final parts = s.split('T');
        if (parts.length > 1 && parts[1].length >= 5) {
          final clock = parts[1].length >= 8 ? parts[1].substring(0, 8) : parts[1].substring(0, 5);
          return '$clock WIB';
        }
      }
      return s.toUpperCase().contains('WIB') ? s : '$s WIB';
    }
    final d = rawDate?.toString().trim() ?? '';
    return d.isNotEmpty ? d : '-';
  }

  static ({Color color, Color bg, Color border, String label}) statusStyle(dynamic rawStatus) {
    final status = (rawStatus?.toString() ?? 'hadir').trim().toLowerCase();
    switch (status) {
      case 'hadir':
        return (
          color: const Color(0xFF15803D),
          bg: const Color(0xFFF0FDF4),
          border: const Color(0xFFBBF7D0),
          label: 'Tepat Waktu',
        );
      case 'terlambat':
        return (
          color: const Color(0xFFB45309),
          bg: const Color(0xFFFFFBEB),
          border: const Color(0xFFFDE68A),
          label: 'Terlambat',
        );
      case 'izin':
        return (
          color: const Color(0xFFD97706),
          bg: const Color(0xFFFFF7ED),
          border: const Color(0xFFFED7AA),
          label: 'Izin',
        );
      case 'sakit':
        return (
          color: const Color(0xFF2563EB),
          bg: const Color(0xFFEFF6FF),
          border: const Color(0xFFBFDBFE),
          label: 'Sakit',
        );
      case 'tidak_hadir':
      case 'alpa':
      case 'alfa':
        return (
          color: const Color(0xFFDC2626),
          bg: const Color(0xFFFEF2F2),
          border: const Color(0xFFFECACA),
          label: 'Alfa',
        );
      default:
        return (
          color: AppColors.emerald700,
          bg: AppColors.emerald50,
          border: AppColors.emerald200,
          label: status.toUpperCase(),
        );
    }
  }

  static double? _toDouble(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString());
  }

  Future<void> _navigateToMonitoring(BuildContext context, String activeRole) async {
    if (onOpenMonitoring != null) {
      onOpenMonitoring!(activeRole);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminMonitoringPresensiPage(
          showBackButton: true,
          initialTabIndex: activeRole == 'guru' ? 1 : 0,
        ),
      ),
    );
    onAfterMonitoringReturn?.call();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final activeRole = provider.recentActivityRole == 'guru' ? 'guru' : 'santri';
    final isGuru = activeRole == 'guru';
    final dateStr = provider.recentActivityDate;
    final items = provider.recentActivities.take(maxItems).toList();
    final isLoading = provider.isLoadingRecentActivities;

    return Padding(
      padding: outerPadding,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(color: Color(0x06000000), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header Title + "Lihat Rekap" Action ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Text(
                    'Aktivitas Presensi Terkini',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMain,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const Key('recent_lihat_rekap_btn'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _navigateToMonitoring(context, activeRole),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Lihat Rekap',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.emerald700,
                          ),
                        ),
                        SizedBox(width: 3),
                        Icon(Icons.north_east_rounded, size: 14, color: AppColors.emerald700),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            // ── Today-Only Pill Badge + Segmented Role Toggle (Santri / Guru) ──
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.access_time_filled, size: 12, color: Color(0xFF166534)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Hari Ini • $dateStr',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RoleToggleChip(
                        key: const Key('recent_toggle_santri'),
                        label: 'Santri',
                        selected: !isGuru,
                        onTap: () => provider.setRecentActivityRole('santri'),
                      ),
                      const SizedBox(width: 2),
                      _RoleToggleChip(
                        key: const Key('recent_toggle_guru'),
                        label: 'Guru',
                        selected: isGuru,
                        onTap: () => provider.setRecentActivityRole('guru'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),
            Text(
              isGuru
                  ? 'Pencatatan kehadiran guru hari ini via GPS Geofence & manual'
                  : 'Pencatatan kehadiran santri hari ini via Kamera AI & koreksi manual',
              style: const TextStyle(fontSize: 11, color: AppColors.textSec),
            ),

            if (isLoading) ...[
              const SizedBox(height: 10),
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(4)),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: Color(0xFFE2E8F0),
                  color: AppColors.emerald700,
                ),
              ),
            ],

            const SizedBox(height: 12),

            // ── Content List / Empty State ──
            if (isLoading && items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.emerald700,
                    ),
                  ),
                ),
              )
            else if (items.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Icon(
                      isGuru ? Icons.badge_outlined : Icons.fact_check_outlined,
                      size: 28,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isGuru
                          ? 'Belum Ada Presensi Guru Tercatat Hari Ini'
                          : 'Belum Ada Presensi Santri Tercatat Hari Ini',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMain,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Belum ada catatan presensi ${isGuru ? 'guru' : 'santri'} pada tanggal $dateStr.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: List.generate(items.length, (idx) {
                  final rec = items[idx];
                  final itemIsGuru = (rec['role']?.toString() ?? activeRole) == 'guru';
                  final fallback = itemIsGuru ? 'Dewan Guru' : 'Santri';
                  final nama = (rec['nama'] ??
                          rec['santri_nama'] ??
                          rec['guru_nama'] ??
                          fallback)
                      .toString()
                      .trim();
                  final displayName = nama.isEmpty ? fallback : nama;
                  final initial = displayName[0].toUpperCase();

                  final subInfo = (rec['sub_info']?.toString() ?? '').trim();
                  final subtitle = subInfo.isNotEmpty
                      ? subInfo
                      : (itemIsGuru
                          ? '${rec['nip'] ?? '-'} • ${rec['bidang_studi'] ?? 'Dewan Guru'} • ${rec['metode'] ?? 'GPS Geofence'}'
                          : '${rec['santri_nis'] ?? '-'} • Kelas ${rec['kelas_nama'] ?? '-'} • ${rec['lokasi_kamera'] ?? 'Kamera / Manual'}');

                  final waktu = formatTimeWib(rec['waktu'] ?? rec['waktu_masuk'], rec['tanggal']);
                  final simScore = _toDouble(rec['similarity_score'] ?? rec['confidence_score']);
                  final metodeText = simScore != null
                      ? 'Sim: ${(simScore * 100).toStringAsFixed(1)}%'
                      : (rec['metode']?.toString() ?? (itemIsGuru ? 'GPS Geofence' : 'Input Manual'));
                  final st = statusStyle(rec['status']);

                  return Padding(
                    padding: EdgeInsets.only(bottom: idx == items.length - 1 ? 0 : 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: itemIsGuru
                                ? const Color(0xFFDBEAFE)
                                : AppColors.emerald50,
                            child: Text(
                              initial,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: itemIsGuru
                                    ? const Color(0xFF1D4ED8)
                                    : AppColors.emerald700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textMain,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSec,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: st.bg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: st.border),
                                ),
                                child: Text(
                                  st.label,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: st.color,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                waktu,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMain,
                                ),
                              ),
                              Text(
                                metodeText,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: simScore != null
                                      ? AppColors.emerald700
                                      : (metodeText == 'GPS Geofence'
                                          ? const Color(0xFF2563EB)
                                          : AppColors.textMuted),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoleToggleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RoleToggleChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.emerald700 : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : AppColors.textSec,
          ),
        ),
      ),
    );
  }
}


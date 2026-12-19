// lib/presentation/widgets/common/active_schedule_status_banner.dart
// Banner status jadwal pembelajaran aktif (WIB) untuk Dashboard Admin & Kamera AI

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class ActiveScheduleStatusBanner extends StatelessWidget {
  final Map<String, dynamic>? scheduleStatus;
  final VoidCallback? onManageScheduleTap;
  final EdgeInsetsGeometry margin;

  const ActiveScheduleStatusBanner({
    super.key,
    required this.scheduleStatus,
    this.onManageScheduleTap,
    this.margin = EdgeInsets.zero,
  });

  static int _asInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    if (scheduleStatus == null) return const SizedBox.shrink();

    final bool isStrict = scheduleStatus!['strict_schedule_attendance'] != false;
    final int activeCount = _asInt(scheduleStatus!['active_schedules_count']);
    final List<Map<String, dynamic>> activeSchedules =
        scheduleStatus!['active_schedules'] is List
            ? List<Map<String, dynamic>>.from(
                (scheduleStatus!['active_schedules'] as List)
                    .whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e)),
              )
            : const [];

    if (!isStrict && activeCount == 0) {
      return const SizedBox.shrink();
    }

    final bool hasActive = activeCount > 0 && activeSchedules.isNotEmpty;
    final Color bgColor = hasActive ? AppColors.emerald50 : const Color(0xFFFFFBEB);
    final Color borderColor = hasActive ? AppColors.emerald200 : const Color(0xFFFDE68A);
    final Color titleColor = hasActive ? AppColors.emerald800 : const Color(0xFF92400E);
    final Color bodyColor = hasActive ? AppColors.emerald700 : const Color(0xFFA16207);
    final IconData iconData =
        hasActive ? Icons.event_available_rounded : Icons.schedule_outlined;

    return Padding(
      padding: margin,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: hasActive
                    ? AppColors.emerald100
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(iconData, size: 18, color: titleColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          hasActive
                              ? 'Jadwal Aktif Saat Ini ($activeCount Sesi • WIB)'
                              : 'Belum Ada Jadwal Pembelajaran Aktif',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: titleColor,
                          ),
                        ),
                      ),
                      if (!hasActive && onManageScheduleTap != null)
                        InkWell(
                          onTap: onManageScheduleTap,
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              'Atur Jadwal →',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: titleColor,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (!hasActive)
                    Text(
                      'Belum ada jadwal pembelajaran aktif — deteksi wajah tidak dicatat sebagai presensi.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: bodyColor,
                        fontWeight: FontWeight.w500,
                      ),
                    )
                  else
                    ...activeSchedules.take(3).map((s) {
                      final mapel = (s['mata_pelajaran_nama'] ?? '-').toString();
                      final kelas = (s['kelas_nama'] ?? '-').toString();
                      final guru = (s['guru_nama'] ?? '-').toString();
                      final jamMulai = (s['jam_mulai'] ?? '--:--').toString();
                      final jamSelesai = (s['jam_selesai'] ?? '--:--').toString();
                      return Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '• $mapel • $kelas ($guru, $jamMulai–$jamSelesai WIB)',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: bodyColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// lib/presentation/widgets/common/status_badge.dart
// Badge status kehadiran & peran yang konsisten

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final double fontSize;

  const StatusBadge({
    super.key,
    required this.status,
    this.fontSize = 11.0,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    switch (status.toLowerCase()) {
      case 'hadir':
        bg = AppColors.emerald50;
        fg = AppColors.emerald700;
        label = 'Hadir';
        icon = Icons.check_circle_outline;
        break;
      case 'terlambat':
        bg = AppColors.gold50;
        fg = AppColors.gold700;
        label = 'Terlambat';
        icon = Icons.access_time;
        break;
      case 'izin':
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        label = 'Izin';
        icon = Icons.info_outline;
        break;
      case 'sakit':
        bg = const Color(0xFFF5F3FF);
        fg = const Color(0xFF6D28D9);
        label = 'Sakit';
        icon = Icons.healing_outlined;
        break;
      case 'alpa':
        bg = const Color(0xFFFEF2F2);
        fg = AppColors.error;
        label = 'Alpa';
        icon = Icons.cancel_outlined;
        break;
      case 'pending':
        bg = const Color(0xFFFFFBEB);
        fg = const Color(0xFFB45309);
        label = 'Menunggu';
        icon = Icons.hourglass_top_outlined;
        break;
      case 'approved':
      case 'active':
        bg = AppColors.emerald50;
        fg = AppColors.emerald700;
        label = 'Aktif';
        icon = Icons.verified_user_outlined;
        break;
      default:
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        label = status;
        icon = Icons.circle_outlined;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withAlpha(51), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: fontSize + 1, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

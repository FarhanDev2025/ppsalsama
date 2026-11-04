// lib/presentation/widgets/cards/notifikasi_card.dart
// Card notifikasi santri & sistem dengan penanda belum dibaca

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/presensi_model.dart';

class NotifikasiCard extends StatelessWidget {
  final NotifikasiModel notifikasi;
  final VoidCallback? onTap;

  const NotifikasiCard({
    super.key,
    required this.notifikasi,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color iconColor;
    Color iconBg;

    switch (notifikasi.tipe.toLowerCase()) {
      case 'presensi':
        icon = Icons.camera_front_outlined;
        iconColor = AppColors.emerald700;
        iconBg = AppColors.emerald50;
        break;
      case 'pengumuman':
        icon = Icons.campaign_outlined;
        iconColor = AppColors.gold600;
        iconBg = AppColors.gold50;
        break;
      case 'peringatan':
        icon = Icons.warning_amber_rounded;
        iconColor = AppColors.error;
        iconBg = const Color(0xFFFEF2F2);
        break;
      default:
        icon = Icons.notifications_none_outlined;
        iconColor = const Color(0xFF2563EB);
        iconBg = const Color(0xFFEFF6FF);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: notifikasi.isRead ? Colors.white : AppColors.emerald50.withAlpha(77),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: notifikasi.isRead ? AppColors.border : AppColors.emerald300,
            width: notifikasi.isRead ? 1 : 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x06000000),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          notifikasi.judul,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: notifikasi.isRead ? FontWeight.w600 : FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!notifikasi.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.emerald600,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notifikasi.pesan,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSec,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    notifikasi.createdAt,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

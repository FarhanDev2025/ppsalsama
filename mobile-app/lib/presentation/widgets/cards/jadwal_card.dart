// lib/presentation/widgets/cards/jadwal_card.dart
// Card tampilan jadwal mengajar guru

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/presensi_model.dart';

class JadwalCard extends StatelessWidget {
  final JadwalModel jadwal;
  final VoidCallback? onTap;

  const JadwalCard({
    super.key,
    required this.jadwal,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Time Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.emerald50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.emerald200, width: 1),
              ),
              child: Column(
                children: [
                  const Icon(Icons.access_time, size: 16, color: AppColors.emerald700),
                  const SizedBox(height: 4),
                  Text(
                    jadwal.jamMulai,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.emerald800,
                    ),
                  ),
                  Text(
                    jadwal.jamSelesai,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: AppColors.emerald600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // Info Mapel & Kelas
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (jadwal.mapelKode != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.gold50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.gold300, width: 0.8),
                          ),
                          child: Text(
                            jadwal.mapelKode!,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.gold700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          jadwal.hari,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSec,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    jadwal.mapelNama ?? 'Mata Pelajaran',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.school_outlined, size: 14, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(
                        jadwal.kelasNama ?? 'Semua Kelas',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                      ),
                      if (jadwal.ruangan != null) ...[
                        const SizedBox(width: 10),
                        const Icon(Icons.room_outlined, size: 14, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            jadwal.ruangan!,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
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

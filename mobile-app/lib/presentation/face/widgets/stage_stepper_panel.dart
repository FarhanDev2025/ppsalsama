// lib/presentation/face/widgets/stage_stepper_panel.dart
// Panel Panduan 4-Tahap di bagian bawah layar dengan status centang real-time

import 'package:flutter/material.dart';

class StageInfo {
  final int id;
  final String title;
  final String shortTitle;
  final String instruction;
  final IconData icon;

  const StageInfo({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.instruction,
    required this.icon,
  });
}

const List<StageInfo> kFaceStages = [
  StageInfo(
    id: 0,
    title: 'Wajah Frontal Presisi Tinggi (Hold 3.0 Detik)',
    shortTitle: 'Frontal Presisi',
    instruction:
        'Aturan Ketat: Kepala lurus sempurna (rotX/Y/Z ±5°), kedua mata terbuka (>85%), jarak wajah dekat (≥60% oval), tahan 3 detik tanpa bergerak.',
    icon: Icons.verified_user_rounded,
  ),
];

class StageStepperPanel extends StatelessWidget {
  final int currentStage; // 0..3
  final int completedStagesCount; // Jumlah tahap yang sudah berhasil dijepret
  final dynamic selectedSantri;
  final VoidCallback? onChangeSantri;

  const StageStepperPanel({
    super.key,
    required this.currentStage,
    required this.completedStagesCount,
    this.selectedSantri,
    this.onChangeSantri,
  });

  @override
  Widget build(BuildContext context) {
    final activeStage = currentStage < kFaceStages.length
        ? kFaceStages[currentStage]
        : kFaceStages.last;

    final progressPercent = (completedStagesCount / kFaceStages.length).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.95), // Deep Slate Navy
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: Santri Info Pill & Drag Handle ─────────────────────────
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Baris Identitas Santri
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF064E3B),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: const Icon(Icons.person, color: Color(0xFF34D399), size: 16),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedSantri != null
                                ? (selectedSantri['nama_lengkap'] ?? 'Santri')
                                : 'Memuat Santri...',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'NIS: ${selectedSantri?['nis'] ?? '-'} • Kelas: ${selectedSantri?['kelas_nama'] ?? '-'}',
                            style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (onChangeSantri != null)
                TextButton.icon(
                  onPressed: onChangeSantri,
                  icon: const Icon(Icons.swap_horiz, size: 16, color: Color(0xFF6EE7B7)),
                  label: const Text(
                    'Ganti',
                    style: TextStyle(color: Color(0xFF6EE7B7), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Progress Bar 4-Tahap ───────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Tahap ${currentStage + 1} dari ${kFaceStages.length}: ${activeStage.title}',
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${(progressPercent * 100).toInt()}%',
                style: const TextStyle(
                  color: Color(0xFF34D399),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progressPercent,
              minHeight: 6,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
            ),
          ),
          const SizedBox(height: 14),

          // ── 4-Tahap Horizontal Step Indicators ─────────────────────────────
          Row(
            children: List.generate(kFaceStages.length, (index) {
              final stage = kFaceStages[index];
              final isCompleted = index < completedStagesCount;
              final isActive = index == currentStage && !isCompleted;

              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(
                    left: index == 0 ? 0 : 4,
                    right: index == kFaceStages.length - 1 ? 0 : 4,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? const Color(0xFF065F46).withValues(alpha: 0.9)
                        : isActive
                            ? const Color(0xFFD97706).withValues(alpha: 0.35)
                            : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isCompleted
                          ? const Color(0xFF34D399)
                          : isActive
                              ? const Color(0xFFF59E0B)
                              : Colors.white12,
                      width: isActive ? 2.0 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Icon status
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isCompleted
                              ? const Color(0xFF10B981)
                              : isActive
                                  ? const Color(0xFFF59E0B)
                                  : Colors.white10,
                        ),
                        child: Icon(
                          isCompleted
                              ? Icons.check
                              : isActive
                                  ? stage.icon
                                  : Icons.lock_outline,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stage.shortTitle,
                        style: TextStyle(
                          color: isCompleted
                              ? const Color(0xFFA7F3D0)
                              : isActive
                                  ? const Color(0xFFFDE68A)
                                  : Colors.white38,
                          fontSize: 10,
                          fontWeight: isActive || isCompleted ? FontWeight.bold : FontWeight.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),

          // Teks Instruksi Aktif Singkat
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF064E3B).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF6EE7B7), size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    activeStage.instruction,
                    style: const TextStyle(
                      color: Color(0xFFE2E8F0),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


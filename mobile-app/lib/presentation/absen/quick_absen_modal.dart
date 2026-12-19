// lib/presentation/absen/quick_absen_modal.dart
// Modal Aksi Nyata Tombol Tengah ABSEN (Menyala / Glowing) Sesuai Peran Pengguna

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../guru/presensi_guru_page.dart';
import '../perizinan/perizinan_page.dart';

class QuickAbsenModal {
  static void show(BuildContext context) {
    final user = context.read<AuthProvider>().currentUser;
    final role = AppConstants.normalizeRole(user?.role);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(color: Color(0x330B3B24), blurRadius: 20, spreadRadius: 4),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle Bar
            Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 18),

            // Glowing Icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0B3B24),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD4AF37), width: 2.2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withOpacity(0.4),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.assignment_turned_in_outlined,
                size: 36,
                color: Color(0xFFFDE68A),
              ),
            ),
            const SizedBox(height: 14),

            const Text(
              'Pusat Presensi & Perizinan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textMain),
            ),
            const SizedBox(height: 4),
            Text(
              role == AppConstants.roleGuru
                  ? 'Presensi Mandiri Guru (GPS Geofence & Kamera Selfie)'
                  : role == AppConstants.roleAdmin
                      ? 'Pusat Kendali Presensi Cepat Administrator'
                      : 'Status Presensi Biometrik Wajah Santri Hari Ini',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.textSec),
            ),

            const Divider(height: 32),

            // Role-Specific Action Buttons
            if (role == AppConstants.roleGuru) ...[
              _buildActionButton(
                context,
                icon: Icons.camera_alt,
                title: 'Presensi GPS & Selfie Guru',
                subtitle: 'Ambil foto selfie di area pondok pesantren',
                color: AppColors.emerald700,
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PresensiGuruPage()),
                  );
                },
              ),
              const SizedBox(height: 12),
              _buildActionButton(
                context,
                icon: Icons.description_outlined,
                title: 'Ajukan Izin Tidak Mengajar',
                subtitle: 'Kirim surat permohonan izin dispensasi dinas',
                color: AppColors.gold600,
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PerizinanPage(initialShowForm: true)),
                  );
                },
              ),
            ] else if (role == AppConstants.roleAdmin) ...[
              _buildActionButton(
                context,
                icon: Icons.qr_code_scanner,
                title: 'Pindai Kamera AI Gerbang',
                subtitle: 'Aktifkan pemindaian biometrik Kamera otomatis',
                color: AppColors.emerald700,
                onTap: () {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Pintu Gerbang AI Online. Pemindaian wajah ArcFace aktif.'),
                      backgroundColor: AppColors.emerald700,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              _buildActionButton(
                context,
                icon: Icons.how_to_reg,
                title: 'Verifikasi & Perizinan Santri',
                subtitle: 'Persetujuan izin keluar dan surat sakit',
                color: const Color(0xFF2563EB),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PerizinanPage()),
                  );
                },
              ),
            ] else ...[
              // Santri & Wali
              _buildActionButton(
                context,
                icon: Icons.face_retouching_natural,
                title: 'Status Kehadiran Hari Ini',
                subtitle: 'Terdeteksi HADIR pukul 06:54 WIB via Kamera AI',
                color: AppColors.emerald700,
                onTap: () {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Presensi Anda tercatat HADIR (06:54 WIB) oleh Kamera Gerbang Utama.'),
                      backgroundColor: AppColors.emerald700,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              _buildActionButton(
                context,
                icon: Icons.note_alt_outlined,
                title: 'Ajukan Surat Izin Keluar / Sakit',
                subtitle: 'Kirim surat keterangan izin kepada pengasuhan',
                color: AppColors.gold600,
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PerizinanPage(initialShowForm: true)),
                  );
                },
              ),
            ],

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  static Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSec)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

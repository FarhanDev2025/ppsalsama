// lib/presentation/wali/wali_profile_page.dart
// Halaman profil, relasi anak santri, & preferensi notifikasi untuk wali santri

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class WaliProfilePage extends StatefulWidget {
  const WaliProfilePage({super.key});

  @override
  State<WaliProfilePage> createState() => _WaliProfilePageState();
}

class _WaliProfilePageState extends State<WaliProfilePage> {
  bool _notifKehadiran = true;
  bool _notifWhatsApp = true;
  bool _notifPengumuman = true;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final anakList = context.watch<PresensiProvider>().anakList;
    final userName = user?.displayName ?? 'Bapak / Ibu Wali Santri';
    final email = user?.email ?? 'wali@pesantren.id';
    final phone = user?.phone ?? '0812-9876-5432';

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const PesantrenAppBar(
        title: 'Profil Wali Santri',
        subtitle: 'Pusat Akun & Relasi Ananda',
        showBackButton: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // ── Avatar Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: AppColors.gold50,
                    child: Text(
                      userName.isNotEmpty ? userName[0] : 'W',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    userName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.emerald50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'WALI SANTRI TERVERIFIKASI',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppColors.emerald700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Daftar Santri Asuhan (Linked Children)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.family_restroom, color: AppColors.emerald700, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Data Santri Terhubung',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (anakList.isEmpty)
                    const Text('Belum ada data santri yang terhubung.', style: TextStyle(fontSize: 12, color: AppColors.textSec))
                  else
                    ...anakList.map((anak) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: AppColors.emerald100,
                              child: const Icon(Icons.person, size: 18, color: AppColors.emerald700),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    anak.namaLengkap,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
                                  ),
                                  Text(
                                    '${anak.kelasNama ?? "Kelas"} • NISN: ${anak.nisn}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.verified, size: 16, color: AppColors.emerald600),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Informasi Akun
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _buildProfileTile(Icons.email_outlined, 'Alamat Email', email),
                  const Divider(height: 20),
                  _buildProfileTile(Icons.phone_outlined, 'Nomor WhatsApp / HP', phone),
                  const Divider(height: 20),
                  _buildProfileTile(Icons.home_outlined, 'Alamat Domisili', 'Bandung, Jawa Barat'),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Pengaturan Notifikasi
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Preferensi Notifikasi Kehadiran',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    title: const Text('Notifikasi Real-time AI Mobile', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Alert instan saat wajah santri terdeteksi kamera gerbang', style: TextStyle(fontSize: 11)),
                    value: _notifKehadiran,
                    activeThumbColor: AppColors.emerald700,
                    onChanged: (v) => setState(() => _notifKehadiran = v),
                    contentPadding: EdgeInsets.zero,
                  ),
                  const Divider(height: 10),
                  SwitchListTile(
                    title: const Text('Pemberitahuan WhatsApp Otomatis', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Menerima laporan harian ke nomor WA terdaftar', style: TextStyle(fontSize: 11)),
                    value: _notifWhatsApp,
                    activeThumbColor: AppColors.emerald700,
                    onChanged: (v) => setState(() => _notifWhatsApp = v),
                    contentPadding: EdgeInsets.zero,
                  ),
                  const Divider(height: 10),
                  SwitchListTile(
                    title: const Text('Pengumuman & Kajian Akbar', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Berita kegiatan pondok dan informasi kepulangan', style: TextStyle(fontSize: 11)),
                    value: _notifPengumuman,
                    activeThumbColor: AppColors.emerald700,
                    onChanged: (v) => setState(() => _notifPengumuman = v),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Logout & Security
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: ListTile(
                leading: const Icon(Icons.lock_reset, color: AppColors.emerald700),
                title: const Text('Ubah Kata Sandi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tautan pengaturan kata sandi baru telah dikirimkan ke email terdaftar.'),
                      backgroundColor: AppColors.emerald700,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 24),

            // ── Logout Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await context.read<AuthProvider>().logout();
                  if (context.mounted) {
                    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
                  }
                },
                icon: const Icon(Icons.logout, color: AppColors.error, size: 18),
                label: const Text('Keluar dari Akun', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFCA5A5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileTile(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.emerald50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.emerald700, size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMain)),
            ],
          ),
        ),
      ],
    );
  }
}

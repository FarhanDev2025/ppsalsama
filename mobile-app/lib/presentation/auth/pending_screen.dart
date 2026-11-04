// lib/presentation/auth/pending_screen.dart
// Tampilan status akun menunggu verifikasi admin/tata usaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/status_badge.dart';

class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key});

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  bool _isChecking = false;

  Future<void> _checkStatusAgain() async {
    setState(() => _isChecking = true);
    final authProvider = context.read<AuthProvider>();
    await authProvider.checkAuth();

    if (!mounted) return;
    setState(() => _isChecking = false);

    if (authProvider.isAuthenticated) {
      final user = authProvider.currentUser;
      if (user != null && !user.isPending) {
        switch (user.role.toLowerCase()) {
          case AppConstants.roleGuru:
            Navigator.of(context).pushReplacementNamed('/guru');
            break;
          case AppConstants.roleWali:
            Navigator.of(context).pushReplacementNamed('/wali');
            break;
          case AppConstants.roleAdmin:
            Navigator.of(context).pushReplacementNamed('/admin');
            break;
          default:
            Navigator.of(context).pushReplacementNamed('/guru');
        }
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Status akun Anda masih dalam antrian verifikasi Admin.'),
        backgroundColor: AppColors.gold700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // ── Islamic Shield / Pending Icon
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppColors.gold50,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold400, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F000000),
                        blurRadius: 16,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.hourglass_top_rounded,
                      size: 48,
                      color: AppColors.gold600,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                const Text(
                  'Pendaftaran Sedang Ditinjau',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMain,
                    letterSpacing: -0.3,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                const StatusBadge(status: 'pending', fontSize: 13),

                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      if (user != null) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Nama:', style: TextStyle(color: AppColors.textSec, fontSize: 13)),
                            Text(user.displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Peran:', style: TextStyle(color: AppColors.textSec, fontSize: 13)),
                            Text(user.role.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.emerald700, fontSize: 13)),
                          ],
                        ),
                        const Divider(height: 16),
                      ],
                      const Text(
                        'Akun Anda telah berhasil didaftarkan ke sistem Pesantren AI. Untuk menjaga keamanan data santri dan keabsahan presensi, Administrator / Bagian Tata Usaha akan melakukan verifikasi identitas terlebih dahulu.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSec,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // ── Refresh Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isChecking ? null : _checkStatusAgain,
                    icon: _isChecking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.refresh),
                    label: Text(_isChecking ? 'Memeriksa...' : 'Cek Status Sekarang'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ── Logout / Back to Login
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () async {
                      await context.read<AuthProvider>().logout();
                      if (context.mounted) {
                        Navigator.of(context).pushReplacementNamed('/login');
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Keluar / Kembali ke Login', style: TextStyle(color: AppColors.textSec)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// lib/presentation/admin/admin_approval_page.dart
// Halaman Quick Approval untuk memverifikasi akun Guru & Wali berstatus pending langsung dari HP

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/user_model.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminApprovalPage extends StatefulWidget {
  final VoidCallback? onBack;
  const AdminApprovalPage({super.key, this.onBack});

  @override
  State<AdminApprovalPage> createState() => _AdminApprovalPageState();
}

class _AdminApprovalPageState extends State<AdminApprovalPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().fetchPendingUsers();
    });
  }

  Future<void> _handleApprove(UserModel user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.emerald700, size: 24),
            SizedBox(width: 8),
            Text('Setujui Akun'),
          ],
        ),
        content: Text(
          'Konfirmasi persetujuan akun ${user.displayName} sebagai ${user.role.toUpperCase()}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emerald700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, Setujui'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final success = await context.read<PresensiProvider>().verifyUser(user.id, 'active');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Akun ${user.displayName} berhasil diaktifkan!'
                  : 'Gagal memverifikasi akun.',
            ),
            backgroundColor: success ? AppColors.emerald700 : AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleReject(UserModel user) async {
    final reasonController = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cancel, color: AppColors.error, size: 24),
            SizedBox(width: 8),
            Text('Tolak Akun'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tolak permohonan pendaftaran ${user.displayName}?'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                hintText: 'Alasan penolakan (opsional)',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.all(10),
              ),
              maxLines: 2,
            ),
          ],
        ),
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
            child: const Text('Tolak Akun'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final reason = reasonController.text.trim();
      final success = await context.read<PresensiProvider>().verifyUser(
            user.id,
            'rejected',
            catatan: reason.isNotEmpty ? reason : 'Verifikasi ditolak oleh Administrator',
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Pendaftaran akun ${user.displayName} ditolak.'
                  : 'Gagal memperbarui status.',
            ),
            backgroundColor: AppColors.textMain,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final pendingUsers = provider.pendingUsers;
    final isLoading = provider.isLoadingPendingUsers;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Quick Approval Akun',
        subtitle: 'Verifikasi Pendaftaran Pengguna Baru',
        showBackButton: true,
        onBack: widget.onBack ?? () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
            tooltip: 'Segarkan',
            onPressed: () => provider.fetchPendingUsers(),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : RefreshIndicator(
              onRefresh: () => provider.fetchPendingUsers(),
              color: AppColors.emerald700,
              child: pendingUsers.isEmpty
                  ? _buildEmptyState()
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        // ── Banner Info
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.emerald50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.emerald200),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.emerald700,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${pendingUsers.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Antrean Persetujuan Mandiri',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.emerald900,
                                      ),
                                    ),
                                    Text(
                                      'Setujui untuk mengizinkan akses ke sistem mobile.',
                                      style: TextStyle(fontSize: 11, color: AppColors.emerald800),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── User Cards
                        ...pendingUsers.map((user) => _buildUserCard(user)),
                      ],
                    ),
            ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.emerald50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 48,
                  color: AppColors.emerald700,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Tidak Ada Antrean Pending',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Seluruh akun Guru & Wali telah terverifikasi aktif.',
                style: TextStyle(fontSize: 12, color: AppColors.textSec),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUserCard(UserModel user) {
    final isGuru = user.role.toLowerCase() == 'guru';
    final badgeColor = isGuru ? AppColors.emerald700 : AppColors.gold600;
    final badgeBg = isGuru ? AppColors.emerald50 : AppColors.gold100;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: badgeBg,
                  child: Text(
                    user.initials,
                    style: TextStyle(
                      color: badgeColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${user.username} • ${user.email}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isGuru ? 'DEWAN ASATIDZ' : 'WALI SANTRI',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20, color: AppColors.border),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                if (user.identitasId != null && user.identitasId!.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.credit_card, size: 13, color: AppColors.emerald700),
                      const SizedBox(width: 4),
                      Text('ID: ${user.identitasId}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMain)),
                    ],
                  ),
                if (user.tanggalLahir != null && user.tanggalLahir!.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cake_outlined, size: 13, color: AppColors.gold700),
                      const SizedBox(width: 4),
                      Text('Lahir: ${user.tanggalLahir}', style: const TextStyle(fontSize: 11, color: AppColors.textSec)),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.phone_android, size: 13, color: AppColors.textSec),
                    const SizedBox(width: 4),
                    Text(user.phone ?? '-', style: const TextStyle(fontSize: 11, color: AppColors.textSec)),
                  ],
                ),
                if (user.nomorHpWali != null && user.nomorHpWali!.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.family_restroom, size: 13, color: Color(0xFF7C3AED)),
                      const SizedBox(width: 4),
                      Text('Wali: ${user.nomorHpWali}', style: const TextStyle(fontSize: 11, color: Color(0xFF7C3AED))),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.gold100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'STATUS: MENUNGGU PERSETUJUAN',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _handleReject(user),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: const Text(
                      'Tolak',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _handleApprove(user),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text(
                      'Setujui Akun',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

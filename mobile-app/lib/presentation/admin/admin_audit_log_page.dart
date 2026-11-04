// lib/presentation/admin/admin_audit_log_page.dart
// Halaman tampilan ringkas Audit Log aktivitas sistem untuk Admin Mobile

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/presensi_model.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminAuditLogPage extends StatefulWidget {
  final VoidCallback? onBack;
  const AdminAuditLogPage({super.key, this.onBack});

  @override
  State<AdminAuditLogPage> createState() => _AdminAuditLogPageState();
}

class _AdminAuditLogPageState extends State<AdminAuditLogPage> {
  String _selectedCategory = 'all'; // 'all', 'ai', 'user', 'broadcast', 'camera'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().fetchAuditLogs();
    });
  }

  List<AuditLogModel> _filterLogs(List<AuditLogModel> logs) {
    if (_selectedCategory == 'all') return logs;
    if (_selectedCategory == 'ai') {
      return logs.where((l) => l.action.toLowerCase().contains('ai')).toList();
    }
    if (_selectedCategory == 'user') {
      return logs.where((l) => l.action.toLowerCase().contains('user') || l.action.toLowerCase().contains('guru')).toList();
    }
    if (_selectedCategory == 'broadcast') {
      return logs.where((l) => l.action.toLowerCase().contains('broadcast')).toList();
    }
    if (_selectedCategory == 'camera') {
      return logs.where((l) => l.action.toLowerCase().contains('camera')).toList();
    }
    return logs;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final allLogs = provider.auditLogs;
    final isLoading = provider.isLoadingAuditLogs;
    final filteredLogs = _filterLogs(allLogs);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Audit Log Sistem',
        subtitle: 'Transparansi & Rekam Jejak Aktivitas',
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
            icon: const Icon(Icons.delete_sweep_outlined, color: Colors.white, size: 22),
            tooltip: 'Bersihkan Semua Log',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  title: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.red),
                      SizedBox(width: 8),
                      Text('Bersihkan Semua Log', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  content: const Text('Apakah Anda yakin ingin menghapus SEMUA rekaman audit log dari database? Tindakan ini tidak dapat dibatalkan.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal', style: TextStyle(color: AppColors.textSec))),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Bersihkan'),
                    ),
                  ],
                ),
              );

              if (confirm == true && context.mounted) {
                final ok = await context.read<PresensiProvider>().clearAllAuditLogs();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(ok ? 'Semua audit log berhasil dibersihkan.' : 'Gagal membersihkan log.'),
                      backgroundColor: ok ? AppColors.emerald700 : Colors.red,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
            tooltip: 'Segarkan',
            onPressed: () => provider.fetchAuditLogs(),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : RefreshIndicator(
              onRefresh: () => provider.fetchAuditLogs(),
              color: AppColors.emerald700,
              child: Column(
                children: [
                  // ── Filter Chips
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          _buildFilterChip('all', 'Semua Aktivitas'),
                          const SizedBox(width: 8),
                          _buildFilterChip('ai', 'Presensi AI CCTV'),
                          const SizedBox(width: 8),
                          _buildFilterChip('user', 'Verifikasi Akun'),
                          const SizedBox(width: 8),
                          _buildFilterChip('broadcast', 'Broadcast Pesan'),
                          const SizedBox(width: 8),
                          _buildFilterChip('camera', 'Probe Kamera'),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),

                  // ── Log List
                  Expanded(
                    child: filteredLogs.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredLogs.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (ctx, index) {
                              final log = filteredLogs[index];
                              return _buildLogCard(log);
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedCategory == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedCategory = key),
      selectedColor: AppColors.emerald700,
      backgroundColor: AppColors.bgApp,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? Colors.white : AppColors.textMain,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isSelected ? AppColors.emerald700 : AppColors.border),
      ),
      showCheckmark: false,
    );
  }

  Widget _buildLogCard(AuditLogModel log) {
    final action = log.action.toUpperCase();
    IconData icon = Icons.history;
    Color iconColor = AppColors.emerald700;
    Color iconBg = AppColors.emerald50;

    if (action.contains('AI')) {
      icon = Icons.face_retouching_natural;
      iconColor = AppColors.gold600;
      iconBg = AppColors.gold100;
    } else if (action.contains('USER') || action.contains('GURU')) {
      icon = Icons.verified_user_outlined;
      iconColor = AppColors.emerald700;
      iconBg = AppColors.emerald50;
    } else if (action.contains('BROADCAST')) {
      icon = Icons.campaign_outlined;
      iconColor = const Color(0xFF2563EB);
      iconBg = const Color(0xFFEFF6FF);
    } else if (action.contains('CAMERA')) {
      icon = Icons.videocam_outlined;
      iconColor = const Color(0xFF7C3AED);
      iconBg = const Color(0xFFF5F3FF);
    }

    return Dismissible(
      key: Key('audit_log_${log.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (dlgCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.delete_outline, color: Colors.red),
                SizedBox(width: 8),
                Text('Hapus Audit Log', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Text('Hapus rekaman audit log #${log.id} secara permanen dari database?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dlgCtx, false), child: const Text('Batal', style: TextStyle(color: AppColors.textSec))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(dlgCtx, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        await context.read<PresensiProvider>().deleteAuditLog(log.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Audit log berhasil dihapus dari database.'), backgroundColor: AppColors.emerald700, duration: Duration(seconds: 2)),
          );
        }
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(Icons.delete_forever, color: Colors.white, size: 24),
            SizedBox(width: 6),
            Text('Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(5),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.bgApp,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          log.action,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            log.createdAt,
                            style: const TextStyle(fontSize: 10, color: AppColors.textSec),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dlgCtx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  title: const Row(
                                    children: [
                                      Icon(Icons.delete_outline, color: Colors.red),
                                      SizedBox(width: 8),
                                      Text('Hapus Audit Log', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  content: Text('Hapus rekaman audit log #${log.id} dari database?'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(dlgCtx, false), child: const Text('Batal', style: TextStyle(color: AppColors.textSec))),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                                      onPressed: () => Navigator.pop(dlgCtx, true),
                                      child: const Text('Hapus'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true && mounted) {
                                final ok = await context.read<PresensiProvider>().deleteAuditLog(log.id);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(ok ? 'Audit log berhasil dihapus.' : 'Gagal menghapus log.'),
                                      backgroundColor: ok ? AppColors.emerald700 : Colors.red,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                              }
                            },
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: const Icon(Icons.delete_outline, color: Colors.red, size: 14),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    log.detail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMain,
                      height: 1.4,
                    ),
                  ),
                  if (log.ipAddress != null && log.ipAddress!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.language, size: 11, color: AppColors.textSec),
                        const SizedBox(width: 4),
                        Text(
                          'IP: ${log.ipAddress}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSec,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notes, size: 40, color: AppColors.textSec),
          SizedBox(height: 8),
          Text(
            'Tidak ada log aktivitas untuk kategori ini',
            style: TextStyle(fontSize: 12, color: AppColors.textSec),
          ),
        ],
      ),
    );
  }
}

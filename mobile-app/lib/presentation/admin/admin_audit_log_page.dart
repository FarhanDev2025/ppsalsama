// lib/presentation/admin/admin_audit_log_page.dart
// Halaman tampilan ringkas & detail Audit Log aktivitas sistem untuk Admin Mobile

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:marquee/marquee.dart';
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
      return logs
          .where((l) =>
              l.action.toLowerCase().contains('user') ||
              l.action.toLowerCase().contains('guru'))
          .toList();
    }
    if (_selectedCategory == 'broadcast') {
      return logs.where((l) => l.action.toLowerCase().contains('broadcast')).toList();
    }
    if (_selectedCategory == 'camera') {
      return logs.where((l) => l.action.toLowerCase().contains('camera')).toList();
    }
    return logs;
  }

  String _formatTimestamp(String raw) {
    if (raw.trim().isEmpty) return '-';
    try {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) {
        return DateFormat('yyyy-MM-dd HH:mm:ss').format(parsed.toLocal());
      }
    } catch (_) {}

    // Fallback: hapus karakter 'T' dan mikrodetik secara manual
    String cleaned = raw.replaceAll('T', ' ');
    final dotIndex = cleaned.indexOf('.');
    if (dotIndex != -1) {
      cleaned = cleaned.substring(0, dotIndex);
    }
    if (cleaned.contains('+')) {
      cleaned = cleaned.substring(0, cleaned.indexOf('+'));
    } else if (cleaned.endsWith('Z')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned.trim();
  }

  Map<String, dynamic> _getCategoryStyle(String actionRaw) {
    final action = actionRaw.toUpperCase();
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

    return {
      'icon': icon,
      'color': iconColor,
      'bg': iconBg,
    };
  }

  Future<bool> _confirmDeleteLog(AuditLogModel log) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('Hapus Audit Log',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text('Hapus rekaman audit log #${log.id} secara permanen dari database?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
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
            content: Text(ok
                ? 'Audit log #${log.id} berhasil dihapus.'
                : 'Gagal menghapus log.'),
            backgroundColor: ok ? AppColors.emerald700 : Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return ok;
    }
    return false;
  }

  void _showLogDetailBottomSheet(AuditLogModel log) {
    final style = _getCategoryStyle(log.action);
    final icon = style['icon'] as IconData;
    final iconColor = style['color'] as Color;
    final iconBg = style['bg'] as Color;
    final formattedTime = _formatTimestamp(log.createdAt);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bCtx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(bCtx).size.height * 0.85,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detail Rekaman Audit Log',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                        Text(
                          'ID Log: #${log.id}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSec,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textSec, size: 20),
                    onPressed: () => Navigator.pop(bCtx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tipe & User Row
                    Row(
                      children: [
                        Expanded(
                          child: _buildDetailInfoTile(
                            label: 'Tipe / Aksi',
                            value: log.action,
                            badgeColor: iconBg,
                            badgeTextColor: iconColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildDetailInfoTile(
                            label: 'Pengguna / Aktor',
                            value: log.userId != null
                                ? 'User ID: ${log.userId}'
                                : 'Sistem / Otomatis',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Waktu Lengkap
                    _buildDetailInfoTile(
                      label: 'Waktu Lengkap',
                      value: formattedTime,
                      secondaryValue: log.createdAt != formattedTime
                          ? 'Raw: ${log.createdAt}'
                          : null,
                      icon: Icons.access_time_rounded,
                    ),
                    const SizedBox(height: 14),

                    // Entity Info & IP jika ada
                    if ((log.entityType != null && log.entityType!.isNotEmpty) ||
                        (log.ipAddress != null && log.ipAddress!.isNotEmpty)) ...[
                      Row(
                        children: [
                          if (log.entityType != null && log.entityType!.isNotEmpty)
                            Expanded(
                              child: _buildDetailInfoTile(
                                label: 'Entitas Terkait',
                                value:
                                    '${log.entityType}${log.entityId != null ? ' (#${log.entityId})' : ''}',
                                icon: Icons.category_outlined,
                              ),
                            ),
                          if (log.entityType != null &&
                              log.entityType!.isNotEmpty &&
                              log.ipAddress != null &&
                              log.ipAddress!.isNotEmpty)
                            const SizedBox(width: 12),
                          if (log.ipAddress != null && log.ipAddress!.isNotEmpty)
                            Expanded(
                              child: _buildDetailInfoTile(
                                label: 'Alamat IP',
                                value: log.ipAddress!,
                                icon: Icons.language,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Pesan Deskripsi Lengkap
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Pesan Deskripsi Lengkap',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSec,
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: log.detail));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Deskripsi log disalin ke clipboard.'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(4),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            child: Row(
                              children: [
                                Icon(Icons.copy, size: 13, color: AppColors.emerald700),
                                SizedBox(width: 4),
                                Text(
                                  'Salin',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.emerald700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.bgApp,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: SelectableText(
                        log.detail.isEmpty
                            ? '(Tidak ada pesan rincian deskripsi)'
                            : log.detail,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMain,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            // Bottom Action buttons
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSec,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.pop(bCtx),
                      child: const Text('Tutup',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Hapus Log',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () async {
                        Navigator.pop(bCtx);
                        await _confirmDeleteLog(log);
                      },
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

  Widget _buildDetailInfoTile({
    required String label,
    required String value,
    String? secondaryValue,
    IconData? icon,
    Color? badgeColor,
    Color? badgeTextColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bgApp,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: AppColors.textSec),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSec,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (badgeColor != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: badgeTextColor ?? AppColors.textMain,
                ),
              ),
            )
          else
            Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textMain,
              ),
            ),
          if (secondaryValue != null) ...[
            const SizedBox(height: 2),
            Text(
              secondaryValue,
              style: const TextStyle(
                fontSize: 9,
                color: AppColors.textMuted,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ],
      ),
    );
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
        onBack: widget.onBack ??
            () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.of(context).pushReplacementNamed('/home');
              }
            },
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined,
                color: Colors.white, size: 22),
            tooltip: 'Bersihkan Semua Log',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  title: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.red),
                      SizedBox(width: 8),
                      Text('Bersihkan Semua Log',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  content: const Text(
                      'Apakah Anda yakin ingin menghapus SEMUA rekaman audit log dari database? Tindakan ini tidak dapat dibatalkan.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Batal',
                            style: TextStyle(color: AppColors.textSec))),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Bersihkan'),
                    ),
                  ],
                ),
              );

              if (confirm == true && context.mounted) {
                final ok = await context
                    .read<PresensiProvider>()
                    .clearAllAuditLogs();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(ok
                          ? 'Semua audit log berhasil dibersihkan.'
                          : 'Gagal membersihkan log.'),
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
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.emerald700))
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
                          _buildFilterChip('ai', 'Presensi Kamera AI'),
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
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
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
        side: BorderSide(
            color: isSelected ? AppColors.emerald700 : AppColors.border),
      ),
      showCheckmark: false,
    );
  }

  Widget _buildLogCard(AuditLogModel log) {
    final style = _getCategoryStyle(log.action);
    final icon = style['icon'] as IconData;
    final iconColor = style['color'] as Color;
    final iconBg = style['bg'] as Color;
    final formattedTime = _formatTimestamp(log.createdAt);

    return Dismissible(
      key: Key('audit_log_${log.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDeleteLog(log),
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
            Text('Hapus',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ],
        ),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => _showLogDetailBottomSheet(log),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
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
                      // Baris Atas: Badge Aksi + Timestamp + Tombol Hapus (Terproteksi dari Overflow)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.bgApp,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                log.action,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textMain,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              formattedTime,
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textSec,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () => _confirmDeleteLog(log),
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(4),
                                border:
                                    Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: const Icon(Icons.delete_outline,
                                  color: Colors.red, size: 14),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Deskripsi dengan efek Marquee jika teks panjang
                      IgnorePointer(
                        ignoring: true,
                        child: _MarqueeOrText(
                          text: log.detail,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMain,
                            height: 1.3,
                          ),
                        ),
                      ),
                      if (log.ipAddress != null &&
                          log.ipAddress!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.language,
                                size: 11, color: AppColors.textSec),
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

/// Widget pintar yang otomatis menampilkan teks bergerak (Marquee) jika
/// panjang teks melebihi lebar layar/kontainer kartu, atau teks biasa jika muat.
class _MarqueeOrText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _MarqueeOrText({
    required this.text,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Hitung lebar string jika dirender satu baris
        final span = TextSpan(text: text, style: style);
        final tp = TextPainter(
          text: span,
          maxLines: 1,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        )..layout(maxWidth: double.infinity);

        final isOverflowing = tp.width > constraints.maxWidth;

        if (isOverflowing && constraints.maxWidth > 0) {
          return SizedBox(
            height: 18,
            child: Marquee(
              text: text,
              style: style,
              scrollAxis: Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.center,
              blankSpace: 32.0,
              velocity: 32.0,
              pauseAfterRound: const Duration(seconds: 2),
              startPadding: 0.0,
              accelerationDuration: const Duration(milliseconds: 500),
              accelerationCurve: Curves.linear,
              decelerationDuration: const Duration(milliseconds: 500),
              decelerationCurve: Curves.easeOut,
            ),
          );
        }

        return Text(
          text,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

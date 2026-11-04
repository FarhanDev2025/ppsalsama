// lib/presentation/notifikasi/notifikasi_page.dart
// Halaman Lengkap Pusat Notifikasi & Pengumuman Pesantren (100% Selaras Web & HP)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/presensi_model.dart';
import '../widgets/admin/admin_broadcast_modal.dart';
import '../widgets/common/pesantren_app_bar.dart';

class NotifikasiPage extends StatefulWidget {
  final bool? canBroadcast;
  final bool? showBackButton;

  const NotifikasiPage({
    super.key,
    this.canBroadcast,
    this.showBackButton,
  });

  @override
  State<NotifikasiPage> createState() => _NotifikasiPageState();
}

class _NotifikasiPageState extends State<NotifikasiPage> {
  String _selectedFilter = 'semua'; // 'semua', 'belum_dibaca', 'broadcast', 'sistem'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _isOpeningModal = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().fetchNotifikasi();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openBroadcastModal() async {
    if (_isSubmitting || _isOpeningModal) return;
    setState(() {
      _isSubmitting = true;
      _isOpeningModal = true;
    });
    try {
      await AdminBroadcastModal.show(context);
      if (mounted) {
        await context.read<PresensiProvider>().fetchNotifikasi();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isOpeningModal = false;
        });
      }
    }
  }

  bool _isUserAdmin(BuildContext context) {
    if (widget.canBroadcast != null) return widget.canBroadcast!;
    final user = context.read<AuthProvider>().currentUser;
    final role = AppConstants.normalizeRole(user?.role);
    return role == AppConstants.roleAdmin;
  }

  List<NotifikasiModel> _filterList(List<NotifikasiModel> list) {
    return list.where((n) {
      if (_selectedFilter == 'belum_dibaca' && n.isRead) return false;
      if (_selectedFilter == 'broadcast') {
        final isBc = n.metadata?['broadcast'] == true ||
            n.tipe.toLowerCase() == 'pengumuman' ||
            n.judul.toLowerCase().contains('pengumuman') ||
            n.judul.toLowerCase().contains('broadcast');
        if (!isBc) return false;
      }
      if (_selectedFilter == 'sistem') {
        final isBc = n.metadata?['broadcast'] == true || n.tipe.toLowerCase() == 'pengumuman';
        if (isBc) return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchJudul = n.judul.toLowerCase().contains(q);
        final matchPesan = n.pesan.toLowerCase().contains(q);
        if (!matchJudul && !matchPesan) return false;
      }
      return true;
    }).toList();
  }

  void _showDetailNotifikasi(NotifikasiModel notif) {
    if (!notif.isRead) {
      context.read<PresensiProvider>().markAsRead(notif.id);
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.emerald50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.campaign, color: AppColors.emerald700, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notif.judul,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textMain),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        notif.createdAt.isNotEmpty
                            ? notif.createdAt.replaceAll('T', ' ').substring(0, 16)
                            : 'Baru saja',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                notif.pesan,
                style: const TextStyle(fontSize: 14, color: AppColors.textMain, height: 1.6),
              ),
            ),
            if (notif.metadata != null && notif.metadata!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  if (notif.metadata!['target_role'] != null)
                    Chip(
                      label: Text('Target: ${notif.metadata!['target_role']}'),
                      backgroundColor: AppColors.emerald50,
                      labelStyle: const TextStyle(fontSize: 11, color: AppColors.emerald800, fontWeight: FontWeight.bold),
                    ),
                  if (notif.metadata!['channel'] != null)
                    Chip(
                      label: Text('Kanal: ${notif.metadata!['channel']}'),
                      backgroundColor: const Color(0xFFFEF3C7),
                      labelStyle: const TextStyle(fontSize: 11, color: Color(0xFFB45309), fontWeight: FontWeight.bold),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final presensiProvider = context.watch<PresensiProvider>();
    final notifikasiList = presensiProvider.notifikasiList;
    final filteredList = _filterList(notifikasiList);
    final unreadCount = presensiProvider.unreadNotifCount;
    final isAdmin = _isUserAdmin(context);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Pusat Pengumuman & Notifikasi',
        subtitle: 'Informasi Terkini & Log Sistem',
        showBackButton: widget.showBackButton ?? Navigator.of(context).canPop(),
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          if (notifikasiList.isNotEmpty && unreadCount > 0)
            IconButton(
              icon: const Icon(Icons.done_all, color: Colors.white, size: 22),
              tooltip: 'Tandai Semua Dibaca',
              onPressed: () async {
                await presensiProvider.markAllAsRead();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Semua notifikasi ditandai telah dibaca.'),
                      backgroundColor: AppColors.emerald700,
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 22),
            tooltip: 'Segarkan Notifikasi',
            onPressed: () => presensiProvider.fetchNotifikasi(),
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              backgroundColor: (_isSubmitting || presensiProvider.isSendingBroadcast) ? Colors.grey.shade400 : AppColors.gold500,
              foregroundColor: AppColors.emerald950,
              elevation: (_isSubmitting || presensiProvider.isSendingBroadcast) ? 0 : 4,
              icon: (_isSubmitting || presensiProvider.isSendingBroadcast)
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.emerald950),
                    )
                  : const Icon(Icons.campaign, size: 22),
              label: Text(
                (_isSubmitting || presensiProvider.isSendingBroadcast) ? 'Mengirim...' : 'Kirim Broadcast',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              onPressed: (_isSubmitting || presensiProvider.isSendingBroadcast) ? null : _openBroadcastModal,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => presensiProvider.fetchNotifikasi(),
        color: AppColors.emerald700,
        child: Column(
          children: [
            // ── Admin Broadcast Action Banner (Khusus Role Admin) ──
            if (isAdmin)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064E3B), Color(0xFF022C22)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.campaign, color: AppColors.gold400, size: 24),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Broadcast Pengumuman', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                          Text('Kirim pesan massal ke wali, guru, atau santri', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: (_isSubmitting || presensiProvider.isSendingBroadcast) ? Colors.grey.shade400 : AppColors.gold500,
                        foregroundColor: AppColors.emerald950,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: (_isSubmitting || presensiProvider.isSendingBroadcast) ? null : _openBroadcastModal,
                      child: (_isSubmitting || presensiProvider.isSendingBroadcast)
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.emerald950),
                            )
                          : const Text('Tulis Pesan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                    ),
                  ],
                ),
              ),

            // ── Search & Filter Bar ──
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Cari judul atau isi pengumuman...',
                  hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textMuted),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
              ),
            ),

            // ── Filter Chips ──
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  _buildFilterChip('semua', 'Semua (${notifikasiList.length})'),
                  const SizedBox(width: 8),
                  _buildFilterChip('belum_dibaca', 'Belum Dibaca ($unreadCount)'),
                  const SizedBox(width: 8),
                  _buildFilterChip('broadcast', 'Pengumuman / Broadcast'),
                  const SizedBox(width: 8),
                  _buildFilterChip('sistem', 'Log Presensi & Sistem'),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // ── Notifications List ──
            Expanded(
              child: presensiProvider.isLoadingNotif && notifikasiList.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.emerald700),
                    )
                  : filteredList.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.notifications_off_outlined,
                                size: 54,
                                color: AppColors.textMuted.withOpacity(0.5),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'Tidak ada notifikasi yang cocok dengan "$_searchQuery"'
                                    : 'Belum ada pengumuman atau notifikasi baru',
                                style: const TextStyle(fontSize: 13, color: AppColors.textSec, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: () => presensiProvider.fetchNotifikasi(),
                                icon: const Icon(Icons.refresh, size: 16, color: AppColors.emerald700),
                                label: const Text('Segarkan Data', style: TextStyle(color: AppColors.emerald700, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 80),
                          itemCount: filteredList.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (ctx, idx) {
                            final notif = filteredList[idx];
                            final isBroadcast = notif.metadata?['broadcast'] == true ||
                                notif.tipe.toLowerCase() == 'pengumuman' ||
                                notif.judul.toLowerCase().contains('pengumuman');

                            return Dismissible(
                              key: Key('notif_${notif.id}_$idx'),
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
                                        Text('Hapus Pengumuman', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    content: Text('Hapus pengumuman "${notif.judul}" secara permanen dari database?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.of(dlgCtx).pop(false),
                                        child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () => Navigator.of(dlgCtx).pop(true),
                                        child: const Text('Hapus'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              onDismissed: (_) {
                                context.read<PresensiProvider>().deleteNotifikasi(notif.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Notifikasi berhasil dihapus dari database.'),
                                    backgroundColor: AppColors.emerald700,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade600,
                                  borderRadius: BorderRadius.circular(16),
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
                              child: InkWell(
                                onTap: () => _showDetailNotifikasi(notif),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: notif.isRead ? Colors.white : const Color(0xFFF0FDF4),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: notif.isRead ? const Color(0xFFE2E8F0) : const Color(0xFF86EFAC),
                                      width: notif.isRead ? 1 : 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.03),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Leading Icon
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: isBroadcast ? const Color(0xFFFEF3C7) : AppColors.emerald50,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isBroadcast ? const Color(0xFFFDE68A) : AppColors.emerald200,
                                          ),
                                        ),
                                        child: Icon(
                                          isBroadcast ? Icons.campaign : Icons.notifications_active_outlined,
                                          size: 20,
                                          color: isBroadcast ? const Color(0xFFB45309) : AppColors.emerald700,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // Content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    notif.judul,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight: notif.isRead ? FontWeight.w600 : FontWeight.w800,
                                                      color: AppColors.textMain,
                                                    ),
                                                  ),
                                                ),
                                                if (!notif.isRead)
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    margin: const EdgeInsets.only(left: 6),
                                                    decoration: const BoxDecoration(
                                                      color: Color(0xFF10B981),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                const SizedBox(width: 8),
                                                // Icon Tombol Hapus Merah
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
                                                            Text('Hapus Pengumuman', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                                          ],
                                                        ),
                                                        content: Text('Hapus pengumuman "${notif.judul}" dari database?'),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () => Navigator.of(dlgCtx).pop(false),
                                                            child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
                                                          ),
                                                          ElevatedButton(
                                                            style: ElevatedButton.styleFrom(
                                                              backgroundColor: Colors.red,
                                                              foregroundColor: Colors.white,
                                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                            ),
                                                            onPressed: () => Navigator.of(dlgCtx).pop(true),
                                                            child: const Text('Hapus'),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                    if (confirm == true && context.mounted) {
                                                      final ok = await context.read<PresensiProvider>().deleteNotifikasi(notif.id);
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(context).showSnackBar(
                                                          SnackBar(
                                                            content: Text(ok ? 'Pengumuman berhasil dihapus.' : 'Gagal menghapus pengumuman.'),
                                                            backgroundColor: ok ? AppColors.emerald700 : Colors.red,
                                                            duration: const Duration(seconds: 2),
                                                          ),
                                                        );
                                                      }
                                                    }
                                                  },
                                                  borderRadius: BorderRadius.circular(6),
                                                  child: Container(
                                                    padding: const EdgeInsets.all(4),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFFEF2F2),
                                                      borderRadius: BorderRadius.circular(6),
                                                      border: Border.all(color: const Color(0xFFFECACA)),
                                                    ),
                                                    child: const Icon(Icons.delete_outline, color: Colors.red, size: 16),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              notif.pesan,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSec,
                                                height: 1.4,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                if (isBroadcast)
                                                  Container(
                                                    margin: const EdgeInsets.only(right: 8),
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFEDE9FE),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: const Text(
                                                      'BROADCAST',
                                                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF7C3AED)),
                                                    ),
                                                  ),
                                                Icon(Icons.access_time, size: 12, color: AppColors.textMuted.withOpacity(0.8)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  notif.createdAt.isNotEmpty
                                                      ? notif.createdAt.replaceAll('T', ' ').substring(0, 16)
                                                      : 'Baru saja',
                                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                                ),
                                                const Spacer(),
                                                Text(
                                                  'Lihat Detail \u2192',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.emerald700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedFilter = key);
      },
      selectedColor: AppColors.emerald700,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? Colors.white : AppColors.textMain,
      ),
      backgroundColor: Colors.white,
      side: BorderSide(color: isSelected ? AppColors.emerald700 : AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

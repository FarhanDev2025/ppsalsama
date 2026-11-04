// lib/presentation/guru/guru_notifikasi_page.dart
// Pusat notifikasi dan alert khusus dewan asatidz

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/cards/notifikasi_card.dart';
import '../widgets/common/pesantren_app_bar.dart';

class GuruNotifikasiPage extends StatefulWidget {
  const GuruNotifikasiPage({super.key});

  @override
  State<GuruNotifikasiPage> createState() => _GuruNotifikasiPageState();
}

class _GuruNotifikasiPageState extends State<GuruNotifikasiPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().fetchNotifikasi();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final notifikasiList = provider.notifikasiList;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const PesantrenAppBar(
        title: 'Notifikasi Asatidz',
        subtitle: 'Pemberitahuan & Pengumuman',
        showBackButton: true,
      ),
      body: provider.isLoadingNotif
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : notifikasiList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_off_outlined, size: 48, color: AppColors.textMuted.withAlpha(128)),
                      const SizedBox(height: 12),
                      const Text('Belum ada notifikasi baru', style: TextStyle(fontSize: 13, color: AppColors.textSec)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => provider.fetchNotifikasi(),
                  color: AppColors.emerald700,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: notifikasiList.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = notifikasiList[index];
                      return NotifikasiCard(
                        notifikasi: item,
                        onTap: () {
                          if (!item.isRead) {
                            provider.markAsRead(item.id);
                          }
                        },
                      );
                    },
                  ),
                ),
    );
  }
}

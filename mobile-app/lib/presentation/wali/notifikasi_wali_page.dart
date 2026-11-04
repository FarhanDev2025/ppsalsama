// lib/presentation/wali/notifikasi_wali_page.dart
// Pusat notifikasi dan alert WhatsApp / Web kehadiran anak

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/cards/notifikasi_card.dart';

class NotifikasiWaliPage extends StatefulWidget {
  const NotifikasiWaliPage({super.key});

  @override
  State<NotifikasiWaliPage> createState() => _NotifikasiWaliPageState();
}

class _NotifikasiWaliPageState extends State<NotifikasiWaliPage> {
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
      body: provider.isLoadingNotif
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : notifikasiList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_off_outlined, size: 48, color: AppColors.textMuted.withAlpha(128)),
                      const SizedBox(height: 12),
                      const Text(
                        'Belum ada notifikasi masuk',
                        style: TextStyle(fontSize: 13, color: AppColors.textSec),
                      ),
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

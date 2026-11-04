// lib/presentation/widgets/santri/koreksi_presensi_modal.dart
// Modal koreksi dan input izin/sakit santri secara manual oleh dewan asatidz

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/presensi_model.dart';

class KoreksiPresensiModal extends StatefulWidget {
  final PresensiSantriModel santri;

  const KoreksiPresensiModal({super.key, required this.santri});

  static Future<bool?> show(BuildContext context, PresensiSantriModel santri) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => KoreksiPresensiModal(santri: santri),
    );
  }

  @override
  State<KoreksiPresensiModal> createState() => _KoreksiPresensiModalState();
}

class _KoreksiPresensiModalState extends State<KoreksiPresensiModal> {
  late String _selectedStatus;
  final _catatanController = TextEditingController();
  bool _isSaving = false;

  final List<Map<String, dynamic>> _statusOptions = [
    {'value': 'hadir', 'label': 'Hadir', 'icon': Icons.check_circle_outline, 'color': AppColors.emerald700},
    {'value': 'terlambat', 'label': 'Terlambat', 'icon': Icons.access_time, 'color': AppColors.gold700},
    {'value': 'izin', 'label': 'Izin', 'icon': Icons.info_outline, 'color': Color(0xFF1D4ED8)},
    {'value': 'sakit', 'label': 'Sakit', 'icon': Icons.healing_outlined, 'color': Color(0xFF6D28D9)},
    {'value': 'alpa', 'label': 'Alpa', 'icon': Icons.cancel_outlined, 'color': AppColors.error},
  ];

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.santri.status.toLowerCase();
    _catatanController.text = widget.santri.catatan ?? '';
  }

  @override
  void dispose() {
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() => _isSaving = true);
    final provider = context.read<PresensiProvider>();

    final success = await provider.updateSantriAttendance(
      santriId: widget.santri.santriId,
      status: _selectedStatus,
      catatan: _catatanController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Presensi ${widget.santri.namaSantri} berhasil diperbarui.'),
          backgroundColor: AppColors.emerald700,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memperbarui presensi. Silakan coba lagi.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Santri Profile Row
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.emerald50,
                  child: Text(
                    widget.santri.namaSantri.isNotEmpty ? widget.santri.namaSantri[0] : 'S',
                    style: const TextStyle(
                      color: AppColors.emerald700,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.santri.namaSantri,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textMain),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.santri.kelas ?? 'Kelas'} • NISN: ${widget.santri.nisn ?? '-'}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 16),

            const Text(
              'Ubah Status Kehadiran:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
            ),
            const SizedBox(height: 10),

            // Status Selector Grid / Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _statusOptions.map((opt) {
                final isSelected = _selectedStatus == opt['value'];
                final color = opt['color'] as Color;

                return ChoiceChip(
                  avatar: Icon(
                    opt['icon'] as IconData,
                    size: 16,
                    color: isSelected ? Colors.white : color,
                  ),
                  label: Text(opt['label'] as String),
                  selected: isSelected,
                  selectedColor: color,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textMain,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 12,
                  ),
                  backgroundColor: const Color(0xFFF8FAFC),
                  side: BorderSide(
                    color: isSelected ? color : AppColors.border,
                  ),
                  onSelected: (val) {
                    if (val) setState(() => _selectedStatus = opt['value'] as String);
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 16),

            const Text(
              'Catatan Alasan / Surat Izin:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
            ),
            const SizedBox(height: 8),

            TextField(
              controller: _catatanController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Contoh: Izin pulang karena ada acara keluarga / Sakit flu di UKS...',
                hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
              ),
            ),

            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _handleSave,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check),
                label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Koreksi Presensi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

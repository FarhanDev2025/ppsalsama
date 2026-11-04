// lib/presentation/widgets/admin/admin_broadcast_modal.dart
// Modal Form Kirim Broadcast Pengumuman Pesantren ke Wali Santri, Guru, atau Seluruh Pengguna

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';

class AdminBroadcastModal extends StatefulWidget {
  const AdminBroadcastModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AdminBroadcastModal(),
    );
  }

  @override
  State<AdminBroadcastModal> createState() => _AdminBroadcastModalState();
}

class _AdminBroadcastModalState extends State<AdminBroadcastModal> {
  final _formKey = GlobalKey<FormState>();
  final _judulController = TextEditingController();
  final _pesanController = TextEditingController();

  String _targetRole = 'all'; // 'all', 'wali', 'guru'
  String _tipe = 'pengumuman'; // 'pengumuman', 'penting', 'kegiatan'
  bool _isSubmitting = false;

  @override
  void dispose() {
    _judulController.dispose();
    _pesanController.dispose();
    super.dispose();
  }

  Future<void> _submitBroadcast() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    if (!_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = false);
      return;
    }

    try {
      final provider = context.read<PresensiProvider>();
      final success = await provider.sendBroadcast(
        judul: _judulController.text.trim(),
        pesan: _pesanController.text.trim(),
        targetRole: _targetRole,
        tipe: _tipe,
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  success ? Icons.check_circle : Icons.error_outline,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    success
                        ? 'Broadcast berhasil dikirim ke sasaran!'
                        : 'Gagal mengirim broadcast.',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: success ? AppColors.emerald700 : AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final providerSending = context.watch<PresensiProvider>().isSendingBroadcast;
    final isSending = _isSubmitting || providerSending;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Drag Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Header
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
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kirim Broadcast Pesantren',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                        Text(
                          'Kirim notifikasi serentak via HP Admin',
                          style: TextStyle(fontSize: 12, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textSec),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Target Audiens Selector
              const Text(
                'Target Penerima',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildAudienceChip('all', 'Semua Pengguna', Icons.groups),
                  _buildAudienceChip('wali', 'Wali Santri', Icons.family_restroom),
                  _buildAudienceChip('guru', 'Dewan Asatidz', Icons.school),
                  _buildAudienceChip('santri', 'Santri / Siswa', Icons.person),
                ],
              ),
              const SizedBox(height: 16),

              // ── Tipe Pengumuman
              const Text(
                'Kategori Pesan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildTypeOption('pengumuman', 'Pengumuman', AppColors.emerald700),
                  const SizedBox(width: 8),
                  _buildTypeOption('penting', 'Penting / Mendesak', AppColors.error),
                  const SizedBox(width: 8),
                  _buildTypeOption('kegiatan', 'Agenda / Kegiatan', AppColors.gold600),
                ],
              ),
              const SizedBox(height: 16),

              // ── Judul Pesan
              const Text(
                'Judul Pesan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _judulController,
                decoration: InputDecoration(
                  hintText: 'Contoh: Jadwal Libur Awal Ramadhan 1448 H',
                  prefixIcon: const Icon(Icons.title, size: 20, color: AppColors.emerald700),
                  filled: true,
                  fillColor: AppColors.bgApp,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.emerald700, width: 1.5),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Judul pesan tidak boleh kosong';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Isi Pesan
              const Text(
                'Isi Pesan Notifikasi',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _pesanController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Tuliskan rincian pengumuman yang akan diterima pada panel notifikasi pengguna...',
                  filled: true,
                  fillColor: AppColors.bgApp,
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.emerald700, width: 1.5),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 5) {
                    return 'Isi pesan minimal 5 karakter';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Pratinjau Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgApp,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: AppColors.gold600),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pesan ini akan langsung muncul pada aplikasi Mobile dan Web Dashboard untuk kelompok: ${_targetRole.toUpperCase()}.',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSending ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: isSending ? null : _submitBroadcast,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        isSending ? 'Mengirim...' : 'Kirim Sekarang',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudienceChip(String role, String label, IconData icon) {
    final isSelected = _targetRole == role;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _targetRole = role),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.emerald700 : AppColors.bgApp,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppColors.emerald700 : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.textSec,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : AppColors.textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeOption(String tipe, String label, Color color) {
    final isSelected = _tipe == tipe;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tipe = tipe),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withAlpha(25) : AppColors.bgApp,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : AppColors.border,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? color : AppColors.textSec,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

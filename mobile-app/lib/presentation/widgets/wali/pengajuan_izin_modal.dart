// lib/presentation/widgets/wali/pengajuan_izin_modal.dart
// Modal formulir pengajuan izin / sakit santri oleh wali santri dari aplikasi mobile

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/presensi_model.dart';

class PengajuanIzinModal extends StatefulWidget {
  final SantriChildModel anak;

  const PengajuanIzinModal({super.key, required this.anak});

  static Future<bool?> show(BuildContext context, SantriChildModel anak) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PengajuanIzinModal(anak: anak),
    );
  }

  @override
  State<PengajuanIzinModal> createState() => _PengajuanIzinModalState();
}

class _PengajuanIzinModalState extends State<PengajuanIzinModal> {
  final _alasanController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  String _selectedTipe = 'Sakit';
  DateTime _tanggalMulai = DateTime.now();
  DateTime _tanggalSelesai = DateTime.now();
  String? _fotoSuratPath;
  bool _isSubmitting = false;

  final List<String> _tipeOptions = [
    'Sakit',
    'Izin Keluarga Mendesak',
    'Dispensasi Pulang',
  ];

  @override
  void dispose() {
    _alasanController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isMulai) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isMulai ? _tanggalMulai : _tanggalSelesai,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (picked != null) {
      setState(() {
        if (isMulai) {
          _tanggalMulai = picked;
          if (_tanggalSelesai.isBefore(_tanggalMulai)) {
            _tanggalSelesai = _tanggalMulai;
          }
        } else {
          _tanggalSelesai = picked;
        }
      });
    }
  }

  Future<void> _pickSurat(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(source: source, imageQuality: 80);
      if (file != null) {
        setState(() => _fotoSuratPath = file.path);
      }
    } catch (_) {}
  }

  Future<void> _handleSubmit() async {
    if (_alasanController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Alasan izin / sakit wajib diisi.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final provider = context.read<PresensiProvider>();

    final dateFormat = DateFormat('yyyy-MM-dd');
    final success = await provider.submitPengajuanIzin(
      santriId: widget.anak.id,
      tipe: _selectedTipe,
      tanggalMulai: dateFormat.format(_tanggalMulai),
      tanggalSelesai: dateFormat.format(_tanggalSelesai),
      alasan: _alasanController.text.trim(),
      fotoSuratPath: _fotoSuratPath,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Permohonan izin ananda ${widget.anak.namaLengkap} telah terkirim ke Pengurus Pondok.'),
          backgroundColor: AppColors.emerald700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');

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
      child: SingleChildScrollView(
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

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.gold50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold300),
                  ),
                  child: const Icon(Icons.edit_calendar_outlined, color: AppColors.gold700, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Form Pengajuan Izin / Sakit',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textMain),
                      ),
                      Text(
                        'Ananda: ${widget.anak.namaLengkap} (${widget.anak.kelasNama ?? "Kelas"})',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Tipe Izin
            const Text(
              'Jenis Keterangan:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _tipeOptions.map((t) {
                final isSelected = _selectedTipe == t;
                return ChoiceChip(
                  label: Text(t),
                  selected: isSelected,
                  selectedColor: AppColors.emerald700,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textSec,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 12,
                  ),
                  backgroundColor: const Color(0xFFF1F5F9),
                  onSelected: (val) {
                    if (val) setState(() => _selectedTipe = t);
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 16),

            // Tanggal Rentang
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Mulai Tanggal:', style: TextStyle(fontSize: 12, color: AppColors.textSec)),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _pickDate(true),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(10),
                            color: const Color(0xFFF8FAFC),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 14, color: AppColors.emerald700),
                              const SizedBox(width: 8),
                              Text(dateFormat.format(_tanggalMulai), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Sampai Tanggal:', style: TextStyle(fontSize: 12, color: AppColors.textSec)),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _pickDate(false),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(10),
                            color: const Color(0xFFF8FAFC),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 14, color: AppColors.emerald700),
                              const SizedBox(width: 8),
                              Text(dateFormat.format(_tanggalSelesai), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Alasan / Keterangan
            const Text(
              'Alasan / Keterangan Lengkap:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _alasanController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Contoh: Mengalami demam dan disarankan istirahat oleh dokter...',
                hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
              ),
            ),

            const SizedBox(height: 16),

            // Lampiran Surat / Bukti Dokter
            const Text(
              'Foto Surat Keterangan Dokter (Opsional):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
            ),
            const SizedBox(height: 6),

            if (_fotoSuratPath != null && File(_fotoSuratPath!).existsSync())
              Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(_fotoSuratPath!), fit: BoxFit.cover),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.black54,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.close, size: 16, color: Colors.white),
                            onPressed: () => setState(() => _fotoSuratPath = null),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickSurat(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt, size: 16, color: AppColors.emerald700),
                      label: const Text('Foto Surat', style: TextStyle(color: AppColors.emerald700, fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickSurat(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library, size: 16, color: AppColors.emerald700),
                      label: const Text('Dari Galeri', style: TextStyle(color: AppColors.emerald700, fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 22),

            // Tombol Kirim
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(_isSubmitting ? 'Mengirimkan...' : 'Kirim Pengajuan Izin'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

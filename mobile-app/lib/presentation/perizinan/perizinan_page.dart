// lib/presentation/perizinan/perizinan_page.dart
// Halaman Manajemen Perizinan & Surat Izin Keluar/Sakit di Mobile dengan Workflow Approval

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class PerizinanPage extends StatefulWidget {
  final bool initialShowForm;
  final bool? showBackButton;
  final VoidCallback? onBack;

  const PerizinanPage({
    super.key,
    this.initialShowForm = false,
    this.showBackButton,
    this.onBack,
  });

  @override
  State<PerizinanPage> createState() => _PerizinanPageState();
}

class _PerizinanPageState extends State<PerizinanPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _perizinanList = [];
  bool _isLoading = true;
  String? _error;

  // Form controllers
  String _selectedTipe = 'izin_keluar';
  DateTime _tanggalMulai = DateTime.now();
  DateTime _tanggalSelesai = DateTime.now().add(const Duration(days: 1));
  final _alasanController = TextEditingController();
  String? _fotoSuratBase64;
  bool _isSubmitting = false;

  Widget _buildImageFromSource(String src) {
    if (src.startsWith('data:image')) {
      final base64Str = src.split(',').last;
      final bytes = base64Decode(base64Str);
      return Image.memory(bytes, fit: BoxFit.contain);
    } else if (src.startsWith('http')) {
      return Image.network(src, fit: BoxFit.contain);
    } else {
      try {
        final bytes = base64Decode(src);
        return Image.memory(bytes, fit: BoxFit.contain);
      } catch (_) {
        return const Center(child: Text('Format gambar tidak didukung'));
      }
    }
  }

  void _showBuktiDialog(String fotoSurat, String pemohon) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.emerald700,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Bukti Lampiran: $pemohon',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 400),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _buildImageFromSource(fotoSurat),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBuktiFoto() async {
    final picker = ImagePicker();
    final picked = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.emerald700),
              title: const Text('Ambil Foto Kamera'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.emerald700),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (picked == null) return;
    try {
      final file = await picker.pickImage(source: picked, maxWidth: 1000, maxHeight: 1000, imageQuality: 80);
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() {
          _fotoSuratBase64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: widget.initialShowForm ? 1 : 0);
    _fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _alasanController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await DioClient().get('/perizinan/');
      if (mounted) {
        setState(() {
          final raw = res.data is Map
              ? (res.data['data'] ?? res.data['items'] ?? [])
              : (res.data is List ? res.data : []);
          _perizinanList = raw is List ? raw : [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat perizinan: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _submitIzin() async {
    final auth = context.read<AuthProvider>();
    final role = AppConstants.normalizeRole(auth.currentUser?.role);
    final isGuru = role == AppConstants.roleGuru;

    if (_alasanController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alasan dan keterangan izin wajib diisi!'), backgroundColor: AppColors.error),
      );
      return;
    }

    // Validasi Wajib Foto Tanda Bukti Khusus Guru
    if (isGuru && (_fotoSuratBase64 == null || _fotoSuratBase64!.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dewan Guru WAJIB mengunggah foto tanda bukti (surat dokter/dinas/tugas)!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final payload = {
        'tipe': _selectedTipe,
        'tanggal_mulai': _tanggalMulai.toIso8601String().substring(0, 10),
        'tanggal_selesai': _tanggalSelesai.toIso8601String().substring(0, 10),
        'alasan': _alasanController.text.trim(),
        'foto_surat': _fotoSuratBase64,
      };

      await DioClient().post('/perizinan/', data: payload);
      if (mounted) {
        _alasanController.clear();
        setState(() => _fotoSuratBase64 = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Surat perizinan berhasil dikirim untuk diverifikasi'),
            backgroundColor: AppColors.emerald700,
          ),
        );
        _tabController.animateTo(0);
        _fetchData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim izin: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleApproval(dynamic p, String status) async {
    final int id = p['id'] as int;
    final catatanCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          status == 'disetujui' ? 'Setujui Perizinan' : 'Tolak Perizinan',
          style: TextStyle(color: status == 'disetujui' ? AppColors.emerald700 : AppColors.error),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Apakah Anda yakin ingin memverifikasi izin ini sebagai "${status.toUpperCase()}"?'),
              if (p['foto_surat'] != null && p['foto_surat'].toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Lampiran Bukti Surat Santri:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald700),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 140),
                    child: _buildImageFromSource(p['foto_surat'].toString()),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: catatanCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Petugas (Opsional)',
                  hintText: 'Misal: Disetujui dengan surat dokter.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: status == 'disetujui' ? AppColors.emerald700 : AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DioClient().patch(
        '/perizinan/$id/approve',
        data: {
          'status': status,
          'catatan_petugas': catatanCtrl.text.trim().isEmpty ? null : catatanCtrl.text.trim(),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Perizinan berhasil di-$status'),
            backgroundColor: AppColors.emerald700,
          ),
        );
        _fetchData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memproses perizinan: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Widget _buildDaftarPerizinan(bool canApprove, bool isAdmin) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.emerald700));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _fetchData,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }
    if (_perizinanList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.mark_email_read_outlined, size: 54, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(
              isAdmin
                  ? 'Belum ada antrean perizinan santri untuk diverifikasi.'
                  : 'Belum ada data perizinan tercatat.',
              style: const TextStyle(color: AppColors.textSec),
            ),
            if (!isAdmin) ...[
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => _tabController.animateTo(1),
                child: const Text('Buat Pengajuan Baru'),
              ),
            ],
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _perizinanList.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final p = _perizinanList[i];
        final status = (p['status'] ?? 'pending').toString().toLowerCase();

        Color statusColor = const Color(0xFFF59E0B);
        String statusLabel = 'MENUNGGU VERIFIKASI';
        if (status == 'disetujui') {
          statusColor = AppColors.emerald700;
          statusLabel = 'DISETUJUI';
        } else if (status == 'ditolak') {
          statusColor = AppColors.error;
          statusLabel = 'DITOLAK';
        }

        final pemohon = p['santri_nama'] ?? p['guru_nama'] ?? 'Pemohon';

        return Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.emerald200),
                      ),
                      child: Text(
                        (p['tipe'] ?? 'izin').toString().replaceAll('_', ' ').toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.emerald700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  pemohon,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Mulai: ${p['tanggal_mulai']} s/d ${p['tanggal_selesai']}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                ),
                const SizedBox(height: 8),
                Text(
                  'Alasan: ${p['alasan']}',
                  style: const TextStyle(fontSize: 13),
                ),
                if (p['catatan_petugas'] != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Catatan Petugas: ${p['catatan_petugas']}',
                    style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: AppColors.textSec),
                  ),
                ],
                if (p['foto_surat'] != null && p['foto_surat'].toString().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _showBuktiDialog(p['foto_surat'].toString(), pemohon),
                    icon: const Icon(Icons.attachment, size: 16, color: AppColors.emerald700),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.emerald700,
                      side: const BorderSide(color: AppColors.emerald200),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                    label: const Text('Lihat Bukti Lampiran Surat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ],
                if (canApprove && (status == 'pending' || status == 'menunggu')) ...[
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _handleApproval(p, 'ditolak'),
                        icon: const Icon(Icons.close, size: 16, color: AppColors.error),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                        ),
                        label: const Text('Tolak'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _handleApproval(p, 'disetujui'),
                        icon: const Icon(Icons.check, size: 16),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                        ),
                        label: const Text('Setujui'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFormPengajuan(String role) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Formulir Pengajuan Surat Izin',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Silakan isi alasan dan rentang tanggal dengan benar.',
                style: TextStyle(fontSize: 12, color: AppColors.textSec),
              ),
              const Divider(height: 24),

              // Tipe Izin
              DropdownButtonFormField<String>(
                value: _selectedTipe,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Jenis Perizinan'),
                items: role == AppConstants.roleGuru
                    ? const [
                        DropdownMenuItem(value: 'izin_mengajar', child: Text('Izin Mengajar / Dinas Luar', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'sakit', child: Text('Izin Sakit / Istirahat Medis', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'dispensasi', child: Text('Dispensasi / Urusan Mendesak', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'izin_keluar', child: Text('Izin Keluar Lingkungan Pondok', overflow: TextOverflow.ellipsis)),
                      ]
                    : const [
                        DropdownMenuItem(value: 'izin_keluar', child: Text('Izin Keluar Pondok', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'sakit', child: Text('Izin Sakit / Istirahat', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'dispensasi', child: Text('Dispensasi Khusus', overflow: TextOverflow.ellipsis)),
                      ],
                onChanged: (val) => setState(() => _selectedTipe = val ?? 'izin_keluar'),
              ),
              const SizedBox(height: 16),

              // Tanggal Mulai
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: const Icon(Icons.calendar_today, color: AppColors.emerald700),
                title: const Text('Tanggal Mulai', style: TextStyle(fontSize: 12, color: AppColors.textSec)),
                subtitle: Text(
                  _tanggalMulai.toIso8601String().substring(0, 10),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _tanggalMulai,
                    firstDate: DateTime.now().subtract(const Duration(days: 7)),
                    lastDate: DateTime.now().add(const Duration(days: 90)),
                  );
                  if (picked != null) setState(() => _tanggalMulai = picked);
                },
              ),
              const SizedBox(height: 12),

              // Tanggal Selesai
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: const Icon(Icons.event, color: AppColors.emerald700),
                title: const Text('Tanggal Selesai', style: TextStyle(fontSize: 12, color: AppColors.textSec)),
                subtitle: Text(
                  _tanggalSelesai.toIso8601String().substring(0, 10),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _tanggalSelesai,
                    firstDate: _tanggalMulai,
                    lastDate: DateTime.now().add(const Duration(days: 90)),
                  );
                  if (picked != null) setState(() => _tanggalSelesai = picked);
                },
              ),
              const SizedBox(height: 16),

              // Alasan
              TextField(
                controller: _alasanController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Alasan Lengkap Perizinan*',
                  hintText: 'Tuliskan keterangan detail keperluan izin...',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),

              // Lampiran Bukti Surat / Foto Dokter
              Text(
                role == AppConstants.roleGuru
                    ? 'Foto Tanda Bukti Resmi (WAJIB UNTUK GURU)*'
                    : 'Lampiran Bukti Surat / Foto Dokter (Opsional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: role == AppConstants.roleGuru ? AppColors.error : AppColors.textMain,
                ),
              ),
              if (role == AppConstants.roleGuru && _fotoSuratBase64 == null) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.error),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Wajib melampirkan foto bukti fisik untuk persetujuan pimpinan.',
                          style: TextStyle(fontSize: 11, color: AppColors.error, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              if (_fotoSuratBase64 == null)
                OutlinedButton.icon(
                  onPressed: _pickBuktiFoto,
                  icon: const Icon(Icons.camera_alt, color: AppColors.emerald700),
                  label: const Text('Unggah Foto Bukti Surat / Dokter'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.emerald700,
                    side: const BorderSide(color: AppColors.emerald700),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.emerald50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.emerald200),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SizedBox(
                          width: 50,
                          height: 50,
                          child: _buildImageFromSource(_fotoSuratBase64!),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Foto bukti terlampir',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.emerald800),
                            ),
                            Text(
                              'Siap dikirim untuk verifikasi',
                              style: TextStyle(fontSize: 11, color: AppColors.textSec),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                        onPressed: () => setState(() => _fotoSuratBase64 = null),
                        tooltip: 'Hapus Bukti',
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitIzin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Kirim Pengajuan Izin', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final role = AppConstants.normalizeRole(user?.role);
    final isAdmin = role == AppConstants.roleAdmin;
    final canApprove = isAdmin || role == AppConstants.roleGuru;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      floatingActionButton: null,
      appBar: AppBar(
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: BackButton(
          color: Colors.white,
          onPressed: () {
            if (widget.onBack != null) {
              widget.onBack!();
            } else if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Navigator.of(context).pushReplacementNamed('/home');
            }
          },
        ),
        title: Column(
          children: [
            Text(
              isAdmin ? 'Verifikasi Perizinan' : 'Perizinan & Surat Izin',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
            ),
            const SizedBox(height: 2),
            Text(
              isAdmin ? 'Daftar Antrean & Otorisasi Izin Santri' : 'Pengajuan & Verifikasi Surat Izin',
              style: const TextStyle(fontSize: 11, color: AppColors.gold300),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Segarkan Data',
            onPressed: _fetchData,
          ),
        ],
        bottom: isAdmin
            ? null
            : TabBar(
                controller: _tabController,
                indicatorColor: AppColors.gold400,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: const [
                  Tab(icon: Icon(Icons.list_alt), text: 'Daftar Perizinan'),
                  Tab(icon: Icon(Icons.post_add), text: 'Ajukan Surat Izin'),
                ],
              ),
      ),
      body: isAdmin
          ? _buildDaftarPerizinan(canApprove, isAdmin)
          : TabBarView(
              controller: _tabController,
              children: [
                _buildDaftarPerizinan(canApprove, isAdmin),
                _buildFormPengajuan(role),
              ],
            ),
    );
  }
}

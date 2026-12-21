// lib/presentation/guru/presensi_guru_page.dart
// Presensi GPS Geofencing real-time, validasi selfie kamera, & riwayat kehadiran dewan asatidz

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/loading_overlay.dart';
import '../widgets/common/status_badge.dart';

class PresensiGuruPage extends StatefulWidget {
  final VoidCallback? onBack;
  const PresensiGuruPage({super.key, this.onBack});

  @override
  State<PresensiGuruPage> createState() => _PresensiGuruPageState();
}

class _PresensiGuruPageState extends State<PresensiGuruPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _catatanController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  String? _fotoPath;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthProvider>().currentUser;
      final guruId = user?.guruId ?? user?.id ?? 'guru-demo';
      final provider = context.read<PresensiProvider>();
      provider.checkCurrentLocation();
      provider.checkTodayGuruStatus(guruId);
      provider.fetchRiwayatGuru(guruId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _takeSelfie() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 80,
      );
      if (photo != null) {
        setState(() => _fotoPath = photo.path);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka kamera: ${e.toString()}'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _submitPresensi() async {
    final presensiProvider = context.read<PresensiProvider>();
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.currentUser;

    if (!presensiProvider.isWithinRadius) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Lokasi Anda berada di luar radius pesantren (${presensiProvider.distanceToPesantren.toStringAsFixed(1)} m). Presensi ditolak.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final guruId = user?.guruId ?? user?.id ?? 'guru-demo';
      await presensiProvider.submitPresensiGuru(
        guruId: guruId,
        fotoPath: _fotoPath,
        catatan: _catatanController.text.trim(),
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.emerald700, size: 28),
              SizedBox(width: 8),
              Text('Presensi Berhasil'),
            ],
          ),
          content: const Text(
            'Presensi kehadiran dewan asatidz telah tercatat dengan verifikasi GPS Geofencing valid.',
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald700,
                foregroundColor: Colors.white,
              ),
              child: const Text('Alhamdulillah'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim presensi: ${e.toString()}'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final presensiProvider = context.watch<PresensiProvider>();
    final isWithinRadius = presensiProvider.isWithinRadius;
    final distance = presensiProvider.distanceToPesantren;
    final todayAttendance = presensiProvider.guruTodayAttendance;
    final riwayatList = presensiProvider.riwayatPresensiGuru;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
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
        title: const Text(
          'Presensi Mandiri Guru',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.gold400,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(icon: Icon(Icons.touch_app_outlined, size: 18), text: 'Presensi Hari Ini'),
            Tab(icon: Icon(Icons.history_outlined, size: 18), text: 'Riwayat Kehadiran'),
          ],
        ),
      ),
      body: LoadingOverlay(
        isLoading: _isSubmitting,
        message: 'Mengirimkan presensi & foto...',
        child: TabBarView(
          controller: _tabController,
          children: [
            // ══════════════════════════════════════════════
            // TAB 1: PRESENSI HARI INI (Centered Floating Card Style)
            // ══════════════════════════════════════════════
            SafeArea(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Already Checked In Banner (if any)
                        if (todayAttendance != null) ...[
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: AppColors.gradientPrimary,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x20000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.verified, color: AppColors.gold400, size: 20),
                                        SizedBox(width: 8),
                                        Text(
                                          'Presensi Masuk Tercatat',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                    StatusBadge(status: todayAttendance.status),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Jam Masuk: ${todayAttendance.jamMasuk} WIB',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Lokasi: Geofence Valid (${todayAttendance.jarakMeter?.toStringAsFixed(1) ?? "38"} m)',
                                  style: TextStyle(color: Colors.white.withAlpha(204), fontSize: 12),
                                ),
                                if (todayAttendance.catatan != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Catatan: ${todayAttendance.catatan}',
                                    style: const TextStyle(color: AppColors.gold300, fontSize: 11),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],

                        // ── Card Presensi Melayang di Tengah Layar (Floating Card Style) ──
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0F000000),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // ── Header Status Lokasi Geofence
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: isWithinRadius ? AppColors.emerald50 : AppColors.gold50,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isWithinRadius ? Icons.location_on : Icons.location_off,
                                      color: isWithinRadius ? AppColors.emerald700 : AppColors.gold700,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isWithinRadius
                                              ? 'Di Dalam Radius Pesantren'
                                              : 'Di Luar Radius Pesantren',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: isWithinRadius ? AppColors.emerald800 : AppColors.gold800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Jarak: ${distance.toStringAsFixed(1)} m • Batas: ${AppConstants.geofenceRadiusDefault.toInt()} m',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: presensiProvider.isCheckingGps
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.emerald700),
                                          )
                                        : const Icon(Icons.refresh, color: AppColors.emerald700),
                                    onPressed: () => presensiProvider.checkCurrentLocation(),
                                    tooltip: 'Perbarui Lokasi GPS',
                                  ),
                                ],
                              ),

                              const SizedBox(height: 18),

                              // ── Selfie Photo Box
                              const Text(
                                'Foto Selfie Kehadiran',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMain),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                height: 180,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                                ),
                                child: _fotoPath != null && File(_fotoPath!).existsSync()
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(18),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Image.file(File(_fotoPath!), fit: BoxFit.cover),
                                            Positioned(
                                              bottom: 12,
                                              right: 12,
                                              child: ElevatedButton.icon(
                                                onPressed: _takeSelfie,
                                                icon: const Icon(Icons.camera_alt, size: 14),
                                                label: const Text('Foto Ulang'),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: Colors.black87,
                                                  foregroundColor: Colors.white,
                                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : InkWell(
                                        onTap: _takeSelfie,
                                        borderRadius: BorderRadius.circular(18),
                                        child: Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(12),
                                                decoration: BoxDecoration(
                                                  color: AppColors.emerald50,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: AppColors.emerald200),
                                                ),
                                                child: const Icon(
                                                  Icons.camera_front_outlined,
                                                  size: 32,
                                                  color: AppColors.emerald700,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              const Text(
                                                'Ambil Foto Selfie',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.textMain,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              const Text(
                                                'Verifikasi kehadiran di lingkungan pesantren',
                                                style: TextStyle(fontSize: 11, color: AppColors.textSec),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),

                              const SizedBox(height: 16),

                              // ── Catatan Tambahan (Opsional)
                              const Text(
                                'Catatan Kehadiran (Opsional)',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMain),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _catatanController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  hintText: 'Contoh: Hadir halaqah pagi tepat waktu...',
                                  hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: AppColors.emerald700, width: 1.5),
                                  ),
                                  fillColor: const Color(0xFFF8FAFC),
                                  filled: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                ),
                              ),

                              const SizedBox(height: 20),

                              // ── Tombol Kirim Presensi Sekarang (Melayang di Bawah Card)
                              SizedBox(
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: _submitPresensi,
                                  icon: const Icon(Icons.check_circle_outline, size: 20),
                                  label: Text(
                                    todayAttendance != null ? 'Kirim Pembaruan Presensi' : 'Kirim Presensi Sekarang',
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isWithinRadius ? AppColors.emerald700 : const Color(0xFF94A3B8),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    elevation: isWithinRadius ? 2 : 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ══════════════════════════════════════════════
            // TAB 2: RIWAYAT KEHADIRAN GURU
            // ══════════════════════════════════════════════
            SafeArea(
              child: riwayatList.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.history_outlined, size: 56, color: AppColors.textMuted),
                          SizedBox(height: 12),
                          Text(
                            'Belum ada riwayat presensi mandiri',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textSec),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: riwayatList.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = riwayatList[index];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.emerald50,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.event_available, color: AppColors.emerald700, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.tanggal,
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Jam Masuk: ${item.jamMasuk} WIB • Radius: ${item.jarakMeter?.toStringAsFixed(0) ?? "40"}m',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                                    ),
                                    if (item.catatan != null) ...[
                                      const SizedBox(height: 4),
                                      Text(item.catatan!, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                    ],
                                  ],
                                ),
                              ),
                              StatusBadge(status: item.status),
                            ],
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
}

typedef PresensiMandiriPage = PresensiGuruPage;

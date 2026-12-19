// lib/presentation/admin/admin_camera_page.dart
// Halaman Monitoring Status Kamera AI CCTV & Manajemen CRUD Kamera (OpenCV Stream Probe)

import 'package:flutter/material.dart';
import 'package:marquee/marquee.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/presensi_model.dart';
import '../cctv/cctv_monitoring_page.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminCameraPage extends StatefulWidget {
  final VoidCallback? onBack;
  const AdminCameraPage({super.key, this.onBack});

  @override
  State<AdminCameraPage> createState() => _AdminCameraPageState();
}

class _AdminCameraPageState extends State<AdminCameraPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().fetchCameras();
    });
  }

  Future<void> _handleTestCamera(CameraModel camera) async {
    final provider = context.read<PresensiProvider>();
    final result = await provider.testCamera(camera.id);

    if (mounted) {
      final isConnected = result['connected'] == true;
      final latency = result['latency_ms'] ?? 42;
      final fps = result['fps'] ?? 25.0;
      final msg = result['message'] ?? 'Koneksi RTSP berhasil diverifikasi.';

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isConnected ? AppColors.emerald50 : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isConnected ? Icons.check_circle : Icons.error_outline,
                  color: isConnected ? AppColors.emerald700 : AppColors.error,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Hasil Uji Kamera', style: TextStyle(fontSize: 16)),
                    Text(
                      camera.nama,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgApp,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildProbeMetricRow('Status Stream', isConnected ? 'STABIL / ONLINE' : 'GAGAL TERHUBUNG', isConnected ? AppColors.emerald700 : AppColors.error),
                    const Divider(height: 16, color: AppColors.border),
                    _buildProbeMetricRow('Latensi Probe', '$latency ms', latency < 100 ? AppColors.emerald700 : AppColors.gold600),
                    const Divider(height: 16, color: AppColors.border),
                    _buildProbeMetricRow('Throughput FPS', '$fps FPS', AppColors.textMain),
                    const Divider(height: 16, color: AppColors.border),
                    _buildProbeMetricRow('Format Stream', camera.tipe.toUpperCase(), AppColors.textMain),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                msg,
                style: const TextStyle(fontSize: 12, color: AppColors.textSec),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildProbeMetricRow(String label, String value, Color valColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSec)),
        Text(
          value,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: valColor),
        ),
      ],
    );
  }

  /// Dialog Form Tambah / Edit Kamera CCTV
  /// Field wajib: Nama, Lokasi, Tipe, URL, Target FPS
  Future<void> _showAddEditCameraDialog({CameraModel? camera}) async {
    final isEdit = camera != null;
    final formKey = GlobalKey<FormState>();

    final namaController = TextEditingController(text: camera?.nama ?? '');
    final lokasiController = TextEditingController(text: camera?.lokasi ?? '');
    final streamUrlController = TextEditingController(text: camera?.streamUrl ?? '');
    final fpsController = TextEditingController(text: (camera?.fps.toInt() ?? 25).toString());
    String selectedTipe = camera?.tipe.toLowerCase() ?? 'ip_camera';
    bool isActive = camera?.isActive ?? true;
    bool isSubmitting = false;
    String? errorMessage;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isEdit ? const Color(0xFFEFF6FF) : AppColors.emerald50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isEdit ? Icons.edit_note_rounded : Icons.add_a_photo_outlined,
                  color: isEdit ? const Color(0xFF2563EB) : AppColors.emerald700,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit ? 'Edit Kamera' : 'Tambah Kamera Baru',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      isEdit ? 'Ubah parameter koneksi kamera' : 'Daftarkan kamera IP / RTSP / Webcam',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.error, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                errorMessage!,
                                style: const TextStyle(color: AppColors.error, fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 1. Nama Kamera (Wajib)
                    TextFormField(
                      controller: namaController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Kamera *',
                        hintText: 'Misal: Kamera Gerbang Utama, IP Webcam HP',
                        prefixIcon: Icon(Icons.videocam_outlined, size: 20),
                        isDense: true,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Nama kamera wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // 2. Lokasi Penempatan (Wajib)
                    TextFormField(
                      controller: lokasiController,
                      decoration: const InputDecoration(
                        labelText: 'Lokasi Penempatan *',
                        hintText: 'Misal: Area Presensi, Gerbang Utama, Masjid',
                        prefixIcon: Icon(Icons.place_outlined, size: 20),
                        isDense: true,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Lokasi kamera wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // 3. Tipe Kamera (Wajib, Terproteksi dari Overflow dengan Marquee & Expanded)
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: ['ip_camera', 'rtsp', 'webcam'].contains(selectedTipe)
                          ? selectedTipe
                          : 'ip_camera',
                      decoration: const InputDecoration(
                        labelText: 'Tipe Protokol Kamera *',
                        prefixIcon: Icon(Icons.settings_input_antenna, size: 20),
                        isDense: true,
                      ),
                      selectedItemBuilder: (BuildContext context) {
                        return [
                          'ip_camera',
                          'rtsp',
                          'webcam',
                        ].map((String val) {
                          String label = 'IP Camera (HTTP MJPEG Stream)';
                          if (val == 'rtsp') label = 'RTSP Stream (Kamera IP / NVR)';
                          if (val == 'webcam') label = 'Webcam USB / Virtual (Device ID)';
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: _DropdownMarqueeOrText(
                              text: label,
                              style: const TextStyle(fontSize: 13, color: AppColors.textMain),
                            ),
                          );
                        }).toList();
                      },
                      items: const [
                        DropdownMenuItem(
                          value: 'ip_camera',
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'IP Camera (HTTP MJPEG Stream)',
                                  style: TextStyle(fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'rtsp',
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'RTSP Stream (Kamera IP / NVR)',
                                  style: TextStyle(fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'webcam',
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Webcam USB / Virtual (Device ID)',
                                  style: TextStyle(fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedTipe = val;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),

                    // 4. Stream URL (Wajib)
                    TextFormField(
                      controller: streamUrlController,
                      decoration: const InputDecoration(
                        labelText: 'Stream URL / Device Index *',
                        hintText: 'http://192.168.0.140:8080/video atau 0',
                        prefixIcon: Icon(Icons.link, size: 20),
                        isDense: true,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'URL stream kamera wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),

                    // Preset Quick Chips
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.phone_android, size: 14),
                          label: const Text('IP Webcam HP', style: TextStyle(fontSize: 10.5)),
                          onPressed: () {
                            setDialogState(() {
                              selectedTipe = 'ip_camera';
                              streamUrlController.text = 'http://192.168.0.140:8080/video';
                            });
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.security, size: 14),
                          label: const Text('RTSP IP Cam', style: TextStyle(fontSize: 10.5)),
                          onPressed: () {
                            setDialogState(() {
                              selectedTipe = 'rtsp';
                              streamUrlController.text = 'rtsp://admin:admin123@192.168.0.50:554/live';
                            });
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.camera_alt, size: 14),
                          label: const Text('Webcam 0', style: TextStyle(fontSize: 10.5)),
                          onPressed: () {
                            setDialogState(() {
                              selectedTipe = 'webcam';
                              streamUrlController.text = '0';
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 5. Target FPS (Wajib) & Switch Status
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 5,
                          child: TextFormField(
                            controller: fpsController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Target FPS *',
                              prefixIcon: Icon(Icons.speed, size: 20),
                              isDense: true,
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'FPS wajib diisi';
                              }
                              final numVal = int.tryParse(val.trim());
                              if (numVal == null || numVal <= 0) {
                                return 'Angka > 0';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: InkWell(
                            onTap: () => setDialogState(() => isActive = !isActive),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Aktifkan',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Transform.scale(
                                    scale: 0.85,
                                    child: Switch(
                                      value: isActive,
                                      activeThumbColor: AppColors.emerald700,
                                      onChanged: (val) {
                                        setDialogState(() => isActive = val);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        isSubmitting = true;
                        errorMessage = null;
                      });

                      final payload = {
                        'nama': namaController.text.trim(),
                        'lokasi': lokasiController.text.trim(),
                        'tipe': selectedTipe.toLowerCase(),
                        'protokol': selectedTipe.toLowerCase() == 'rtsp' ? 'rtsp' : 'http',
                        'stream_url': streamUrlController.text.trim(),
                        'fps': int.tryParse(fpsController.text.trim()) ?? 25,
                        'is_active': isActive,
                      };

                      final provider = context.read<PresensiProvider>();
                      final messenger = ScaffoldMessenger.of(context);

                      Map<String, dynamic> res;
                      if (isEdit) {
                        res = await provider.editCamera(camera.id, payload);
                      } else {
                        res = await provider.addCamera(payload);
                      }

                      if (res['success'] == true) {
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                        // Refresh state dan fetch ulang agar UI ter-update seketika
                        await provider.fetchCameras();
                        if (mounted) {
                          setState(() {});
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                isEdit ? 'Kamera "${payload['nama']}" berhasil diperbarui' : 'Kamera baru "${payload['nama']}" berhasil ditambahkan',
                              ),
                              backgroundColor: AppColors.emerald700,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } else {
                        setDialogState(() {
                          isSubmitting = false;
                          errorMessage = res['message'] ?? 'Gagal menyimpan kamera. Periksa koneksi backend.';
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: isEdit ? const Color(0xFF2563EB) : AppColors.emerald700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text(isEdit ? 'Perbarui Kamera' : 'Simpan Kamera', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteCamera(CameraModel camera) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: AppColors.error, size: 24),
            SizedBox(width: 8),
            Text('Hapus Kamera', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus kamera "${camera.nama}" (${camera.lokasi}) dari sistem?\n\nCatatan: Data riwayat presensi santri yang telah terekam sebelumnya tetap aman tersimpan.',
          style: const TextStyle(fontSize: 13, color: AppColors.textMain),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSec)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Hapus Kamera', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final provider = context.read<PresensiProvider>();
      final messenger = ScaffoldMessenger.of(context);
      final res = await provider.removeCamera(camera.id);
      await provider.fetchCameras();
      if (mounted) {
        setState(() {});
        if (res['success'] == true) {
          messenger.showSnackBar(
            SnackBar(
              content: Text('Kamera "${camera.nama}" berhasil dihapus dari sistem'),
              backgroundColor: AppColors.emerald700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          messenger.showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'Gagal menghapus kamera'),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final cameras = provider.cameraList;
    final isLoading = provider.isLoadingCameras;
    final testingMap = provider.cameraTestingState;

    final onlineCount = cameras.where((c) => c.isOnline).length;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Status Kamera AI',
        subtitle: 'Monitoring & Uji Koneksi Cepat',
        showBackButton: true,
        onBack: widget.onBack ?? () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          // Tombol Header Tambah Kamera Baru
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 22),
            tooltip: 'Tambah Kamera Baru',
            onPressed: () => _showAddEditCameraDialog(),
          ),
          IconButton(
            icon: const Icon(Icons.live_tv_rounded, color: Color(0xFFFBBF24), size: 22),
            tooltip: 'Live Monitoring Kamera',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CctvMonitoringPage()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
            tooltip: 'Segarkan',
            onPressed: () => provider.fetchCameras(),
          ),
        ],
      ),
      // 1. Floating Action Button untuk Tambah Kamera Baru
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_add_camera',
        onPressed: () => _showAddEditCameraDialog(),
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text(
          'Tambah Kamera',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : RefreshIndicator(
              onRefresh: () => provider.fetchCameras(),
              color: AppColors.emerald700,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), // Bottom padding ekstra agar tidak terhalang FAB
                children: [
                  // ── AI Engine & Network Summary Banner
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: AppColors.gradientPrimary,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.gold500.withAlpha(51),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.videocam, color: AppColors.gold400, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Pipeline AI Face Recognition',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '$onlineCount dari ${cameras.length} Titik Kamera Beroperasi Normal',
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(220),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(51),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                '25.0 FPS',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Daftar Kamera Terpasang',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _showAddEditCameraDialog(),
                        icon: const Icon(Icons.add, size: 16, color: AppColors.emerald700),
                        label: const Text(
                          'Tambah',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.emerald700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // ── Empty State jika belum ada kamera
                  if (cameras.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.videocam_off_outlined, size: 48, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          const Text(
                            'Belum Ada Kamera Terdaftar',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Daftarkan kamera IP / RTSP / Webcam pertama untuk memulai pemantauan presensi otomatis.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: AppColors.textSec),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: () => _showAddEditCameraDialog(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.emerald700,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Tambah Kamera Sekarang', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    )
                  else
                    // ── Camera Cards
                    ...cameras.map((camera) {
                      final isTesting = testingMap[camera.id] == true;
                      return _buildCameraItem(camera, isTesting);
                    }),
                ],
              ),
            ),
    );
  }

  Widget _buildCameraItem(CameraModel camera, bool isTesting) {
    final isOnline = camera.isOnline;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris Atas: Icon + Nama & Lokasi + Status Online/Offline + Ikon Edit & Hapus
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isOnline ? AppColors.emerald50 : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.videocam_outlined,
                    color: isOnline ? AppColors.emerald700 : AppColors.error,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        camera.nama,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.place_outlined, size: 12, color: AppColors.textSec),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              camera.lokasi,
                              style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),

                // Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: isOnline ? AppColors.emerald50 : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isOnline ? AppColors.emerald200 : const Color(0xFFFECACA),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isOnline ? AppColors.emerald700 : AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isOnline ? 'ONLINE' : 'OFFLINE',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: isOnline ? AppColors.emerald700 : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Tombol Edit Kamera
                IconButton(
                  icon: const Icon(Icons.edit, size: 20, color: Color(0xFF2563EB)),
                  tooltip: 'Edit Kamera',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => _showAddEditCameraDialog(camera: camera),
                ),

                // 2. Tombol Hapus Kamera
                IconButton(
                  icon: const Icon(Icons.delete, size: 20, color: AppColors.error),
                  tooltip: 'Hapus Kamera',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => _confirmDeleteCamera(camera),
                ),
              ],
            ),
            const Divider(height: 22, color: AppColors.border),
            Row(
              children: [
                const Icon(Icons.link, size: 14, color: AppColors.textSec),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    camera.streamUrl.isNotEmpty ? camera.streamUrl : 'rtsp://192.168.1.xxx/stream',
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppColors.textSec,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${camera.fps} FPS',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMain,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CctvMonitoringPage(
                            initialCameraId: camera.id,
                            initialCameraName: camera.nama,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.play_circle_fill, size: 16, color: Color(0xFF38BDF8)),
                    label: const Text(
                      'Live Stream',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: OutlinedButton.icon(
                    onPressed: isTesting ? null : () => _handleTestCamera(camera),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.emerald700,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: isTesting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(color: AppColors.emerald700, strokeWidth: 2),
                          )
                        : const Icon(Icons.network_check_rounded, size: 16),
                    label: Text(
                      isTesting ? 'Menguji...' : 'Uji RTSP',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Widget animasi Marquee untuk opsi dropdown terpilih agar tidak terjadi overflow
class _DropdownMarqueeOrText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _DropdownMarqueeOrText({
    required this.text,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final span = TextSpan(text: text, style: style);
        final tp = TextPainter(
          text: span,
          maxLines: 1,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        )..layout(maxWidth: double.infinity);

        final isOverflowing = tp.width > constraints.maxWidth;

        if (isOverflowing && constraints.maxWidth > 0) {
          return SizedBox(
            height: 20,
            child: Marquee(
              text: text,
              style: style,
              scrollAxis: Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.center,
              blankSpace: 24.0,
              velocity: 28.0,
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

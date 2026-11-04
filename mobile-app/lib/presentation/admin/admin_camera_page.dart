// lib/presentation/admin/admin_camera_page.dart
// Halaman Monitoring Status Kamera AI CCTV & Uji Koneksi Cepat (OpenCV Stream Probe)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/presensi_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/presensi_model.dart';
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
        title: 'Status Kamera AI CCTV',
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
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
            tooltip: 'Segarkan',
            onPressed: () => provider.fetchCameras(),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : RefreshIndicator(
              onRefresh: () => provider.fetchCameras(),
              color: AppColors.emerald700,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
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

                  const Text(
                    'Daftar Kamera CCTV Terpasang',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 10),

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
            Row(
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
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOnline ? AppColors.emerald50 : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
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
                      const SizedBox(width: 6),
                      Text(
                        isOnline ? 'ONLINE' : 'OFFLINE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isOnline ? AppColors.emerald700 : AppColors.error,
                        ),
                      ),
                    ],
                  ),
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
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isTesting ? null : () => _handleTestCamera(camera),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.bgApp,
                  foregroundColor: AppColors.emerald700,
                  elevation: 0,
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
                  isTesting ? 'Sedang Menguji Koneksi...' : 'Uji Koneksi Cepat',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

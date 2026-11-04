// lib/presentation/admin/admin_settings_page.dart
// Pengaturan Sistem AI, Geofence GPS, dan Operasional Presensi Pesantren

import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key});

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  // ArcFace AI
  double _arcfaceThreshold = 0.55;
  double _arcfaceMinHits = 2.0;
  double _arcfaceCooldownTrack = 120.0;

  // YOLOv8
  double _yoloConfidence = 0.40;
  double _yoloSkipFrame = 2.0;

  // GPS Geofence
  double _geofenceRadius = AppConstants.geofenceRadiusDefault;
  double _geofenceLat = AppConstants.pesantrenLat;
  double _geofenceLng = AppConstants.pesantrenLng;
  double _toleransiGuru = 15.0; // menit

  // Notifications
  bool _notifWhatsappEnabled = true;
  bool _notifPushEnabled = true;

  bool _isSaving = false;

  void _saveSettings() async {
    setState(() => _isSaving = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengaturan sistem berhasil disimpan dan diterapkan.'),
        backgroundColor: AppColors.emerald700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _resetDefaults() {
    setState(() {
      _arcfaceThreshold = 0.55;
      _arcfaceMinHits = 2.0;
      _arcfaceCooldownTrack = 120.0;
      _yoloConfidence = 0.40;
      _yoloSkipFrame = 2.0;
      _geofenceRadius = AppConstants.geofenceRadiusDefault;
      _toleransiGuru = 15.0;
      _notifWhatsappEnabled = true;
      _notifPushEnabled = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengaturan dikembalikan ke nilai default pabrik.'),
        backgroundColor: AppColors.gold700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Pengaturan Sistem',
        subtitle: 'Konfigurasi AI, GPS & Notifikasi',
        actions: [
          IconButton(
            icon: const Icon(Icons.restore, color: Colors.white, size: 20),
            tooltip: 'Reset Default',
            onPressed: _resetDefaults,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner Hero AI Engine
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(color: Color(0x1F000000), blurRadius: 10, offset: Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.gold500.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gold400),
                    ),
                    child: const Icon(Icons.settings_suggest, color: AppColors.gold400, size: 28),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sistem Konfigurasi Cerdas',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Ubah toleransi deteksi wajah AI, radius presensi GPS, dan kanal broadcast.',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── 1. Threshold ArcFace AI
            _buildSectionHeader(Icons.face_retouching_natural, 'Threshold Pengenalan Wajah (ArcFace AI)'),
            const SizedBox(height: 10),
            _buildSliderCard(
              title: 'Cosine Similarity Threshold',
              subtitle: 'Nilai kecocokan minimal wajah (${(_arcfaceThreshold * 100).toInt()}%)',
              value: _arcfaceThreshold,
              min: 0.30,
              max: 0.85,
              divisions: 55,
              unit: '%',
              displayValue: '${(_arcfaceThreshold * 100).toInt()}%',
              onChanged: (v) => setState(() => _arcfaceThreshold = v),
            ),
            _buildSliderCard(
              title: 'Multi-Hit Frame Confirmation',
              subtitle: 'Berapa frame berturut-turut wajah harus terverifikasi',
              value: _arcfaceMinHits,
              min: 1.0,
              max: 5.0,
              divisions: 4,
              unit: ' Frame',
              displayValue: '${_arcfaceMinHits.toInt()} Frame',
              onChanged: (v) => setState(() => _arcfaceMinHits = v),
            ),
            _buildSliderCard(
              title: 'Cooldown Anti-Duplikasi per Track',
              subtitle: 'Waktu tunggu sebelum Track ID kamera yang sama dapat dicatat ulang',
              value: _arcfaceCooldownTrack,
              min: 30.0,
              max: 300.0,
              divisions: 27,
              unit: ' Detik',
              displayValue: '${_arcfaceCooldownTrack.toInt()} Detik',
              onChanged: (v) => setState(() => _arcfaceCooldownTrack = v),
            ),

            const SizedBox(height: 20),

            // ── 2. YOLOv8 Skip Frame & Detection
            _buildSectionHeader(Icons.memory, 'Optimasi CPU & Model YOLOv8'),
            const SizedBox(height: 10),
            _buildSliderCard(
              title: 'Confidence Threshold Deteksi Orang',
              subtitle: 'Tingkat keyakinan bounding box YOLO (${(_yoloConfidence * 100).toInt()}%)',
              value: _yoloConfidence,
              min: 0.20,
              max: 0.80,
              divisions: 60,
              unit: '%',
              displayValue: '${(_yoloConfidence * 100).toInt()}%',
              onChanged: (v) => setState(() => _yoloConfidence = v),
            ),
            _buildSliderCard(
              title: 'Skip-Frame Inference CPU',
              subtitle: 'Lewati N-frame untuk meringankan beban processor CPU',
              value: _yoloSkipFrame,
              min: 0.0,
              max: 5.0,
              divisions: 5,
              unit: ' Frame',
              displayValue: '${_yoloSkipFrame.toInt()} Frame (1:${_yoloSkipFrame.toInt() + 1})',
              onChanged: (v) => setState(() => _yoloSkipFrame = v),
            ),

            const SizedBox(height: 20),

            // ── 3. Geofence GPS Pesantren
            _buildSectionHeader(Icons.location_on, 'Geofencing GPS Presensi Guru'),
            const SizedBox(height: 10),
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.my_location, color: AppColors.emerald700, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Koordinat Pusat Pesantren', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 2),
                          Text('Lat: $_geofenceLat, Lng: $_geofenceLng', style: const TextStyle(fontSize: 11, color: AppColors.textSec)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text('TERKUNCI', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.emerald700)),
                    ),
                  ],
                ),
              ),
            ),
            _buildSliderCard(
              title: 'Radius Validasi Lokasi',
              subtitle: 'Jarak maksimum guru dari titik pusat pesantren',
              value: _geofenceRadius,
              min: 50.0,
              max: 500.0,
              divisions: 45,
              unit: ' Meter',
              displayValue: '${_geofenceRadius.toInt()} Meter',
              onChanged: (v) => setState(() => _geofenceRadius = v),
            ),
            _buildSliderCard(
              title: 'Toleransi Jam Masuk Guru',
              subtitle: 'Batas menit keterlambatan sebelum status menjadi Terlambat',
              value: _toleransiGuru,
              min: 0.0,
              max: 45.0,
              divisions: 9,
              unit: ' Menit',
              displayValue: '${_toleransiGuru.toInt()} Menit',
              onChanged: (v) => setState(() => _toleransiGuru = v),
            ),

            const SizedBox(height: 20),

            // ── 4. Kanal Notifikasi
            _buildSectionHeader(Icons.notifications_active, 'Notifikasi Otomatis ke Wali Santri'),
            const SizedBox(height: 10),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  SwitchListTile(
                    activeColor: AppColors.emerald700,
                    secondary: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.chat_bubble_outline, color: AppColors.emerald700, size: 20),
                    ),
                    title: const Text('Kirim WhatsApp Gateway', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: const Text('Kirim notifikasi otomatis saat santri terdeteksi kamera AI', style: TextStyle(fontSize: 11, color: AppColors.textSec)),
                    value: _notifWhatsappEnabled,
                    onChanged: (v) => setState(() => _notifWhatsappEnabled = v),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeColor: AppColors.emerald700,
                    secondary: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.notifications_none, color: AppColors.emerald700, size: 20),
                    ),
                    title: const Text('Push Notification Mobile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: const Text('Kirim notifikasi lonceng ke aplikasi wali & santri', style: TextStyle(fontSize: 11, color: AppColors.textSec)),
                    value: _notifPushEnabled,
                    onChanged: (v) => setState(() => _notifPushEnabled = v),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // Save Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save, size: 20),
                label: Text(
                  _isSaving ? 'Menyimpan...' : 'Simpan Semua Pengaturan',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ),

            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.emerald700),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textMain,
          ),
        ),
      ],
    );
  }

  Widget _buildSliderCard({
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String unit,
    required String displayValue,
    required ValueChanged<double> onChanged,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSec)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.emerald50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.emerald200),
                  ),
                  child: Text(
                    displayValue,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: AppColors.emerald700,
                    ),
                  ),
                ),
              ],
            ),
            Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              activeColor: AppColors.emerald700,
              inactiveColor: AppColors.emerald100,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

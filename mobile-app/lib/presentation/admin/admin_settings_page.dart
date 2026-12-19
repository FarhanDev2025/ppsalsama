// lib/presentation/admin/admin_settings_page.dart
// Pengaturan Sistem AI, Geofence GPS, dan Operasional Presensi Pesantren

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key});

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  static const String _prefsKey = 'admin_local_ui_settings_v1';

  // ArcFace AI
  double _arcfaceThreshold = 0.55;
  double _arcfaceMinHits = 2.0;
  double _arcfaceCooldownTrack = 120.0;

  // YOLOv8
  double _yoloConfidence = 0.40;
  double _yoloSkipFrame = 2.0;

  // GPS Geofence
  double _geofenceRadius = AppConstants.geofenceRadiusDefault;
  final double _geofenceLat = AppConstants.pesantrenLat;
  final double _geofenceLng = AppConstants.pesantrenLng;
  double _toleransiGuru = 15.0; // menit

  // Notifications
  bool _notifWhatsappEnabled = true;
  bool _notifPushEnabled = true;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadLocalPrefs();
  }

  Future<void> _loadLocalPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _arcfaceThreshold = (data['arcfaceThreshold'] as num?)?.toDouble() ?? _arcfaceThreshold;
        _arcfaceMinHits = (data['arcfaceMinHits'] as num?)?.toDouble() ?? _arcfaceMinHits;
        _arcfaceCooldownTrack = (data['arcfaceCooldownTrack'] as num?)?.toDouble() ?? _arcfaceCooldownTrack;
        _yoloConfidence = (data['yoloConfidence'] as num?)?.toDouble() ?? _yoloConfidence;
        _yoloSkipFrame = (data['yoloSkipFrame'] as num?)?.toDouble() ?? _yoloSkipFrame;
        _geofenceRadius = (data['geofenceRadius'] as num?)?.toDouble() ?? _geofenceRadius;
        _toleransiGuru = (data['toleransiGuru'] as num?)?.toDouble() ?? _toleransiGuru;
        _notifWhatsappEnabled = (data['notifWhatsappEnabled'] as bool?) ?? _notifWhatsappEnabled;
        _notifPushEnabled = (data['notifPushEnabled'] as bool?) ?? _notifPushEnabled;
      });
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'arcfaceThreshold': _arcfaceThreshold,
          'arcfaceMinHits': _arcfaceMinHits,
          'arcfaceCooldownTrack': _arcfaceCooldownTrack,
          'yoloConfidence': _yoloConfidence,
          'yoloSkipFrame': _yoloSkipFrame,
          'geofenceRadius': _geofenceRadius,
          'toleransiGuru': _toleransiGuru,
          'notifWhatsappEnabled': _notifWhatsappEnabled,
          'notifPushEnabled': _notifPushEnabled,
        }),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preferensi lokal perangkat disimpan (parameter AI inti tetap dikunci di Backend/CV Lab).'),
          backgroundColor: AppColors.emerald700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _resetDefaults() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
    if (!mounted) return;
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
        content: Text('Preferensi dikembalikan ke nilai default.'),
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

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Color(0xFF2563EB), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Parameter AI inti (YOLOv8n-face, Deep SORT, ArcFace) dikunci di sisi Backend/CV Lab. Halaman ini menyimpan preferensi tampilan lokal perangkat.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF1E3A8A), height: 1.35),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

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
                  _isSaving ? 'Menyimpan...' : 'Simpan Preferensi Lokal',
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

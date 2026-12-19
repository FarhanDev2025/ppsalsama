// lib/core/constants/app_constants.dart
// Konstanta global aplikasi Pesantren AI Mobile

class AppConstants {
  AppConstants._();

  // ── API Network Configuration
  // Default ke 127.0.0.1:8000 (USB adb reverse tcp:8000 tcp:8000), mudah diganti ke IP Wi-Fi laptop
  static const String defaultHost = '127.0.0.1';
  static const String lanHost = '192.168.0.114';
  static const String apiHost = '127.0.0.1';
  static const String fallbackHost = '127.0.0.1';
  static const String emulatorHost = '10.0.2.2';
  static const String baseUrl = 'http://127.0.0.1:8000';
  static const String apiVersion = '/api/v1';
  static const String apiBaseUrl = '$baseUrl$apiVersion';

  // ── Storage keys
  static const String keyServerHost = 'custom_server_host';
  static const String keyServerPort = 'custom_server_port';

  // ── Token keys (flutter_secure_storage)
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';
  static const String keyUserProfile = 'user_profile';

  // ── Timeouts
  static const int connectTimeout = 15; // seconds
  static const int receiveTimeout = 30;

  // ── Geofence (Sinkron dengan koordinat backend di config.py)
  static const double geofenceRadiusDefault = 250.0; // meters
  static const double pesantrenLat = -7.2575;
  static const double pesantrenLng = 112.7521;

  // ── App Info
  static const String appName = 'Pesantren AI';
  static const String appTagline = 'Sistem Presensi Cerdas Pesantren';
  static const String appVersion = '1.0.0';

  // ── Role codes
  static const String roleAdmin = 'admin';
  static const String roleGuru = 'guru';
  static const String roleWali = 'wali';
  static const String roleWaliSantri = 'wali_santri';
  static const String roleSantri = 'santri';

  static String normalizeRole(String? role) {
    final r = (role ?? '').trim().toLowerCase();
    if (r == roleAdmin) return roleAdmin;
    if (r == roleGuru || r == 'dewan_guru') return roleGuru;
    if (r == roleSantri || r == 'santri_putra' || r == 'santri_putri') return roleSantri;
    if (r == roleWali || r == roleWaliSantri) return roleWaliSantri;
    return roleGuru;
  }
}

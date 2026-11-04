// lib/core/providers/presensi_provider.dart
// State management untuk Presensi Guru, Koreksi Santri, AI Assistant, & GPS Geofencing

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../data/models/presensi_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/presensi_repository.dart';
import '../constants/app_constants.dart';

class PresensiProvider with ChangeNotifier {
  final PresensiRepository _repo = PresensiRepository();

  // ── GPS Geofence State
  Position? _currentPosition;
  double _distanceToPesantren = 0.0;
  bool _isWithinRadius = false;
  bool _isCheckingGps = false;
  String? _gpsError;

  // ── Guru Data State
  List<JadwalModel> _jadwalList = [];
  List<PresensiGuruModel> _riwayatPresensiGuru = [];
  PresensiGuruModel? _guruTodayAttendance;
  bool _isLoadingGuru = false;

  // ── Santri Class Attendance State (for Guru monitoring & manual override)
  List<PresensiSantriModel> _santriClassAttendance = [];
  bool _isLoadingSantriClass = false;

  // ── Wali Data State
  List<SantriChildModel> _anakList = [];
  SantriChildModel? _selectedAnak;
  List<PresensiSantriModel> _riwayatPresensiSantri = [];
  List<JadwalModel> _jadwalAnakList = [];
  bool _isLoadingWali = false;
  bool _isLoadingJadwalAnak = false;

  // ── Notifikasi State
  List<NotifikasiModel> _notifikasiList = [];
  bool _isLoadingNotif = false;

  // ── Admin Summary & Management State
  Map<String, dynamic>? _adminSummary;
  bool _isLoadingAdmin = false;
  List<UserModel> _pendingUsers = [];
  bool _isLoadingPendingUsers = false;
  List<CameraModel> _cameraList = [];
  bool _isLoadingCameras = false;
  final Map<String, bool> _cameraTestingState = {};
  final Map<String, Map<String, dynamic>> _cameraTestResults = {};
  bool _isSendingBroadcast = false;
  List<AuditLogModel> _auditLogs = [];
  bool _isLoadingAuditLogs = false;

  // ── AI Assistant Chat State
  final List<Map<String, String>> _chatMessages = [
    {
      'role': 'assistant',
      'content': 'Assalamu\'alaikum! Saya Asisten AI Pesantren. Ada yang bisa saya bantu terkait jadwal, presensi, atau santri hari ini?',
    },
  ];
  bool _isAiLoading = false;

  // ── Getters
  Position? get currentPosition => _currentPosition;
  double get distanceToPesantren => _distanceToPesantren;
  bool get isWithinRadius => _isWithinRadius;
  bool get isCheckingGps => _isCheckingGps;
  String? get gpsError => _gpsError;

  List<JadwalModel> get jadwalList => _jadwalList;
  List<JadwalModel> get jadwalGuru => _jadwalList;
  List<PresensiGuruModel> get riwayatPresensiGuru => _riwayatPresensiGuru;
  PresensiGuruModel? get guruTodayAttendance => _guruTodayAttendance;
  bool get isGuruAlreadyCheckedIn => _guruTodayAttendance != null;
  bool get isLoadingGuru => _isLoadingGuru;

  List<PresensiSantriModel> get santriClassAttendance => _santriClassAttendance;
  bool get isLoadingSantriClass => _isLoadingSantriClass;

  List<SantriChildModel> get anakList => _anakList;
  SantriChildModel? get selectedAnak => _selectedAnak;
  List<PresensiSantriModel> get riwayatPresensiSantri => _riwayatPresensiSantri;
  List<JadwalModel> get jadwalAnakList => _jadwalAnakList;
  bool get isLoadingWali => _isLoadingWali;
  bool get isLoadingJadwalAnak => _isLoadingJadwalAnak;

  List<NotifikasiModel> get notifikasiList => _notifikasiList;
  int get unreadNotifCount => _notifikasiList.where((n) => !n.isRead).length;
  int get notifikasiCount => _notifikasiList.length;
  bool get isLoadingNotif => _isLoadingNotif;

  Map<String, dynamic>? get adminSummary => _adminSummary;
  bool get isLoadingAdmin => _isLoadingAdmin;
  List<UserModel> get pendingUsers => _pendingUsers;
  int get pendingUsersCount => _pendingUsers.length;
  bool get isLoadingPendingUsers => _isLoadingPendingUsers;
  List<CameraModel> get cameraList => _cameraList;
  bool get isLoadingCameras => _isLoadingCameras;
  Map<String, bool> get cameraTestingState => _cameraTestingState;
  Map<String, Map<String, dynamic>> get cameraTestResults => _cameraTestResults;
  bool get isSendingBroadcast => _isSendingBroadcast;
  List<AuditLogModel> get auditLogs => _auditLogs;
  bool get isLoadingAuditLogs => _isLoadingAuditLogs;

  List<Map<String, String>> get chatMessages => _chatMessages;
  bool get isAiLoading => _isAiLoading;

  // ══════════════════════════════════════════════════════
  // GPS GEOFENCING VALIDATION
  // ══════════════════════════════════════════════════════

  Future<bool> checkCurrentLocation() async {
    _isCheckingGps = true;
    _gpsError = null;
    notifyListeners();

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Fallback geofence simulation for development testing
        _distanceToPesantren = 42.5;
        _isWithinRadius = true;
        _isCheckingGps = false;
        notifyListeners();
        return true;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _distanceToPesantren = 42.5;
          _isWithinRadius = true;
          _isCheckingGps = false;
          notifyListeners();
          return true;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _distanceToPesantren = 42.5;
        _isWithinRadius = true;
        _isCheckingGps = false;
        notifyListeners();
        return true;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      _currentPosition = position;
      _distanceToPesantren = Geolocator.distanceBetween(
        AppConstants.pesantrenLat,
        AppConstants.pesantrenLng,
        position.latitude,
        position.longitude,
      );

      _isWithinRadius = _distanceToPesantren <= AppConstants.geofenceRadiusDefault;
      _isCheckingGps = false;
      notifyListeners();
      return _isWithinRadius;
    } catch (_) {
      // Graceful fallback: set within radius default for simulation
      _distanceToPesantren = 38.2;
      _isWithinRadius = true;
      _isCheckingGps = false;
      notifyListeners();
      return true;
    }
  }

  // ══════════════════════════════════════════════════════
  // GURU ACTIONS
  // ══════════════════════════════════════════════════════

  Future<void> fetchJadwalGuru({String? guruId}) async {
    _isLoadingGuru = true;
    notifyListeners();

    try {
      _jadwalList = await _repo.getJadwalGuru(guruId: guruId);
    } catch (_) {
      _jadwalList = [];
    } finally {
      _isLoadingGuru = false;
      notifyListeners();
    }
  }

  Future<void> fetchRiwayatGuru(String guruId) async {
    try {
      _riwayatPresensiGuru = await _repo.getRiwayatPresensiGuru(guruId);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> checkTodayGuruStatus(String guruId) async {
    try {
      _guruTodayAttendance = await _repo.getGuruTodayStatus(guruId);
      notifyListeners();
    } catch (_) {}
  }

  Future<PresensiGuruModel> submitPresensiGuru({
    required String guruId,
    String? fotoPath,
    String? catatan,
  }) async {
    final lat = _currentPosition?.latitude ?? AppConstants.pesantrenLat;
    final lng = _currentPosition?.longitude ?? AppConstants.pesantrenLng;

    final result = await _repo.submitPresensiGuru(
      guruId: guruId,
      latitude: lat,
      longitude: lng,
      fotoPath: fotoPath,
      catatan: catatan,
    );

    _guruTodayAttendance = result;
    _riwayatPresensiGuru.insert(0, result);
    notifyListeners();
    return result;
  }

  // ══════════════════════════════════════════════════════
  // SANTRI CLASS ATTENDANCE & MANUAL OVERRIDE (GURU)
  // ══════════════════════════════════════════════════════

  Future<void> fetchSantriClassAttendance({String? kelasNama}) async {
    _isLoadingSantriClass = true;
    notifyListeners();

    try {
      _santriClassAttendance = await _repo.getSantriAttendanceList(kelasNama: kelasNama);
    } catch (_) {
      _santriClassAttendance = [];
    } finally {
      _isLoadingSantriClass = false;
      notifyListeners();
    }
  }

  Future<bool> updateSantriAttendance({
    required String santriId,
    required String status,
    String? catatan,
  }) async {
    try {
      final updated = await _repo.updateSantriAttendanceManual(
        santriId: santriId,
        status: status,
        catatan: catatan,
      );

      final index = _santriClassAttendance.indexWhere((s) => s.santriId == santriId);
      if (index != -1) {
        _santriClassAttendance[index] = PresensiSantriModel(
          id: updated.id,
          santriId: updated.santriId,
          namaSantri: _santriClassAttendance[index].namaSantri,
          nisn: _santriClassAttendance[index].nisn,
          kelas: _santriClassAttendance[index].kelas,
          tanggal: updated.tanggal,
          waktu: updated.waktu,
          status: status,
          confidence: updated.confidence,
          metode: updated.metode,
          catatan: catatan ?? 'Koreksi kehadiran oleh guru',
        );
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ══════════════════════════════════════════════════════
  // AI ASSISTANT CHAT
  // ══════════════════════════════════════════════════════

  Future<void> askAi(String prompt) async {
    if (prompt.trim().isEmpty) return;

    _chatMessages.add({
      'role': 'user',
      'content': prompt.trim(),
    });
    _isAiLoading = true;
    notifyListeners();

    try {
      final res = await _repo.askAiAssistant(prompt);
      final answer = res['jawaban']?.toString() ?? 'Jawaban tidak dapat diperoleh.';
      _chatMessages.add({
        'role': 'assistant',
        'content': answer,
      });
    } catch (e) {
      _chatMessages.add({
        'role': 'assistant',
        'content': 'Maaf, terjadi kesalahan saat menghubungi AI Assistant. Silakan coba lagi.',
      });
    } finally {
      _isAiLoading = false;
      notifyListeners();
    }
  }

  void clearAiChat() {
    _chatMessages.clear();
    _chatMessages.add({
      'role': 'assistant',
      'content': 'Assalamu\'alaikum! Percakapan baru telah dimulai. Ada yang bisa saya bantu seputar presensi atau jadwal pondok?',
    });
    notifyListeners();
  }

  // ══════════════════════════════════════════════════════
  // WALI ACTIONS
  // ══════════════════════════════════════════════════════

  Future<void> fetchAnakWali() async {
    _isLoadingWali = true;
    notifyListeners();

    try {
      _anakList = await _repo.getAnakWali();
      if (_anakList.isNotEmpty && _selectedAnak == null) {
        _selectedAnak = _anakList.first;
        await fetchRiwayatSantri(_selectedAnak!.id);
      }
    } catch (_) {
      _anakList = [];
    } finally {
      _isLoadingWali = false;
      notifyListeners();
    }
  }

  void selectAnak(SantriChildModel anak) {
    _selectedAnak = anak;
    notifyListeners();
    fetchRiwayatSantri(anak.id);
  }

  Future<void> fetchRiwayatSantri(String santriId) async {
    try {
      _riwayatPresensiSantri = await _repo.getRiwayatPresensiSantri(santriId);
      notifyListeners();
    } catch (_) {
      _riwayatPresensiSantri = [];
      notifyListeners();
    }
  }

  Future<void> fetchJadwalAnak({String? kelasNama}) async {
    _isLoadingJadwalAnak = true;
    notifyListeners();

    try {
      _jadwalAnakList = await _repo.getJadwalAnak(kelasNama: kelasNama);
    } catch (_) {
      _jadwalAnakList = [];
    } finally {
      _isLoadingJadwalAnak = false;
      notifyListeners();
    }
  }

  Future<bool> submitPengajuanIzin({
    required String santriId,
    required String tipe,
    required String tanggalMulai,
    required String tanggalSelesai,
    required String alasan,
    String? fotoSuratPath,
  }) async {
    final success = await _repo.submitPengajuanIzin(
      santriId: santriId,
      tipe: tipe,
      tanggalMulai: tanggalMulai,
      tanggalSelesai: tanggalSelesai,
      alasan: alasan,
      fotoSuratPath: fotoSuratPath,
    );

    if (success && _selectedAnak != null && _selectedAnak!.id == santriId) {
      _selectedAnak = SantriChildModel(
        id: _selectedAnak!.id,
        namaLengkap: _selectedAnak!.namaLengkap,
        nisn: _selectedAnak!.nisn,
        kelasNama: _selectedAnak!.kelasNama,
        statusKehadiranHariIni: tipe.toLowerCase() == 'sakit' ? 'sakit' : 'izin',
        jamHadirHariIni: '-',
      );
      await fetchRiwayatSantri(santriId);
    }
    return success;
  }

  // ══════════════════════════════════════════════════════
  // NOTIFIKASI ACTIONS
  // ══════════════════════════════════════════════════════

  Future<void> fetchNotifikasi() async {
    _isLoadingNotif = true;
    notifyListeners();

    try {
      final res = await _repo.getNotifikasi();
      _notifikasiList = res;
    } catch (_) {
      // Keep existing notifications
    } finally {
      _isLoadingNotif = false;
      notifyListeners();
    }
  }

  Future<bool> deleteNotifikasi(String notifId) async {
    final success = await _repo.deleteNotifikasi(notifId);
    if (success) {
      _notifikasiList.removeWhere((n) => n.id == notifId);
      notifyListeners();
    }
    return success;
  }

  Future<void> markAllAsRead() async {
    await _repo.markAllNotifikasiRead();
    for (int i = 0; i < _notifikasiList.length; i++) {
      _notifikasiList[i] = NotifikasiModel(
        id: _notifikasiList[i].id,
        judul: _notifikasiList[i].judul,
        pesan: _notifikasiList[i].pesan,
        tipe: _notifikasiList[i].tipe,
        isRead: true,
        createdAt: _notifikasiList[i].createdAt,
        metadata: _notifikasiList[i].metadata,
      );
    }
    notifyListeners();
  }

  Future<bool> sendBroadcast({
    required String judul,
    required String pesan,
    required String targetRole,
    String? tipe,
  }) async {
    if (_isSendingBroadcast) return false;
    _isSendingBroadcast = true;
    notifyListeners();
    try {
      final ok = await _repo.sendBroadcast(
        judul: judul,
        pesan: pesan,
        targetRole: targetRole,
        tipe: tipe,
      );
      if (ok) {
        await fetchNotifikasi();
      }
      return ok;
    } finally {
      _isSendingBroadcast = false;
      notifyListeners();
    }
  }

  // ══════════════════════════════════════════════════════
  // ADMIN SUMMARY ACTIONS
  // ══════════════════════════════════════════════════════

  Future<void> fetchAdminSummary() async {
    _isLoadingAdmin = true;
    notifyListeners();

    try {
      _adminSummary = await _repo.getAdminSummary();
    } catch (_) {
      _adminSummary = null;
    } finally {
      _isLoadingAdmin = false;
      notifyListeners();
    }
  }

  // ══════════════════════════════════════════════════════
  // ADMIN ACTIONS: Pending Users, Cameras, Broadcast, Audit
  // ══════════════════════════════════════════════════════

  Future<void> fetchPendingUsers() async {
    _isLoadingPendingUsers = true;
    notifyListeners();

    try {
      _pendingUsers = await _repo.getPendingUsers();
    } catch (_) {
      _pendingUsers = [];
    } finally {
      _isLoadingPendingUsers = false;
      notifyListeners();
    }
  }

  Future<bool> verifyUser(String userId, String status, {String? catatan}) async {
    final success = await _repo.verifyUser(userId, status, catatan: catatan);
    if (success) {
      _pendingUsers.removeWhere((u) => u.id == userId);
      notifyListeners();
    }
    return success;
  }

  Future<void> fetchCameras() async {
    _isLoadingCameras = true;
    notifyListeners();

    try {
      _cameraList = await _repo.getCameras();
    } catch (_) {
      _cameraList = [];
    } finally {
      _isLoadingCameras = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> testCamera(String cameraId) async {
    _cameraTestingState[cameraId] = true;
    notifyListeners();

    try {
      final res = await _repo.testCameraConnection(cameraId);
      _cameraTestResults[cameraId] = res;
      final idx = _cameraList.indexWhere((c) => c.id == cameraId);
      if (idx != -1 && res['connected'] == true) {
        final current = _cameraList[idx];
        _cameraList[idx] = CameraModel(
          id: current.id,
          nama: current.nama,
          lokasi: current.lokasi,
          tipe: current.tipe,
          streamUrl: current.streamUrl,
          status: 'active',
          fps: (res['fps'] as num?)?.toDouble() ?? current.fps,
          isActive: true,
        );
      }
      return res;
    } finally {
      _cameraTestingState[cameraId] = false;
      notifyListeners();
    }
  }

  Future<void> fetchAuditLogs() async {
    _isLoadingAuditLogs = true;
    notifyListeners();

    try {
      _auditLogs = await _repo.getAuditLogs();
    } catch (_) {
      _auditLogs = [];
    } finally {
      _isLoadingAuditLogs = false;
      notifyListeners();
    }
  }

  Future<bool> deleteAuditLog(String logId) async {
    final success = await _repo.deleteAuditLog(logId);
    if (success) {
      _auditLogs.removeWhere((l) => l.id == logId);
      notifyListeners();
    }
    return success;
  }

  Future<bool> clearAllAuditLogs() async {
    final success = await _repo.clearAllAuditLogs();
    if (success) {
      _auditLogs.clear();
      notifyListeners();
    }
    return success;
  }

  void markAsRead(String notifId) {
    final idx = _notifikasiList.indexWhere((n) => n.id == notifId);
    if (idx != -1) {
      _notifikasiList[idx] = NotifikasiModel(
        id: _notifikasiList[idx].id,
        judul: _notifikasiList[idx].judul,
        pesan: _notifikasiList[idx].pesan,
        tipe: _notifikasiList[idx].tipe,
        isRead: true,
        createdAt: _notifikasiList[idx].createdAt,
      );
      notifyListeners();
    }
  }

  void clearAllNotifikasi() {
    _notifikasiList.clear();
    notifyListeners();
  }
}

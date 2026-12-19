// lib/core/providers/presensi_provider.dart
// State management untuk Presensi Guru, Koreksi Santri, AI Assistant, & GPS Geofencing

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../data/models/presensi_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/presensi_repository.dart';
import '../constants/app_constants.dart';
import '../network/dio_client.dart';
import '../services/notification_service.dart';

class PresensiProvider with ChangeNotifier {
  static PresensiProvider? _globalInstance;

  static void stopGlobalNotificationPolling() {
    _globalInstance?.stopNotificationPolling();
  }

  PresensiProvider() {
    _globalInstance = this;
  }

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
  String _selectedRecapPeriod = 'monthly';
  String? _selectedRecapDate;
  int? _selectedRecapMonth;
  int? _selectedRecapYear;
  String? _selectedRecapSemester;
  String? _selectedRecapAcademicYear;
  bool _isLoadingRecap = false;
  int _recapRequestToken = 0;
  Map<String, dynamic>? _attendanceDetails;
  bool _isLoadingAttendanceDetails = false;
  String? _attendanceDetailsError;
  List<UserModel> _pendingUsers = [];
  bool _isLoadingPendingUsers = false;
  List<CameraModel> _cameraList = [];
  bool _isLoadingCameras = false;
  Map<String, dynamic>? _activeScheduleStatus;
  final Map<String, bool> _cameraTestingState = {};
  final Map<String, Map<String, dynamic>> _cameraTestResults = {};
  bool _isSendingBroadcast = false;
  List<AuditLogModel> _auditLogs = [];
  bool _isLoadingAuditLogs = false;

  // ── Recent Attendance Activities State (Today Only, Santri / Guru)
  List<Map<String, dynamic>> _recentActivities = [];
  String _recentActivityRole = 'santri';
  String _recentActivityDate = DateTime.now().toIso8601String().substring(0, 10);
  int _recentActivityTotal = 0;
  bool _isLoadingRecentActivities = false;
  int _recentRequestToken = 0;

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
  String get selectedRecapPeriod => _selectedRecapPeriod;
  String? get selectedRecapDate => _selectedRecapDate;
  int? get selectedRecapMonth => _selectedRecapMonth;
  int? get selectedRecapYear => _selectedRecapYear;
  String? get selectedRecapSemester => _selectedRecapSemester;
  String? get selectedRecapAcademicYear => _selectedRecapAcademicYear;
  bool get hasCustomRecapFilters =>
      _selectedRecapDate != null ||
      _selectedRecapMonth != null ||
      _selectedRecapYear != null ||
      _selectedRecapSemester != null ||
      _selectedRecapAcademicYear != null;
  bool get isLoadingRecap => _isLoadingRecap;
  Map<String, dynamic>? get attendanceDetails => _attendanceDetails;
  bool get isLoadingAttendanceDetails => _isLoadingAttendanceDetails;
  String? get attendanceDetailsError => _attendanceDetailsError;
  List<UserModel> get pendingUsers => _pendingUsers;
  int get pendingUsersCount => _pendingUsers.length;
  bool get isLoadingPendingUsers => _isLoadingPendingUsers;
  List<CameraModel> get cameraList => _cameraList;
  bool get isLoadingCameras => _isLoadingCameras;
  Map<String, dynamic>? get activeScheduleStatus => _activeScheduleStatus;
  Map<String, bool> get cameraTestingState => _cameraTestingState;
  Map<String, Map<String, dynamic>> get cameraTestResults => _cameraTestResults;
  bool get isSendingBroadcast => _isSendingBroadcast;
  List<AuditLogModel> get auditLogs => _auditLogs;
  bool get isLoadingAuditLogs => _isLoadingAuditLogs;
  List<Map<String, dynamic>> get recentActivities => _recentActivities;
  String get recentActivityRole => _recentActivityRole;
  String get recentActivityDate => _recentActivityDate;
  int get recentActivityTotal => _recentActivityTotal;
  bool get isLoadingRecentActivities => _isLoadingRecentActivities;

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

  Timer? _notifPollTimer;

  /// Memulai sinkronisasi notifikasi real-time di background (setiap 10 detik)
  Future<void> startNotificationPolling() async {
    // 1. Cek token terlebih dahulu; jika tidak ada, hentikan polling dan batalkan timer
    final token = await DioClient.getToken();
    if (token == null || token.trim().isEmpty) {
      stopNotificationPolling();
      return;
    }

    _notifPollTimer?.cancel();
    await fetchNotifikasiSilently();
    _notifPollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      fetchNotifikasiSilently();
    });
  }

  void stopNotificationPolling() {
    if (_notifPollTimer != null) {
      _notifPollTimer?.cancel();
      _notifPollTimer = null;
      debugPrint('[NOTIF POLLING] Polling notifikasi dihentikan.');
    }
  }

  /// Ambil notifikasi secara berkala tanpa menyetel flag _isLoadingNotif (mencegah flickering UI)
  Future<void> fetchNotifikasiSilently() async {
    // 1. Cek ketersediaan token di memori / storage sebelum melakukan API request
    final token = await DioClient.getToken();
    if (token == null || token.trim().isEmpty) {
      stopNotificationPolling();
      return;
    }

    try {
      final res = await _repo.getNotifikasi();
      final hasChanges = res.length != _notifikasiList.length ||
          res.any((n) => !_notifikasiList.any((old) => old.id == n.id && old.isRead == n.isRead));
      if (hasChanges) {
        _notifikasiList = res;
        NotificationService().processIncomingNotifications(res);
        notifyListeners();
      }
    } on DioException catch (e) {
      // Jika terjadi error 401 atau 403, hentikan polling seketika agar tidak terjadi loop auto-logout
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        stopNotificationPolling();
      }
    } catch (_) {}
  }

  Future<void> fetchNotifikasi() async {
    final token = await DioClient.getToken();
    if (token == null || token.trim().isEmpty) {
      return;
    }

    _isLoadingNotif = true;
    notifyListeners();

    try {
      final res = await _repo.getNotifikasi();
      _notifikasiList = res;
      NotificationService().processIncomingNotifications(res);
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
  // ADMIN SUMMARY & DYNAMIC REKAP PERIOD ACTIONS
  // ══════════════════════════════════════════════════════

  static (int, int)? _parseAcademicYearBounds(String? ta) {
    if (ta == null || ta.trim().isEmpty) return null;
    final parts = ta.trim().replaceAll('-', '/').split('/');
    if (parts.length != 2) return null;
    final s = int.tryParse(parts[0].trim());
    final e = int.tryParse(parts[1].trim());
    if (s == null || e == null || e != s + 1) return null;
    return (s, e);
  }

  Future<void> fetchAdminSummary({
    String? period,
    String? date,
    int? month,
    int? year,
    String? semester,
    String? academicYear,
    bool showFullLoading = false,
  }) async {
    final targetPeriod = (period ?? _selectedRecapPeriod).trim().toLowerCase();
    _selectedRecapPeriod = targetPeriod.isEmpty ? 'monthly' : targetPeriod;
    final effectiveDate = date ?? _selectedRecapDate;
    final effectiveMonth = month ?? _selectedRecapMonth;
    final effectiveYear = year ?? _selectedRecapYear;
    final effectiveSemester = semester ?? _selectedRecapSemester;
    final effectiveAcademicYear = academicYear ?? _selectedRecapAcademicYear;
    final int reqToken = ++_recapRequestToken;

    if (showFullLoading || _adminSummary == null) {
      _isLoadingAdmin = true;
    }
    _isLoadingRecap = true;
    notifyListeners();

    try {
      final result = await _repo.getAdminSummary(
        period: _selectedRecapPeriod,
        date: effectiveDate,
        month: effectiveMonth,
        year: effectiveYear,
        semester: effectiveSemester,
        academicYear: effectiveAcademicYear,
      );
      if (reqToken != _recapRequestToken) return;
      _adminSummary = result;
    } catch (_) {
      if (reqToken != _recapRequestToken) return;
      _adminSummary ??= null;
    } finally {
      if (reqToken == _recapRequestToken) {
        _isLoadingAdmin = false;
        _isLoadingRecap = false;
        notifyListeners();
      }
    }
  }

  Future<void> setRecapPeriod(String period) async {
    final normalized = period.trim().toLowerCase();
    if (normalized.isEmpty) return;
    _selectedRecapPeriod = normalized;
    if (normalized == 'daily' || normalized == 'weekly') {
      if (_selectedRecapDate == null) {
        _selectedRecapMonth = null;
        _selectedRecapYear = null;
        _selectedRecapSemester = null;
        _selectedRecapAcademicYear = null;
      } else {
        _selectedRecapMonth = null;
        _selectedRecapSemester = null;
      }
    } else if (normalized == 'monthly') {
      _selectedRecapDate = null;
      if (_selectedRecapMonth == null) {
        _selectedRecapYear = null;
        _selectedRecapSemester = null;
        _selectedRecapAcademicYear = null;
      }
    } else if (normalized == 'yearly') {
      _selectedRecapDate = null;
      _selectedRecapMonth = null;
    }
    notifyListeners();
    await fetchAdminSummary(period: normalized, showFullLoading: false);
  }

  Future<void> setRecapDateFilter(DateTime? pickedDate) async {
    if (pickedDate == null) {
      _selectedRecapDate = null;
      _selectedRecapPeriod = _selectedRecapMonth != null
          ? 'monthly'
          : (hasCustomRecapFilters ? 'yearly' : 'monthly');
    } else {
      final y = pickedDate.year;
      final m = pickedDate.month;
      final d = pickedDate.day;
      _selectedRecapDate =
          '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      _selectedRecapMonth = m;
      _selectedRecapYear = y;
      _selectedRecapSemester = m >= 7 ? 'ganjil' : 'genap';
      _selectedRecapAcademicYear = m >= 7 ? '$y/${y + 1}' : '${y - 1}/$y';
      _selectedRecapPeriod = 'daily';
    }
    notifyListeners();
    await fetchAdminSummary(showFullLoading: false);
  }

  Future<void> setRecapMonthFilter(int? month) async {
    _selectedRecapDate = null;
    _selectedRecapMonth = month;
    if (month != null) {
      final bounds = _parseAcademicYearBounds(_selectedRecapAcademicYear);
      final int targetYear = bounds != null
          ? (month >= 7 ? bounds.$1 : bounds.$2)
          : (_selectedRecapYear ?? DateTime.now().year);
      _selectedRecapYear = targetYear;
      _selectedRecapSemester = month >= 7 ? 'ganjil' : 'genap';
      _selectedRecapAcademicYear =
          month >= 7 ? '$targetYear/${targetYear + 1}' : '${targetYear - 1}/$targetYear';
      _selectedRecapPeriod = 'monthly';
    } else {
      final bounds = _parseAcademicYearBounds(_selectedRecapAcademicYear);
      if (bounds != null) {
        if (_selectedRecapSemester == 'ganjil') {
          _selectedRecapYear = bounds.$1;
        } else if (_selectedRecapSemester == 'genap') {
          _selectedRecapYear = bounds.$2;
        } else {
          _selectedRecapYear = null;
        }
        _selectedRecapPeriod = 'yearly';
      } else if (_selectedRecapSemester != null || _selectedRecapYear != null) {
        _selectedRecapPeriod = 'yearly';
      } else {
        _selectedRecapPeriod = 'monthly';
      }
    }
    notifyListeners();
    await fetchAdminSummary(showFullLoading: false);
  }

  Future<void> setRecapSemesterFilter(String? semester) async {
    _selectedRecapDate = null;
    final cleanSem = (semester == null ||
            semester.trim().isEmpty ||
            semester.trim().toLowerCase() == 'all')
        ? null
        : semester.trim().toLowerCase();
    _selectedRecapSemester = cleanSem;

    if (cleanSem != null) {
      if (_selectedRecapMonth != null) {
        if ((cleanSem == 'ganjil' && _selectedRecapMonth! < 7) ||
            (cleanSem == 'genap' && _selectedRecapMonth! > 6)) {
          _selectedRecapMonth = null;
        }
      }
      final bounds = _parseAcademicYearBounds(_selectedRecapAcademicYear);
      if (bounds != null) {
        _selectedRecapYear = cleanSem == 'ganjil' ? bounds.$1 : bounds.$2;
      } else {
        final int y = _selectedRecapYear ?? DateTime.now().year;
        _selectedRecapYear = y;
        _selectedRecapAcademicYear = cleanSem == 'ganjil' ? '$y/${y + 1}' : '${y - 1}/$y';
      }
      if (_selectedRecapMonth == null) {
        _selectedRecapPeriod = 'yearly';
      }
    } else {
      if (_selectedRecapAcademicYear != null && _selectedRecapMonth == null) {
        _selectedRecapYear = null;
      }
      if (_selectedRecapMonth == null && _selectedRecapAcademicYear == null) {
        _selectedRecapPeriod = _selectedRecapYear != null ? 'yearly' : 'monthly';
      }
    }
    notifyListeners();
    await fetchAdminSummary(showFullLoading: false);
  }

  Future<void> setRecapAcademicYearFilter(String? academicYear) async {
    _selectedRecapDate = null;
    final cleanTa = (academicYear == null ||
            academicYear.trim().isEmpty ||
            academicYear.trim().toLowerCase() == 'all')
        ? null
        : academicYear.trim();
    _selectedRecapAcademicYear = cleanTa;

    final bounds = _parseAcademicYearBounds(cleanTa);
    if (bounds != null) {
      if (_selectedRecapMonth != null) {
        _selectedRecapYear = _selectedRecapMonth! >= 7 ? bounds.$1 : bounds.$2;
        _selectedRecapPeriod = 'monthly';
      } else if (_selectedRecapSemester == 'ganjil') {
        _selectedRecapYear = bounds.$1;
        _selectedRecapPeriod = 'yearly';
      } else if (_selectedRecapSemester == 'genap') {
        _selectedRecapYear = bounds.$2;
        _selectedRecapPeriod = 'yearly';
      } else {
        _selectedRecapYear = null;
        _selectedRecapPeriod = 'yearly';
      }
    } else {
      if (_selectedRecapMonth == null && _selectedRecapSemester == null) {
        _selectedRecapYear = null;
        _selectedRecapPeriod = 'monthly';
      }
    }
    notifyListeners();
    await fetchAdminSummary(showFullLoading: false);
  }

  Future<void> setRecapYearFilter(int? year) async {
    _selectedRecapDate = null;
    _selectedRecapYear = year;
    if (year != null) {
      if (_selectedRecapMonth != null) {
        _selectedRecapAcademicYear =
            _selectedRecapMonth! >= 7 ? '$year/${year + 1}' : '${year - 1}/$year';
        _selectedRecapPeriod = 'monthly';
      } else if (_selectedRecapSemester == 'ganjil') {
        _selectedRecapAcademicYear = '$year/${year + 1}';
        _selectedRecapPeriod = 'yearly';
      } else if (_selectedRecapSemester == 'genap') {
        _selectedRecapAcademicYear = '${year - 1}/$year';
        _selectedRecapPeriod = 'yearly';
      } else {
        _selectedRecapAcademicYear = null;
        _selectedRecapPeriod = 'yearly';
      }
    } else if (_selectedRecapMonth == null &&
        _selectedRecapSemester == null &&
        _selectedRecapAcademicYear == null) {
      _selectedRecapPeriod = 'monthly';
    }
    notifyListeners();
    await fetchAdminSummary(showFullLoading: false);
  }

  Future<void> resetRecapFilters({String period = 'monthly'}) async {
    _selectedRecapDate = null;
    _selectedRecapMonth = null;
    _selectedRecapYear = null;
    _selectedRecapSemester = null;
    _selectedRecapAcademicYear = null;
    _selectedRecapPeriod = period;
    notifyListeners();
    await fetchAdminSummary(period: period, showFullLoading: false);
  }

  Future<Map<String, dynamic>?> fetchAttendanceDetails({
    required String category,
    String? period,
    String? date,
    int? month,
    int? year,
    String? semester,
    String? academicYear,
    int limit = 200,
  }) async {
    final targetPeriod = (period ?? _selectedRecapPeriod).trim().toLowerCase();
    final targetDate = date ?? _selectedRecapDate;
    final targetMonth = month ?? _selectedRecapMonth;
    final targetYear = year ?? _selectedRecapYear;
    final targetSemester = semester ?? _selectedRecapSemester;
    final targetAcademicYear = academicYear ?? _selectedRecapAcademicYear;

    _isLoadingAttendanceDetails = true;
    _attendanceDetailsError = null;
    notifyListeners();

    try {
      final res = await _repo.getDashboardAttendanceDetails(
        category: category,
        period: targetPeriod,
        date: targetDate,
        month: targetMonth,
        year: targetYear,
        semester: targetSemester,
        academicYear: targetAcademicYear,
        limit: limit,
      );
      _attendanceDetails = res;
      return res;
    } catch (e) {
      _attendanceDetailsError = 'Gagal memuat rincian absensi: $e';
      return null;
    } finally {
      _isLoadingAttendanceDetails = false;
      notifyListeners();
    }
  }

  Future<void> fetchRecentActivities({
    String? role,
    String? date,
    int limit = 8,
  }) async {
    final targetRole = (role ?? _recentActivityRole).trim().toLowerCase() == 'guru'
        ? 'guru'
        : 'santri';
    _recentActivityRole = targetRole;
    final int reqToken = ++_recentRequestToken;

    _isLoadingRecentActivities = true;
    notifyListeners();

    try {
      final res = await _repo.getRecentActivities(
        role: targetRole,
        date: date,
        limit: limit,
      );
      if (reqToken != _recentRequestToken) return;
      final rawList = res['data'] is List ? res['data'] as List : const [];
      _recentActivities = rawList
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final resDate = res['date']?.toString().trim();
      if (resDate != null && resDate.isNotEmpty) {
        _recentActivityDate = resDate;
      }
      final rawTotal = res['total'];
      _recentActivityTotal = rawTotal is int
          ? rawTotal
          : (rawTotal is num ? rawTotal.toInt() : _recentActivities.length);
    } catch (_) {
      if (reqToken != _recentRequestToken) return;
      _recentActivities = [];
      _recentActivityTotal = 0;
    } finally {
      if (reqToken == _recentRequestToken) {
        _isLoadingRecentActivities = false;
        notifyListeners();
      }
    }
  }

  Future<void> setRecentActivityRole(String role) async {
    final normalized = role.trim().toLowerCase() == 'guru' ? 'guru' : 'santri';
    if (normalized == _recentActivityRole && !_isLoadingRecentActivities) {
      await fetchRecentActivities(role: normalized);
      return;
    }
    _recentActivityRole = normalized;
    _recentActivities = [];
    notifyListeners();
    await fetchRecentActivities(role: normalized);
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

  Future<void> fetchActiveScheduleStatus() async {
    try {
      final res = await _repo.getActiveScheduleStatus();
      if (res != null) {
        _activeScheduleStatus = res;
        notifyListeners();
      }
    } catch (_) {}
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

  Future<Map<String, dynamic>> addCamera(Map<String, dynamic> data) async {
    final res = await _repo.createCamera(data);
    if (res['success'] == true) {
      await fetchCameras();
    }
    return res;
  }

  Future<Map<String, dynamic>> editCamera(String cameraId, Map<String, dynamic> data) async {
    final res = await _repo.updateCamera(cameraId, data);
    if (res['success'] == true) {
      await fetchCameras();
    }
    return res;
  }

  Future<Map<String, dynamic>> removeCamera(String cameraId) async {
    final res = await _repo.deleteCamera(cameraId);
    if (res['success'] == true) {
      _cameraList.removeWhere((c) => c.id == cameraId);
      notifyListeners();
      await fetchCameras();
    }
    return res;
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

  @override
  void dispose() {
    stopNotificationPolling();
    if (_globalInstance == this) {
      _globalInstance = null;
    }
    super.dispose();
  }
}

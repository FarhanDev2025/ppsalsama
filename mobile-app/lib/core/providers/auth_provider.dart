// lib/core/providers/auth_provider.dart
// State management untuk otentikasi, session, & peran pengguna

import 'package:flutter/material.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';
import '../network/dio_client.dart';
import 'presensi_provider.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  pending,
  error,
}

class AuthProvider with ChangeNotifier {
  final AuthRepository _repo = AuthRepository();

  AuthStatus _status = AuthStatus.initial;
  UserModel? _currentUser;
  String? _errorMessage;
  bool _isLoading = false;

  AuthStatus get status => _status;
  UserModel? get currentUser => _currentUser;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isPending => _status == AuthStatus.pending;

  // ── Inisialisasi & Cek Sesi Tersimpan
  Future<void> checkAuth() async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      final hasToken = await _repo.hasValidToken();
      if (!hasToken) {
        _status = AuthStatus.unauthenticated;
        notifyListeners();
        return;
      }

      final token = await DioClient.getToken();
      if (token != null && token.isNotEmpty) {
        DioClient().setToken(token);
      }

      final savedUser = await _repo.getSavedUser();
      if (savedUser != null) {
        _currentUser = savedUser;
        _status = savedUser.isPending ? AuthStatus.pending : AuthStatus.authenticated;
        notifyListeners();
        // Background silent refresh profile dari server agar data selalu fresh & tersinkron
        try {
          final fresh = await _repo.fetchProfile();
          _currentUser = fresh;
          notifyListeners();
        } catch (_) {}
        return;
      }

      // Fetch profile dari server jika local storage kosong
      final fetchedUser = await _repo.fetchProfile();
      _currentUser = fetchedUser;
      if (fetchedUser.isPending) {
        _status = AuthStatus.pending;
      } else {
        _status = AuthStatus.authenticated;
      }
    } catch (_) {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  // ── Refresh Profile dari Server & Perbarui State
  Future<UserModel> refreshProfile() async {
    _setLoading(true);
    try {
      final user = await _repo.fetchProfile();
      _currentUser = user;
      _status = user.isPending ? AuthStatus.pending : AuthStatus.authenticated;
      notifyListeners();
      return user;
    } finally {
      _setLoading(false);
    }
  }

  // ── Update Profile Pengguna (Email, Nama, HP, Foto) & Sinkron State
  Future<UserModel> updateUserProfile({
    String? namaLengkap,
    String? email,
    String? phone,
    String? fotoProfil,
  }) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final user = await _repo.updateProfile(
        namaLengkap: namaLengkap,
        email: email,
        noTelepon: phone,
        fotoProfil: fotoProfil,
      );
      _currentUser = user;
      _status = user.isPending ? AuthStatus.pending : AuthStatus.authenticated;
      notifyListeners();
      return user;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // ── Login
  Future<bool> login(String identifier, String password, {String? role}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final res = await _repo.login(identifier, password, role: role);
      _currentUser = res.user;

      if (res.user.isPending) {
        _status = AuthStatus.pending;
      } else {
        _status = AuthStatus.authenticated;
      }
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _status = AuthStatus.error;
      _setLoading(false);
      return false;
    }
  }

  // ── Register (Dengan Persetujuan Admin - Tanpa OTP)
  Future<bool> register({
    required String namaLengkap,
    required String email,
    required String password,
    required String role,
    required String phone,
    String? tempatLahir,
    String? tanggalLahir,
    String? jenisKelamin,
    String? alamat,
    String? nomorHpWali,
    String? identitasId,
    String? anakNis,
    String? username,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final res = await _repo.register(
        namaLengkap: namaLengkap,
        email: email,
        password: password,
        role: role,
        phone: phone,
        tempatLahir: tempatLahir,
        tanggalLahir: tanggalLahir,
        jenisKelamin: jenisKelamin,
        alamat: alamat,
        nomorHpWali: nomorHpWali,
        identitasId: identitasId,
        anakNis: anakNis,
        username: username,
      );

      // Status pendaftaran baru adalah pending
      _status = AuthStatus.pending;
      if (res['user'] != null) {
        _currentUser = UserModel.fromJson(res['user'] as Map<String, dynamic>);
      }
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _status = AuthStatus.error;
      _setLoading(false);
      return false;
    }
  }

  // ── Lupa Password: Kirim OTP 6-Digit via Gmail SMTP
  Future<String> forgotPassword(String email) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final msg = await _repo.forgotPassword(email);
      _setLoading(false);
      return msg;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _setLoading(false);
      rethrow;
    }
  }

  // ── Verifikasi Kode OTP (Step 2)
  Future<bool> verifyOtpStep(String email, String otp) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final valid = await _repo.verifyOtpStep(email, otp);
      _setLoading(false);
      return valid;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _setLoading(false);
      rethrow;
    }
  }

  // ── Reset Password Baru dengan OTP (Step 3)
  Future<String> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final msg = await _repo.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      );
      _setLoading(false);
      return msg;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _setLoading(false);
      rethrow;
    }
  }

  // ── Logout Manual
  Future<void> logout() async {
    PresensiProvider.stopGlobalNotificationPolling();
    _setLoading(true);
    await _repo.logout();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    _setLoading(false);
  }

  // ── Auto-Logout Paksa saat HTTP 401 Unauthorized (Token Kedaluwarsa / Tidak Valid)
  Future<void> handleSessionExpired() async {
    PresensiProvider.stopGlobalNotificationPolling();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    _isLoading = false;
    _errorMessage = null;
    DioClient().clearToken();
    notifyListeners();
    await DioClient().purgeLocalAuthData();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}


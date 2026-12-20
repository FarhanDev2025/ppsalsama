// lib/data/repositories/auth_repository.dart
// Repository untuk manajemen autentikasi (login, register, logout, get profile)

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/user_model.dart';

class AuthRepository {
  final DioClient _client = DioClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  // ── Login
  Future<AuthResponse> login(String identifier, String password, {String? role}) async {
    try {
      final trimmed = identifier.trim();
      final response = await _client.post(
        '/auth/login',
        data: {
          'username': trimmed,
          'email': trimmed,
          'identifier': trimmed,
          'login_identifier': trimmed,
          'password': password,
          if (role != null && role.isNotEmpty) 'role': role,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );

      final data = response.data as Map<String, dynamic>;
      final authResponse = AuthResponse.fromJson(data);

      // Simpan token ke SharedPreferences (sesuai instruksi utama)
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('access_token', authResponse.accessToken);
        await prefs.setString(AppConstants.keyAccessToken, authResponse.accessToken);
        await prefs.setString('token', authResponse.accessToken);
        if (authResponse.refreshToken != null) {
          await prefs.setString(AppConstants.keyRefreshToken, authResponse.refreshToken!);
          await prefs.setString('refresh_token', authResponse.refreshToken!);
        }
        await prefs.setString(AppConstants.keyUserProfile, jsonEncode(authResponse.user.toJson()));
      } catch (e) {
        debugPrint('[AuthRepo] Error saving to SharedPreferences: $e');
      }

      // Update token in-memory dan header default di DioClient
      DioClient().setToken(authResponse.accessToken);

      // Simpan token & user ke SecureStorage
      try {
        await _storage.write(
          key: AppConstants.keyAccessToken,
          value: authResponse.accessToken,
        );
        if (authResponse.refreshToken != null) {
          await _storage.write(
            key: AppConstants.keyRefreshToken,
            value: authResponse.refreshToken!,
          );
        }
        await _storage.write(
          key: AppConstants.keyUserProfile,
          value: jsonEncode(authResponse.user.toJson()),
        );
      } catch (e) {
        debugPrint('[AuthRepo] Error saving to SecureStorage: $e');
      }

      return authResponse;
    } on DioException catch (e) {
      final msg = _extractErrorMessage(e);
      throw Exception(msg);
    } catch (e) {
      throw Exception('Gagal login: ${e.toString()}');
    }
  }

  // ── Register (Dengan Persetujuan Admin - Tanpa OTP)
  Future<Map<String, dynamic>> register({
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
    try {
      final cleanUsername = (username != null && username.trim().isNotEmpty)
          ? username.trim()
          : email.split('@').first.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');

      final response = await _client.post(
        '/auth/register',
        data: {
          'nama_lengkap': namaLengkap.trim(),
          'email': email.trim(),
          'password': password,
          'role': role.toLowerCase().trim(),
          'no_telepon': phone.trim(),
          'phone': phone.trim(),
          if (tempatLahir != null && tempatLahir.isNotEmpty) 'tempat_lahir': tempatLahir.trim(),
          if (tanggalLahir != null && tanggalLahir.isNotEmpty) 'tanggal_lahir': tanggalLahir,
          if (jenisKelamin != null && jenisKelamin.isNotEmpty) 'jenis_kelamin': jenisKelamin.trim(),
          if (alamat != null && alamat.isNotEmpty) 'alamat': alamat.trim(),
          if (nomorHpWali != null && nomorHpWali.isNotEmpty) 'nomor_hp_wali': nomorHpWali.trim(),
          if (identitasId != null && identitasId.isNotEmpty) 'identitas_id': identitasId.trim(),
          if (anakNis != null && anakNis.isNotEmpty) 'anak_nis': anakNis.trim(),
          if (cleanUsername.isNotEmpty) 'username': cleanUsername,
        },
      );

      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final msg = _extractErrorMessage(e);
      throw Exception(msg);
    } catch (e) {
      throw Exception('Gagal registrasi: ${e.toString()}');
    }
  }

  // ── Lupa Password: Kirim OTP 6-Digit via Gmail SMTP (Expired 5 Menit)
  Future<String> forgotPassword(String email) async {
    try {
      final response = await _client.post(
        '/auth/forgot-password',
        data: {'email': email.trim()},
      );
      final data = response.data;
      if (data is Map && data['message'] != null) {
        return data['message'] as String;
      }
      return 'Kode OTP telah dikirim ke alamat email Anda (berlaku 5 menit).';
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e));
    } catch (e) {
      throw Exception('Gagal mengirim kode OTP: ${e.toString()}');
    }
  }

  // ── Verifikasi Kode OTP (Step 2)
  Future<bool> verifyOtpStep(String email, String otp) async {
    try {
      await _client.post(
        '/auth/verify-otp-step',
        data: {
          'email': email.trim(),
          'otp': otp.trim(),
        },
      );
      return true;
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e));
    } catch (e) {
      throw Exception('Kode OTP tidak valid atau kedaluwarsa: ${e.toString()}');
    }
  }

  // ── Reset Password Baru dengan OTP (Step 3)
  Future<String> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    try {
      final response = await _client.post(
        '/auth/verify-otp',
        data: {
          'email': email.trim(),
          'otp': otp.trim(),
          'new_password': newPassword,
        },
      );
      final data = response.data;
      if (data is Map && data['message'] != null) {
        return data['message'] as String;
      }
      return 'Kata sandi berhasil diperbarui. Silakan login kembali.';
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e));
    } catch (e) {
      throw Exception('Gagal mengatur ulang kata sandi: ${e.toString()}');
    }
  }

  // ── Ambil User Tersimpan di Local Storage
  Future<UserModel?> getSavedUser() async {
    try {
      final raw = await _storage.read(key: AppConstants.keyUserProfile);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return UserModel.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  // ── Cek apakah access token masih tersimpan
  Future<bool> hasValidToken() async {
    final token = await DioClient.getToken();
    return token != null && token.isNotEmpty;
  }

  // ── Fetch Profile Terkini dari Server
  Future<UserModel> fetchProfile() async {
    try {
      final response = await _client.get('/users/me');
      final user = UserModel.fromJson(response.data as Map<String, dynamic>);
      await _storage.write(
        key: AppConstants.keyUserProfile,
        value: jsonEncode(user.toJson()),
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_email', user.email);
        await prefs.setString(AppConstants.keyUserProfile, jsonEncode(user.toJson()));
      } catch (_) {}
      return user;
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e));
    }
  }

  // ── Update Profile Pengguna (Email, Nama, HP, Foto) & Sinkron Local Storage
  Future<UserModel> updateProfile({
    String? namaLengkap,
    String? email,
    String? noTelepon,
    String? fotoProfil,
  }) async {
    try {
      final cleanEmail = email?.trim().toLowerCase();
      final response = await _client.put(
        '/users/me',
        data: {
          if (namaLengkap != null) 'nama_lengkap': namaLengkap,
          'email': (cleanEmail != null && cleanEmail.isNotEmpty) ? cleanEmail : '',
          if (noTelepon != null) 'no_telepon': noTelepon.trim(),
          if (fotoProfil != null) 'foto_profil': fotoProfil,
        },
      );
      final data = response.data as Map<String, dynamic>;
      final user = UserModel.fromJson(data);

      // Simpan pembaruan JWT Access Token jika ada regenerasi token
      if (data['access_token'] != null && (data['access_token'] as String).isNotEmpty) {
        final newTok = data['access_token'] as String;
        DioClient().setToken(newTok);
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', newTok);
          await prefs.setString(AppConstants.keyAccessToken, newTok);
        } catch (_) {}
        await _storage.write(key: AppConstants.keyAccessToken, value: newTok);
      }

      // Simpan data terbaru ke Secure Storage & SharedPreferences
      await _storage.write(
        key: AppConstants.keyUserProfile,
        value: jsonEncode(user.toJson()),
      );

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_email', user.email);
        await prefs.setString(AppConstants.keyUserProfile, jsonEncode(user.toJson()));
      } catch (_) {}

      return user;
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e));
    }
  }

  // ── Logout
  Future<void> logout() async {
    try {
      DioClient().clearToken();
      await _storage.deleteAll();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('access_token');
        await prefs.remove(AppConstants.keyAccessToken);
        await prefs.remove('token');
        await prefs.remove('refresh_token');
        await prefs.remove(AppConstants.keyRefreshToken);
        await prefs.remove('user_email');
        await prefs.remove(AppConstants.keyUserProfile);
      } catch (_) {}
    } catch (_) {}
  }

  String _extractErrorMessage(DioException e) {
    if (e.response != null && e.response?.data != null) {
      if (e.response?.statusCode == 401) {
        final reqPath = e.requestOptions.path.toLowerCase();
        if (reqPath.contains('/auth/login') || reqPath.contains('/auth/token')) {
          return 'Email/Password salah. Silakan periksa kembali.';
        }
        return 'Sesi telah berakhir. Silakan login kembali.';
      }
      if (e.response?.data is Map) {
        final data = e.response!.data as Map;
        final detail = data['detail'];
        if (detail is String && detail.trim().isNotEmpty) return detail.trim();
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] != null) {
            return first['msg'].toString();
          }
          return detail.first.toString();
        }
        final msg = data['message'];
        if (msg is String && msg.trim().isNotEmpty) return msg.trim();
      } else if (e.response?.data is String && (e.response!.data as String).trim().isNotEmpty) {
        return (e.response!.data as String).trim();
      }
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Koneksi ke server timeout (${DioClient().currentHost}:8000). Pastikan server aktif.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Tidak dapat terhubung ke server backend (${DioClient().currentHost}:8000). Pastikan HP & laptop di Wi-Fi yang sama.';
    }
    return 'Terjadi kesalahan jaringan (${e.response?.statusCode ?? 'Unknown'}).';
  }
}

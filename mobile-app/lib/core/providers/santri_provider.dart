// lib/core/providers/santri_provider.dart
// Centralized Provider State Management untuk Data Santri & Sinkronisasi Face Enrollment AI

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../network/dio_client.dart';

class SantriProvider with ChangeNotifier {
  List<dynamic> _santriList = [];
  bool _isLoading = false;
  String? _error;

  List<dynamic> get santriList => _santriList;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Mengambil daftar santri dari backend dan memicu pembaruan state ke seluruh UI
  Future<void> fetchSantri({String? query, bool notify = true}) async {
    _isLoading = true;
    if (notify) notifyListeners();

    try {
      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }

      final res = await DioClient().get('/santri/', queryParameters: params);
      if (res.data is Map && res.data['data'] is List) {
        _santriList = res.data['data'];
      } else if (res.data is List) {
        _santriList = res.data;
      } else {
        _santriList = [];
      }
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Memperbarui status registrasi wajah secara instan di state memori
  void updateFaceRegistered(int santriId, bool isRegistered) {
    final idx = _santriList.indexWhere((s) => s['id'] == santriId);
    if (idx != -1) {
      final updated = Map<String, dynamic>.from(_santriList[idx]);
      updated['face_registered'] = isRegistered;
      _santriList[idx] = updated;
      notifyListeners();
    }
  }

  /// Eksekusi pendaftaran wajah biometrik ArcFace terpusat
  Future<bool> enrollFace({
    required int santriId,
    required File imageFile,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          imageFile.path,
          filename: 'face_enrollment_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      });

      final res = await DioClient().post(
        '/face-enrollment/$santriId/upload',
        data: formData,
      );

      if (res.statusCode == 200 || res.statusCode == 201) {
        // Update memori secara instan
        updateFaceRegistered(santriId, true);
        // Refresh penuh dari server
        await fetchSantri(notify: true);
        return true;
      }
      return false;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Hapus biometrik wajah santri secara terpusat dan sinkronkan status
  Future<bool> deleteFace(int santriId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final res = await DioClient().delete('/face-enrollment/$santriId');
      if (res.statusCode == 200 || res.statusCode == 204) {
        updateFaceRegistered(santriId, false);
        try {
          await fetchSantri(notify: true);
        } catch (_) {}
        return true;
      }
      return false;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Ambil status pendaftaran wajah akun pengguna saat ini atau santri tertentu
  Future<Map<String, dynamic>?> getFaceStatus([int? santriId]) async {
    try {
      final endpoint = santriId != null
          ? '/face-enrollment/$santriId/status'
          : '/face-enrollment/me/status';
      final res = await DioClient().get(endpoint);
      if (res.data is Map<String, dynamic>) {
        return res.data;
      } else if (res.data is Map) {
        return Map<String, dynamic>.from(res.data);
      }
    } catch (_) {}
    return null;
  }

  /// Hapus santri dari state memori seketika
  void removeSantri(int santriId) {
    _santriList.removeWhere((s) => s['id'] == santriId || s['id'].toString() == santriId.toString());
    notifyListeners();
  }
}


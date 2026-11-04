// lib/core/network/dio_client.dart
// Dio HTTP Client dengan konfigurasi jaringan lokal otomatis, JWT interceptor, refresh token, & error handling

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';

class DioClient {
  static final DioClient _instance = DioClient._internal();
  factory DioClient() => _instance;

  late final Dio _dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static String? _inMemoryToken;

  /// Update token secara langsung di memori dan header default instance
  void setToken(String token) {
    _inMemoryToken = token.trim();
    final authHeader = _inMemoryToken!.startsWith('Bearer ')
        ? _inMemoryToken!
        : 'Bearer $_inMemoryToken';
    _dio.options.headers['Authorization'] = authHeader;
    debugPrint('[DIO] Token set in memory: ${authHeader.substring(0, authHeader.length > 20 ? 20 : authHeader.length)}...');
  }

  /// Hapus token saat logout
  void clearToken() {
    _inMemoryToken = null;
    _dio.options.headers.remove('Authorization');
    debugPrint('[DIO] Token cleared from memory and default headers');
  }

  /// Ambil token autentikasi JWT dari SharedPreferences (dengan fallback in-memory & SecureStorage)
  static Future<String?> getToken() async {
    // 1. Cek in-memory token (paling cepat & aman)
    if (_inMemoryToken != null && _inMemoryToken!.isNotEmpty) {
      return _inMemoryToken;
    }

    // 2. Ambil dari SharedPreferences (sesuai instruksi utama)
    try {
      final prefs = await SharedPreferences.getInstance();
      final spToken = prefs.getString('access_token') ??
          prefs.getString(AppConstants.keyAccessToken) ??
          prefs.getString('token') ??
          prefs.getString('jwt_token');
      if (spToken != null && spToken.trim().isNotEmpty) {
        _inMemoryToken = spToken.trim();
        return _inMemoryToken;
      }
    } catch (e) {
      debugPrint('[DIO] Error reading token from SharedPreferences: $e');
    }

    // 3. Fallback ke FlutterSecureStorage jika ada
    try {
      const storage = FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true),
      );
      final secToken = await storage.read(key: AppConstants.keyAccessToken);
      if (secToken != null && secToken.trim().isNotEmpty) {
        _inMemoryToken = secToken.trim();
        // Sinkronkan ke SharedPreferences agar request berikutnya langsung cepat
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', _inMemoryToken!);
          await prefs.setString(AppConstants.keyAccessToken, _inMemoryToken!);
        } catch (_) {}
        return _inMemoryToken;
      }
    } catch (e) {
      debugPrint('[DIO] Error reading token from SecureStorage: $e');
    }

    return null;
  }

  DioClient._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: Duration(seconds: AppConstants.connectTimeout),
        receiveTimeout: Duration(seconds: AppConstants.receiveTimeout),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // 1. Fallback Network Interceptor
    _dio.interceptors.add(_NetworkFallbackInterceptor(_dio));

    // 2. Interceptor JWT Auth Token Otomatis (InterceptorsWrapper)
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Lewati endpoint auth publik yang tidak membutuhkan token
          final isPublicAuth = options.path.contains('/auth/login') ||
              options.path.contains('/auth/register') ||
              options.path.contains('/auth/forgot-password') ||
              options.path.contains('/auth/reset-password') ||
              options.path.contains('/auth/verify-otp') ||
              options.path.contains('/auth/roles') ||
              options.path.contains('/health');

          if (!isPublicAuth) {
            final token = await getToken();
            if (token != null && token.isNotEmpty) {
              final authHeader = token.startsWith('Bearer ') ? token : 'Bearer $token';
              options.headers['Authorization'] = authHeader;
              debugPrint('[DIO Interceptor] Injected Authorization Header for: ${options.method} ${options.path}');
            } else {
              debugPrint('[DIO Interceptor Warning] Token belum tersedia untuk request: ${options.method} ${options.path}');
            }
          }
          return handler.next(options);
        },
        onError: (err, handler) async {
          if (err.response?.statusCode == 401) {
            debugPrint('[DIO Interceptor 401] Unauthorized on ${err.requestOptions.path}');
            // Coba lakukan refresh token jika 401
            try {
              final refreshed = await _handleTokenRefresh();
              if (refreshed) {
                final newToken = await getToken();
                if (newToken != null && newToken.isNotEmpty) {
                  final opts = err.requestOptions;
                  opts.headers['Authorization'] = 'Bearer $newToken';
                  final response = await _dio.fetch(opts);
                  return handler.resolve(response);
                }
              }
            } catch (_) {}
          }
          return handler.next(err);
        },
      ),
    );

    // 3. Logger Interceptor
    _dio.interceptors.add(LogInterceptor(
      requestBody: true,
      responseBody: true,
      logPrint: (obj) => debugPrint('[DIO] $obj'),
    ));

    // Auto-load saved custom host if configured
    initCustomBaseUrl();
  }

  Future<bool> _handleTokenRefresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? refreshToken = prefs.getString(AppConstants.keyRefreshToken) ??
          prefs.getString('refresh_token');

      refreshToken ??= await _storage.read(key: AppConstants.keyRefreshToken);

      if (refreshToken != null && refreshToken.isNotEmpty) {
        final res = await _dio.post(
          '/auth/refresh',
          data: {'refresh_token': refreshToken},
        );

        final newAccess = res.data['data']?['access_token'] ?? res.data['access_token'];
        final newRefresh = res.data['data']?['refresh_token'] ?? res.data['refresh_token'];

        if (newAccess != null && (newAccess as String).isNotEmpty) {
          setToken(newAccess);
          await prefs.setString('access_token', newAccess);
          await prefs.setString(AppConstants.keyAccessToken, newAccess);
          await _storage.write(key: AppConstants.keyAccessToken, value: newAccess);

          if (newRefresh != null && (newRefresh as String).isNotEmpty) {
            await prefs.setString('refresh_token', newRefresh);
            await prefs.setString(AppConstants.keyRefreshToken, newRefresh);
            await _storage.write(key: AppConstants.keyRefreshToken, value: newRefresh);
          }
          debugPrint('[DIO] Token refreshed successfully');
          return true;
        }
      }
    } catch (e) {
      debugPrint('[DIO] Refresh token failed: $e');
    }
    return false;
  }

  Dio get dio => _dio;

  // ── Network IP Configuration Helpers
  Future<void> initCustomBaseUrl() async {
    try {
      final savedHost = await _storage.read(key: AppConstants.keyServerHost);
      if (savedHost != null && savedHost.trim().isNotEmpty) {
        final host = savedHost.trim();
        // Jika terdapat sisa cache host lama atau localhost, reset ke default Wi-Fi (10.10.1.72)
        if (host == '10.110.22.57' || host == '10.26.158.57' || host == '127.0.0.1' || host == 'localhost') {
          _dio.options.baseUrl = AppConstants.apiBaseUrl;
          await _storage.delete(key: AppConstants.keyServerHost);
          debugPrint('[DIO] Cleared old host cache ($host), reset to default: ${_dio.options.baseUrl}');
        } else {
          _dio.options.baseUrl = 'http://$host:8000${AppConstants.apiVersion}';
          debugPrint('[DIO] Loaded custom base URL: ${_dio.options.baseUrl}');
        }
      }
    } catch (e) {
      debugPrint('[DIO] Error loading custom base URL: $e');
    }
  }

  String get currentBaseUrl => _dio.options.baseUrl;

  String get currentHost {
    final uri = Uri.tryParse(_dio.options.baseUrl);
    return uri?.host ?? AppConstants.defaultHost;
  }

  Future<void> setServerHost(String host, {int port = 8000}) async {
    final cleanHost = host.trim().replaceAll('http://', '').replaceAll('https://', '').split(':')[0].split('/')[0];
    final newBaseUrl = 'http://$cleanHost:$port${AppConstants.apiVersion}';
    _dio.options.baseUrl = newBaseUrl;
    await _storage.write(key: AppConstants.keyServerHost, value: cleanHost);
    debugPrint('[DIO] Base URL updated to: $newBaseUrl');
  }

  Future<bool> testConnection(String host, {int port = 8000}) async {
    final cleanHost = host.trim().replaceAll('http://', '').replaceAll('https://', '').split(':')[0].split('/')[0];
    final testDio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 4),
    ));
    try {
      final res = await testDio.get('http://$cleanHost:$port/health');
      return res.statusCode == 200;
    } catch (_) {
      try {
        final res = await testDio.get('http://$cleanHost:$port/api/v1/auth/roles');
        return res.statusCode == 200;
      } catch (_) {
        return false;
      }
    }
  }

  // ── Convenience methods
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      _dio.get<T>(path, queryParameters: queryParameters, options: options);

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      _dio.post<T>(path, data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Options? options,
  }) =>
      _dio.put<T>(path, data: data, options: options);

  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Options? options,
  }) =>
      _dio.patch<T>(path, data: data, options: options);

  Future<Response<T>> delete<T>(
    String path, {
    Options? options,
  }) =>
      _dio.delete<T>(path, options: options);

  Future<Response<T>> postMultipart<T>(
    String path, {
    required FormData formData,
  }) =>
      _dio.post<T>(path, data: formData);
}

// Interceptor lama digantikan oleh InterceptorsWrapper di atas

// ── Network Fallback Interceptor — auto switch if localhost is mistakenly used
class _NetworkFallbackInterceptor extends Interceptor {
  final Dio _dio;
  _NetworkFallbackInterceptor(this._dio);

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final isConnError = err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.error is SocketException ||
        (err.message != null && err.message!.toLowerCase().contains('connection refused'));

    final alreadyRetried = err.requestOptions.extra['retried_fallback'] == true;

    if (isConnError && !alreadyRetried) {
      final currentBaseUrl = _dio.options.baseUrl;
      final isLocalhost = currentBaseUrl.contains('localhost') || currentBaseUrl.contains('127.0.0.1');

      // Tentukan target fallback: jika gagal di localhost/127.0.0.1 -> alihkan ke Wi-Fi (10.10.1.72).
      // Sebaliknya jika gagal di Wi-Fi -> alihkan ke 127.0.0.1 (USB adb reverse).
      final newHost = isLocalhost ? AppConstants.lanHost : '127.0.0.1';
      final newBaseUrl = 'http://$newHost:8000${AppConstants.apiVersion}';

      debugPrint('[DIO Fallback] Mengalihkan baseUrl dari $currentBaseUrl ke $newBaseUrl');
      _dio.options.baseUrl = newBaseUrl;

      final reqOptions = err.requestOptions;
      reqOptions.extra['retried_fallback'] = true;

      String newUriStr = reqOptions.uri.toString()
          .replaceAll(RegExp(r'http://[0-9.]+:\d+'), 'http://$newHost:8000');

      try {
        final newOptions = Options(
          method: reqOptions.method,
          headers: reqOptions.headers,
          responseType: reqOptions.responseType,
          contentType: reqOptions.contentType,
          extra: reqOptions.extra,
        );

        final retryResponse = await _dio.request(
          newUriStr,
          data: reqOptions.data,
          queryParameters: reqOptions.queryParameters,
          options: newOptions,
        );
        return handler.resolve(retryResponse);
      } catch (retryErr) {
        if (retryErr is DioException) {
          return handler.next(retryErr);
        }
      }
    }

    handler.next(err);
  }
}

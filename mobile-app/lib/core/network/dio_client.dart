// lib/core/network/dio_client.dart
// Dio HTTP Client dengan konfigurasi jaringan lokal otomatis, JWT interceptor, refresh token, & error handling

import 'dart:async';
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
  String? get currentToken => _inMemoryToken;
  VoidCallback? _onUnauthorized;
  Completer<bool>? _refreshCompleter;
  bool _isHandlingUnauthorized = false;
  DateTime? _lastUnauthorizedAt;

  /// Daftarkan callback auto-logout global saat menerima HTTP 401 Unauthorized
  void setUnauthorizedHandler(VoidCallback callback) {
    _onUnauthorized = callback;
  }

  /// Update token secara langsung di memori dan header default instance
  void setToken(String token) {
    _inMemoryToken = token.trim();
    _isHandlingUnauthorized = false;
    _lastUnauthorizedAt = null;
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

  /// Hapus seluruh token & profil sesi lokal dari memory, SharedPreferences, dan SecureStorage
  Future<void> purgeLocalAuthData() async {
    clearToken();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('access_token');
      await prefs.remove(AppConstants.keyAccessToken);
      await prefs.remove('token');
      await prefs.remove('jwt_token');
      await prefs.remove('auth_token');
      await prefs.remove('refresh_token');
      await prefs.remove(AppConstants.keyRefreshToken);
      await prefs.remove('user_email');
      await prefs.remove(AppConstants.keyUserProfile);
    } catch (e) {
      debugPrint('[DIO] Error clearing SharedPreferences auth keys: $e');
    }

    try {
      await _storage.delete(key: AppConstants.keyAccessToken);
      await _storage.delete(key: AppConstants.keyRefreshToken);
      await _storage.delete(key: AppConstants.keyUserProfile);
    } catch (e) {
      debugPrint('[DIO] Error clearing SecureStorage auth keys: $e');
    }
  }

  Future<void> _forceSessionLogout() async {
    final now = DateTime.now();
    final withinCooldown = _lastUnauthorizedAt != null &&
        now.difference(_lastUnauthorizedAt!) < const Duration(seconds: 2);
    if (_isHandlingUnauthorized || withinCooldown) {
      await purgeLocalAuthData();
      return;
    }

    _isHandlingUnauthorized = true;
    _lastUnauthorizedAt = now;

    try {
      await purgeLocalAuthData();
      debugPrint('[DIO Interceptor 401] Token tidak valid / kedaluwarsa. Memicu auto-logout...');
      final handler = _onUnauthorized;
      if (handler != null) {
        try {
          handler();
        } catch (e) {
          debugPrint('[DIO] Error running unauthorized handler: $e');
        }
      }
    } finally {
      _isHandlingUnauthorized = false;
    }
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
            final reqPath = err.requestOptions.path.toLowerCase();
            final isPublicAuthFailure = reqPath.contains('/auth/login') ||
                reqPath.contains('/auth/token') ||
                reqPath.contains('/auth/register') ||
                reqPath.contains('/auth/forgot-password') ||
                reqPath.contains('/auth/reset-password') ||
                reqPath.contains('/auth/verify-otp');

            if (isPublicAuthFailure) {
              return handler.next(err);
            }

            debugPrint('[DIO Interceptor 401] Unauthorized on ${err.requestOptions.path}');

            final alreadyRetried = err.requestOptions.extra['retried_auth'] == true;
            if (reqPath.contains('/auth/refresh') || alreadyRetried) {
              await _forceSessionLogout();
              return handler.next(err);
            }

            // Coba refresh token sekali (tersinkronisasi agar request paralel tidak balapan)
            final refreshed = await _refreshTokenSafely();
            if (refreshed) {
              final newToken = await getToken();
              if (newToken != null && newToken.isNotEmpty) {
                try {
                  final opts = err.requestOptions;
                  opts.headers['Authorization'] = 'Bearer $newToken';
                  opts.extra['retried_auth'] = true;
                  final response = await _dio.fetch(opts);
                  return handler.resolve(response);
                } on DioException catch (retryErr) {
                  if (retryErr.response?.statusCode == 401) {
                    await _forceSessionLogout();
                  }
                  return handler.next(retryErr);
                } catch (_) {}
              }
            }

            // Refresh gagal / tidak ada refresh token -> hapus token lokal & arahkan ke Login
            await _forceSessionLogout();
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

  Future<bool> _refreshTokenSafely() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<bool>();
    try {
      final result = await _handleTokenRefresh();
      _refreshCompleter?.complete(result);
      return result;
    } catch (_) {
      _refreshCompleter?.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<bool> _handleTokenRefresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? refreshToken = prefs.getString(AppConstants.keyRefreshToken) ??
          prefs.getString('refresh_token');

      refreshToken ??= await _storage.read(key: AppConstants.keyRefreshToken);

      if (refreshToken != null && refreshToken.isNotEmpty) {
        // Gunakan Dio terpisah tanpa interceptor agar kegagalan refresh 401 tidak memicu rekursi
        final refreshDio = Dio(
          BaseOptions(
            baseUrl: _dio.options.baseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        );

        final res = await refreshDio.post(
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

  /// Normalisasi input IP/host/URL & port agar bebas double slash atau /api/v1/api/v1.
  static ({String host, int port}) normalizeServerTarget(String rawHost, {int fallbackPort = 8000}) {
    var trimmed = rawHost.trim();
    if (trimmed.isEmpty) {
      return (host: AppConstants.defaultHost, port: fallbackPort);
    }
    if (!trimmed.toLowerCase().startsWith('http://') &&
        !trimmed.toLowerCase().startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    final parsed = Uri.tryParse(trimmed);
    var host = (parsed?.host ?? '').trim();
    if (host.isEmpty) {
      host = rawHost
          .trim()
          .replaceAll(RegExp(r'^https?://', caseSensitive: false), '')
          .split('/')
          .first
          .split(':')
          .first
          .trim();
    }
    if (host.isEmpty) {
      host = AppConstants.defaultHost;
    }
    final port = (parsed != null && parsed.hasPort && parsed.port > 0)
        ? parsed.port
        : fallbackPort;
    return (host: host, port: port);
  }

  static String buildApiBaseUrl(String host, {int port = 8000}) {
    final norm = normalizeServerTarget(host, fallbackPort: port);
    final apiSuffix = AppConstants.apiVersion.startsWith('/')
        ? AppConstants.apiVersion
        : '/${AppConstants.apiVersion}';
    return 'http://${norm.host}:${norm.port}$apiSuffix';
  }

  // ── Network IP Configuration Helpers
  Future<void> initCustomBaseUrl() async {
    try {
      String? savedHost;
      String? savedPortStr;
      try {
        savedHost = await _storage.read(key: AppConstants.keyServerHost);
        savedPortStr = await _storage.read(key: AppConstants.keyServerPort);
      } catch (_) {}
      if (savedHost == null || savedHost.trim().isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        savedHost = prefs.getString(AppConstants.keyServerHost);
        savedPortStr ??= prefs.getString(AppConstants.keyServerPort);
      }
      final savedPort = int.tryParse((savedPortStr ?? '').trim()) ?? 8000;

      if (savedHost != null && savedHost.trim().isNotEmpty) {
        final norm = normalizeServerTarget(savedHost, fallbackPort: savedPort);
        // Bersihkan hanya sisa IP LAN lawas yang sudah usang; pertahankan 127.0.0.1 / localhost / 192.168.0.114!
        if (norm.host == '10.10.3.226' ||
            norm.host == '10.79.42.57' ||
            norm.host == '10.40.58.57' ||
            norm.host == '10.110.22.57' ||
            norm.host == '10.26.158.57' ||
            norm.host == '10.10.1.72' ||
            norm.host == '0.0.0.0') {
          _dio.options.baseUrl = AppConstants.apiBaseUrl;
          try {
            await _storage.delete(key: AppConstants.keyServerHost);
            await _storage.delete(key: AppConstants.keyServerPort);
          } catch (_) {}
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove(AppConstants.keyServerHost);
            await prefs.remove(AppConstants.keyServerPort);
          } catch (_) {}
          debugPrint('[DIO] Cleared stale LAN host cache (${norm.host}), using default: ${_dio.options.baseUrl}');
        } else {
          _dio.options.baseUrl = buildApiBaseUrl(norm.host, port: norm.port);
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
    return (uri != null && uri.host.isNotEmpty) ? uri.host : AppConstants.defaultHost;
  }

  int get currentPort {
    final uri = Uri.tryParse(_dio.options.baseUrl);
    return (uri != null && uri.hasPort && uri.port > 0) ? uri.port : 8000;
  }

  Future<void> setServerHost(String host, {int port = 8000}) async {
    final norm = normalizeServerTarget(host, fallbackPort: port);
    final newBaseUrl = buildApiBaseUrl(norm.host, port: norm.port);
    _dio.options.baseUrl = newBaseUrl;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyServerHost, norm.host);
      await prefs.setString(AppConstants.keyServerPort, norm.port.toString());
    } catch (_) {}
    try {
      await _storage.write(key: AppConstants.keyServerHost, value: norm.host);
      await _storage.write(key: AppConstants.keyServerPort, value: norm.port.toString());
    } catch (_) {}
    debugPrint('[DIO] Base URL updated to: $newBaseUrl');
  }

  Future<({bool success, String message})> testConnectionDetailed(String host, {int port = 8000}) async {
    final norm = normalizeServerTarget(host, fallbackPort: port);
    final targetRoot = 'http://${norm.host}:${norm.port}';
    final testDio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
    ));
    for (final endpoint in ['/health', '/']) {
      final url = '$targetRoot$endpoint';
      try {
        final res = await testDio.get(url);
        if (res.statusCode == 200) {
          return (
            success: true,
            message: 'Berhasil terhubung ke Backend ($targetRoot$endpoint -> HTTP 200 OK)',
          );
        }
      } on DioException catch (e) {
        final errText = e.message ?? e.error?.toString() ?? e.type.name;
        debugPrint('[DIO] testConnection failed on $url: ${e.type} - $errText');
        if (endpoint == '/') {
          return (
            success: false,
            message: 'Gagal terhubung ke $targetRoot (${e.type.name}: $errText)',
          );
        }
      } catch (e) {
        debugPrint('[DIO] testConnection unexpected error on $url: $e');
        if (endpoint == '/') {
          return (success: false, message: 'Gagal terhubung ke $targetRoot ($e)');
        }
      }
    }
    return (success: false, message: 'Backend di $targetRoot tidak mengembalikan HTTP 200 OK');
  }

  Future<bool> testConnection(String host, {int port = 8000}) async {
    final res = await testConnectionDetailed(host, port: port);
    return res.success;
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

// ── Network Fallback Interceptor — fallback aman dari 127.0.0.1 ke Wi-Fi LAN hanya jika berhasil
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
      final isLocalhost = currentBaseUrl.contains('localhost') ||
          currentBaseUrl.contains('127.0.0.1') ||
          currentBaseUrl.contains('10.0.2.2');

      final fallbackHost = isLocalhost ? AppConstants.lanHost : AppConstants.defaultHost;
      if (fallbackHost == AppConstants.defaultHost && isLocalhost) {
        return handler.next(err);
      }

      final curUri = Uri.tryParse(currentBaseUrl);
      final port = (curUri != null && curUri.hasPort && curUri.port > 0) ? curUri.port : 8000;
      final newBaseUrl = DioClient.buildApiBaseUrl(fallbackHost, port: port);

      final reqOptions = err.requestOptions;
      reqOptions.extra['retried_fallback'] = true;

      final newUriStr = reqOptions.uri.toString().replaceAll(
            RegExp(r'http://[^/]+:\d+'),
            'http://$fallbackHost:$port',
          );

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
        debugPrint('[DIO Fallback] Koneksi gagal, beralih ke $newBaseUrl');
        _dio.options.baseUrl = newBaseUrl;
        return handler.resolve(retryResponse);
      } catch (_) {
        // Tetap pertahankan baseUrl semula jika fallback juga gagal
      }
    }

    handler.next(err);
  }
}

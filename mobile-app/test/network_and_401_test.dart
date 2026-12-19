// test/network_and_401_test.dart
// Unit tests untuk memastikan konfigurasi IP Wi-Fi (192.168.0.114),
// larangan fallback ke localhost/127.0.0.1, dan interceptor 401 auto-logout.

import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pesantren_ai_mobile/core/constants/app_constants.dart';
import 'package:pesantren_ai_mobile/core/network/dio_client.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) onFetch;
  _MockHttpAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      onFetch(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DioClient client;
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    client = DioClient();
    originalAdapter = client.dio.httpClientAdapter;
    await client.initCustomBaseUrl();
    client.dio.options.baseUrl = AppConstants.apiBaseUrl;
    await client.purgeLocalAuthData();
  });

  tearDown(() async {
    client.dio.httpClientAdapter = originalAdapter;
    client.dio.options.baseUrl = AppConstants.apiBaseUrl;
    await client.purgeLocalAuthData();
  });

  test('Base URL default mengarah ke 127.0.0.1:8000 (USB adb reverse) dan lanHost 192.168.0.114', () {
    expect(AppConstants.defaultHost, equals('127.0.0.1'));
    expect(AppConstants.lanHost, equals('192.168.0.114'));
    expect(AppConstants.apiHost, equals('127.0.0.1'));
    expect(AppConstants.fallbackHost, equals('127.0.0.1'));
    expect(AppConstants.baseUrl, equals('http://127.0.0.1:8000'));
    expect(AppConstants.apiBaseUrl, equals('http://127.0.0.1:8000/api/v1'));
    expect(client.currentBaseUrl, equals('http://127.0.0.1:8000/api/v1'));
  });

  test('Normalisasi host/URL tidak menghasilkan slash ganda atau /api/v1 ganda', () {
    expect(
      DioClient.buildApiBaseUrl('http://192.168.0.114:8000/api/v1/'),
      equals('http://192.168.0.114:8000/api/v1'),
    );
    expect(
      DioClient.buildApiBaseUrl('127.0.0.1/', port: 8000),
      equals('http://127.0.0.1:8000/api/v1'),
    );
  });

  test('Connection error pada 192.168.0.114 TIDAK mengalihkan baseUrl ke 127.0.0.1', () async {
    await client.setServerHost('192.168.0.114', port: 8000);
    client.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
        message: 'Connection timeout test',
      );
    });

    await expectLater(
      () => client.get('/dashboard/stats'),
      throwsA(isA<DioException>()),
    );

    expect(client.currentBaseUrl, equals('http://192.168.0.114:8000/api/v1'));
    expect(client.currentHost, equals('192.168.0.114'));
  });

  test('Base URL 127.0.0.1 yang error mencoba fallback Wi-Fi 192.168.0.114 dan beralih jika berhasil', () async {
    client.dio.options.baseUrl = 'http://127.0.0.1:8000/api/v1';

    final requestedHosts = <String>[];
    client.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      requestedHosts.add(options.uri.host);
      if (options.uri.host == '127.0.0.1') {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'Connection refused on 127.0.0.1',
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'status': 'ok'}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    final response = await client.get('/health');
    expect(response.statusCode, equals(200));
    expect(requestedHosts, containsAllInOrder(['127.0.0.1', '192.168.0.114']));
    expect(client.currentHost, equals('192.168.0.114'));
  });

  test('HTTP 401 pada endpoint terproteksi menghapus token & memicu auto-logout satu kali', () async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'expired.jwt.token',
      'token': 'expired.jwt.token',
    });
    client.setToken('expired.jwt.token');

    int unauthorizedCallCount = 0;
    client.setUnauthorizedHandler(() {
      unauthorizedCallCount++;
    });

    client.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      return ResponseBody.fromString(
        jsonEncode({'detail': 'Could not validate credentials'}),
        401,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    await expectLater(
      Future.wait([
        client.get('/users/me'),
        client.get('/dashboard/stats'),
      ]),
      throwsA(isA<DioException>()),
    );

    expect(unauthorizedCallCount, equals(1));
    expect(await DioClient.getToken(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), isNull);
    expect(prefs.getString('token'), isNull);
  });

  test('HTTP 401 pada /auth/login TIDAK memicu auto-logout', () async {
    int unauthorizedCallCount = 0;
    client.setUnauthorizedHandler(() {
      unauthorizedCallCount++;
    });

    client.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      return ResponseBody.fromString(
        jsonEncode({'detail': 'Incorrect email or password'}),
        401,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    await expectLater(
      () => client.post('/auth/login', data: {'username': 'u', 'password': 'wrong'}),
      throwsA(isA<DioException>()),
    );

    expect(unauthorizedCallCount, equals(0));
  });
}


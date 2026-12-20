// test/guru_delete_test.dart
// Widget tests untuk memastikan fitur Hapus Guru berjalan di GuruCrudPage dan AdminUserManajemenPage.

import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pesantren_ai_mobile/core/constants/app_constants.dart';
import 'package:pesantren_ai_mobile/core/network/dio_client.dart';
import 'package:pesantren_ai_mobile/core/providers/auth_provider.dart';
import 'package:pesantren_ai_mobile/data/models/user_model.dart';
import 'package:pesantren_ai_mobile/presentation/admin/admin_user_manajemen_page.dart';
import 'package:pesantren_ai_mobile/presentation/crud/guru_crud_page.dart';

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

class _FakeAdminAuthProvider extends AuthProvider {
  final UserModel _admin = const UserModel(
    id: '1',
    username: 'admin',
    email: 'admin@pesantren.ac.id',
    role: 'admin',
    status: 'active',
    namaLengkap: 'Administrator Pondok',
    isApproved: true,
  );

  @override
  UserModel? get currentUser => _admin;

  @override
  AuthStatus get status => AuthStatus.authenticated;

  @override
  bool get isAuthenticated => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DioClient client;
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'access_token': 'test.jwt.token'});
    client = DioClient();
    originalAdapter = client.dio.httpClientAdapter;
    client.dio.options.baseUrl = AppConstants.apiBaseUrl;
    client.setToken('test.jwt.token');
  });

  tearDown(() async {
    client.dio.httpClientAdapter = originalAdapter;
    await client.purgeLocalAuthData();
  });

  testWidgets(
    'GuruCrudPage menampilkan tombol hapus, konfirmasi AlertDialog, memanggil DELETE /guru/{id}, memperbarui UI, dan menampilkan SnackBar',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final gurus = <Map<String, dynamic>>[
        {
          'id': 42,
          'user_id': 142,
          'nip': 'NIP-2026-042',
          'nama_lengkap': 'Ustadz Zaid Al-Faqih',
          'jenis_kelamin': 'laki-laki',
          'bidang_studi': 'Fiqih',
          'jenjang_kode': 'MA',
          'is_active': true,
        },
        {
          'id': 43,
          'user_id': 143,
          'nip': 'NIP-2026-043',
          'nama_lengkap': 'Ustadz Ahmad Dahlan',
          'jenis_kelamin': 'laki-laki',
          'bidang_studi': 'Tahfidz',
          'jenjang_kode': 'MTs',
          'is_active': true,
        },
      ];

      final deletedPaths = <String>[];
      client.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        final path = options.path;
        if (options.method == 'GET' && path.contains('/guru/')) {
          return ResponseBody.fromString(
            jsonEncode({'success': true, 'data': gurus}),
            200,
            headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
          );
        }
        if (options.method == 'GET' && path.contains('/jenjang/')) {
          return ResponseBody.fromString(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
          );
        }
        if (options.method == 'DELETE' && path.contains('/guru/42')) {
          deletedPaths.add(path);
          gurus.removeWhere((g) => g['id'] == 42);
          return ResponseBody.fromString(
            jsonEncode({'success': true, 'message': 'Guru berhasil dihapus'}),
            200,
            headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'detail': 'Not found'}),
          404,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: _FakeAdminAuthProvider(),
          child: const MaterialApp(
            home: GuruCrudPage(showBackButton: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ustadz Zaid Al-Faqih'), findsOneWidget);
      expect(find.text('Ustadz Ahmad Dahlan'), findsOneWidget);

      // Tap direct trash button on the first guru card
      final trashButtons = find.byIcon(Icons.delete_outline);
      expect(trashButtons, findsNWidgets(2));
      await tester.tap(trashButtons.first);
      await tester.pumpAndSettle();

      // AlertDialog confirmation appears
      expect(find.text('Hapus Data Guru'), findsOneWidget);
      expect(find.textContaining('Apakah Anda yakin ingin menghapus guru ini?'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(deletedPaths, contains('/guru/42'));
      expect(find.text('Ustadz Zaid Al-Faqih'), findsNothing);
      expect(find.text('Ustadz Ahmad Dahlan'), findsOneWidget);
      expect(find.text('Guru berhasil dihapus'), findsOneWidget);
      expect(errors, isEmpty, reason: 'Unexpected Flutter/overflow errors: $errors');
    },
  );

  testWidgets(
    'AdminUserManajemenPage menyediakan tombol hapus guru, menyembunyikan hapus akun sendiri, dan memperbarui list',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.binding.setSurfaceSize(const Size(380, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final users = <Map<String, dynamic>>[
        {
          'id': 1,
          'username': 'admin',
          'email': 'admin@pesantren.ac.id',
          'nama_lengkap': 'Administrator Pondok',
          'role': 'admin',
          'status': 'active',
        },
        {
          'id': 77,
          'username': 'guru_zaid',
          'email': 'zaid@pesantren.ac.id',
          'nama_lengkap': 'Ustadz Zaid Al-Faqih',
          'role': 'guru',
          'status': 'active',
        },
      ];

      final deletedPaths = <String>[];
      client.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        final path = options.path;
        if (options.method == 'GET' && path.contains('/users')) {
          return ResponseBody.fromString(
            jsonEncode({'success': true, 'data': users}),
            200,
            headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
          );
        }
        if (options.method == 'DELETE' && path.contains('/users/77')) {
          deletedPaths.add(path);
          users.removeWhere((u) => u['id'] == 77);
          return ResponseBody.fromString(
            jsonEncode({'success': true, 'message': 'User guru_zaid berhasil dihapus'}),
            200,
            headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'detail': 'Not found'}),
          404,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: _FakeAdminAuthProvider(),
          child: const MaterialApp(
            home: AdminUserManajemenPage(showBackButton: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Ustadz Zaid Al-Faqih'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      expect(find.text('Ustadz Zaid Al-Faqih'), findsOneWidget);

      // Only 1 trash icon (for guru_zaid), NOT for currently logged-in admin (id 1)
      final trashButtons = find.byIcon(Icons.delete_outline);
      expect(trashButtons, findsOneWidget);

      await tester.tap(trashButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Hapus Data Guru'), findsOneWidget);
      expect(find.textContaining('Apakah Anda yakin ingin menghapus guru ini?'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(deletedPaths, contains('/users/77'));
      expect(find.text('Ustadz Zaid Al-Faqih'), findsNothing);
      expect(find.text('Administrator Pondok'), findsOneWidget);
      expect(find.text('Guru berhasil dihapus'), findsOneWidget);
      expect(errors, isEmpty, reason: 'Unexpected Flutter/overflow errors: $errors');
    },
  );
}

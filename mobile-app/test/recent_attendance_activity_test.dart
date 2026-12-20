import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pesantren_ai_mobile/core/providers/presensi_provider.dart';
import 'package:pesantren_ai_mobile/presentation/home/widgets/recent_attendance_activity_card.dart';
import 'package:pesantren_ai_mobile/presentation/admin/admin_monitoring_presensi_page.dart';

class _FakeRecentPresensiProvider extends PresensiProvider {
  String _role = 'santri';
  final String _date = '2026-11-10';
  final List<String> requestedRoles = [];
  List<Map<String, dynamic>> _items = [
    {
      'id': 1,
      'role': 'santri',
      'santri_id': 11,
      'nama': 'Ahmad Santri Hari Ini',
      'santri_nis': '2026001',
      'kelas_nama': 'VIII A',
      'status': 'hadir',
      'tanggal': '2026-11-10',
      'waktu': '2026-11-10T07:05:00',
      'lokasi_kamera': 'Gerbang Utama AI',
      'similarity_score': 0.945,
      'metode': 'AI CCTV',
    },
  ];

  @override
  String get recentActivityRole => _role;

  @override
  String get recentActivityDate => _date;

  @override
  List<Map<String, dynamic>> get recentActivities => _items;

  @override
  bool get isLoadingRecentActivities => false;

  @override
  Future<void> setRecentActivityRole(String role) async {
    final normalized = role.trim().toLowerCase() == 'guru' ? 'guru' : 'santri';
    _role = normalized;
    requestedRoles.add(normalized);
    if (normalized == 'guru') {
      _items = [
        {
          'id': 2,
          'role': 'guru',
          'guru_id': 7,
          'nama': 'Ustadz Hasan Hari Ini',
          'nip': '19880101',
          'bidang_studi': 'Fiqih & Usul',
          'status': 'terlambat',
          'tanggal': '2026-11-10',
          'waktu': '2026-11-10T07:18:00',
          'metode': 'GPS Geofence',
        },
      ];
    } else {
      _items = [
        {
          'id': 1,
          'role': 'santri',
          'santri_id': 11,
          'nama': 'Ahmad Santri Hari Ini',
          'santri_nis': '2026001',
          'kelas_nama': 'VIII A',
          'status': 'hadir',
          'tanggal': '2026-11-10',
          'waktu': '2026-11-10T07:05:00',
          'lokasi_kamera': 'Gerbang Utama AI',
          'similarity_score': 0.945,
          'metode': 'AI CCTV',
        },
      ];
    }
    notifyListeners();
  }
}

void main() {
  testWidgets(
    'RecentAttendanceActivityCard shows today-only badge, toggles Santri/Guru, triggers Lihat Rekap, and avoids overflow at 320px',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fakeProvider = _FakeRecentPresensiProvider();
      String? openedRole;

      await tester.pumpWidget(
        ChangeNotifierProvider<PresensiProvider>.value(
          value: fakeProvider,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecentAttendanceActivityCard(
                  onOpenMonitoring: (role) => openedRole = role,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aktivitas Presensi Terkini'), findsOneWidget);
      expect(find.text('Hari Ini • 2026-11-10'), findsOneWidget);
      expect(find.text('Ahmad Santri Hari Ini'), findsOneWidget);
      expect(find.text('Tepat Waktu'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recent_toggle_guru')));
      await tester.pumpAndSettle();

      expect(fakeProvider.requestedRoles, contains('guru'));
      expect(find.text('Ustadz Hasan Hari Ini'), findsOneWidget);
      expect(find.text('Terlambat'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recent_lihat_rekap_btn')));
      await tester.pumpAndSettle();
      expect(openedRole, 'guru');

      expect(errors, isEmpty, reason: 'Unexpected Flutter/overflow errors: $errors');
    },
  );

  testWidgets(
    'AdminMonitoringPresensiPage time-range, status, and class filters query backend params cleanly on 320px viewport',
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

      final List<Map<String, dynamic>> requests = [];
      Future<dynamic> mockFetch(String path, Map<String, dynamic> params) async {
        requests.add({'path': path, 'params': Map<String, dynamic>.from(params)});
        if (path == '/kelas/') {
          return {
            'data': [
              {'id': 1, 'nama_kelas': 'VIII A'},
              {'id': 2, 'nama_kelas': 'IX B'},
            ],
          };
        }
        if (path == '/santri/') {
          return {
            'data': [
              {'id': 11, 'nama_lengkap': 'Ahmad Santri', 'nis': '2026001'},
            ],
          };
        }
        if (path == '/presensi-santri/') {
          final period = params['period'] ?? 'all';
          return {
            'data': [
              {
                'id': 101,
                'santri_id': 11,
                'santri_nama': 'Santri-$period',
                'kelas_nama': 'VIII A',
                'tanggal': '2026-11-10',
                'waktu_masuk': '2026-11-10T07:05:00',
                'status': params['status'] ?? 'tidak_hadir',
                'metode': 'ai_cctv',
              },
            ],
          };
        }
        if (path == '/presensi-guru/') {
          final period = params['period'] ?? 'all';
          return {
            'data': [
              {
                'id': 201,
                'guru_id': 7,
                'guru_nama': 'Guru-$period',
                'bidang_studi': 'Fiqih & Usul',
                'tanggal': '2026-11-10',
                'waktu': '2026-11-10T06:58:00',
                'status': params['status'] ?? 'hadir',
                'metode': 'gps_selfie',
              },
            ],
          };
        }
        return {'data': []};
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AdminMonitoringPresensiPage(
            showBackButton: true,
            initialTabIndex: 0,
            fetchHandler: mockFetch,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default renders Santri-all and both chip + badge for ALFA
      expect(find.text('Santri-all'), findsOneWidget);
      expect(find.text('ALFA'), findsAtLeastNWidgets(2));

      // Tap Hari Ini, Minggu Ini, Bulan Ini, Tahun Ini period chips on Santri tab
      for (final p in ['today', 'this_week', 'this_month', 'this_year']) {
        final chipFinder = find.byKey(Key('santri_period_$p'));
        await tester.ensureVisible(chipFinder);
        await tester.tap(chipFinder);
        await tester.pumpAndSettle();
        expect(find.text('Santri-$p'), findsOneWidget);
      }

      // Tap status ALFA chip -> sends 'tidak_hadir'
      final alfaChip = find.byKey(const Key('santri_status_tidak_hadir'));
      await tester.ensureVisible(alfaChip);
      await tester.tap(alfaChip);
      await tester.pumpAndSettle();

      // Switch to Presensi Guru tab & verify period chips
      await tester.tap(find.text('Presensi Guru'));
      await tester.pumpAndSettle();

      expect(find.text('Guru-all'), findsOneWidget);
      for (final p in ['today', 'this_week', 'this_month', 'this_year']) {
        final chipFinder = find.byKey(Key('guru_period_$p'));
        await tester.ensureVisible(chipFinder);
        await tester.tap(chipFinder);
        await tester.pumpAndSettle();
        expect(find.text('Guru-$p'), findsOneWidget);
      }

      final santriPeriods = requests
          .where((r) => r['path'] == '/presensi-santri/')
          .map((r) => (r['params'] as Map)['period'])
          .toList();
      final santriStatuses = requests
          .where((r) => r['path'] == '/presensi-santri/')
          .map((r) => (r['params'] as Map)['status'])
          .toList();
      final guruPeriods = requests
          .where((r) => r['path'] == '/presensi-guru/')
          .map((r) => (r['params'] as Map)['period'])
          .toList();

      expect(santriPeriods, containsAll(['all', 'today', 'this_week', 'this_month', 'this_year']));
      expect(santriStatuses, contains('tidak_hadir'));
      expect(guruPeriods, containsAll(['all', 'today', 'this_week', 'this_month', 'this_year']));
      expect(errors, isEmpty, reason: 'Unexpected Flutter/overflow errors: $errors');
    },
  );
}


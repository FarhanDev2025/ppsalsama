import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pesantren_ai_mobile/core/providers/presensi_provider.dart';
import 'package:pesantren_ai_mobile/presentation/home/widgets/rekap_absensi_global_card.dart';

class _FakePresensiProvider extends PresensiProvider {
  String _period = 'monthly';
  String? _date;
  int? _month;
  int? _year;
  String? _semester;
  String? _academicYear;
  String? lastCategoryQueried;
  String? lastAcademicYearQueried;
  String? lastSemesterQueried;
  int? lastMonthQueried;

  Map<String, dynamic> _summary = {
    'period': 'monthly',
    'period_label': 'Bulanan',
    'period_start': '2026-11-01',
    'period_end': '2026-11-10',
    'semester': 'Semester Ganjil (2026/2027)',
    'izin_pending': 3,
    'persen_hadir': 70.0,
    'persen_izin': 15.0,
    'persen_alfa': 10.0,
    'persen_sakit': 5.0,
    'rekap_hadir': 140,
    'rekap_izin': 30,
    'rekap_alfa': 20,
    'rekap_sakit': 10,
    'rekap_absensi': {
      'hadir': {'count': 140, 'unique_santri': 45, 'percentage': 70.0},
      'izin': {'count': 30, 'unique_santri': 12, 'percentage': 15.0},
      'alfa': {'count': 20, 'unique_santri': 8, 'percentage': 10.0},
      'sakit': {'count': 10, 'unique_santri': 5, 'percentage': 5.0},
    },
  };

  @override
  String get selectedRecapPeriod => _period;
  @override
  String? get selectedRecapDate => _date;
  @override
  int? get selectedRecapMonth => _month;
  @override
  int? get selectedRecapYear => _year;
  @override
  String? get selectedRecapSemester => _semester;
  @override
  String? get selectedRecapAcademicYear => _academicYear;
  @override
  bool get hasCustomRecapFilters =>
      _date != null ||
      _month != null ||
      _year != null ||
      _semester != null ||
      _academicYear != null;

  @override
  Map<String, dynamic>? get adminSummary => _summary;

  @override
  bool get isLoadingRecap => false;

  @override
  Future<void> setRecapPeriod(String period) async {
    _period = period;
    _date = null;
    if (period == 'daily') {
      _summary = {
        'period': 'daily',
        'period_label': 'Harian',
        'period_start': '2026-11-10',
        'period_end': '2026-11-10',
        'semester': 'Semester Ganjil (2026/2027)',
        'izin_pending': 1,
        'persen_hadir': 80.0,
        'persen_izin': 10.0,
        'persen_alfa': 5.0,
        'persen_sakit': 5.0,
        'rekap_hadir': 40,
        'rekap_izin': 5,
        'rekap_alfa': 2,
        'rekap_sakit': 3,
        'rekap_absensi': {
          'hadir': {'count': 40, 'unique_santri': 40, 'percentage': 80.0},
          'izin': {'count': 5, 'unique_santri': 5, 'percentage': 10.0},
          'alfa': {'count': 2, 'unique_santri': 2, 'percentage': 5.0},
          'sakit': {'count': 3, 'unique_santri': 3, 'percentage': 5.0},
        },
      };
    }
    notifyListeners();
  }

  @override
  Future<void> setRecapMonthFilter(int? month) async {
    _date = null;
    _month = month;
    if (month == 10) {
      _year = 2025;
      _semester = 'ganjil';
      _academicYear = '2025/2026';
      _period = 'monthly';
      _summary = {
        'period': 'monthly',
        'period_label': 'Bulanan',
        'period_start': '2025-10-01',
        'period_end': '2025-10-31',
        'semester': 'Semester Ganjil (2025/2026)',
        'izin_pending': 0,
        'persen_hadir': 60.0,
        'persen_izin': 20.0,
        'persen_alfa': 15.0,
        'persen_sakit': 5.0,
        'rekap_hadir': 60,
        'rekap_izin': 20,
        'rekap_alfa': 15,
        'rekap_sakit': 5,
        'rekap_absensi': {
          'hadir': {'count': 60, 'unique_santri': 30, 'percentage': 60.0},
          'izin': {'count': 20, 'unique_santri': 10, 'percentage': 20.0},
          'alfa': {'count': 15, 'unique_santri': 8, 'percentage': 15.0},
          'sakit': {'count': 5, 'unique_santri': 3, 'percentage': 5.0},
        },
      };
    }
    notifyListeners();
  }

  @override
  Future<void> setRecapSemesterFilter(String? semester) async {
    _date = null;
    _semester = semester;
    _period = 'yearly';
    _summary = {
      'period': 'yearly',
      'period_label': semester == 'genap' ? 'Semester Genap' : 'Semester Ganjil',
      'period_start': '2026-01-01',
      'period_end': '2026-06-30',
      'semester': semester == 'genap'
          ? 'Semester Genap (2025/2026)'
          : 'Semester Ganjil (2026/2027)',
      'izin_pending': 2,
      'persen_hadir': 85.0,
      'persen_izin': 5.0,
      'persen_alfa': 5.0,
      'persen_sakit': 5.0,
      'rekap_hadir': 170,
      'rekap_izin': 10,
      'rekap_alfa': 10,
      'rekap_sakit': 10,
      'rekap_absensi': {
        'hadir': {'count': 170, 'unique_santri': 50, 'percentage': 85.0},
        'izin': {'count': 10, 'unique_santri': 5, 'percentage': 5.0},
        'alfa': {'count': 10, 'unique_santri': 4, 'percentage': 5.0},
        'sakit': {'count': 10, 'unique_santri': 5, 'percentage': 5.0},
      },
    };
    notifyListeners();
  }

  @override
  Future<void> setRecapAcademicYearFilter(String? academicYear) async {
    _date = null;
    _academicYear = academicYear;
    _period = 'yearly';
    _summary = {
      'period': 'yearly',
      'period_label': 'TA ${academicYear ?? "2025/2026"}',
      'period_start': '2025-07-01',
      'period_end': '2026-06-30',
      'semester': 'TA ${academicYear ?? "2025/2026"} (Ganjil & Genap)',
      'izin_pending': 2,
      'persen_hadir': 90.0,
      'persen_izin': 4.0,
      'persen_alfa': 3.0,
      'persen_sakit': 3.0,
      'rekap_hadir': 90,
      'rekap_izin': 4,
      'rekap_alfa': 3,
      'rekap_sakit': 3,
      'rekap_absensi': {
        'hadir': {'count': 90, 'unique_santri': 45, 'percentage': 90.0},
        'izin': {'count': 4, 'unique_santri': 3, 'percentage': 4.0},
        'alfa': {'count': 3, 'unique_santri': 2, 'percentage': 3.0},
        'sakit': {'count': 3, 'unique_santri': 2, 'percentage': 3.0},
      },
    };
    notifyListeners();
  }

  @override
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
    lastCategoryQueried = category;
    lastMonthQueried = month ?? _month;
    lastSemesterQueried = semester ?? _semester;
    lastAcademicYearQueried = academicYear ?? _academicYear;
    return {
      'success': true,
      'category': category,
      'period': period ?? _period,
      'period_label': _period == 'daily' ? 'Harian' : 'Bulanan',
      'start_date': '2026-11-10',
      'end_date': '2026-11-10',
      'bulan': 'November',
      'tahun': 2026,
      'semester': 'Semester Ganjil (2026/2027)',
      'total': 1,
      'unique_santri': 1,
      'data': [
        {
          'id': 1,
          'santri_id': 11,
          'santri_nama': 'Muhammad Abdurrahman Al-Farisi',
          'santri_nis': '2026001',
          'kelas_nama': 'VIII A Putra Tahfidz',
          'status': category,
          'status_label': category == 'sakit' ? 'Sakit' : 'Hadir',
          'kategori': category,
          'tanggal': '2026-11-10',
          'tanggal_formatted': '10 November 2026',
          'hari': 'Selasa',
          'bulan': 'November',
          'bulan_angka': 11,
          'tahun': 2026,
          'semester': 'Semester Ganjil (2026/2027)',
          'semester_nama': 'Ganjil',
          'tahun_ajaran': '2026/2027',
          'waktu_masuk': '07:10',
          'lokasi_kamera': 'Kamera Gerbang Utama Pondok',
          'catatan': 'Demam ringan, istirahat di UKS',
        },
      ],
    };
  }
}

void main() {
  testWidgets('RekapAbsensiGlobalCard dynamic filter, 4 categories & drill-down sheet render without overflow at 320px', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = _FakePresensiProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<PresensiProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RekapAbsensiGlobalCard(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 4 periods & 4 separate categories present + interactive Tanggal/Bulan/Semester/Tahun Ajaran controls
    final dateBtn = find.byKey(const ValueKey('rekap_date_picker_btn'));
    final monthDrop = find.byKey(const ValueKey('rekap_month_dropdown'));
    final semesterDrop = find.byKey(const ValueKey('rekap_semester_dropdown'));
    final taDrop = find.byKey(const ValueKey('rekap_academic_year_dropdown'));

    expect(dateBtn, findsOneWidget);
    expect(monthDrop, findsOneWidget);
    expect(semesterDrop, findsOneWidget);
    expect(taDrop, findsOneWidget);

    // Verify Row 1 (Tanggal, Bulan, Semester) share same horizontal row and Row 2 (Tahun Ajaran) is below spanning full width left-to-right
    final dateRect = tester.getRect(dateBtn);
    final monthRect = tester.getRect(monthDrop);
    final semRect = tester.getRect(semesterDrop);
    final taRect = tester.getRect(taDrop);
    final semBoxRect = tester.getRect(find.ancestor(of: semesterDrop, matching: find.byType(Container)).first);
    final taBoxRect = tester.getRect(find.ancestor(of: taDrop, matching: find.byType(Container)).first);

    expect((dateRect.center.dy - monthRect.center.dy).abs(), lessThan(8.0));
    expect((monthRect.center.dy - semRect.center.dy).abs(), lessThan(8.0));
    expect(taRect.top, greaterThan(dateRect.bottom - 2.0));
    expect((taBoxRect.left - dateRect.left).abs(), lessThan(2.0));
    expect((taBoxRect.right - semBoxRect.right).abs(), lessThan(2.0));
    expect(taBoxRect.width, greaterThan(240.0));

    expect(find.text('Harian'), findsOneWidget);
    expect(find.text('Mingguan'), findsOneWidget);
    expect(find.text('Bulanan'), findsOneWidget);
    expect(find.text('Tahunan'), findsOneWidget);
    expect(find.text('HADIR'), findsOneWidget);
    expect(find.text('IZIN'), findsOneWidget);
    expect(find.text('ALFA'), findsOneWidget);
    expect(find.text('SAKIT'), findsOneWidget);
    expect(find.text('70%'), findsOneWidget);
    expect(find.text('5%'), findsOneWidget);

    // Switch filter to Harian -> percentages and santri counts update smoothly
    await tester.tap(find.text('Harian'));
    await tester.pumpAndSettle();
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('40 Santri'), findsOneWidget);
    expect(find.text('3 Santri'), findsOneWidget);

    // Change Bulan dropdown -> Oktober -> triggers fetch & animated update
    await tester.tap(find.byKey(const ValueKey('rekap_month_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oktober').last);
    await tester.pumpAndSettle();
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('2025-10-01 s/d 2025-10-31 • Semester Ganjil (2025/2026)'), findsOneWidget);

    // Click SAKIT category -> forwards active month/semester/academicYear to drill-down details
    await tester.tap(find.text('SAKIT'));
    await tester.pumpAndSettle();

    expect(provider.lastCategoryQueried, 'sakit');
    expect(provider.lastMonthQueried, 10);
    expect(provider.lastSemesterQueried, 'ganjil');
    expect(provider.lastAcademicYearQueried, '2025/2026');
    expect(find.text('Muhammad Abdurrahman Al-Farisi'), findsOneWidget);
    expect(find.text('Selasa, 10 November 2026'), findsOneWidget);
    expect(find.text('November'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('Semester Ganjil (2026/2027)'), findsWidgets);
  });
}


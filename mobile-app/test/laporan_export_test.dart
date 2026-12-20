import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesantren_ai_mobile/presentation/laporan/laporan_page.dart';

void main() {
  testWidgets(
    'LaporanPage renders filters (Harian, Mingguan, Bulanan, Semester), synced preview, and PDF/CSV export without overflow at 320px',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final summaryQueries = <Map<String, dynamic>>[];
      final exportCalls = <Map<String, dynamic>>[];

      Future<List<Map<String, dynamic>>> fakeKelas() async => [
            {'id': 1, 'nama_kelas': '7A Putra Tahfidz'},
            {'id': 2, 'nama_kelas': '8B Putri'},
          ];

      Future<Map<String, dynamic>> fakeSummary(Map<String, dynamic> query) async {
        summaryQueries.add(Map<String, dynamic>.from(query));
        final p = (query['period'] ?? 'harian').toString();
        final r = (query['role'] ?? 'santri').toString();

        if (p == 'harian') {
          return {
            'success': true,
            'metadata': {
              'period': 'harian',
              'period_label': 'Harian',
              'start_date': query['date'] ?? '2026-11-10',
              'end_date': query['date'] ?? '2026-11-10',
              'hari': 'Selasa',
              'bulan': 'November',
              'tahun': 2026,
              'semester': 'Semester Ganjil (2026/2027)',
              'kelas_nama': 'Semua Kelas',
            },
            'summary': {
              'total_records': 2,
              'hadir': 1,
              'izin': 0,
              'sakit': 1,
              'alfa': 0,
              'persentase_kehadiran': 50.0,
            },
            'columns': const [
              'No',
              'Hari',
              'Tanggal',
              'Bulan',
              'Tahun',
              'Semester',
              'Kelas',
              'Nama Guru',
              'NIS',
              'Nama Santri',
              'Jam Masuk',
              'Status',
              'Keterangan',
            ],
            'rows': [
              [
                1,
                'Selasa',
                '10-11-2026',
                'November',
                '2026',
                'Semester Ganjil (2026/2027)',
                '7A Putra Tahfidz',
                'Ustadz Ahmad Fauzi',
                '2026101',
                r == 'guru' ? 'Ustadz Ahmad Fauzi' : 'Ahmad Zidan',
                '07:15 WIB',
                'HADIR',
                'Kamera AI',
              ],
            ],
            'preview_rows': [
              {
                'No': 1,
                'Hari': 'Selasa',
                'Tanggal': '10-11-2026',
                'Bulan': 'November',
                'Tahun': '2026',
                'Semester': 'Semester Ganjil (2026/2027)',
                'Kelas': '7A Putra Tahfidz',
                'Nama Guru': 'Ustadz Ahmad Fauzi',
                'NIS': '2026101',
                'Nama Santri': 'Ahmad Zidan',
                'Jam Masuk': '07:15 WIB',
                'Status': 'HADIR',
                'Keterangan': 'Kamera AI',
              },
            ],
          };
        }

        return {
          'success': true,
          'metadata': {
            'period': p,
            'period_label': p == 'mingguan'
                ? 'Mingguan'
                : (p == 'bulanan' ? 'Bulanan' : 'Semester Ganjil'),
            'start_date': '2026-11-01',
            'end_date': '2026-11-30',
            'bulan': 'November',
            'tahun': query['year'] ?? 2026,
            'semester': 'Semester Ganjil (2026/2027)',
            'kelas_nama': 'Semua Kelas',
          },
          'summary': {
            'total_records': 10,
            'hadir': 8,
            'izin': 1,
            'sakit': 1,
            'alfa': 0,
            'persentase_kehadiran': 80.0,
          },
          'columns': const [
            'No',
            'Bulan',
            'Tahun',
            'Semester',
            'NIS',
            'Nama Santri',
            'Kelas',
            'Nama Guru',
            'Total Sesi',
            'Hadir',
            'Izin',
            'Sakit',
            'Alfa',
            '% Hadir',
          ],
          'rows': const [
            [
              1,
              'November',
              '2026',
              'Semester Ganjil (2026/2027)',
              '2026101',
              'Ahmad Zidan',
              '7A Putra Tahfidz',
              'Ustadz Ahmad Fauzi',
              10,
              8,
              1,
              1,
              0,
              '80.0%',
            ],
          ],
          'preview_rows': const [
            {
              'No': 1,
              'Bulan': 'November',
              'Tahun': '2026',
              'Semester': 'Semester Ganjil (2026/2027)',
              'NIS': '2026101',
              'Nama Santri': 'Ahmad Zidan',
              'Kelas': '7A Putra Tahfidz',
              'Nama Guru': 'Ustadz Ahmad Fauzi',
              'Hadir': 8,
              'Izin': 1,
              'Sakit': 1,
              'Alfa': 0,
              '% Hadir': '80.0%',
            },
          ],
        };
      }

      Future<List<int>> fakeExport(String format, Map<String, dynamic> query) async {
        exportCalls.add({'format': format, ...query});
        if (format == 'pdf') {
          return utf8.encode('%PDF-1.4\n%MockPDFContent\n%%EOF\n');
        }
        return utf8.encode(
          '"REKAPITULASI PRESENSI"\r\n'
          '"No","Hari","Tanggal","Bulan","Tahun","Semester","Kelas","Nama Guru","Nama Santri","Status"\r\n'
          '1,"Selasa","10-11-2026","November","2026","Semester Ganjil (2026/2027)","7A Putra Tahfidz","Ustadz Ahmad Fauzi","Ahmad Zidan","HADIR"\r\n',
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: LaporanPage(
            showBackButton: false,
            fetchKelasHandler: fakeKelas,
            fetchSummaryHandler: fakeSummary,
            exportHandler: fakeExport,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default Harian state & required controls present
      expect(find.byKey(const ValueKey('laporan_period_harian')), findsOneWidget);
      expect(find.byKey(const ValueKey('laporan_period_mingguan')), findsOneWidget);
      expect(find.byKey(const ValueKey('laporan_period_bulanan')), findsOneWidget);
      expect(find.byKey(const ValueKey('laporan_period_semester')), findsOneWidget);
      expect(find.byKey(const ValueKey('laporan_date_picker')), findsOneWidget);
      expect(find.text('Ahmad Zidan'), findsOneWidget);
      expect(summaryQueries.first['period'], 'harian');

      // Export PDF on Harian
      final pdfBtn = find.byKey(const ValueKey('laporan_export_pdf_btn'));
      await tester.ensureVisible(pdfBtn);
      await tester.tap(pdfBtn);
      await tester.pumpAndSettle();

      expect(exportCalls.last['format'], 'pdf');
      expect(exportCalls.last['period'], 'harian');
      expect(find.text('Berkas PDF Resmi Siap'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Switch to Semester & change period -> verify Semester dropdown appears & query params update
      await tester.ensureVisible(find.byKey(const ValueKey('laporan_period_semester')));
      await tester.tap(find.byKey(const ValueKey('laporan_period_semester')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('laporan_semester_dropdown')), findsOneWidget);
      expect(summaryQueries.last['period'], 'semester');
      expect(summaryQueries.last['semester_type'], isNotNull);

      // Export CSV while Semester filter active -> sends active semester filters
      final csvBtn = find.byKey(const ValueKey('laporan_export_csv_btn'));
      await tester.ensureVisible(csvBtn);
      await tester.tap(csvBtn);
      await tester.pumpAndSettle();

      expect(exportCalls.last['format'], 'csv');
      expect(exportCalls.last['period'], 'semester');
      expect(exportCalls.last['semester_type'], isNotNull);
      expect(find.text('Berkas CSV Siap Cetak'), findsOneWidget);
    },
  );
}


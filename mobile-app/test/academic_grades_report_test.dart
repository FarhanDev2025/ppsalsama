import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesantren_ai_mobile/presentation/academic/academic_grades_page.dart';
import 'package:pesantren_ai_mobile/presentation/prestasi/prestasi_poin_page.dart';

void main() {
  testWidgets(
    'AcademicGradesPage renders Parameter Laporan dropdowns, grade details, and synced PDF/CSV export without overflow at 320px',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final gradeQueries = <Map<String, dynamic>>[];
      final exportCalls = <Map<String, dynamic>>[];

      Future<List<Map<String, dynamic>>> fakeKelas() async => [
            {'id': 1, 'nama_kelas': '7A Putra Tahfidz'},
            {'id': 2, 'nama_kelas': '8B Putri'},
          ];

      Future<List<Map<String, dynamic>>> fakeMapel() async => [
            {'id': 10, 'kode': 'NHW01', 'nama': 'Nahwu Shorof'},
            {'id': 11, 'kode': 'TFS02', 'nama': 'Tafsir Al-Quran'},
          ];

      Future<Map<String, dynamic>> fakeGrades(Map<String, dynamic> query) async {
        gradeQueries.add(Map<String, dynamic>.from(query));
        final sem = (query['semester'] ?? 'all').toString();
        final kls = query['kelas']?.toString() ?? 'all';

        return {
          'success': true,
          'metadata': {
            'kelas': kls,
            'kelas_nama': kls == '1' ? '7A Putra Tahfidz' : 'Semua Kelas',
            'semester': sem,
            'semester_label': sem == 'ganjil'
                ? 'Semester Ganjil'
                : (sem == 'genap' ? 'Semester Genap' : 'Semua Semester'),
            'tahun_ajaran': query['tahun_ajaran'] ?? 'all',
            'tahun_ajaran_label': query['tahun_ajaran'] ?? 'Semua Tahun Ajaran',
            'mata_pelajaran': query['mata_pelajaran']?.toString() ?? 'all',
            'mata_pelajaran_nama': query['mata_pelajaran'] == 10 ? 'Nahwu Shorof' : 'Semua Mata Pelajaran',
          },
          'summary': {
            'total': 1,
            'total_catatan': 1,
            'rata_rata': 92.5,
            'tertinggi': 92.5,
            'terendah': 92.5,
          },
          'columns': const [
            'No',
            'NIS',
            'Nama Siswa',
            'Kelas',
            'Nama Guru',
            'Mata Pelajaran',
            'Kategori',
            'Semester',
            'Tahun Ajaran',
            'Nilai (Angka/Huruf)',
            'Tanggal',
            'Keterangan',
          ],
          'rows': const [
            [
              1,
              '2026101',
              'Ahmad Zidan',
              '7A Putra Tahfidz',
              'Ustadz Ahmad Fauzi',
              'Nahwu Shorof',
              'Nilai Ujian Semester 1',
              'Ganjil',
              '2026/2027',
              '92.5 (A)',
              '15-10-2026',
              'Sangat baik',
            ],
          ],
          'data': const [
            {
              'id': 1,
              'santri_id': 100,
              'santri_nama': 'Ahmad Zidan',
              'nama_siswa': 'Ahmad Zidan',
              'santri_nis': '2026101',
              'kelas_id': 1,
              'kelas_nama': '7A Putra Tahfidz',
              'mapel_id': 10,
              'mapel_nama': 'Nahwu Shorof',
              'mata_pelajaran': 'Nahwu Shorof',
              'guru_id': 5,
              'guru_nama': 'Ustadz Ahmad Fauzi',
              'nama_guru': 'Ustadz Ahmad Fauzi',
              'kategori_nilai': 'Nilai Ujian Semester 1',
              'semester': 'Ganjil',
              'tahun_ajaran': '2026/2027',
              'skor_nilai': 92.5,
              'nilai_huruf': 'A',
              'nilai_display': '92.5 (A)',
              'keterangan': 'Sangat baik',
              'tanggal': '2026-10-15',
            },
          ],
          'filters': {
            'tahun_ajaran_options': ['2027/2028', '2026/2027', '2025/2026'],
          },
        };
      }

      Future<List<int>> fakeExport(String format, Map<String, dynamic> query) async {
        exportCalls.add({'format': format, ...query});
        if (format == 'pdf') {
          return utf8.encode('%PDF-1.4\n%MockAcademicGradesPDF\n%%EOF\n');
        }
        return utf8.encode(
          '"REKAPITULASI LAPORAN NILAI AKADEMIK & UJIAN SANTRI"\r\n'
          '"No","NIS","Nama Siswa","Kelas","Nama Guru","Mata Pelajaran","Kategori","Semester","Tahun Ajaran","Nilai (Angka/Huruf)"\r\n'
          '1,"2026101","Ahmad Zidan","7A Putra Tahfidz","Ustadz Ahmad Fauzi","Nahwu Shorof","Nilai Ujian Semester 1","Ganjil","2026/2027","92.5 (A)"\r\n',
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: PrestasiPoinPage(
            showBackButton: false,
            forcedRole: 'admin',
            fetchKelasHandler: fakeKelas,
            fetchMapelHandler: fakeMapel,
            fetchGradesHandler: fakeGrades,
            exportHandler: fakeExport,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Parameter Laporan controls and cards rendered cleanly
      expect(find.text('Parameter Laporan'), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_kelas_dropdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_semester_dropdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_tahun_ajaran_dropdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_mapel_dropdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_export_pdf_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_export_csv_btn')), findsOneWidget);

      // Required JOINed fields visible in list cards
      expect(find.text('Ahmad Zidan'), findsOneWidget);
      expect(find.text('Mapel: Nahwu Shorof'), findsOneWidget);
      expect(find.text('Guru Pengampu: Ustadz Ahmad Fauzi'), findsOneWidget);
      expect(find.text('92.5 (A)'), findsOneWidget);

      // Export PDF from bottom bar
      await tester.tap(find.byKey(const ValueKey('academic_export_pdf_btn')));
      await tester.pumpAndSettle();
      expect(exportCalls.last['format'], 'pdf');
      expect(find.text('Berkas PDF Resmi Siap'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Select Kelas = 7A Putra Tahfidz & Semester = Ganjil -> triggers filtered fetch
      final kelasDropdown = find.descendant(
        of: find.byKey(const ValueKey('academic_kelas_dropdown')),
        matching: find.byType(DropdownButtonFormField<int?>),
      );
      await tester.ensureVisible(kelasDropdown);
      await tester.tap(kelasDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('7A Putra Tahfidz').last);
      await tester.pumpAndSettle();

      final semDropdown = find.descendant(
        of: find.byKey(const ValueKey('academic_semester_dropdown')),
        matching: find.byType(DropdownButtonFormField<String>),
      );
      await tester.ensureVisible(semDropdown);
      await tester.tap(semDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ganjil').last);
      await tester.pumpAndSettle();

      expect(gradeQueries.last['kelas'], 1);
      expect(gradeQueries.last['semester'], 'ganjil');

      // Export CSV with active filters
      await tester.tap(find.byKey(const ValueKey('academic_export_csv_btn')));
      await tester.pumpAndSettle();
      expect(exportCalls.last['format'], 'csv');
      expect(exportCalls.last['kelas'], 1);
      expect(exportCalls.last['semester'], 'ganjil');
      expect(find.text('Berkas CSV Siap Cetak'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Render Guru view cleanly at 320px (top Input Nilai button + bottom export buttons)
      await tester.pumpWidget(
        MaterialApp(
          home: AcademicGradesPage(
            showBackButton: false,
            forcedRole: 'guru',
            fetchKelasHandler: fakeKelas,
            fetchMapelHandler: fakeMapel,
            fetchGradesHandler: fakeGrades,
            exportHandler: fakeExport,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('academic_add_grade_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_export_pdf_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('academic_export_csv_btn')), findsOneWidget);
    },
  );
}


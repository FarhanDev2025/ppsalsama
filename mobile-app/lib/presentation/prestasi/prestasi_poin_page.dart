// lib/presentation/prestasi/prestasi_poin_page.dart
// Wrapper kompatibel mundur untuk halaman Nilai Akademik & Rekapan Ujian Santri.

import 'package:flutter/material.dart';
import '../academic/academic_grades_page.dart';

class PrestasiPoinPage extends StatelessWidget {
  final bool? showBackButton;
  final String? forcedRole;
  final FetchAcademicGradesFn? fetchGradesHandler;
  final FetchAcademicOptionsFn? fetchKelasHandler;
  final FetchAcademicOptionsFn? fetchMapelHandler;
  final ExportAcademicGradesFn? exportHandler;

  const PrestasiPoinPage({
    super.key,
    this.showBackButton,
    this.forcedRole,
    this.fetchGradesHandler,
    this.fetchKelasHandler,
    this.fetchMapelHandler,
    this.exportHandler,
  });

  @override
  Widget build(BuildContext context) {
    return AcademicGradesPage(
      showBackButton: showBackButton,
      forcedRole: forcedRole,
      fetchGradesHandler: fetchGradesHandler,
      fetchKelasHandler: fetchKelasHandler,
      fetchMapelHandler: fetchMapelHandler,
      exportHandler: exportHandler,
    );
  }
}

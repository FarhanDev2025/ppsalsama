// lib/presentation/home/widgets/rekap_absensi_global_card.dart
// Widget Rekap Absensi Global Dinamis & Interaktif (4 Kategori Terpisah + Filter Periode + Drill-Down Detail)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/presensi_provider.dart';
import '../../../core/theme/app_theme.dart';
import 'drill_down_stats_sheet.dart';

class _PeriodOption {
  final String key;
  final String label;

  const _PeriodOption(this.key, this.label);
}

class _MonthOption {
  final int? value;
  final String label;

  const _MonthOption(this.value, this.label);
}

class RekapAbsensiGlobalCard extends StatelessWidget {
  final String title;
  final bool showPendingIzinBadge;
  final VoidCallback? onAfterDrillDown;
  final EdgeInsetsGeometry outerPadding;

  const RekapAbsensiGlobalCard({
    super.key,
    this.title = 'Rekap Absensi Global',
    this.showPendingIzinBadge = true,
    this.onAfterDrillDown,
    this.outerPadding = const EdgeInsets.symmetric(horizontal: 16),
  });

  static const List<_PeriodOption> _periodOptions = [
    _PeriodOption('daily', 'Harian'),
    _PeriodOption('weekly', 'Mingguan'),
    _PeriodOption('monthly', 'Bulanan'),
    _PeriodOption('yearly', 'Tahunan'),
  ];

  static const List<_MonthOption> _monthOptions = [
    _MonthOption(null, 'Semua Bulan'),
    _MonthOption(1, 'Januari'),
    _MonthOption(2, 'Februari'),
    _MonthOption(3, 'Maret'),
    _MonthOption(4, 'April'),
    _MonthOption(5, 'Mei'),
    _MonthOption(6, 'Juni'),
    _MonthOption(7, 'Juli'),
    _MonthOption(8, 'Agustus'),
    _MonthOption(9, 'September'),
    _MonthOption(10, 'Oktober'),
    _MonthOption(11, 'November'),
    _MonthOption(12, 'Desember'),
  ];

  static const List<String> _monthShortNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static List<String> _buildAcademicYears(String? selectedTa) {
    final nowYear = DateTime.now().year;
    final Set<String> set = {
      for (int y = nowYear - 3; y <= nowYear + 1; y++) '$y/${y + 1}',
    };
    if (selectedTa != null && selectedTa.trim().isNotEmpty) {
      set.add(selectedTa.trim());
    }
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  static DateTime _resolveInitialPickerDate(String? selectedDate, String periodEnd) {
    final candidate = (selectedDate != null && selectedDate.isNotEmpty) ? selectedDate : periodEnd;
    if (candidate.isNotEmpty) {
      final parsed = DateTime.tryParse(candidate);
      if (parsed != null) return parsed;
    }
    return DateTime.now();
  }

  static String _formatDateShort(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    final mName = _monthShortNames[(parsed.month - 1).clamp(0, 11)];
    return '${parsed.day.toString().padLeft(2, '0')} $mName ${parsed.year}';
  }

  static String _formatPct(double val) {
    final clamped = val.clamp(0.0, 100.0);
    return clamped.truncateToDouble() == clamped
        ? clamped.toInt().toString()
        : clamped.toStringAsFixed(1);
  }

  static String _periodLabel(String key, Map<String, dynamic>? summary) {
    final fromApi = summary?['period_label']?.toString();
    if (fromApi != null && fromApi.isNotEmpty) return fromApi;
    for (final opt in _periodOptions) {
      if (opt.key == key) return opt.label;
    }
    return 'Bulanan';
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PresensiProvider>();
    final period = provider.selectedRecapPeriod;
    final summary = provider.adminSummary;
    final isLoading = provider.isLoadingRecap;

    final rekapMap = summary?['rekap_absensi'] is Map
        ? Map<String, dynamic>.from(summary!['rekap_absensi'] as Map)
        : <String, dynamic>{};

    final hadirMap = rekapMap['hadir'] is Map
        ? Map<String, dynamic>.from(rekapMap['hadir'] as Map)
        : <String, dynamic>{};
    final izinMap = rekapMap['izin'] is Map
        ? Map<String, dynamic>.from(rekapMap['izin'] as Map)
        : <String, dynamic>{};
    final alfaMap = rekapMap['alfa'] is Map
        ? Map<String, dynamic>.from(rekapMap['alfa'] as Map)
        : <String, dynamic>{};
    final sakitMap = rekapMap['sakit'] is Map
        ? Map<String, dynamic>.from(rekapMap['sakit'] as Map)
        : <String, dynamic>{};

    final persenHadir = _toDouble(summary?['persen_hadir'] ?? hadirMap['percentage']);
    final persenIzin = _toDouble(summary?['persen_izin'] ?? izinMap['percentage']);
    final persenAlfa = _toDouble(summary?['persen_alfa'] ?? alfaMap['percentage']);
    final persenSakit = _toDouble(summary?['persen_sakit'] ?? sakitMap['percentage']);

    final countHadir = _toInt(summary?['rekap_hadir'] ?? hadirMap['count']);
    final countIzin = _toInt(summary?['rekap_izin'] ?? izinMap['count']);
    final countAlfa = _toInt(summary?['rekap_alfa'] ?? alfaMap['count']);
    final countSakit = _toInt(summary?['rekap_sakit'] ?? sakitMap['count']);

    final uniqueHadir = _toInt(hadirMap['unique_santri'] ?? countHadir);
    final uniqueIzin = _toInt(izinMap['unique_santri'] ?? countIzin);
    final uniqueAlfa = _toInt(alfaMap['unique_santri'] ?? countAlfa);
    final uniqueSakit = _toInt(sakitMap['unique_santri'] ?? countSakit);

    final izinPending = _toInt(summary?['izin_pending']);
    final periodLabel = _periodLabel(period, summary);
    final periodStart = (summary?['period_start'] ?? rekapMap['start_date'] ?? '').toString();
    final periodEnd = (summary?['period_end'] ?? rekapMap['end_date'] ?? '').toString();
    final semester = (summary?['semester'] ?? rekapMap['semester'] ?? '').toString();

    final selectedDate = provider.selectedRecapDate;
    final selectedMonth = provider.selectedRecapMonth;
    final selectedSemester = provider.selectedRecapSemester;
    final selectedAcademicYear = provider.selectedRecapAcademicYear;
    final academicYears = _buildAcademicYears(selectedAcademicYear);

    final dateSubtitle = periodStart.isEmpty
        ? 'Periode aktif'
        : (periodStart == periodEnd ? periodStart : '$periodStart s/d $periodEnd');

    return Padding(
      padding: outerPadding,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(color: Color(0x06000000), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header Title & Optional Izin Pending Badge ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    '$title ($periodLabel)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: AppColors.textMain,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showPendingIzinBadge) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      await DrillDownStatsSheet.show(
                        context,
                        DrillDownType.izinPending,
                        period: period,
                      );
                      onAfterDrillDown?.call();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.pending_actions, size: 12, color: Color(0xFFB45309)),
                          const SizedBox(width: 4),
                          Text(
                            '$izinPending Izin',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 8),

            // ── Baris Kontrol Interaktif (Baris 1: Tanggal, Bulan, Semester | Baris 2: Tahun Ajaran full-width) ──
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    // 1. DatePicker Tanggal Spesifik (Hari/Bulan/Tahun)
                    Expanded(
                      flex: 3,
                      child: Material(
                        color: selectedDate != null
                            ? AppColors.emerald50
                            : const Color(0xFFF8FAFC),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: selectedDate != null
                                ? AppColors.emerald700
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: InkWell(
                          key: const ValueKey('rekap_date_picker_btn'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            final initial = _resolveInitialPickerDate(selectedDate, periodEnd);
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: initial,
                              firstDate: DateTime(2020, 1, 1),
                              lastDate: DateTime(2035, 12, 31),
                              helpText: 'Pilih Tanggal Rekap Absensi',
                              cancelText: 'Batal',
                              confirmText: 'Pilih',
                            );
                            if (picked != null && context.mounted) {
                              context.read<PresensiProvider>().setRecapDateFilter(picked);
                            }
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 12,
                                  color: selectedDate != null
                                      ? AppColors.emerald700
                                      : AppColors.textSec,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    selectedDate != null
                                        ? _formatDateShort(selectedDate)
                                        : 'Tanggal',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: selectedDate != null
                                          ? AppColors.emerald800
                                          : AppColors.textMain,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 14,
                                  color: selectedDate != null
                                      ? AppColors.emerald700
                                      : AppColors.textSec,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),

                    // 2. Dropdown Bulan (Januari - Desember)
                    Expanded(
                      flex: 4,
                      child: _buildFilterDropdownPill<int?>(
                        key: const ValueKey('rekap_month_dropdown'),
                        value: selectedMonth,
                        isHighlighted: selectedMonth != null,
                        isExpanded: true,
                        onChanged: (val) =>
                            context.read<PresensiProvider>().setRecapMonthFilter(val),
                        items: _monthOptions.map((opt) {
                          return DropdownMenuItem<int?>(
                            value: opt.value,
                            child: Text(
                              opt.value == null ? 'Semua Bulan' : opt.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(width: 6),

                    // 3. Dropdown Semester (Ganjil / Genap)
                    Expanded(
                      flex: 4,
                      child: _buildFilterDropdownPill<String?>(
                        key: const ValueKey('rekap_semester_dropdown'),
                        value: selectedSemester,
                        isHighlighted: selectedSemester != null,
                        isExpanded: true,
                        onChanged: (val) =>
                            context.read<PresensiProvider>().setRecapSemesterFilter(val),
                        items: const [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Semua Sem.', maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem<String?>(
                            value: 'ganjil',
                            child: Text('Sem. Ganjil', maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem<String?>(
                            value: 'genap',
                            child: Text('Sem. Genap', maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Baris 2: Dropdown Tahun Ajaran (memanjang penuh kiri ke kanan) + tombol Reset opsional
                Row(
                  children: [
                    Expanded(
                      child: _buildFilterDropdownPill<String?>(
                        key: const ValueKey('rekap_academic_year_dropdown'),
                        value: selectedAcademicYear,
                        isHighlighted: selectedAcademicYear != null,
                        isExpanded: true,
                        onChanged: (val) =>
                            context.read<PresensiProvider>().setRecapAcademicYearFilter(val),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text(
                              'Semua Tahun Ajaran',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ...academicYears.map(
                            (ta) => DropdownMenuItem<String?>(
                              value: ta,
                              child: Text(
                                'Tahun Ajaran $ta',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (provider.hasCustomRecapFilters) ...[
                      const SizedBox(width: 6),
                      Material(
                        color: const Color(0xFFFEE2E2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                        ),
                        child: InkWell(
                          key: const ValueKey('rekap_reset_filter_btn'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => context.read<PresensiProvider>().resetRecapFilters(),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.refresh, size: 12, color: Color(0xFFB91C1C)),
                                SizedBox(width: 3),
                                Text(
                                  'Reset',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFB91C1C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),

            const SizedBox(height: 6),

            // Info rentang hasil query backend (readout konfirmasi)
            Text(
              semester.isNotEmpty ? '$dateSubtitle • $semester' : dateSubtitle,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSec,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 12),

            // ── Filter Periode Waktu: Harian, Mingguan, Bulanan, Tahunan ──
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: _periodOptions.map((opt) {
                  final isSelected = period == opt.key;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => context.read<PresensiProvider>().setRecapPeriod(opt.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.emerald700 : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.emerald700.withValues(alpha: 0.22),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            opt.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : AppColors.textSec,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            if (isLoading) ...[
              const SizedBox(height: 6),
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(4)),
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  color: AppColors.emerald700,
                  backgroundColor: Color(0xFFE2E8F0),
                ),
              ),
            ] else
              const SizedBox(height: 14),

            // ── 4 Lingkaran Progress Interaktif: Hadir, Izin, Alfa, Sakit ──
            Row(
              children: [
                Expanded(
                  child: _buildCategoryItem(
                    context: context,
                    label: 'HADIR',
                    pct: persenHadir,
                    count: countHadir,
                    uniqueCount: uniqueHadir,
                    color: const Color(0xFF16A34A),
                    period: period,
                    type: DrillDownType.rekapHadir,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _buildCategoryItem(
                    context: context,
                    label: 'IZIN',
                    pct: persenIzin,
                    count: countIzin,
                    uniqueCount: uniqueIzin,
                    color: const Color(0xFFD97706),
                    period: period,
                    type: DrillDownType.rekapIzin,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _buildCategoryItem(
                    context: context,
                    label: 'ALFA',
                    pct: persenAlfa,
                    count: countAlfa,
                    uniqueCount: uniqueAlfa,
                    color: const Color(0xFFDC2626),
                    period: period,
                    type: DrillDownType.rekapAlfa,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _buildCategoryItem(
                    context: context,
                    label: 'SAKIT',
                    pct: persenSakit,
                    count: countSakit,
                    uniqueCount: uniqueSakit,
                    color: const Color(0xFF2563EB),
                    period: period,
                    type: DrillDownType.rekapSakit,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.touch_app_outlined, size: 13, color: AppColors.emerald700),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Ketuk kategori (Hadir/Izin/Alfa/Sakit) untuk rincian Tanggal, Bulan, Tahun & Semester',
                      style: TextStyle(fontSize: 10, color: AppColors.textSec, fontWeight: FontWeight.w500),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterDropdownPill<T>({
    Key? key,
    required T value,
    required bool isHighlighted,
    required ValueChanged<T?> onChanged,
    required List<DropdownMenuItem<T>> items,
    bool isExpanded = false,
  }) {
    return Container(
      width: isExpanded ? double.infinity : null,
      constraints: isExpanded ? null : const BoxConstraints(maxWidth: 248),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isHighlighted ? AppColors.emerald50 : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isHighlighted ? AppColors.emerald700 : const Color(0xFFCBD5E1),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          key: key,
          value: value,
          isDense: true,
          isExpanded: isExpanded,
          borderRadius: BorderRadius.circular(12),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 15,
            color: isHighlighted ? AppColors.emerald700 : AppColors.textSec,
          ),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: isHighlighted ? AppColors.emerald800 : AppColors.textMain,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildCategoryItem({
    required BuildContext context,
    required String label,
    required double pct,
    required int count,
    required int uniqueCount,
    required Color color,
    required String period,
    required DrillDownType type,
  }) {
    final targetPct = pct.clamp(0.0, 100.0);
    final primaryCountLabel = period == 'daily' ? '$count Santri' : '$count Data';

    return InkWell(
      onTap: () async {
        await DrillDownStatsSheet.show(context, type, period: period);
        onAfterDrillDown?.call();
      },
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain,
                ),
              ),
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: targetPct),
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (context, animatedPct, _) {
                final progressValue = animatedPct > 0
                    ? (animatedPct / 100.0).clamp(0.0, 1.0)
                    : 0.0;
                final pctStr = '${_formatPct(animatedPct)}%';
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 52,
                      height: 52,
                      child: CircularProgressIndicator(
                        value: progressValue,
                        strokeWidth: 4.5,
                        backgroundColor: color.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          pctStr,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            color: color,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: FittedBox(
                key: ValueKey('$label-$primaryCountLabel'),
                fit: BoxFit.scaleDown,
                child: Text(
                  primaryCountLabel,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMain,
                  ),
                ),
              ),
            ),
            if (period != 'daily')
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: FittedBox(
                  key: ValueKey('$label-u-$uniqueCount'),
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$uniqueCount Santri',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSec,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

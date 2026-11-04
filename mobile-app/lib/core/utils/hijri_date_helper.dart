// lib/core/utils/hijri_date_helper.dart
// Utilitas Konversi Penanggalan Hijriah (Kalender Islam) dan Masehi Real-Time

class HijriDateHelper {
  HijriDateHelper._();

  static const List<String> hijriMonths = [
    'Muharram',
    'Safar',
    'Rabi\'ul Awwal',
    'Rabi\'ul Akhir',
    'Jumadil Awwal',
    'Jumadil Akhir',
    'Rajab',
    'Sya\'ban',
    'Ramadhan',
    'Syawal',
    'Dzulqa\'dah',
    'Dzulhijjah',
  ];

  static const List<String> daysIndonesian = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> monthsIndonesian = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  /// Mengonversi DateTime (Masehi) ke data Hijriah {day, month, monthName, year}
  static HijriDate convertToHijri(DateTime date) {
    int day = date.day;
    int month = date.month;
    int year = date.year;

    int m = month;
    int y = year;
    if (m < 3) {
      y -= 1;
      m += 12;
    }

    int a = y ~/ 100;
    int b = 2 - a + (a ~/ 4);
    int jd = (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524;

    // Epoch Hijriah dalam Julian Day: 1948439.5
    double z = jd - 1948440 + 10632;
    int n = ((z - 1) / 10631).floor();
    double l = z - 10631 * n + 354;
    int j = ((10985 - l) / 5316).floor() * ((50 * l) / 17719).floor() +
        (l / 5670).floor() * ((43 * l) / 15238).floor();
    double l2 = l -
        ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() -
        (j / 16).floor() * ((15238 * j) / 43).floor() +
        29;
    int hijriMonth = ((24 * l2) / 709).floor();
    int hijriDay = (l2 - ((709 * hijriMonth) / 24).floor()).floor();
    int hijriYear = (30 * n + j - 30).toInt();

    // Penyesuaian batas bulan Hijriah (1..12)
    if (hijriMonth < 1) {
      hijriMonth = 1;
    } else if (hijriMonth > 12) {
      hijriMonth = 12;
    }
    if (hijriDay < 1) hijriDay = 1;
    if (hijriDay > 30) hijriDay = 30;

    final monthName = hijriMonths[hijriMonth - 1];

    return HijriDate(
      day: hijriDay,
      month: hijriMonth,
      monthName: monthName,
      year: hijriYear,
    );
  }

  /// Format lengkap Masehi + Hijriah
  /// Contoh: "Sabtu, 24 Oktober 2026 | 13 Jumadil Awwal 1448 H"
  static String formatFullHeader(DateTime date) {
    final dayName = daysIndonesian[date.weekday - 1];
    final masehiDay = date.day;
    final masehiMonth = monthsIndonesian[date.month - 1];
    final masehiYear = date.year;

    final hijri = convertToHijri(date);

    return '$dayName, $masehiDay $masehiMonth $masehiYear M / ${hijri.day} ${hijri.monthName} ${hijri.year} H';
  }

  /// Format ringkas Hijriah saja
  /// Contoh: "13 Jumadil Awwal 1448 H"
  static String formatHijriOnly(DateTime date) {
    final hijri = convertToHijri(date);
    return '${hijri.day} ${hijri.monthName} ${hijri.year} H';
  }
}

class HijriDate {
  final int day;
  final int month;
  final String monthName;
  final int year;

  const HijriDate({
    required this.day,
    required this.month,
    required this.monthName,
    required this.year,
  });

  @override
  String toString() => '$day $monthName $year H';
}

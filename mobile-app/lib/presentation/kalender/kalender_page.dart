// lib/presentation/kalender/kalender_page.dart
// Halaman Kalender Akademik & Presensi Harian Mobile

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class KalenderPage extends StatefulWidget {
  const KalenderPage({super.key});

  @override
  State<KalenderPage> createState() => _KalenderPageState();
}

class _KalenderPageState extends State<KalenderPage> {
  DateTime _selectedDate = DateTime.now();

  final Map<int, String> _monthNames = {
    1: 'Januari', 2: 'Februari', 3: 'Maret', 4: 'April',
    5: 'Mei', 6: 'Juni', 7: 'Juli', 8: 'Agustus',
    9: 'September', 10: 'Oktober', 11: 'November', 12: 'Desember',
  };

  @override
  Widget build(BuildContext context) {
    final year = _selectedDate.year;
    final month = _selectedDate.month;
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    final firstDayOfWeek = DateTime(year, month, 1).weekday; // 1 = Mon, 7 = Sun

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const PesantrenAppBar(
        title: 'Kalender Presensi & KBM',
        subtitle: 'Jadwal Agenda & Kehadiran Bulanan',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, color: AppColors.emerald700),
                    onPressed: () {
                      setState(() {
                        _selectedDate = DateTime(year, month - 1, 1);
                      });
                    },
                  ),
                  Text(
                    '${_monthNames[month]} $year',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textMain),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: AppColors.emerald700),
                    onPressed: () {
                      setState(() {
                        _selectedDate = DateTime(year, month + 1, 1);
                      });
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Calendar Grid Card
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Day of week labels
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: const [
                        Text('Sen', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSec)),
                        Text('Sel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSec)),
                        Text('Rab', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSec)),
                        Text('Kam', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSec)),
                        Text('Jum', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.emerald700)),
                        Text('Sab', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSec)),
                        Text('Ahad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.error)),
                      ],
                    ),
                    const Divider(height: 20),

                    // Days grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                        childAspectRatio: 1.0,
                      ),
                      itemCount: (firstDayOfWeek - 1) + daysInMonth,
                      itemBuilder: (context, index) {
                        if (index < firstDayOfWeek - 1) {
                          return const SizedBox.shrink();
                        }

                        final dayNum = index - (firstDayOfWeek - 2);
                        final isSelected = _selectedDate.day == dayNum &&
                            _selectedDate.month == month &&
                            _selectedDate.year == year;

                        final isToday = DateTime.now().day == dayNum &&
                            DateTime.now().month == month &&
                            DateTime.now().year == year;

                        final isFriday = (index % 7) == 4;

                        return InkWell(
                          onTap: () {
                            setState(() {
                              _selectedDate = DateTime(year, month, dayNum);
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.emerald700
                                  : isToday
                                      ? AppColors.emerald50
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: isToday && !isSelected
                                  ? Border.all(color: AppColors.emerald700, width: 1.5)
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$dayNum',
                                  style: TextStyle(
                                    fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 13,
                                    color: isSelected
                                        ? Colors.white
                                        : isFriday
                                            ? AppColors.emerald700
                                            : AppColors.textMain,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                // Attendance dot indicator
                                Container(
                                  width: 4,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.gold400
                                        : dayNum % 5 == 0
                                            ? AppColors.gold600
                                            : AppColors.emerald600,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Detail selected date
            Text(
              'Agenda & Status Tanggal: ${_selectedDate.day} ${_monthNames[month]} $year',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 10),

            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildAgendaItem(
                      '06:54 WIB',
                      'Presensi Otomatis Kamera AI',
                      'Kamera Gerbang Utama • Status: Tepat Waktu',
                      Icons.check_circle,
                      AppColors.emerald700,
                    ),
                    const Divider(height: 16),
                    _buildAgendaItem(
                      '07:30 - 09:00 WIB',
                      'KBM: Nahwu & Shorof',
                      'Kelas X-A • Ustadz Ahmad Fauzi (Ruang 101)',
                      Icons.menu_book,
                      const Color(0xFF2563EB),
                    ),
                    const Divider(height: 16),
                    _buildAgendaItem(
                      '16:00 - 17:30 WIB',
                      'Halaqah Tahfidz Sore',
                      'Masjid Jami Lt. 1 • Tasmi Juz 30',
                      Icons.auto_stories,
                      AppColors.gold700,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgendaItem(String time, String title, String subtitle, IconData icon, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSec)),
            ],
          ),
        ),
        Text(
          time,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }
}

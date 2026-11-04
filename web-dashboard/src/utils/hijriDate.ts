// web-dashboard/src/utils/hijriDate.ts
// Utilitas Konversi Kalender Hijriah Real-Time

export const HIJRI_MONTHS = [
  'Muharram',
  'Safar',
  "Rabi'ul Awwal",
  "Rabi'ul Akhir",
  'Jumadil Awwal',
  'Jumadil Akhir',
  'Rajab',
  "Sya'ban",
  'Ramadhan',
  'Syawal',
  "Dzulqa'dah",
  'Dzulhijjah',
];

export const DAYS_INDONESIAN = [
  'Minggu',
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
];

export const MONTHS_INDONESIAN = [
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

export interface HijriDateResult {
  day: number;
  month: number;
  monthName: string;
  year: number;
}

export function convertToHijri(date: Date): HijriDateResult {
  const day = date.getDate();
  const month = date.getMonth() + 1;
  let year = date.getFullYear();

  let m = month;
  let y = year;
  if (m < 3) {
    y -= 1;
    m += 12;
  }

  const a = Math.floor(y / 100);
  const b = 2 - a + Math.floor(a / 4);
  const jd =
    Math.floor(365.25 * (y + 4716)) +
    Math.floor(30.6001 * (m + 1)) +
    day +
    b -
    1524;

  const z = jd - 1948440 + 10632;
  const n = Math.floor((z - 1) / 10631);
  const l = z - 10631 * n + 354;
  const j =
    Math.floor((10985 - l) / 5316) * Math.floor((50 * l) / 17719) +
    Math.floor(l / 5670) * Math.floor((43 * l) / 15238);
  const l2 =
    l -
    Math.floor((30 - j) / 15) * Math.floor((17719 * j) / 50) -
    Math.floor(j / 16) * Math.floor((15238 * j) / 43) +
    29;
  let hijriMonth = Math.floor((24 * l2) / 709);
  let hijriDay = Math.floor(l2 - Math.floor((709 * hijriMonth) / 24));
  const hijriYear = Math.floor(30 * n + j - 30);

  if (hijriMonth < 1) hijriMonth = 1;
  if (hijriMonth > 12) hijriMonth = 12;
  if (hijriDay < 1) hijriDay = 1;
  if (hijriDay > 30) hijriDay = 30;

  return {
    day: hijriDay,
    month: hijriMonth,
    monthName: HIJRI_MONTHS[hijriMonth - 1],
    year: hijriYear,
  };
}

export function formatFullHeaderDate(date: Date): string {
  const dayName = DAYS_INDONESIAN[date.getDay()];
  const masehiDay = date.getDate();
  const masehiMonth = MONTHS_INDONESIAN[date.getMonth()];
  const masehiYear = date.getFullYear();

  const hijri = convertToHijri(date);

  return `${dayName}, ${masehiDay} ${masehiMonth} ${masehiYear} M / ${hijri.day} ${hijri.monthName} ${hijri.year} H`;
}

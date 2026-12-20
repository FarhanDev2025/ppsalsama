// lib/app_router.dart
// Pendaftaran dan routing navigasi aplikasi Pesantren AI Mobile

import 'package:flutter/material.dart';
import 'core/constants/app_constants.dart';
import 'presentation/academic/academic_grades_page.dart';
import 'presentation/admin/admin_approval_page.dart';
import 'presentation/admin/admin_audit_log_page.dart';
import 'presentation/admin/admin_camera_page.dart';
import 'presentation/admin/admin_settings_page.dart';
import 'presentation/ai_assistant/ai_assistant_page.dart';
import 'presentation/auth/login_page.dart';
import 'presentation/auth/pending_screen.dart';
import 'presentation/auth/register_page.dart';
import 'presentation/cctv/cctv_monitoring_page.dart';
import 'presentation/crud/guru_crud_page.dart';
import 'presentation/crud/kelas_crud_page.dart';
import 'presentation/crud/santri_crud_page.dart';
import 'presentation/face/face_enrollment_hub_page.dart';
import 'presentation/face/face_enrollment_mobile_page.dart';
import 'presentation/guru/guru_notifikasi_page.dart';
import 'presentation/guru/guru_profile_page.dart';
import 'presentation/home/mobile_main_shell.dart';
import 'presentation/kalender/kalender_page.dart';
import 'presentation/laporan/laporan_page.dart';
import 'presentation/perizinan/perizinan_page.dart';
import 'presentation/prestasi/prestasi_poin_page.dart';
import 'presentation/profile/account_settings_page.dart';
import 'presentation/wali/wali_profile_page.dart';

class AppRouter {
  AppRouter._();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static const String routeLogin = '/login';
  static const String routeRegister = '/register';
  static const String routePending = '/pending';
  static const String routeHome = '/home';
  static const String routeGuru = '/guru';
  static const String routeGuruProfil = '/guru/profil';
  static const String routeGuruNotifikasi = '/guru/notifikasi';
  static const String routeSantri = '/santri';
  static const String routeWali = '/wali';
  static const String routeWaliProfil = '/wali/profil';
  static const String routeAdmin = '/admin';
  static const String routeAdminApproval = '/admin/approval';
  static const String routeAdminKamera = '/admin/kamera';
  static const String routeCctvLive = '/cctv/live';
  static const String routeAdminAuditLog = '/admin/audit-log';
  static const String routeAdminSettings = '/admin/settings';
  static const String routeAIAssistant = '/ai-assistant';
  static const String routeAccountSettings = '/account/settings';

  // ── Modul Operasional CRUD Lengkap (Tanpa Keuangan/SPP & Kamar)
  static const String routeSantriCrud = '/santri-crud';
  static const String routeGuruCrud = '/guru-crud';
  static const String routeKelas = '/kelas';
  static const String routeKelasKamar = '/kelas';
  static const String routePerizinan = '/perizinan';
  static const String routePrestasiPoin = '/prestasi-poin';
  static const String routeAcademicGrades = '/academic-grades';
  static const String routeLaporan = '/laporan';
  static const String routeFaceEnrollment = '/face-enrollment';
  static const String routeKalender = '/kalender';

  static Map<String, WidgetBuilder> get routes => {
        routeLogin: (context) => const LoginPage(),
        routeRegister: (context) => const RegisterPage(),
        routePending: (context) => const PendingScreen(),

        // Role-based main shell routes
        routeHome: (context) => const MobileMainShell(),
        routeGuru: (context) => const MobileMainShell(forcedRole: AppConstants.roleGuru),
        routeGuruProfil: (context) => const GuruProfilePage(),
        routeGuruNotifikasi: (context) => const GuruNotifikasiPage(),
        routeSantri: (context) => const MobileMainShell(forcedRole: AppConstants.roleSantri),
        routeWali: (context) => const MobileMainShell(forcedRole: AppConstants.roleWaliSantri),
        routeWaliProfil: (context) => const WaliProfilePage(),
        routeAdmin: (context) => const MobileMainShell(forcedRole: AppConstants.roleAdmin),

        // Sub-pages
        routeAdminApproval: (context) => const AdminApprovalPage(),
        routeAdminKamera: (context) => const AdminCameraPage(),
        routeCctvLive: (context) => const CctvMonitoringPage(),
        routeAdminAuditLog: (context) => const AdminAuditLogPage(),
        routeAdminSettings: (context) => const AdminSettingsPage(),
        routeAIAssistant: (context) => const AIAssistantPage(),
        routeAccountSettings: (context) => const AccountSettingsPage(),

        // Full CRUD & Operational Pages
        routeSantriCrud: (context) => const SantriCrudPage(),
        routeGuruCrud: (context) => const GuruCrudPage(),
        routeKelas: (context) => const KelasCrudPage(),
        routePerizinan: (context) => const PerizinanPage(),
        routePrestasiPoin: (context) => const PrestasiPoinPage(),
        routeAcademicGrades: (context) => const AcademicGradesPage(),
        routeLaporan: (context) => const LaporanPage(),
        routeFaceEnrollment: (context) => const FaceEnrollmentHubPage(),
        routeKalender: (context) => const KalenderPage(),
      };
}

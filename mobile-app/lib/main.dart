// lib/main.dart
// Entrypoint Pesantren AI Mobile Application

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_router.dart';
import 'core/constants/app_constants.dart';
import 'core/network/dio_client.dart';
import 'core/providers/auth_provider.dart';
import 'core/providers/presensi_provider.dart';
import 'core/providers/santri_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/services/notification_service.dart';
import 'presentation/auth/login_page.dart';
import 'presentation/auth/pending_screen.dart';
import 'presentation/home/mobile_main_shell.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await NotificationService().init();
  runApp(const PesantrenAiApp());
}

class PesantrenAiApp extends StatelessWidget {
  const PesantrenAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          lazy: false,
          create: (_) {
            final authProvider = AuthProvider();
            DioClient().setUnauthorizedHandler(() {
              PresensiProvider.stopGlobalNotificationPolling();
              authProvider.handleSessionExpired();
              Future.microtask(() {
                final navState = AppRouter.navigatorKey.currentState;
                if (navState != null) {
                  navState.pushNamedAndRemoveUntil(
                    AppRouter.routeLogin,
                    (route) => false,
                  );
                }
              });
            });
            return authProvider;
          },
        ),
        ChangeNotifierProvider(create: (_) => PresensiProvider()),
        ChangeNotifierProvider(create: (_) => SantriProvider()),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        navigatorKey: AppRouter.navigatorKey,
        theme: AppTheme.lightTheme,
        home: const AuthWrapper(),
        routes: AppRouter.routes,
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().checkAuth();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    switch (authProvider.status) {
      case AuthStatus.loading:
      case AuthStatus.initial:
        return Scaffold(
          backgroundColor: AppColors.bgApp,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.emerald50,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.emerald200, width: 2),
                  ),
                  child: const Icon(
                    Icons.mosque_outlined,
                    size: 48,
                    color: AppColors.emerald700,
                  ),
                ),
                const SizedBox(height: 20),
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.emerald700),
                  strokeWidth: 3,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Memuat Pesantren AI...',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSec,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );

      case AuthStatus.pending:
        return const PendingScreen();

      case AuthStatus.authenticated:
        return const MobileMainShell();

      case AuthStatus.unauthenticated:
      case AuthStatus.error:
        return const LoginPage();
    }
  }
}

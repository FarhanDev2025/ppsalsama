// lib/presentation/auth/login_page.dart
// Halaman Login Pesantren AI dengan multi-kriteria login berbasis peran (Admin, Dewan Guru, Santri, Wali Santri)

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/loading_overlay.dart';
import '../widgets/common/server_config_dialog.dart';

enum LoginRole {
  admin,
  guru,
  santri,
  wali,
}

class RoleLoginConfig {
  final String title;
  final String subtitle;
  final String identifierLabel;
  final String identifierHint;
  final String helperNote;
  final IconData icon;
  final TextInputType keyboardType;

  const RoleLoginConfig({
    required this.title,
    required this.subtitle,
    required this.identifierLabel,
    required this.identifierHint,
    required this.helperNote,
    required this.icon,
    required this.keyboardType,
  });
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  bool _obscurePassword = true;
  LoginRole _selectedRole = LoginRole.admin;
  late final AnimationController _glowController;

  static final Map<LoginRole, RoleLoginConfig> _roleConfigs = {
    LoginRole.admin: const RoleLoginConfig(
      title: 'Admin',
      subtitle: 'Pengelola & Administrator Sistem',
      identifierLabel: 'Email / Username / ID',
      identifierHint: 'Email / Username / ID',
      helperNote: 'Gunakan Email, Username, atau ID akun Administrator.',
      icon: Icons.admin_panel_settings_outlined,
      keyboardType: TextInputType.text,
    ),
    LoginRole.guru: const RoleLoginConfig(
      title: 'Dewan Guru',
      subtitle: 'Asatidz & Tenaga Pendidik',
      identifierLabel: 'Email / Username / ID',
      identifierHint: 'Email / Username / ID',
      helperNote: 'Dapat masuk menggunakan Email, Username, atau NIP/ID Guru.',
      icon: Icons.school_outlined,
      keyboardType: TextInputType.text,
    ),
    LoginRole.santri: const RoleLoginConfig(
      title: 'Santri',
      subtitle: 'Santriwan & Santriwati Pondok',
      identifierLabel: 'Email / Username / ID',
      identifierHint: 'Email / Username / ID',
      helperNote: 'Dapat masuk menggunakan Email, Username, atau NIS/ID Santri.',
      icon: Icons.badge_outlined,
      keyboardType: TextInputType.text,
    ),
    LoginRole.wali: const RoleLoginConfig(
      title: 'Wali Santri',
      subtitle: 'Orang Tua / Wali Murid',
      identifierLabel: 'Email / Username',
      identifierHint: 'Email / Username',
      helperNote: 'Dapat masuk menggunakan Email atau Username Wali Santri.',
      icon: Icons.family_restroom_outlined,
      keyboardType: TextInputType.text,
    ),
  };

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _glowController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }


  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    // Login dinamis: Mendukung username, email (Gmail), NIS santri, atau NIP guru
    final success = await authProvider.login(
      _userController.text.trim(),
      _passController.text,
    );

    if (!mounted) return;

    if (success) {
      final user = authProvider.currentUser;
      if (user != null && user.isPending) {
        Navigator.of(context).pushReplacementNamed('/pending');
      } else if (user != null) {
        final normalizedRole = AppConstants.normalizeRole(user.role);
        switch (normalizedRole) {
          case AppConstants.roleAdmin:
            Navigator.of(context).pushReplacementNamed('/admin');
            break;
          case AppConstants.roleGuru:
            Navigator.of(context).pushReplacementNamed('/guru');
            break;
          case AppConstants.roleSantri:
            Navigator.of(context).pushReplacementNamed('/santri');
            break;
          case AppConstants.roleWaliSantri:
          case AppConstants.roleWali:
            Navigator.of(context).pushReplacementNamed('/wali');
            break;
          default:
            Navigator.of(context).pushReplacementNamed('/guru');
        }
      }
    } else {
      final rawError = authProvider.errorMessage ?? 'Login gagal. Periksa kembali kredensial Anda.';
      final isWrongCreds = rawError.contains('401') ||
          rawError.toLowerCase().contains('salah') ||
          rawError.toLowerCase().contains('tidak ditemukan') ||
          rawError.toLowerCase().contains('unauthorized');
      final isConnError = rawError.toLowerCase().contains('terhubung') ||
          rawError.toLowerCase().contains('timeout') ||
          rawError.toLowerCase().contains('jaringan') ||
          rawError.toLowerCase().contains('socket');

      final displayMsg = isWrongCreds
          ? 'Email/Password salah. Silakan periksa kembali.'
          : (isConnError
              ? 'Tidak dapat terhubung ke server backend (${DioClient().currentHost}:8000). Pastikan HP dan laptop di Wi-Fi yang sama.'
              : rawError);

      if (rawError.contains('persetujuan') || rawError.contains('Pendaftaran berhasil')) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.hourglass_top_rounded, color: AppColors.gold600),
                SizedBox(width: 8),
                Text('Menunggu Persetujuan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: const Text(
              'Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.',
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Mengerti'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    displayMsg,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        );
      }
    }
  }

  void _showForgotPasswordModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const ForgotPasswordSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentConfig = _roleConfigs[_selectedRole]!;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      body: LoadingOverlay(
        isLoading: authProvider.isLoading,
        message: 'Memverifikasi kredensial...',
        child: SingleChildScrollView(
          child: Column(
            children: [
              // ── Header Mewah Emerald-Gold dengan Animasi Gelombang Cahaya Emas
              AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  return CustomPaint(
                    painter: _GoldFlowingWavesPainter(
                      animationValue: _glowController.value,
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.only(top: 52, bottom: 28, left: 20, right: 20),
                      child: Column(
                        children: [
                          // ── Server IP Indicator & Settings Button
                          Align(
                            alignment: Alignment.topRight,
                            child: InkWell(
                              onTap: () async {
                                await ServerConfigDialog.show(context);
                                setState(() {});
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFD4AF37).withOpacity(0.6),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.wifi_tethering_rounded,
                                      size: 13,
                                      color: Color(0xFFFDE68A),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'IP: ${DioClient().currentHost}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.tune_rounded,
                                      size: 12,
                                      color: Color(0xFFFDE68A),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // ── Logo Pesantren Resmi dengan Pulsing Gold Aura
                          Builder(
                            builder: (context) {
                              final pulse = math.sin(_glowController.value * 2 * math.pi) * 0.5 + 0.5;
                              return Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Color.lerp(
                                      const Color(0xFFD4AF37),
                                      const Color(0xFFFDE68A),
                                      pulse,
                                    )!,
                                    width: 2.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFD4AF37).withOpacity(0.35 + 0.25 * pulse),
                                      blurRadius: 18 + 8 * pulse,
                                      spreadRadius: 2 + 2 * pulse,
                                    ),
                                  ],
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/images/logo_pesantren.jpg',
                                    width: 92,
                                    height: 92,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),

                          // ── Teks Branding ABSENSI PPSALSAMA
                          const Text(
                            'ABSENSI PPSALSAMA',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 2.2,
                              shadows: [
                                Shadow(
                                  color: Color(0xFFD4AF37),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'SISTEM ABSENSI OTOMATIS BERBASIS AI',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              color: const Color(0xFFFDE68A).withOpacity(0.95),
                            ),
                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 16),

                          // ── 3 Ikon Fitur Utama (Kecerdasan Buatan AI, Kamera IP, Pengenalan Wajah)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildFeatureBadge(Icons.auto_awesome, 'Kecerdasan Buatan AI'),
                                const SizedBox(width: 8),
                                _buildFeatureBadge(Icons.videocam_rounded, 'Kamera Pemantau IP'),
                                const SizedBox(width: 8),
                                _buildFeatureBadge(Icons.face_retouching_natural_rounded, 'Pengenalan Wajah'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // ── Role Selector Segmented Tabs (4 Peran: Admin, Dewan Guru, Santri, Wali Santri)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pilih Peran Masuk:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSec,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x08000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          _buildRoleTab(LoginRole.admin, 'Admin', Icons.admin_panel_settings_outlined),
                          _buildRoleTab(LoginRole.guru, 'Dewan Guru', Icons.school_outlined),
                          _buildRoleTab(LoginRole.santri, 'Santri', Icons.badge_outlined),
                          _buildRoleTab(LoginRole.wali, 'Wali Santri', Icons.family_restroom_outlined),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Form Login Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.emerald50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.emerald200),
                              ),
                              child: Icon(
                                currentConfig.icon,
                                size: 20,
                                color: AppColors.emerald700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    currentConfig.title,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textMain,
                                    ),
                                  ),
                                  Text(
                                    currentConfig.subtitle,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSec,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Helper note banner
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline, size: 16, color: AppColors.emerald700),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  currentConfig.helperNote,
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Dynamic Identifier Input
                        TextFormField(
                          controller: _userController,
                          keyboardType: currentConfig.keyboardType,
                          decoration: InputDecoration(
                            labelText: currentConfig.identifierLabel,
                            hintText: currentConfig.identifierHint,
                            prefixIcon: Icon(currentConfig.icon, color: AppColors.emerald700),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return '${currentConfig.identifierLabel} wajib diisi';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Password Input
                        TextFormField(
                          controller: _passController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Kata Sandi',
                            hintText: '••••••••',
                            prefixIcon: const Icon(Icons.lock_outline, color: AppColors.emerald700),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                color: AppColors.textMuted,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Kata sandi wajib diisi';
                            }
                            return null;
                          },
                        ),

                        // Lupa Password Link
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => _showForgotPasswordModal(context),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
                              minimumSize: const Size(50, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Lupa Password?',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.emerald700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Error Banner Visual Feedback (Universal for all role tabs)
                        if (authProvider.errorMessage != null &&
                            !authProvider.isLoading &&
                            !authProvider.errorMessage!.contains('persetujuan')) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    authProvider.errorMessage!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFB91C1C),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ] else ...[
                          const SizedBox(height: 4),
                        ],

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: authProvider.isLoading ? null : _handleLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.emerald700,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 2,
                            ),
                            child: authProvider.isLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Masuk sebagai ${currentConfig.title}',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(Icons.arrow_forward, size: 18),
                                    ],
                                  ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Daftar Akun Baru Button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Belum memiliki akun?',
                              style: TextStyle(fontSize: 13, color: AppColors.textSec),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).pushNamed('/register'),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                minimumSize: const Size(50, 30),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Daftar Sekarang',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.emerald700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleTab(LoginRole role, String label, IconData icon) {
    final isSelected = _selectedRole == role;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedRole = role;
            _userController.clear();
            _passController.clear();
          });
          context.read<AuthProvider>().clearError();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0B3B24) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isSelected
                ? Border.all(color: const Color(0xFFD4AF37), width: 1.2)
                : null,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF0B3B24).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? const Color(0xFFFDE68A) : AppColors.textSec,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : AppColors.textSec,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildFeatureBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF041C10).withOpacity(0.70),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFD4AF37).withOpacity(0.45),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD4AF37).withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFFDE68A)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// CustomPainter untuk Efek Gelombang Cahaya Emas Mengalir (Gold Flowing Waves & Shimmer Glow)
class _GoldFlowingWavesPainter extends CustomPainter {
  final double animationValue;

  _GoldFlowingWavesPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // 1. Background gradient: Emerald Hijau Zamrud Tua Mewah
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF041C10),
          Color(0xFF0B3B24),
          Color(0xFF082B1B),
          Color(0xFF02120A),
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), bgPaint);

    // 2. Ambient radial pulsing gold aura
    final pulse = math.sin(animationValue * 2 * math.pi) * 0.5 + 0.5;
    final ambientPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.3),
        radius: 0.85,
        colors: [
          const Color(0xFFD4AF37).withOpacity(0.20 + 0.12 * pulse),
          const Color(0xFF059669).withOpacity(0.15),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawCircle(Offset(width * 0.3, height * 0.35), width * 0.55, ambientPaint);

    final ambientPaintRight = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.6, 0.5),
        radius: 0.75,
        colors: [
          const Color(0xFFF59E0B).withOpacity(0.12 + 0.08 * pulse),
          const Color(0xFF10B981).withOpacity(0.10),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawCircle(Offset(width * 0.8, height * 0.65), width * 0.45, ambientPaintRight);

    // 3. Flowing Gold Waves
    // Wave 1: Gelombang Keemasan Utama
    final wave1Paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..shader = LinearGradient(
        colors: [
          const Color(0x00D4AF37),
          const Color(0x66D4AF37),
          const Color(0xFFF3E5AB).withOpacity(0.75),
          const Color(0x80D4AF37),
          const Color(0x00D4AF37),
        ],
        stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, width, height));

    final path1 = Path();
    final waveOffset1 = animationValue * 2 * math.pi;
    path1.moveTo(0, height * 0.65 + math.sin(waveOffset1) * 12);
    for (double x = 0; x <= width; x += 10) {
      final y = height * 0.65 +
          math.sin((x / width * 3 * math.pi) + waveOffset1) * 16 +
          math.cos((x / width * 2 * math.pi) + waveOffset1 * 0.7) * 8;
      path1.lineTo(x, y);
    }
    canvas.drawPath(path1, wave1Paint);

    // Wave 2: Gelombang Sekunder Lembut
    final wave2Paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = LinearGradient(
        colors: [
          const Color(0x00F59E0B),
          const Color(0x4DF59E0B),
          const Color(0xB3FDE68A),
          const Color(0x4DF59E0B),
          const Color(0x00F59E0B),
        ],
        stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, width, height));

    final path2 = Path();
    final waveOffset2 = (animationValue + 0.35) * 2 * math.pi;
    path2.moveTo(0, height * 0.42 + math.sin(waveOffset2) * 14);
    for (double x = 0; x <= width; x += 10) {
      final y = height * 0.42 +
          math.sin((x / width * 2.5 * math.pi) + waveOffset2) * 18 -
          math.cos((x / width * 1.5 * math.pi) + waveOffset2 * 0.5) * 10;
      path2.lineTo(x, y);
    }
    canvas.drawPath(path2, wave2Paint);

    // 4. Shimmer Light Beam Menyala Melintang
    final shimmerProgress = (animationValue * 1.3) % 1.3;
    if (shimmerProgress < 1.0) {
      final beamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.transparent,
            const Color(0xFFD4AF37).withOpacity(0.08 * (1.0 - (shimmerProgress - 0.5).abs() * 2)),
            const Color(0xFFFFFBEB).withOpacity(0.18 * (1.0 - (shimmerProgress - 0.5).abs() * 2)),
            const Color(0xFFD4AF37).withOpacity(0.08 * (1.0 - (shimmerProgress - 0.5).abs() * 2)),
            Colors.transparent,
          ],
          stops: const [0.0, 0.4, 0.5, 0.6, 1.0],
        ).createShader(Rect.fromLTWH(
          -width + shimmerProgress * 2.5 * width,
          0,
          width * 1.5,
          height,
        ));
      canvas.drawRect(Rect.fromLTWH(0, 0, width, height), beamPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GoldFlowingWavesPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

// ══════════════════════════════════════════════════════════════════
// MODAL BOTTOM SHEET: LUPA KATA SANDI (3-STEP OTP VERIFICATION VIA GMAIL SMTP)
// ══════════════════════════════════════════════════════════════════
class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key});

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  int _step = 1; // 1: Email, 2: OTP, 3: New Password
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  Timer? _cooldownTimer;
  int _resendCooldown = 0;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _otpController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  Future<void> _handleSendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Masukkan alamat email yang valid.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authProvider = context.read<AuthProvider>();
      await authProvider.forgotPassword(email);
      if (mounted) {
        setState(() {
          _step = 2;
          _isLoading = false;
          _successMessage = 'Kode OTP 6-digit berhasil dikirim ke $email via Gmail SMTP (berlaku 5 menit).';
        });
        _startCooldown(60);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  Future<void> _handleVerifyOtp() async {
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      setState(() => _errorMessage = 'Masukkan 6 digit kode OTP verifikasi.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authProvider = context.read<AuthProvider>();
      await authProvider.verifyOtpStep(_emailController.text.trim(), otp);
      if (mounted) {
        setState(() {
          _step = 3;
          _isLoading = false;
          _successMessage = 'Kode OTP valid! Silakan masukkan kata sandi baru Anda.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  Future<void> _handleResetPassword() async {
    final newPass = _newPassController.text;
    final confirmPass = _confirmPassController.text;

    if (newPass.length < 6) {
      setState(() => _errorMessage = 'Kata sandi minimal 6 karakter.');
      return;
    }
    if (newPass != confirmPass) {
      setState(() => _errorMessage = 'Konfirmasi kata sandi tidak cocok.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authProvider = context.read<AuthProvider>();
      await authProvider.resetPassword(
        email: _emailController.text.trim(),
        otp: _otpController.text.trim(),
        newPassword: newPass,
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kata sandi berhasil diperbarui! Silakan masuk dengan kata sandi baru.'),
            backgroundColor: AppColors.emerald700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: bottomInset + 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle Bar
            Center(
              child: Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Header Title
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.gold50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.key_rounded, color: AppColors.gold600, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Lupa Kata Sandi',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textMain),
                      ),
                      Text(
                        'Verifikasi OTP Gmail (Langkah $_step dari 3)',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Stepper indicator
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: _step >= 1 ? AppColors.emerald700 : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: _step >= 2 ? AppColors.emerald700 : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: _step >= 3 ? AppColors.emerald700 : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Messages
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_errorMessage!, style: const TextStyle(fontSize: 12, color: AppColors.error)),
                    ),
                  ],
                ),
              ),

            if (_successMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: AppColors.emerald700, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_successMessage!, style: const TextStyle(fontSize: 12, color: AppColors.emerald700)),
                    ),
                  ],
                ),
              ),

            // STEP 1: Input Email
            if (_step == 1) ...[
              const Text(
                'Masukkan alamat email yang terdaftar pada akun Anda. Sistem akan mengirim 6-digit kode verifikasi OTP (berlaku 5 menit).',
                style: TextStyle(fontSize: 13, color: AppColors.textSec, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Alamat Email Terdaftar',
                  hintText: 'nama@email.com',
                  prefixIcon: const Icon(Icons.email_outlined, color: AppColors.emerald700),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleSendOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Kirim Kode Verifikasi OTP', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],

            // STEP 2: Input OTP
            if (_step == 2) ...[
              Text(
                'Masukkan 6-digit kode OTP yang telah dikirim ke:\n${_emailController.text}',
                style: const TextStyle(fontSize: 13, color: AppColors.textSec, height: 1.4),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.gold50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.gold300),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 16, color: AppColors.gold700),
                    SizedBox(width: 6),
                    Text(
                      'Batas Waktu: 5 Menit (Gmail SMTP)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.gold800),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 10, color: AppColors.emerald700),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '123456',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                            _cooldownTimer?.cancel();
                            _otpController.clear();
                            setState(() {
                              _step = 1;
                              _resendCooldown = 0;
                              _errorMessage = null;
                              _successMessage = null;
                            });
                          },
                    child: const Text('← Ubah Email', style: TextStyle(fontSize: 12, color: AppColors.textSec)),
                  ),
                  TextButton(
                    onPressed: (_isLoading || _resendCooldown > 0) ? null : _handleSendOtp,
                    child: Text(
                      _resendCooldown > 0 ? 'Kirim Ulang (${_resendCooldown}d)' : 'Kirim Ulang OTP',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: (_isLoading || _resendCooldown > 0) ? AppColors.textSec : AppColors.emerald700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleVerifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Verifikasi Kode OTP', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],

            // STEP 3: Password Baru
            if (_step == 3) ...[
              const Text(
                'Kode OTP terverifikasi! Masukkan kata sandi baru untuk akun Anda.',
                style: TextStyle(fontSize: 13, color: AppColors.textSec, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _newPassController,
                obscureText: _obscureNew,
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Baru *',
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.lock_outline, color: AppColors.emerald700),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureNew ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscureNew = !_obscureNew),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirmPassController,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Sandi Baru *',
                  hintText: 'Ulangi kata sandi baru',
                  prefixIcon: const Icon(Icons.lock_clock_outlined, color: AppColors.emerald700),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleResetPassword,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Simpan Kata Sandi Baru', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

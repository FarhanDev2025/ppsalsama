// lib/presentation/profile/account_settings_page.dart
// Halaman Pengaturan Akun & Profil — Tersinkronisasi Penuh dengan Web Dashboard

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../auth/login_page.dart';

class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({super.key});

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final DioClient _dio = DioClient();
  final ImagePicker _picker = ImagePicker();

  int _activeTab = 0; // 0: Edit Profil & Foto, 1: Ganti Kata Sandi

  late TextEditingController _namaController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;

  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _isLoadingProfile = false;
  bool _isLoadingPassword = false;
  bool _obscureOldPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  String? _localAvatarPath;
  String? _base64Image;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _namaController = TextEditingController(text: user?.namaLengkap ?? user?.username ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );

      if (picked != null) {
        final bytes = await File(picked.path).readAsBytes();
        final base64Str = 'data:image/jpeg;base64,${base64Encode(bytes)}';

        setState(() {
          _localAvatarPath = picked.path;
          _base64Image = base64Str;
        });

        // Simpan langsung ke backend
        _saveAvatar(base64Str);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih foto: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _saveAvatar(String base64Photo) async {
    try {
      final authProvider = context.read<AuthProvider>();
      final currentUser = authProvider.currentUser;
      if (currentUser != null) {
        await authProvider.updateUserProfile(
          namaLengkap: currentUser.namaLengkap,
          email: currentUser.email.isNotEmpty ? currentUser.email : null,
          phone: currentUser.phone,
          fotoProfil: base64Photo,
        );
        await authProvider.refreshProfile();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto profil berhasil diperbarui!'),
            backgroundColor: Color(0xFF0B4619),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan foto profil: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showImagePickerSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Pilih Sumber Foto Profil',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.emerald50,
                  child: Icon(Icons.camera_alt, color: Color(0xFF0B4619)),
                ),
                title: const Text('Ambil dari Kamera HP', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.emerald50,
                  child: Icon(Icons.photo_library, color: Color(0xFF0B4619)),
                ),
                title: const Text('Pilih dari Galeri Foto', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSaveProfile() async {
    final cleanName = _namaController.text.trim();
    if (cleanName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama lengkap tidak boleh kosong'), backgroundColor: AppColors.error),
      );
      return;
    }

    final cleanEmail = _emailController.text.trim();
    if (cleanEmail.isNotEmpty) {
      final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
      if (!emailRegex.hasMatch(cleanEmail)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Format email tidak valid (contoh: user@pesantren.id)'), backgroundColor: AppColors.error),
        );
        return;
      }
    }

    setState(() => _isLoadingProfile = true);
    try {
      final authProvider = context.read<AuthProvider>();

      final updatedUser = await authProvider.updateUserProfile(
        namaLengkap: cleanName,
        email: cleanEmail.isNotEmpty ? cleanEmail : null,
        phone: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
        fotoProfil: _base64Image,
      );

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_email', updatedUser.email);
      } catch (_) {}

      await authProvider.refreshProfile();

      if (!mounted) return;

      _namaController.text = updatedUser.displayName;
      _emailController.text = updatedUser.email;
      _phoneController.text = updatedUser.phone ?? '';

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil akun berhasil disimpan secara permanen!'),
          backgroundColor: Color(0xFF0B4619),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan profil: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  Future<void> _handleChangePassword() async {
    if (_oldPasswordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi lama harus diisi'), backgroundColor: AppColors.error),
      );
      return;
    }
    if (_newPasswordController.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi baru minimal 8 karakter'), backgroundColor: AppColors.error),
      );
      return;
    }
    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi kata sandi tidak cocok'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoadingPassword = true);
    try {
      await _dio.post(
        '/auth/change-password',
        data: {
          'old_password': _oldPasswordController.text,
          'new_password': _newPasswordController.text,
        },
      );

      if (mounted) {
        _oldPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kata sandi berhasil diperbarui!'),
            backgroundColor: Color(0xFF0B4619),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengganti password: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingPassword = false);
    }
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.logout_rounded, color: AppColors.error),
            SizedBox(width: 10),
            Text('Konfirmasi Keluar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun ini? Sesi Anda akan dihapus dan Anda akan diarahkan ke halaman Login.',
          style: TextStyle(fontSize: 13, color: AppColors.textMain),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSec, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AuthProvider>().logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Keluar Akun', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  ImageProvider? _getAvatarImage(String? fotoUrl) {
    if (_localAvatarPath != null) {
      return FileImage(File(_localAvatarPath!));
    }
    if (_base64Image != null && _base64Image!.contains(',')) {
      try {
        final b64 = _base64Image!.split(',').last;
        return MemoryImage(base64Decode(b64));
      } catch (_) {}
    }
    if (fotoUrl != null && fotoUrl.isNotEmpty) {
      if (fotoUrl.startsWith('http')) {
        return NetworkImage(fotoUrl);
      }
      if (fotoUrl.contains(',')) {
        try {
          final b64 = fotoUrl.split(',').last;
          return MemoryImage(base64Decode(b64));
        } catch (_) {}
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final roleName = user?.role.toUpperCase() ?? 'PENGGUNA';

    // Label & value ID akun berdasarkan peran
    String idLabel = 'NIS / NIP (Terkunci)';
    String idValue = '-';
    if (user != null) {
      if (user.role.toLowerCase() == 'santri') {
        idLabel = 'NIS (Terkunci)';
        idValue = (user.identitasId?.isNotEmpty == true) ? user.identitasId! : user.username;
      } else if (user.role.toLowerCase() == 'guru') {
        idLabel = 'NIP (Terkunci)';
        idValue = (user.guruId?.isNotEmpty == true)
            ? user.guruId!
            : (user.identitasId?.isNotEmpty == true ? user.identitasId! : user.username);
      } else if (user.role.toLowerCase() == 'wali') {
        idLabel = 'ID Wali (Terkunci)';
        idValue = (user.waliId?.isNotEmpty == true)
            ? user.waliId!
            : (user.identitasId?.isNotEmpty == true ? user.identitasId! : user.username);
      } else {
        idLabel = 'ID Akun (Terkunci)';
        idValue = user.username.isNotEmpty ? user.username : user.id;
      }
    }

    final avatarImage = _getAvatarImage(user?.fotoUrl);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Pengaturan Akun & Profil',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF0B4619),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Kembali',
                onPressed: () => Navigator.pop(context),
              )
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Color(0xFFFECACA)),
            tooltip: 'Keluar Akun',
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Header Ringkas Profil (Sesuai Web Dashboard) ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B4619), Color(0xFF165B37)],
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFD4AF37).withOpacity(0.2),
                    border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
                  ),
                  child: const Center(
                    child: Icon(Icons.person, color: Color(0xFFFDE68A), size: 22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ?? 'Pengguna',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Text(
                            'Role: ',
                            style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              roleName,
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Tab Bar Navigasi (Sesuai Web: Edit Profil & Foto vs Ganti Kata Sandi) ──
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _activeTab = 0;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: _activeTab == 0 ? Colors.white : Colors.transparent,
                        border: Border(
                          bottom: BorderSide(
                            color: _activeTab == 0 ? const Color(0xFF0B4619) : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Edit Profil & Foto',
                          style: TextStyle(
                            color: _activeTab == 0 ? const Color(0xFF0B4619) : const Color(0xFF64748B),
                            fontWeight: _activeTab == 0 ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _activeTab = 1;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: _activeTab == 1 ? Colors.white : Colors.transparent,
                        border: Border(
                          bottom: BorderSide(
                            color: _activeTab == 1 ? const Color(0xFF0B4619) : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Ganti Kata Sandi',
                          style: TextStyle(
                            color: _activeTab == 1 ? const Color(0xFF0B4619) : const Color(0xFF64748B),
                            fontWeight: _activeTab == 1 ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Isi Form berdasarkan Tab Aktif ──
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  if (_activeTab == 0) ...[
                    // ── TAB 1: Edit Profil & Foto ──
                    // Upload Avatar Section
                    Center(
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFFD4AF37), width: 3),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x20000000), blurRadius: 10, offset: Offset(0, 4)),
                                  ],
                                ),
                                child: CircleAvatar(
                                  radius: 44,
                                  backgroundColor: const Color(0xFF0B4619),
                                  backgroundImage: avatarImage,
                                  child: avatarImage == null
                                      ? Text(
                                          user?.initials ?? 'U',
                                          style: const TextStyle(
                                            fontSize: 32,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFFDE68A),
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: InkWell(
                                  onTap: _showImagePickerSheet,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFD4AF37),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(color: Color(0x30000000), blurRadius: 6, offset: Offset(0, 2)),
                                      ],
                                    ),
                                    child: const Icon(Icons.camera_alt, size: 17, color: Color(0xFF041C10)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Klik ikon kamera untuk ganti foto profil',
                            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Locked Fields: Username & NIS/NIP
                    Row(
                      children: [
                        Expanded(
                          child: _buildReadOnlyField(
                            label: 'Username (ID Akun)',
                            value: user?.username ?? '-',
                            icon: Icons.lock_outline,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildReadOnlyField(
                            label: idLabel,
                            value: idValue,
                            icon: Icons.lock_outline,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '* Username dan NIS/NIP bersifat permanen dan tidak dapat diubah oleh pengguna.',
                        style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Editable Field: Nama Lengkap
                    _buildTextInput(
                      controller: _namaController,
                      label: 'Nama Lengkap',
                      placeholder: 'Masukkan nama lengkap',
                      icon: Icons.person_outline,
                      isRequired: true,
                    ),

                    const SizedBox(height: 14),

                    // Editable Field: Email (Opsional)
                    _buildTextInput(
                      controller: _emailController,
                      label: 'Email (Opsional)',
                      placeholder: 'Belum diatur (opsional)',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      helperText: 'Bisa dikosongkan jika santri belum memiliki email.',
                    ),

                    const SizedBox(height: 14),

                    // Editable Field: Nomor HP / WA (Opsional)
                    _buildTextInput(
                      controller: _phoneController,
                      label: 'Nomor HP / WhatsApp (Opsional)',
                      placeholder: 'Belum diatur (contoh: 08123456789)',
                      icon: Icons.phone_android_outlined,
                      keyboardType: TextInputType.phone,
                    ),

                    const SizedBox(height: 20),

                    // Tombol Simpan Profil
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isLoadingProfile ? null : _handleSaveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0B4619),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                        ),
                        child: _isLoadingProfile
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                'Simpan Perubahan',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                      ),
                    ),
                  ] else ...[
                    // ── TAB 2: Ganti Kata Sandi ──
                    _buildTextInput(
                      controller: _oldPasswordController,
                      label: 'Kata Sandi Lama',
                      placeholder: 'Masukkan kata sandi saat ini',
                      icon: Icons.key_outlined,
                      obscureText: _obscureOldPassword,
                      isRequired: true,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureOldPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 18,
                          color: const Color(0xFF64748B),
                        ),
                        onPressed: () => setState(() => _obscureOldPassword = !_obscureOldPassword),
                      ),
                    ),

                    const SizedBox(height: 14),

                    _buildTextInput(
                      controller: _newPasswordController,
                      label: 'Kata Sandi Baru (Minimal 8 Karakter)',
                      placeholder: 'Minimal 8 karakter unik',
                      icon: Icons.lock_reset_outlined,
                      obscureText: _obscureNewPassword,
                      isRequired: true,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNewPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 18,
                          color: const Color(0xFF64748B),
                        ),
                        onPressed: () => setState(() => _obscureNewPassword = !_obscureNewPassword),
                      ),
                    ),

                    const SizedBox(height: 14),

                    _buildTextInput(
                      controller: _confirmPasswordController,
                      label: 'Konfirmasi Kata Sandi Baru',
                      placeholder: 'Ketik ulang kata sandi baru',
                      icon: Icons.check_circle_outline,
                      obscureText: _obscureConfirmPassword,
                      isRequired: true,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 18,
                          color: const Color(0xFF64748B),
                        ),
                        onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Tombol Perbarui Sandi
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isLoadingPassword ? null : _handleChangePassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0B4619),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                        ),
                        child: _isLoadingPassword
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                'Perbarui Kata Sandi',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                      ),
                    ),
                  ],

                  // ── Sesi Pengguna / Logout Section (Tersinkron dengan Modal Web) ──
                  const SizedBox(height: 30),
                  Container(
                    padding: const EdgeInsets.only(top: 18),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Sesi Pengguna',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Keluar dari akun Anda saat ini',
                              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          onPressed: _confirmLogout,
                          icon: const Icon(Icons.logout_rounded, size: 16),
                          label: const Text('Keluar Akun', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFEF2F2),
                            foregroundColor: const Color(0xFFDC2626),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextInput({
    required TextEditingController controller,
    required String label,
    required String placeholder,
    required IconData icon,
    bool obscureText = false,
    bool isRequired = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    String? helperText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
            ),
            if (isRequired)
              const Text(' *', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            keyboardType: keyboardType,
            style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              isDense: true,
              hintText: placeholder,
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13, fontWeight: FontWeight.normal),
              prefixIcon: Icon(icon, size: 18, color: const Color(0xFF64748B)),
              suffixIcon: suffixIcon,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            ),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            helperText,
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
          ),
        ],
      ],
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: const Color(0xFF64748B)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF475569),
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

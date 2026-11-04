// lib/presentation/auth/register_page.dart
// Halaman Registrasi Akun Baru (Santri, Guru, Wali Santri) dengan formulir dinamis & persetujuan admin

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/loading_overlay.dart';
import '../widgets/common/pesantren_app_bar.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _tempatLahirController = TextEditingController();
  final _tglLahirController = TextEditingController();
  final _alamatController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _identitasIdController = TextEditingController(); // NIS (Santri) atau NIP (Guru)
  final _nomorHpWaliController = TextEditingController(); // Khusus Santri (Opsional)
  final _anakNisController = TextEditingController(); // Khusus Wali Santri (Wajib)
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();

  DateTime? _selectedTglLahir;
  String _selectedRole = AppConstants.roleSantri;
  String _selectedJenisKelamin = 'laki-laki';
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _namaController.dispose();
    _tempatLahirController.dispose();
    _tglLahirController.dispose();
    _alamatController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _identitasIdController.dispose();
    _nomorHpWaliController.dispose();
    _anakNisController.dispose();
    _passController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final now = DateTime.now();
    final initialDate = _selectedTglLahir ?? DateTime(now.year - 15, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.emerald700,
              onPrimary: Colors.white,
              onSurface: AppColors.textMain,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedTglLahir = picked;
        _tglLahirController.text =
            "${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      });
    }
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final isWali = _selectedRole == AppConstants.roleWali || _selectedRole == AppConstants.roleWaliSantri;
    final isSantri = _selectedRole == AppConstants.roleSantri;
    final isGuru = _selectedRole == AppConstants.roleGuru;

    // Validasi eksplisit per peran
    if (isSantri && _identitasIdController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('NIS (Nomor Induk Santri) wajib diisi!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (isGuru && _identitasIdController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('NIP / ID Guru wajib diisi!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (isWali && _anakNisController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('NIS Anak (Santri) yang Diwakili wajib diisi!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_passController.text != _confirmPassController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Konfirmasi kata sandi tidak cocok!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.register(
      namaLengkap: _namaController.text.trim(),
      tempatLahir: _tempatLahirController.text.trim(),
      tanggalLahir: _tglLahirController.text.isNotEmpty ? _tglLahirController.text : null,
      jenisKelamin: _selectedJenisKelamin,
      alamat: _alamatController.text.trim(),
      email: _emailController.text.trim(),
      password: _passController.text,
      role: _selectedRole,
      phone: _phoneController.text.trim(),
      nomorHpWali: isSantri && _nomorHpWaliController.text.trim().isNotEmpty
          ? _nomorHpWaliController.text.trim()
          : null,
      identitasId: !isWali && _identitasIdController.text.trim().isNotEmpty
          ? _identitasIdController.text.trim()
          : null,
      anakNis: isWali && _anakNisController.text.trim().isNotEmpty
          ? _anakNisController.text.trim()
          : null,
    );

    if (!mounted) return;

    if (success) {
      // Tampilkan notifikasi persetujuan admin sesuai instruksi mutlak
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: Color(0xFFD1FAE5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline, color: AppColors.emerald700, size: 38),
              ),
              const SizedBox(height: 18),
              const Text(
                'Pendaftaran Berhasil!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textMain),
              ),
              const SizedBox(height: 10),
              const Text(
                'Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.textSec, height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop(); // Kembali ke login
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Kembali ke Halaman Login', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final errorMsg = authProvider.errorMessage ?? 'Pendaftaran gagal. Silakan coba lagi.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Widget _buildRoleTab({
    required String role,
    required String label,
    required IconData icon,
    required String subtitle,
  }) {
    final isSelected = _selectedRole == role || (role == AppConstants.roleWali && _selectedRole == AppConstants.roleWaliSantri);
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedRole = role;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.emerald700 : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.emerald700 : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? Colors.white : AppColors.textSec,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : AppColors.textMain,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? const Color(0xFFA7F3D0) : AppColors.textMuted,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Pendaftaran Akun Baru',
        subtitle: 'Santri, Dewan Guru & Wali Santri',
        showBackButton: true,
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/login');
          }
        },
      ),
      body: LoadingOverlay(
        isLoading: authProvider.isLoading,
        message: 'Mendaftarkan akun baru...',
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Info Card Verifikasi
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.gold50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.gold300),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: AppColors.gold700, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Setiap pendaftaran baru berstatus "Menunggu Verifikasi" dan harus disetujui oleh Bagian Administrasi / Tata Usaha Pesantren.',
                        style: TextStyle(fontSize: 12, color: AppColors.gold800, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── 1. Role Selector Tab (Santri / Guru / Wali Santri)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pilih Peran Akun (*):',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textMain),
                  ),
                  Text(
                    _selectedRole == AppConstants.roleSantri
                        ? 'Wajib NIS & HP Wali Opsional'
                        : (_selectedRole == AppConstants.roleGuru
                            ? 'Wajib NIP Guru'
                            : 'Wajib NIS Anak Santri'),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emerald700),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    _buildRoleTab(
                      role: AppConstants.roleSantri,
                      label: 'Santri',
                      icon: Icons.school_outlined,
                      subtitle: 'Wajib NIS',
                    ),
                    const SizedBox(width: 6),
                    _buildRoleTab(
                      role: AppConstants.roleGuru,
                      label: 'Guru',
                      icon: Icons.menu_book,
                      subtitle: 'Wajib NIP',
                    ),
                    const SizedBox(width: 6),
                    _buildRoleTab(
                      role: AppConstants.roleWali,
                      label: 'Wali Santri',
                      icon: Icons.family_restroom,
                      subtitle: 'NIS Anak',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── 2. Form Input Fields
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    // 1. Nama Lengkap (Wajib)
                    TextFormField(
                      controller: _namaController,
                      decoration: InputDecoration(
                        labelText: 'Nama Lengkap *',
                        hintText: 'Ahmad Al-Faruq',
                        prefixIcon: const Icon(Icons.badge_outlined, color: AppColors.emerald700),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Nama lengkap wajib diisi' : null,
                    ),
                    const SizedBox(height: 14),

                    // 2. Tempat Lahir (Wajib)
                    TextFormField(
                      controller: _tempatLahirController,
                      decoration: InputDecoration(
                        labelText: 'Tempat Lahir *',
                        hintText: 'Contoh: Surabaya',
                        prefixIcon: const Icon(Icons.location_city_outlined, color: AppColors.emerald700),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Tempat lahir wajib diisi' : null,
                    ),
                    const SizedBox(height: 14),

                    // 3. Tanggal Lahir (Wajib)
                    TextFormField(
                      controller: _tglLahirController,
                      readOnly: true,
                      onTap: () => _selectDate(context),
                      decoration: InputDecoration(
                        labelText: 'Tanggal Lahir *',
                        hintText: 'Pilih Tanggal Lahir',
                        prefixIcon: const Icon(Icons.calendar_today_outlined, color: AppColors.emerald700),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.edit_calendar_outlined, color: AppColors.emerald700),
                          onPressed: () => _selectDate(context),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Tanggal lahir wajib diisi' : null,
                    ),
                    const SizedBox(height: 14),

                    // 4. Jenis Kelamin (Wajib)
                    DropdownButtonFormField<String>(
                      initialValue: _selectedJenisKelamin,
                      decoration: InputDecoration(
                        labelText: 'Jenis Kelamin *',
                        prefixIcon: const Icon(Icons.people_outline, color: AppColors.emerald700),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'laki-laki', child: Text('Laki-laki')),
                        DropdownMenuItem(value: 'perempuan', child: Text('Perempuan')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedJenisKelamin = val;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),

                    // 5. Alamat Lengkap (Wajib)
                    TextFormField(
                      controller: _alamatController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Alamat Lengkap *',
                        hintText: 'Contoh: Jl. Pesantren No. 12, RT 02/05, Sukamaju',
                        prefixIcon: const Icon(Icons.home_outlined, color: AppColors.emerald700),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Alamat lengkap wajib diisi' : null,
                    ),
                    const SizedBox(height: 14),

                    // 6. Email (Wajib)
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email Aktif *',
                        hintText: 'nama@email.com',
                        prefixIcon: const Icon(Icons.email_outlined, color: AppColors.emerald700),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
                        if (!v.contains('@')) return 'Format email tidak valid';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // 7. Nomor HP (Wajib)
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Nomor HP / WhatsApp *',
                        hintText: '081234567890',
                        prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.emerald700),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Nomor HP wajib diisi' : null,
                    ),
                    const SizedBox(height: 14),

                    // ─────────────────────────────────────────────────────────────
                    // 5. KOLOM DINAMIS BERDASARKAN PERAN
                    // ─────────────────────────────────────────────────────────────

                    // KONDISI 1: JIKA ROLE = SANTRI
                    if (_selectedRole == AppConstants.roleSantri) ...[
                      // Kolom NIS (Nomor Induk Santri) * (Wajib)
                      TextFormField(
                        key: const ValueKey('field_santri_nis'),
                        controller: _identitasIdController,
                        keyboardType: TextInputType.text,
                        decoration: InputDecoration(
                          labelText: 'NIS (Nomor Induk Santri) *',
                          hintText: 'Contoh: 2024001',
                          prefixIcon: const Icon(Icons.badge_outlined, color: AppColors.emerald700),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          helperText: 'Nomor Induk Santri resmi terdaftar di pondok',
                        ),
                        validator: (v) {
                          if (_selectedRole == AppConstants.roleSantri) {
                            if (v == null || v.trim().isEmpty) return 'NIS (Nomor Induk Santri) wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Kolom Nomor HP Wali (Opsional)
                      TextFormField(
                        key: const ValueKey('field_santri_hp_wali'),
                        controller: _nomorHpWaliController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'Nomor HP Wali (Opsional)',
                          hintText: 'Bisa dikosongkan jika belum ada',
                          prefixIcon: const Icon(Icons.contact_phone_outlined, color: AppColors.textMuted),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          helperText: 'Nomor kontak wali untuk notifikasi pondok',
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // KONDISI 2: JIKA ROLE = GURU
                    if (_selectedRole == AppConstants.roleGuru) ...[
                      // Kolom NIP / ID Guru * (Wajib)
                      // (Nomor HP Wali disembunyikan/dihapus)
                      TextFormField(
                        key: const ValueKey('field_guru_nip'),
                        controller: _identitasIdController,
                        keyboardType: TextInputType.text,
                        decoration: InputDecoration(
                          labelText: 'NIP / ID Guru *',
                          hintText: 'Contoh: 198501012010011001',
                          prefixIcon: const Icon(Icons.badge_outlined, color: AppColors.emerald700),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          helperText: 'Nomor Induk Pegawai atau ID Asatidz',
                        ),
                        validator: (v) {
                          if (_selectedRole == AppConstants.roleGuru) {
                            if (v == null || v.trim().isEmpty) return 'NIP / ID Guru wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                    ],

                    // KONDISI 3: JIKA ROLE = WALI SANTRI
                    if (_selectedRole == AppConstants.roleWali || _selectedRole == AppConstants.roleWaliSantri) ...[
                      // (ID/NIS/NIP disembunyikan/dihapus)
                      // (Nomor HP Wali disembunyikan/dihapus)
                      // Kolom NIS Anak (Santri) yang Diwakili * (Wajib di bawah Nomor HP)
                      TextFormField(
                        key: const ValueKey('field_wali_anak_nis'),
                        controller: _anakNisController,
                        keyboardType: TextInputType.text,
                        decoration: InputDecoration(
                          labelText: 'NIS Anak (Santri) yang Diwakili *',
                          hintText: 'Contoh: 2024001',
                          prefixIcon: const Icon(Icons.family_restroom, color: AppColors.emerald700),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          helperText: 'Wajib diisi agar sistem dapat merelasikan akun Anda dengan data anak',
                        ),
                        validator: (v) {
                          if (_selectedRole == AppConstants.roleWali || _selectedRole == AppConstants.roleWaliSantri) {
                            if (v == null || v.trim().isEmpty) return 'NIS Anak (Santri) yang Diwakili wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                    ],

                    // 6. Kata Sandi (Wajib)
                    TextFormField(
                      controller: _passController,
                      obscureText: _obscurePass,
                      decoration: InputDecoration(
                        labelText: 'Kata Sandi *',
                        hintText: 'Minimal 6 karakter',
                        prefixIcon: const Icon(Icons.lock_outline, color: AppColors.emerald700),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscurePass = !_obscurePass),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) {
                        if (v == null || v.length < 6) return 'Kata sandi minimal 6 karakter';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // 7. Konfirmasi Kata Sandi (Wajib)
                    TextFormField(
                      controller: _confirmPassController,
                      obscureText: _obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Konfirmasi Kata Sandi *',
                        hintText: 'Ulangi kata sandi',
                        prefixIcon: const Icon(Icons.lock_clock_outlined, color: AppColors.emerald700),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) {
                        if (v != _passController.text) return 'Konfirmasi kata sandi tidak cocok';
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: authProvider.isLoading ? null : _handleRegister,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 2,
                        ),
                        child: const Text('Kirim Pendaftaran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Sudah punya akun? Masuk di sini', style: TextStyle(color: AppColors.emerald700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

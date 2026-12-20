// lib/presentation/admin/admin_user_manajemen_page.dart
// Halaman Manajemen User & Admin (100% Selaras dengan UserManajemenPage.tsx di Web)

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../home/views/admin_beranda_view.dart';
import '../widgets/common/pesantren_app_bar.dart';

class AdminUserManajemenPage extends StatefulWidget {
  final bool? showBackButton;

  const AdminUserManajemenPage({super.key, this.showBackButton});

  @override
  State<AdminUserManajemenPage> createState() => _AdminUserManajemenPageState();
}

class _AdminUserManajemenPageState extends State<AdminUserManajemenPage> {
  final DioClient _dio = DioClient();
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  bool _isDeleting = false;
  String _searchQuery = '';
  String _selectedRole = 'semua';
  String _selectedStatus = 'semua';

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchUsers({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _isLoading = true);
    }
    try {
      final res = await _dio.get('/users?per_page=100');
      final raw = res.data is Map
          ? (res.data['data'] ?? res.data['items'] ?? [])
          : (res.data is List ? res.data : []);
      if (raw is List && mounted) {
        setState(() {
          _users = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> get _filteredUsers {
    return _users.where((u) {
      final role = (u['role'] ?? u['role_nama'] ?? '').toString().toLowerCase();
      final status = (u['status'] ?? 'active').toString().toLowerCase();
      final name = (u['nama_lengkap'] ?? u['username'] ?? '').toString().toLowerCase();
      final username = (u['username'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();

      if (_selectedRole != 'semua') {
        if (_selectedRole == 'wali' && (role != 'wali' && role != 'wali_santri')) return false;
        if (_selectedRole != 'wali' && role != _selectedRole) return false;
      }

      if (_selectedStatus != 'semua' && status != _selectedStatus) return false;

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final match = name.contains(q) || username.contains(q) || email.contains(q);
        if (!match) return false;
      }

      return true;
    }).toList();
  }

  void _showAddAdminDialog() {
    final namaC = TextEditingController();
    final userC = TextEditingController();
    final emailC = TextEditingController();
    final passC = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.person_add_alt_1, color: AppColors.emerald700),
              SizedBox(width: 10),
              Text('Tambah Admin Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: namaC,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap *', hintText: 'Contoh: H. Ahmad Fauzi'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: userC,
                  decoration: const InputDecoration(labelText: 'Username *', hintText: 'Contoh: admin_fauzi'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailC,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email *', hintText: 'fauzi@pesantren.id'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passC,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password Akun *', hintText: 'Minimal 6 karakter'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      if (namaC.text.trim().isEmpty ||
                          userC.text.trim().isEmpty ||
                          emailC.text.trim().isEmpty ||
                          passC.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Semua kolom wajib diisi!')),
                        );
                        return;
                      }

                      setDialogState(() => isSaving = true);
                      try {
                        await _dio.post('/users/admin', data: {
                          'nama_lengkap': namaC.text.trim(),
                          'username': userC.text.trim(),
                          'email': emailC.text.trim(),
                          'password': passC.text.trim(),
                        });

                        if (!mounted) return;
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Admin baru berhasil ditambahkan!'),
                            backgroundColor: AppColors.emerald700,
                          ),
                        );
                        _fetchUsers();
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Gagal menambah admin: $e'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              child: Text(isSaving ? 'Menyimpan...' : 'Simpan Admin'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleUserStatus(Map<String, dynamic> u) async {
    final currentStatus = (u['status'] ?? 'active').toString().toLowerCase();
    final newStatus = currentStatus == 'active' ? 'suspended' : 'active';
    final userId = u['id'];

    try {
      await _dio.put('/users/$userId/status', data: {'status': newStatus});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status pengguna berhasil diubah menjadi ${newStatus.toUpperCase()}'),
          backgroundColor: AppColors.emerald700,
        ),
      );
      _fetchUsers();
    } catch (_) {
      try {
        await _dio.put('/users/$userId/verify', data: {'status': newStatus});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status pengguna diubah menjadi ${newStatus.toUpperCase()}'),
            backgroundColor: AppColors.emerald700,
          ),
        );
        _fetchUsers();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengubah status: $e'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  String _extractErrorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final detail = data['detail'] ?? data['message'];
        if (detail != null && detail.toString().trim().isNotEmpty) {
          return detail.toString();
        }
      }
      if (error.message != null && error.message!.trim().isNotEmpty) {
        return error.message!;
      }
    }
    return error.toString();
  }

  Future<void> _deleteUser(Map<String, dynamic> u) async {
    final userId = u['id'];
    if (userId == null || _isDeleting) return;

    final nama = (u['nama_lengkap'] ?? u['username'] ?? 'Pengguna').toString();
    final role = (u['role'] ?? u['role_nama'] ?? '').toString().toLowerCase();
    final isGuru = role == 'guru';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(isGuru ? 'Hapus Data Guru' : 'Hapus Akun Pengguna'),
        content: Text(
          isGuru
              ? 'Apakah Anda yakin ingin menghapus guru ini?\n\nNama: $nama\nProfil guru, jadwal mengajar, dan riwayat absensi terkait akan ikut terhapus.'
              : 'Apakah Anda yakin ingin menghapus pengguna ini?\n\nNama: $nama\nSeluruh data terkait akun ini akan ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      final res = await _dio.delete('/users/$userId');
      if (res.statusCode == 200 || res.statusCode == 204 || res.statusCode == 404) {
        if (mounted) {
          setState(() {
            _users.removeWhere((item) => item['id'].toString() == userId.toString());
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isGuru ? 'Guru berhasil dihapus' : 'Pengguna berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
            ),
          );
          AdminBerandaView.refresh();
          await _fetchUsers(silent: true);
        }
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        if (mounted) {
          setState(() {
            _users.removeWhere((item) => item['id'].toString() == userId.toString());
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isGuru ? 'Guru berhasil dihapus' : 'Pengguna berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
            ),
          );
          AdminBerandaView.refresh();
          await _fetchUsers(silent: true);
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus akun: ${_extractErrorMessage(e)}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  Color _getRoleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return const Color(0xFF065F46);
      case 'guru':
        return const Color(0xFF1D4ED8);
      case 'wali':
      case 'wali_santri':
        return const Color(0xFF7C3AED);
      case 'santri':
        return const Color(0xFFB45309);
      default:
        return AppColors.textSec;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.watch<AuthProvider>().currentUser?.id;
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Manajemen User & Admin',
        subtitle: 'Pengelolaan Hak Akses & Status Akun',
        showBackButton: widget.showBackButton ?? Navigator.of(context).canPop(),
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Segarkan',
            onPressed: _fetchUsers,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.gold500,
        foregroundColor: AppColors.emerald950,
        elevation: 4,
        icon: const Icon(Icons.person_add_alt_1, size: 20),
        label: const Text('+ Tambah Admin Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        onPressed: _showAddAdminDialog,
      ),
      body: Column(
        children: [
          // ── Quick Add Admin Banner ──
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF064E3B), Color(0xFF022C22)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.admin_panel_settings, color: AppColors.gold400, size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Manajemen Admin & RBAC', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                      Text('Tambah pengelola atau atur hak akses pengguna', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold500,
                    foregroundColor: AppColors.emerald950,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _showAddAdminDialog,
                  icon: const Icon(Icons.person_add_alt_1, size: 16),
                  label: const Text('+ Admin Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                ),
              ],
            ),
          ),

          // ── Search Bar ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama, username, atau email...',
                hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textMuted),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
            ),
          ),

          // ── Filter Chips ──
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                _buildFilterChip('semua', 'Semua (${_users.length})'),
                const SizedBox(width: 8),
                _buildFilterChip('admin', 'Admin'),
                const SizedBox(width: 8),
                _buildFilterChip('guru', 'Guru'),
                const SizedBox(width: 8),
                _buildFilterChip('wali', 'Wali Santri'),
                const SizedBox(width: 8),
                _buildFilterChip('santri', 'Santri'),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // ── Users List ──
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                : _filteredUsers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.people_outline, size: 48, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'Tidak ada akun yang cocok dengan "$_searchQuery"'
                                  : 'Belum ada pengguna terdaftar',
                              style: const TextStyle(fontSize: 13, color: AppColors.textSec, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                        itemCount: _filteredUsers.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final u = _filteredUsers[idx];
                          final role = (u['role'] ?? u['role_nama'] ?? 'santri').toString();
                          final status = (u['status'] ?? 'active').toString().toLowerCase();
                          final isActive = status == 'active';
                          final roleColor = _getRoleColor(role);
                          final isSelf = currentUserId != null && u['id'].toString() == currentUserId.toString();
                          final displayName = (u['nama_lengkap'] ?? u['username'] ?? 'U').toString().trim();
                          final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: roleColor.withOpacity(0.12),
                                  child: Text(
                                    initial,
                                    style: TextStyle(color: roleColor, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              u['nama_lengkap'] ?? u['username'] ?? 'Pengguna',
                                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textMain),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: roleColor.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              role.toUpperCase(),
                                              style: TextStyle(color: roleColor, fontSize: 10, fontWeight: FontWeight.w800),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '@${u['username']} • ${u['email'] ?? '-'}',
                                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSec),
                                      ),
                                      const SizedBox(height: 8),
                                      SizedBox(
                                        width: double.infinity,
                                        child: Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isActive ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isActive ? '● AKTIF' : '● SUSPEND',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: isActive ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                                                ),
                                              ),
                                            ),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                TextButton(
                                                  style: TextButton.styleFrom(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                  ),
                                                  onPressed: () => _toggleUserStatus(u),
                                                  child: Text(
                                                    isActive ? 'Nonaktifkan' : 'Aktifkan Akun',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.bold,
                                                      color: isActive ? AppColors.error : AppColors.emerald700,
                                                    ),
                                                  ),
                                                ),
                                                if (!isSelf) ...[
                                                  const SizedBox(width: 4),
                                                  SizedBox(
                                                    width: 28,
                                                    height: 28,
                                                    child: IconButton(
                                                      icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 18),
                                                      tooltip: role.toLowerCase() == 'guru' ? 'Hapus Guru' : 'Hapus Pengguna',
                                                      padding: EdgeInsets.zero,
                                                      visualDensity: VisualDensity.compact,
                                                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                                      onPressed: _isDeleting ? null : () => _deleteUser(u),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedRole == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedRole = key);
      },
      selectedColor: AppColors.emerald700,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? Colors.white : AppColors.textMain,
      ),
      backgroundColor: Colors.white,
      side: BorderSide(color: isSelected ? AppColors.emerald700 : AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

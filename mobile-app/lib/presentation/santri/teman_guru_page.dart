// lib/presentation/santri/teman_guru_page.dart
// Halaman Khusus Santri: Teman Sekelas (Murni Data Santri Satu Rombel Tanpa Tab Dewan Guru)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class TemanGuruPage extends StatefulWidget {
  final int initialTabIndex;

  const TemanGuruPage({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<TemanGuruPage> createState() => _TemanGuruPageState();
}

class _TemanGuruPageState extends State<TemanGuruPage> {
  final TextEditingController _searchTemanController = TextEditingController();

  List<dynamic> _temanList = [];
  dynamic _currentKelasId;
  String _namaKelas = 'Kelas Santri';
  bool _isLoadingTeman = true;
  String? _errorTeman;

  @override
  void initState() {
    super.initState();
    _fetchTemanSekelas();
  }

  @override
  void dispose() {
    _searchTemanController.dispose();
    super.dispose();
  }

  Future<void> _fetchTemanSekelas() async {
    setState(() {
      _isLoadingTeman = true;
      _errorTeman = null;
    });

    dynamic targetKelasId = _currentKelasId;
    String? currentUserName;
    String? currentUserId;
    if (mounted) {
      try {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final user = auth.currentUser;
        if (user != null) {
          currentUserName = user.namaLengkap ?? user.username;
          currentUserId = user.id;
        }
      } catch (_) {}
    }

    try {
      final dio = DioClient();
      // 1. Panggil endpoint resmi teman-sekelas
      final res = await dio.get('/santri/teman-sekelas');
      if (mounted && res.data != null) {
        final serverKelasId = res.data['kelas_id'];
        if (serverKelasId != null) {
          targetKelasId = serverKelasId;
          _currentKelasId = serverKelasId;
        }

        final rawList = (res.data['data'] as List<dynamic>?) ?? [];

        // Logika filter ketat: HANYA role == 'santri' DAN ID kelas yang sama
        final santriClassmates = rawList.where((item) {
          final role = (item['role'] ?? item['role_nama'] ?? '').toString().toLowerCase();
          if (role.isNotEmpty && role != 'santri') return false;
          if (role == 'guru' ||
              role == 'admin' ||
              role == 'administrator' ||
              role == 'staf' ||
              role == 'staff' ||
              role == 'wali' ||
              role == 'wali_santri') {
            return false;
          }

          // Blokir ketat jika ada data/atribut guru
          if (item['nip'] != null && item['nip'].toString().isNotEmpty && item['nip'].toString() != '-') {
            return false;
          }
          if (item['bidang_studi'] != null && item['bidang_studi'].toString().isNotEmpty) {
            return false;
          }
          if (item['spesialisasi'] != null && item['spesialisasi'].toString().isNotEmpty) {
            return false;
          }

          // Pastikan santri (memiliki NIS atau role santri)
          final hasNis = item['nis'] != null && item['nis'].toString().isNotEmpty;
          if (!hasNis && role != 'santri') return false;

          // Pastikan memiliki ID kelas yang sama dengan santri yang sedang login
          if (targetKelasId != null && item['kelas_id'] != null) {
            if (item['kelas_id'].toString() != targetKelasId.toString()) {
              return false;
            }
          }

          return true;
        }).toList();

        setState(() {
          _temanList = santriClassmates;
          _namaKelas = res.data['nama_kelas'] ?? 'Kelas Pembelajaran';
          _isLoadingTeman = false;
        });
        return;
      }
    } catch (e) {
      debugPrint('Endpoint /santri/teman-sekelas gagal, menggunakan fallback terfilter: $e');
    }

    // 2. Fallback: Jika endpoint spesifik gagal, pastikan HANYA memanggil /santri/?kelas_id=X (BUKAN /users/all)
    try {
      final dio = DioClient();

      // Cari ID kelas santri yang sedang login jika belum terdeteksi
      if (targetKelasId == null && (currentUserName != null || currentUserId != null)) {
        try {
          final myRes = await dio.get('/santri/', queryParameters: {
            'search': currentUserName ?? '',
          });
          final myData = (myRes.data['data'] as List<dynamic>?) ?? [];
          if (myData.isNotEmpty) {
            final me = myData.firstWhere(
              (s) => (currentUserId != null && s['user_id']?.toString() == currentUserId) ||
                     (currentUserName != null && s['nama_lengkap'] == currentUserName),
              orElse: () => myData.first,
            );
            if (me['kelas_id'] != null) {
              targetKelasId = me['kelas_id'];
              _currentKelasId = me['kelas_id'];
              if (me['kelas_nama'] != null) {
                _namaKelas = me['kelas_nama'];
              }
            }
          }
        } catch (_) {}
      }

      // Parameter query yang spesifik kelas_id (BUKAN /users/all)
      final Map<String, dynamic> queryParams = {'per_page': 100};
      if (targetKelasId != null) {
        queryParams['kelas_id'] = targetKelasId;
      }

      final res = await dio.get('/santri/', queryParameters: queryParams);
      if (mounted) {
        final rawData = (res.data['data'] as List<dynamic>?) ?? [];

        // Logika filter ketat: HANYA role santri & ID kelas yang sama
        final santriClassmates = rawData.where((item) {
          final role = (item['role'] ?? item['role_nama'] ?? '').toString().toLowerCase();
          if (role.isNotEmpty && role != 'santri') return false;
          if (role == 'guru' ||
              role == 'admin' ||
              role == 'administrator' ||
              role == 'staf' ||
              role == 'staff' ||
              role == 'wali' ||
              role == 'wali_santri') {
            return false;
          }

          if (item['nip'] != null && item['nip'].toString().isNotEmpty && item['nip'].toString() != '-') {
            return false;
          }
          if (item['bidang_studi'] != null && item['bidang_studi'].toString().isNotEmpty) {
            return false;
          }
          if (item['spesialisasi'] != null && item['spesialisasi'].toString().isNotEmpty) {
            return false;
          }

          final hasNis = item['nis'] != null && item['nis'].toString().isNotEmpty;
          if (!hasNis && role != 'santri') return false;

          if (targetKelasId != null && item['kelas_id'] != null) {
            if (item['kelas_id'].toString() != targetKelasId.toString()) {
              return false;
            }
          }

          return true;
        }).toList();

        setState(() {
          _temanList = santriClassmates;
          if (santriClassmates.isNotEmpty && santriClassmates.first['kelas_nama'] != null) {
            _namaKelas = santriClassmates.first['kelas_nama'];
          }
          _isLoadingTeman = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _errorTeman = 'Gagal memuat data teman: $err';
          _isLoadingTeman = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const PesantrenAppBar(
        title: 'Teman Sekelas',
        subtitle: 'Daftar Santri Satu Rombel',
        showBackButton: true,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final filtered = _temanList.where((t) {
      // 1. Role filter: HANYA role == 'santri', blokir ketat guru, admin, staf, wali
      final role = (t['role'] ?? t['role_nama'] ?? '').toString().toLowerCase();
      if (role.isNotEmpty && role != 'santri') return false;
      if (role == 'guru' ||
          role == 'admin' ||
          role == 'administrator' ||
          role == 'staf' ||
          role == 'staff' ||
          role == 'wali' ||
          role == 'wali_santri') {
        return false;
      }

      // 2. Blokir data apa pun yang memiliki atribut guru atau staf
      if (t['nip'] != null && t['nip'].toString().isNotEmpty && t['nip'].toString() != '-') {
        return false;
      }
      if (t['bidang_studi'] != null && t['bidang_studi'].toString().isNotEmpty) {
        return false;
      }
      if (t['spesialisasi'] != null && t['spesialisasi'].toString().isNotEmpty) {
        return false;
      }

      // 3. Pastikan ID kelas sama persis dengan santri login jika diketahui
      if (_currentKelasId != null && _currentKelasId.toString().isNotEmpty && t['kelas_id'] != null) {
        if (t['kelas_id'].toString() != _currentKelasId.toString()) {
          return false;
        }
      }

      // 4. Filter teks pencarian
      final q = _searchTemanController.text.toLowerCase().trim();
      if (q.isEmpty) return true;
      final nama = (t['nama_lengkap'] ?? '').toString().toLowerCase();
      final nis = (t['nis'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nis.contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _fetchTemanSekelas(),
      color: AppColors.emerald700,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner Info Kelas
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF041C10), Color(0xFF0B3B24), Color(0xFF135C35)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
              boxShadow: const [
                BoxShadow(color: Color(0x20000000), blurRadius: 10, offset: Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFD4AF37).withOpacity(0.18),
                    border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
                  ),
                  child: const Icon(Icons.class_outlined, color: Color(0xFFFDE68A), size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _namaKelas,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Total ${filtered.length} Santri',
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '• Semester Aktif',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Search Box Teman
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: TextField(
              controller: _searchTemanController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Cari nama teman sekelas atau NIS...',
                hintStyle: const TextStyle(fontSize: 13, color: AppColors.textSec),
                prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.emerald700),
                suffixIcon: _searchTemanController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchTemanController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // List Data Teman Sekelas
          if (_isLoadingTeman)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(color: AppColors.emerald700),
              ),
            )
          else if (_errorTeman != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Text(_errorTeman!, style: const TextStyle(color: AppColors.error)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => _fetchTemanSekelas(),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          else if (filtered.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  children: const [
                    Icon(Icons.search_off, size: 48, color: AppColors.textSec),
                    SizedBox(height: 12),
                    Text(
                      'Belum ada data',
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textMain, fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...List.generate(filtered.length, (i) {
              final t = filtered[i];
              final isLaki = (t['jenis_kelamin'] ?? '').toString().toLowerCase().contains('laki');

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 1,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor: isLaki ? AppColors.emerald50 : const Color(0xFFFDF2F8),
                    child: Text(
                      (t['nama_lengkap'] ?? 'S')[0].toUpperCase(),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isLaki ? AppColors.emerald700 : const Color(0xFFDB2777),
                      ),
                    ),
                  ),
                  title: Text(
                    t['nama_lengkap'] ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Row(
                    children: [
                      Text(
                        'NIS: ${t['nis'] ?? '-'}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: isLaki ? AppColors.emerald50 : const Color(0xFFFDF2F8),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: isLaki ? AppColors.emerald200 : const Color(0xFFFBCFE8),
                          ),
                        ),
                        child: Text(
                          isLaki ? 'Santri' : 'Santriwati',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isLaki ? AppColors.emerald700 : const Color(0xFFDB2777),
                          ),
                        ),
                      ),
                    ],
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Aktif',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

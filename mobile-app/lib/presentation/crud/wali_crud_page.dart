// lib/presentation/crud/wali_crud_page.dart
// Halaman CRUD Master Data Wali Santri Lengkap di Mobile (Create, Read, Update, Delete)

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';
import '../home/views/admin_beranda_view.dart';

class WaliCrudPage extends StatefulWidget {
  final bool? showBackButton;

  const WaliCrudPage({super.key, this.showBackButton});

  @override
  State<WaliCrudPage> createState() => _WaliCrudPageState();
}

class _WaliCrudPageState extends State<WaliCrudPage> {
  final _searchController = TextEditingController();
  List<dynamic> _waliList = [];
  List<dynamic> _santriList = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchData();
    _fetchSantri();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchData([String? query]) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final token = await DioClient.getToken();
      final dio = DioClient();
      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }

      final res = await dio.get(
        '/wali/',
        queryParameters: params,
        options: Options(
          headers: token != null
              ? {'Authorization': token.startsWith('Bearer ') ? token : 'Bearer $token'}
              : null,
        ),
      );
      if (mounted) {
        setState(() {
          _waliList = res.data['data'] ?? [];
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      debugPrint('[FETCH WALI ERROR] ${e.response?.statusCode}: ${e.response?.data}');
      String errMsg = 'Gagal memuat data wali';
      if (e.response?.data != null && e.response?.data is Map) {
        errMsg = e.response!.data['detail']?.toString() ?? e.message ?? errMsg;
      } else if (e.message != null) {
        errMsg = e.message!;
      }
      if (mounted) {
        setState(() {
          _error = errMsg;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat data wali: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchSantri() async {
    try {
      final dio = DioClient();
      final res = await dio.get('/santri/', queryParameters: {'per_page': 100});
      if (mounted) {
        setState(() {
          _santriList = res.data['data'] ?? [];
        });
      }
    } catch (e) {
      debugPrint('Gagal mengambil daftar santri untuk wali: $e');
    }
  }

  Future<void> _deleteWali(int id, String nama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Data Wali Santri'),
        content: Text('Yakin ingin menghapus relasi wali "$nama"? Data santri terkait tidak akan terhapus.'),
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

    if (confirm != true) return;

    try {
      final res = await DioClient().delete('/wali/$id');
      if (res.statusCode == 200 || res.statusCode == 204 || res.statusCode == 404) {
        if (mounted) {
          setState(() {
            _waliList.removeWhere((w) => w['id'] == id || w['id'].toString() == id.toString());
          });
          AdminBerandaView.refresh();
          _fetchData();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Data wali $nama berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
            ),
          );
        }
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        if (mounted) {
          setState(() {
            _waliList.removeWhere((w) => w['id'] == id || w['id'].toString() == id.toString());
          });
          AdminBerandaView.refresh();
          _fetchData();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Data wali $nama berhasil dihapus (sudah terhapus di backend)'),
              backgroundColor: AppColors.emerald700,
            ),
          );
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showFormModal({Map<String, dynamic>? item}) {
    final isEdit = item != null;
    final id = item?['id'];

    final namaController = TextEditingController(text: item?['nama_lengkap'] ?? '');
    final usernameController = TextEditingController(text: item?['username'] ?? '');
    final emailController = TextEditingController(text: item?['email'] ?? '');
    final teleponController = TextEditingController(text: item?['no_telepon'] ?? '');
    final pekerjaanController = TextEditingController(text: item?['pekerjaan'] ?? '');
    final alamatController = TextEditingController(text: item?['alamat'] ?? '');
    final passwordController = TextEditingController();

    String hubungan = item?['hubungan'] ?? 'Ayah Kandung';
    String jenisKelamin = item?['jenis_kelamin'] ?? 'laki-laki';
    int? selectedSantriId = item?['santri_id'];

    if (selectedSantriId == null && _santriList.isNotEmpty) {
      selectedSantriId = _santriList.first['id'];
    }

    final hubunganOptions = [
      'Ayah Kandung',
      'Ibu Kandung',
      'Kakek/Nenek',
      'Paman/Bibi',
      'Wali Hukum',
      'Kerabat Lainnya'
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.people_alt_outlined, color: AppColors.emerald700, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      isEdit ? 'Edit Data Wali Santri' : 'Tambah Wali Santri Baru',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),

                // Nama Lengkap
                TextField(
                  controller: namaController,
                  decoration: InputDecoration(
                    labelText: 'Nama Lengkap Wali *',
                    hintText: 'Contoh: H. Ahmad Fauzi',
                    prefixIcon: const Icon(Icons.person_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),

                // Username Akun Login (Wajib)
                TextField(
                  controller: usernameController,
                  decoration: InputDecoration(
                    labelText: 'Username Akun Login *',
                    hintText: 'Contoh: ahmad_fauzi',
                    helperText: 'Wajib diisi sebagai ID login utama akun Wali Santri',
                    prefixIcon: const Icon(Icons.alternate_email),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),

                // Email (Opsional)
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email (Gmail) - Opsional',
                    hintText: 'ahmad@gmail.com',
                    helperText: 'Bisa dikosongkan jika wali belum memiliki email',
                    prefixIcon: const Icon(Icons.mail_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),

                // Pilih Santri Binaan
                DropdownButtonFormField<int>(
                  value: selectedSantriId,
                  decoration: InputDecoration(
                    labelText: 'Santri Binaan / Anak *',
                    prefixIcon: const Icon(Icons.school_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _santriList.map<DropdownMenuItem<int>>((s) {
                    final nama = s['nama_lengkap'] ?? 'Santri #${s['id']}';
                    final nisn = s['nisn'] != null ? ' (${s['nisn']})' : '';
                    return DropdownMenuItem<int>(
                      value: s['id'],
                      child: Text('$nama$nisn', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedSantriId = val);
                    }
                  },
                ),
                const SizedBox(height: 14),

                // Hubungan Keluarga
                DropdownButtonFormField<String>(
                  value: hubunganOptions.contains(hubungan) ? hubungan : hubunganOptions.first,
                  decoration: InputDecoration(
                    labelText: 'Hubungan dengan Santri *',
                    prefixIcon: const Icon(Icons.family_restroom),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: hubunganOptions.map((h) => DropdownMenuItem(value: h, child: Text(h))).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => hubungan = val);
                    }
                  },
                ),
                const SizedBox(height: 14),

                // Jenis Kelamin
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Laki-laki', style: TextStyle(fontSize: 14)),
                        value: 'laki-laki',
                        groupValue: jenisKelamin,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => setModalState(() => jenisKelamin = val!),
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Perempuan', style: TextStyle(fontSize: 14)),
                        value: 'perempuan',
                        groupValue: jenisKelamin,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => setModalState(() => jenisKelamin = val!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Nomor Telepon / WA
                TextField(
                  controller: teleponController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Nomor WhatsApp / Telepon *',
                    hintText: '081234567890',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),

                // Pekerjaan
                TextField(
                  controller: pekerjaanController,
                  decoration: InputDecoration(
                    labelText: 'Pekerjaan',
                    hintText: 'Wiraswasta / PNS / Guru',
                    prefixIcon: const Icon(Icons.work_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),

                // Alamat
                TextField(
                  controller: alamatController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Alamat Tempat Tinggal',
                    hintText: 'Jl. Melati No. 12, Kec. Cisarua',
                    prefixIcon: const Icon(Icons.home_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),

                if (!isEdit) ...[
                  // Password Akun
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Password Akun Wali (Opsional)',
                      hintText: 'Default: 12345678',
                      helperText: 'Password default untuk akun baru adalah 12345678',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final nama = namaController.text.trim();
                          final uname = usernameController.text.trim();
                          final email = emailController.text.trim();
                          final telp = teleponController.text.trim();

                          if (nama.isEmpty || selectedSantriId == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Nama lengkap dan santri binaan wajib diisi!'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          if (!isEdit && uname.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Username akun wali santri wajib diisi sebagai ID login!'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          Navigator.of(ctx).pop();

                          final payload = <String, dynamic>{
                            'nama_lengkap': nama,
                            'santri_id': selectedSantriId,
                            'hubungan': hubungan,
                            'jenis_kelamin': jenisKelamin,
                            'no_telepon': telp.isNotEmpty ? telp : null,
                            'pekerjaan': pekerjaanController.text.trim(),
                            'alamat': alamatController.text.trim(),
                          };

                          if (uname.isNotEmpty) {
                            payload['username'] = uname;
                          }

                          if (email.isNotEmpty) {
                            payload['email'] = email;
                          }

                          if (!isEdit) {
                            payload['password'] = passwordController.text.trim().isNotEmpty
                                ? passwordController.text.trim()
                                : '12345678';
                          } else if (passwordController.text.trim().isNotEmpty) {
                            payload['password'] = passwordController.text.trim();
                          }

                          try {
                            final token = await DioClient.getToken();
                            final dio = DioClient();
                            final requestOptions = Options(
                              headers: token != null
                                  ? {'Authorization': token.startsWith('Bearer ') ? token : 'Bearer $token'}
                                  : null,
                            );

                            if (isEdit) {
                              await dio.put('/wali/$id', data: payload, options: requestOptions);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Wali $nama berhasil diperbarui'),
                                    backgroundColor: AppColors.emerald700,
                                  ),
                                );
                              }
                            } else {
                              await dio.post('/wali/', data: payload, options: requestOptions);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Wali $nama berhasil ditambahkan ke database!'),
                                    backgroundColor: AppColors.emerald700,
                                  ),
                                );
                              }
                            }
                            _fetchData();
                            AdminBerandaView.refresh();
                          } on DioException catch (e) {
                            debugPrint('[WALI POST/PUT ERROR] ${e.response?.statusCode}: ${e.response?.data}');
                            String errorMsg = 'Gagal menyimpan wali';
                            if (e.response != null && e.response?.data != null) {
                              final respData = e.response!.data;
                              if (respData is Map && respData.containsKey('detail')) {
                                final detail = respData['detail'];
                                if (detail is List) {
                                  errorMsg = detail.map((d) => d['msg'] ?? d.toString()).join(', ');
                                } else {
                                  errorMsg = detail.toString();
                                }
                              } else {
                                errorMsg = respData.toString();
                              }
                            } else if (e.type == DioExceptionType.connectionTimeout ||
                                e.type == DioExceptionType.sendTimeout ||
                                e.type == DioExceptionType.receiveTimeout) {
                              errorMsg = 'Koneksi timeout. Pastikan server backend aktif di ${DioClient().currentBaseUrl}';
                            } else if (e.type == DioExceptionType.connectionError) {
                              errorMsg = 'Tidak dapat terhubung ke server (${DioClient().currentBaseUrl}). Periksa jaringan atau IP server.';
                            } else {
                              errorMsg = e.message ?? 'Terjadi kesalahan jaringan (${e.type})';
                            }

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(errorMsg),
                                  backgroundColor: AppColors.error,
                                  duration: const Duration(seconds: 4),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Gagal menyimpan: $e'),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(isEdit ? 'Simpan Perubahan' : 'Tambah Wali'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: PesantrenAppBar(
        title: 'Data Wali Santri',
        subtitle: 'Manajemen Relasi Orang Tua & Wali',
        showBackButton: widget.showBackButton ?? true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showFormModal(),
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah Wali', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _fetchData(_searchController.text);
          await _fetchSantri();
        },
        child: Column(
          children: [
            // Search Bar & Summary
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (val) => _fetchData(val),
                    decoration: InputDecoration(
                      hintText: 'Cari nama wali, santri, atau telepon...',
                      prefixIcon: const Icon(Icons.search, color: AppColors.emerald700),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                _fetchData();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Terdaftar: ${_waliList.length} Wali',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.emerald50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.emerald200),
                        ),
                        child: const Text(
                          'Tersinkron Database',
                          style: TextStyle(fontSize: 11, color: AppColors.emerald800, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Content Area
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error_outline, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              Text(_error!, style: TextStyle(color: Colors.grey.shade700)),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => _fetchData(),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald700),
                                child: const Text('Coba Lagi', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        )
                      : _waliList.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.people_outline, size: 64, color: Colors.grey.shade300),
                                  const SizedBox(height: 16),
                                  Text(
                                    _searchController.text.isNotEmpty
                                        ? 'Tidak ada data wali yang cocok'
                                        : 'Belum ada data wali santri',
                                    style: TextStyle(fontSize: 15, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Klik tombol + Tambah Wali di bawah',
                                    style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _waliList.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (ctx, index) {
                                final item = _waliList[index];
                                final id = item['id'];
                                final nama = item['nama_lengkap'] ?? 'Tanpa Nama';
                                final hubungan = item['hubungan'] ?? 'Wali';
                                final santriNama = item['santri_nama'] ?? (item['santri'] != null ? item['santri']['nama_lengkap'] : null) ?? '-';
                                final telepon = item['no_telepon'] ?? '-';
                                final pekerjaan = item['pekerjaan'] ?? '-';
                                final alamat = item['alamat'] ?? '-';

                                return Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxStyle.subtle(),
                                    ],
                                    border: Border.all(color: Colors.grey.shade200),
                                  ),
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            radius: 22,
                                            backgroundColor: AppColors.emerald100,
                                            child: const Icon(Icons.person, color: AppColors.emerald800, size: 24),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  nama,
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                                if (item['username'] != null) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '@${item['username']}${item['email'] != null && item['email'].toString().isNotEmpty ? ' • ${item['email']}' : ''}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                      color: AppColors.emerald700,
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: AppColors.emerald50,
                                                        borderRadius: BorderRadius.circular(6),
                                                        border: Border.all(color: AppColors.emerald200),
                                                      ),
                                                      child: Text(
                                                        hubungan,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                          color: AppColors.emerald800,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        'Santri: $santriNama',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: Colors.grey.shade700,
                                                          fontWeight: FontWeight.w500,
                                                        ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            icon: const Icon(Icons.more_vert, color: Colors.grey),
                                            onSelected: (val) {
                                              if (val == 'edit') {
                                                _showFormModal(item: item);
                                              } else if (val == 'delete') {
                                                _deleteWali(id, nama);
                                              }
                                            },
                                            itemBuilder: (ctx) => [
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.edit, size: 18, color: AppColors.emerald700),
                                                    SizedBox(width: 8),
                                                    Text('Edit Wali'),
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuItem(
                                                value: 'delete',
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.delete, size: 18, color: AppColors.error),
                                                    SizedBox(width: 8),
                                                    Text('Hapus Wali', style: TextStyle(color: AppColors.error)),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      const Divider(height: 1),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          const Icon(Icons.phone, size: 14, color: Colors.grey),
                                          const SizedBox(width: 6),
                                          Text(
                                            telepon,
                                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                          ),
                                          const SizedBox(width: 16),
                                          const Icon(Icons.work_outline, size: 14, color: Colors.grey),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              pekerjaan,
                                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (alamat.isNotEmpty && alamat != '-') ...[
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                alamat,
                                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

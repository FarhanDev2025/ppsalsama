// lib/presentation/crud/santri_crud_page.dart
// Halaman CRUD Master Data Santri Lengkap di Mobile (Create, Read, Update, Delete)

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/santri_provider.dart';
import '../widgets/common/pesantren_app_bar.dart';
import '../home/views/admin_beranda_view.dart';
import '../face/face_enrollment_mobile_page.dart';

class SantriCrudPage extends StatefulWidget {
  final bool? showBackButton;

  const SantriCrudPage({super.key, this.showBackButton});

  @override
  State<SantriCrudPage> createState() => _SantriCrudPageState();
}

class _SantriCrudPageState extends State<SantriCrudPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  final _searchController = TextEditingController();
  List<dynamic> _santriList = [];
  List<dynamic> _kelasList = [];
  List<dynamic> _jenjangList = [];
  String _selectedKelasFilter = 'all';
  String _selectedGenderFilter = 'all';
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: 0);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
    _fetchData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchData(_searchController.text);
      if (mounted) {
        context.read<SantriProvider>().fetchSantri(notify: true);
      }
    }
  }

  Future<void> _fetchData([String? query]) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final dio = DioClient();
      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }

      final res = await dio.get('/santri/', queryParameters: params);
      final kelasRes = await dio.get('/kelas/');
      dynamic jenjangRes;
      try {
        jenjangRes = await dio.get('/jenjang/');
      } catch (_) {}

      if (mounted) {
        setState(() {
          _santriList = res.data['data'] ?? [];
          _kelasList = kelasRes.data['data'] ?? [];
          if (jenjangRes?.data != null) {
            _jenjangList = jenjangRes.data['data'] ?? [];
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat data: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteSantri(dynamic item) async {
    final Map<String, dynamic> santri = item is Map<String, dynamic> ? item : Map<String, dynamic>.from(item as Map);
    final int santriId = santri['id'] is int ? santri['id'] : int.tryParse(santri['id'].toString()) ?? 0;
    final int? userId = santri['user_id'] != null
        ? (santri['user_id'] is int ? santri['user_id'] : int.tryParse(santri['user_id'].toString()))
        : null;
    final String nama = santri['nama_lengkap']?.toString() ?? 'Santri';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Data Santri'),
        content: Text('Yakin ingin menghapus santri "$nama"? Seluruh data terkait akan dihapus permanen.'),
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
      final dio = DioClient();
      Response res;

      // Panggil endpoint penghapusan santri dengan JWT otorisasi via DioClient
      try {
        res = await dio.delete('/santri/$santriId');
      } catch (err) {
        if (userId != null && userId > 0) {
          res = await dio.delete('/users/$userId');
        } else {
          rethrow;
        }
      }

      if (res.statusCode == 200 || res.statusCode == 204 || res.statusCode == 404) {
        if (mounted) {
          // Hapus data secara lokal dari state list seketika & sinkronkan provider global
          context.read<SantriProvider>().removeSantri(santriId);
          context.read<SantriProvider>().fetchSantri(notify: true);
          setState(() {
            _santriList.removeWhere((element) => element['id'] == santriId || element['id'].toString() == santriId.toString());
          });
          AdminBerandaView.refresh();
          _fetchData();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data santri berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        throw Exception('Status ${res.statusCode}: ${res.statusMessage}');
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        if (mounted) {
          setState(() {
            _santriList.removeWhere((element) => element['id'] == santriId || element['id'].toString() == santriId.toString());
          });
          AdminBerandaView.refresh();
          _fetchData();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data santri berhasil dihapus (sudah terhapus di backend)'),
              backgroundColor: AppColors.emerald700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      if (mounted) {
        String errorMsg = e.toString();
        if (e is DioException) {
          final detail = e.response?.data is Map ? e.response?.data['detail'] : null;
          errorMsg = detail?.toString() ?? e.message ?? e.toString();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  String? _normalizeDate(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final isoReg = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (isoReg.hasMatch(trimmed)) return trimmed;
    final dmyReg = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$');
    final match = dmyReg.firstMatch(trimmed);
    if (match != null) {
      final day = match.group(1)!.padLeft(2, '0');
      final month = match.group(2)!.padLeft(2, '0');
      final year = match.group(3)!;
      return '$year-$month-$day';
    }
    final dt = DateTime.tryParse(trimmed);
    if (dt != null) {
      return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    }
    return null;
  }

  void _showFormDialog({Map<String, dynamic>? editItem}) {
    final isEdit = editItem != null;
    final nisCtrl = TextEditingController(text: editItem?['nis'] ?? '');
    final namaCtrl = TextEditingController(text: editItem?['nama_lengkap'] ?? '');
    final passCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool obscurePass = true;
    bool obscureConfirmPass = true;
    final tempatLahirCtrl = TextEditingController(text: editItem?['tempat_lahir'] ?? '');
    final tglLahirCtrl = TextEditingController(text: editItem?['tanggal_lahir'] ?? '');
    final alamatCtrl = TextEditingController(text: editItem?['alamat'] ?? '');
    final telpCtrl = TextEditingController(text: editItem?['no_telepon_wali'] ?? '');
    String gender = editItem?['jenis_kelamin'] ?? 'laki-laki';
    int? selectedKelasId = editItem?['kelas_id'];
    int? selectedJenjangId = editItem?['jenjang_id'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(isEdit ? Icons.edit : Icons.person_add, color: AppColors.emerald700),
                const SizedBox(width: 8),
                Text(
                  isEdit ? 'Ubah Data Santri' : 'Tambah Santri Baru',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nisCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nomor Induk Santri (NIS)*',
                      hintText: 'NIS-2026-001',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: namaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap Santri*',
                      hintText: 'Ahmad Fauzan',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passCtrl,
                    obscureText: obscurePass,
                    decoration: InputDecoration(
                      labelText: isEdit ? 'Kata Sandi Baru (Opsional)' : 'Kata Sandi Akun Santri *',
                      hintText: isEdit ? 'Kosongkan jika tidak diubah' : 'Minimal 6 karakter',
                      prefixIcon: const Icon(Icons.lock_outline, color: AppColors.emerald700),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscurePass ? Icons.visibility_off : Icons.visibility,
                          color: Colors.grey,
                        ),
                        onPressed: () => setDialogState(() => obscurePass = !obscurePass),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmPassCtrl,
                    obscureText: obscureConfirmPass,
                    decoration: InputDecoration(
                      labelText: isEdit ? 'Konfirmasi Kata Sandi Baru' : 'Konfirmasi Kata Sandi *',
                      hintText: isEdit ? 'Ulangi kata sandi baru jika diubah' : 'Ulangi kata sandi akun santri',
                      prefixIcon: const Icon(Icons.lock_reset_outlined, color: AppColors.emerald700),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureConfirmPass ? Icons.visibility_off : Icons.visibility,
                          color: Colors.grey,
                        ),
                        onPressed: () => setDialogState(() => obscureConfirmPass = !obscureConfirmPass),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: selectedJenjangId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Jenjang / Tingkatan Pendidikan'),
                    items: [
                      const DropdownMenuItem<int>(
                        value: null,
                        child: Text('-- Tanpa Jenjang / Otomatis dari Kelas --', style: TextStyle(color: Colors.grey)),
                      ),
                      ..._jenjangList.map<DropdownMenuItem<int>>((j) {
                        final int? id = j['id'] is int ? j['id'] : int.tryParse(j['id']?.toString() ?? '');
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text('${j['nama']} (${j['kode']})', overflow: TextOverflow.ellipsis),
                        );
                      }),
                    ],
                    onChanged: (val) => setDialogState(() => selectedJenjangId = val),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: selectedKelasId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Rombel / Kelas'),
                    items: [
                      const DropdownMenuItem<int>(
                        value: null,
                        child: Text('-- Belum Ditentukan / Bebas --', style: TextStyle(color: Colors.grey)),
                      ),
                      ..._kelasList.map<DropdownMenuItem<int>>((k) {
                        final int? id = k['id'] is int ? k['id'] : int.tryParse(k['id']?.toString() ?? '');
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(k['nama_kelas'] ?? '-', overflow: TextOverflow.ellipsis),
                        );
                      }),
                    ],
                    onChanged: (val) => setDialogState(() => selectedKelasId = val),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: gender,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Jenis Kelamin *'),
                    items: const [
                      DropdownMenuItem(value: 'laki-laki', child: Text('Laki-laki')),
                      DropdownMenuItem(value: 'perempuan', child: Text('Perempuan')),
                    ],
                    onChanged: (val) => setDialogState(() => gender = val ?? 'laki-laki'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tempatLahirCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tempat Lahir',
                      hintText: 'Contoh: Surabaya',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: tglLahirCtrl,
                    readOnly: true,
                    onTap: () async {
                      DateTime initialDate = DateTime(2010, 1, 1);
                      if (tglLahirCtrl.text.isNotEmpty) {
                        final parsed = DateTime.tryParse(tglLahirCtrl.text);
                        if (parsed != null) initialDate = parsed;
                      }
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: initialDate,
                        firstDate: DateTime(1980),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        final formatted = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                        setDialogState(() {
                          tglLahirCtrl.text = formatted;
                        });
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Tanggal Lahir (Opsional)',
                      hintText: 'Pilih tanggal lahir (YYYY-MM-DD)',
                      prefixIcon: const Icon(Icons.cake_outlined, color: AppColors.emerald700),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (tglLahirCtrl.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear, size: 18, color: Colors.grey),
                              onPressed: () => setDialogState(() => tglLahirCtrl.clear()),
                            ),
                          const Icon(Icons.calendar_month, color: AppColors.emerald700),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: telpCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor HP Wali',
                      hintText: '081234567890',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: alamatCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Asal / Tempat Tinggal',
                      hintText: 'Jl. Pesantren No. 12, Kota Asal Santri',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (nisCtrl.text.trim().isEmpty || namaCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('NIS dan Nama Santri wajib diisi!')),
                    );
                    return;
                  }

                  if (!isEdit && passCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Kata Sandi akun santri wajib diisi (minimal 6 karakter)!')),
                    );
                    return;
                  }

                  if (passCtrl.text.trim().isNotEmpty && passCtrl.text.trim() != confirmPassCtrl.text.trim()) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Konfirmasi kata sandi tidak cocok!'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                    return;
                  }

                  final normalizedTglLahir = _normalizeDate(tglLahirCtrl.text);

                  // Susun payload bersih persis seperti Web Dashboard
                  final Map<String, dynamic> payload = {
                    'nis': nisCtrl.text.trim(),
                    'nama_lengkap': namaCtrl.text.trim(),
                    'jenis_kelamin': gender.toLowerCase(),
                  };

                  if (tempatLahirCtrl.text.trim().isNotEmpty) {
                    payload['tempat_lahir'] = tempatLahirCtrl.text.trim();
                  }
                  if (normalizedTglLahir != null && normalizedTglLahir.isNotEmpty) {
                    payload['tanggal_lahir'] = normalizedTglLahir;
                  }
                  if (alamatCtrl.text.trim().isNotEmpty) {
                    payload['alamat'] = alamatCtrl.text.trim();
                  }
                  if (selectedKelasId != null && selectedKelasId! > 0) {
                    payload['kelas_id'] = selectedKelasId;
                  }
                  if (selectedJenjangId != null && selectedJenjangId! > 0) {
                    payload['jenjang_id'] = selectedJenjangId;
                  }
                  if (telpCtrl.text.trim().isNotEmpty) {
                    payload['no_telepon_wali'] = telpCtrl.text.trim();
                  }
                  if (passCtrl.text.trim().isNotEmpty) {
                    payload['password'] = passCtrl.text.trim();
                  }

                  try {
                    if (isEdit) {
                      await DioClient().put('/santri/${editItem['id']}', data: payload);
                    } else {
                      await DioClient().post('/santri/', data: payload);
                    }
                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isEdit ? 'Data santri berhasil diubah' : 'Santri baru berhasil didaftarkan'),
                          backgroundColor: AppColors.emerald700,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      _fetchData(_searchController.text);
                      context.read<SantriProvider>().fetchSantri(notify: true);
                      AdminBerandaView.refresh();
                    }
                  } catch (e) {
                    if (context.mounted) {
                      String errorMsg = 'Gagal menyimpan: $e';
                      if (e is DioException) {
                        final data = e.response?.data;
                        if (data is Map) {
                          final detail = data['detail'];
                          if (detail is List) {
                            errorMsg = detail.map((d) {
                              final loc = (d['loc'] as List?)?.last ?? 'field';
                              final msg = d['msg'] ?? 'tidak valid';
                              return '$loc: $msg';
                            }).join('\n');
                          } else if (detail != null) {
                            errorMsg = detail.toString();
                          } else if (data['message'] != null) {
                            errorMsg = data['message'].toString();
                          }
                        } else if (data is String) {
                          errorMsg = data;
                        }
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(errorMsg),
                          backgroundColor: AppColors.error,
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald700, foregroundColor: Colors.white),
                child: Text(isEdit ? 'Simpan' : 'Tambah'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _buildImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = AppConstants.baseUrl;
    return path.startsWith('/') ? '$base$path' : '$base/$path';
  }

  void _showDetailSheet(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final santriProv = context.watch<SantriProvider>();
          final liveItem = santriProv.santriList.firstWhere(
            (x) => x['id'] == item['id'],
            orElse: () => item,
          );
          final bool isFaceRegistered = liveItem['face_registered'] == true;
          final String? rawFoto = liveItem['foto']?.toString() ?? item['foto']?.toString();
          final String fotoUrl = _buildImageUrl(rawFoto);
          final auth = context.read<AuthProvider>();
          final isAdmin = AppConstants.normalizeRole(auth.currentUser?.role) == AppConstants.roleAdmin;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                if (isFaceRegistered) ...[
                  // ── TAMPILAN SIMPLIFIKASI BIOMETRIK (TANPA FOTO UNTUK MENCEGAH OVERFLOW) ──
                  Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: const Color(0xFFD1FAE5),
                      child: Text(
                        (liveItem['nama_lengkap'] ?? item['nama_lengkap'] ?? 'S')[0].toUpperCase(),
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.emerald700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // NAMA SANTRI
                  Text(
                    liveItem['nama_lengkap'] ?? item['nama_lengkap'] ?? '-',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'NIS: ${liveItem['nis'] ?? item['nis'] ?? '-'} • Kelas: ${liveItem['kelas_nama'] ?? item['kelas_nama'] ?? '-'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSec),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF34D399)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, size: 14, color: AppColors.emerald700),
                        SizedBox(width: 6),
                        Text(
                          'Status: Wajah Terdaftar',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ── AKSI: 2 TOMBOL SEJAJAR (REGISTRASI ULANG & HAPUS MERAH) ──
                  if (isAdmin)
                    Row(
                      children: [
                        // a. Tombol "Registrasi Ulang"
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final bool? proceed = await showDialog<bool>(
                                context: ctx,
                                builder: (dialogCtx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  title: const Row(
                                    children: [
                                      Icon(Icons.sync, color: AppColors.gold600),
                                      SizedBox(width: 8),
                                      Text('Registrasi Ulang Wajah', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  content: const Text(
                                    'Santri ini sudah memiliki data wajah. Apakah Anda yakin ingin mendaftarkan ulang dan menimpa data sebelumnya?',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                                      child: const Text('Batal'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2563EB),
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Lanjutkan'),
                                    ),
                                  ],
                                ),
                              );

                              if (proceed != true) return;

                              Navigator.of(ctx).pop();
                              if (!mounted) return;

                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => FaceEnrollmentMobilePage(
                                    santri: item,
                                    initialSantriId: item['id'],
                                    showBackButton: true,
                                  ),
                                ),
                              ).then((_) async {
                                await _fetchData();
                                if (mounted) {
                                  await context.read<SantriProvider>().fetchSantri();
                                }
                              });
                            },
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Registrasi Ulang', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // b. Tombol "Hapus" (Warna merah)
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final bool? confirm = await showDialog<bool>(
                                context: ctx,
                                builder: (dialogCtx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  title: const Row(
                                    children: [
                                      Icon(Icons.delete_outline, color: AppColors.error),
                                      SizedBox(width: 8),
                                      Text('Hapus Data Wajah', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  content: const Text(
                                    'Yakin ingin menghapus data biometrik wajah santri ini?',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                                      child: const Text('Batal'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.error,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Hapus'),
                                    ),
                                  ],
                                ),
                              );

                              if (confirm != true) return;

                              try {
                                await context.read<SantriProvider>().deleteFace(item['id']);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Data biometrik wajah berhasil dihapus'),
                                      backgroundColor: AppColors.emerald700,
                                    ),
                                  );
                                  await _fetchData();
                                }
                                Navigator.of(ctx).pop();
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Gagal menghapus biometrik: $e'),
                                      backgroundColor: AppColors.error,
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Hapus', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.error,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                ] else ...[
                  // ── TAMPILAN JIKA BELUM ADA WAJAH TERDAFTAR ──
                  Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: const Color(0xFFFEF3C7),
                      child: Text(
                        (item['nama_lengkap'] ?? 'S')[0].toUpperCase(),
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFFD97706)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item['nama_lengkap'] ?? '-',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'NIS: ${item['nis'] ?? '-'} • Kelas: ${item['kelas_nama'] ?? '-'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSec),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.face_retouching_off, size: 14, color: AppColors.error),
                        SizedBox(width: 6),
                        Text(
                          'Status: Belum Terdaftar',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.error),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (isAdmin)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FaceEnrollmentMobilePage(
                                santri: item,
                                initialSantriId: item['id'],
                                showBackButton: true,
                              ),
                            ),
                          ).then((_) async {
                            await _fetchData();
                            if (mounted) {
                              await context.read<SantriProvider>().fetchSantri();
                            }
                          });
                        },
                        icon: const Icon(Icons.camera_front, size: 20),
                        label: const Text('Daftarkan Wajah AI', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                ],

                const Divider(height: 32),
                _buildDetailRow('Jenis Kelamin', (item['jenis_kelamin'] ?? '-').toString().toUpperCase()),
                _buildDetailRow('No HP Wali', item['no_telepon_wali'] ?? '-'),
                _buildDetailRow('Alamat', item['alamat'] ?? '-'),
                _buildDetailRow(
                  'Biometrik ArcFace',
                  isFaceRegistered ? 'Terdaftar & Aktif' : 'Belum Terdaftar',
                ),
                const SizedBox(height: 16),

                // Edit Data & Hapus Data Santri
                if (isAdmin)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _showFormDialog(editItem: item);
                          },
                          icon: const Icon(Icons.edit, size: 18),
                          label: const Text('Edit Data'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _deleteSantri(item);
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                          label: const Text('Hapus Santri'),
                        ),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Tutup'),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSec, fontSize: 13)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }

  void _navigateToEnrollment(dynamic item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FaceEnrollmentMobilePage(
          santri: item,
          initialSantriId: item['id'],
          showBackButton: true,
        ),
      ),
    ).then((result) async {
      await _fetchData(_searchController.text);
      if (mounted) {
        await context.read<SantriProvider>().fetchSantri(notify: true);
      }
    });
  }

  Widget _buildSantriListView(List<dynamic> list, {required int tabType}) {
    if (list.isEmpty) {
      IconData emptyIcon = Icons.people_outline;
      String emptyTitle = 'Belum ada data santri';
      String emptySubtitle = 'Tarik ke bawah untuk memuat ulang data terbaru.';

      final bool hasActiveFilter = _searchController.text.isNotEmpty ||
          _selectedKelasFilter != 'all' ||
          _selectedGenderFilter != 'all';

      if (tabType == 0) {
        emptyIcon = hasActiveFilter ? Icons.search_off : Icons.people_outline;
        emptyTitle = hasActiveFilter
            ? 'Santri tidak ditemukan'
            : 'Belum ada data santri';
        emptySubtitle = hasActiveFilter
            ? 'Coba sesuaikan kata kunci pencarian, filter kelas, atau filter jenis kelamin.'
            : 'Silakan tambahkan santri baru melalui tombol Tambah Santri.';
      } else if (tabType == 1) {
        emptyIcon = hasActiveFilter ? Icons.search_off : Icons.check_circle_outline;
        emptyTitle = hasActiveFilter
            ? 'Tidak ada santri belum registrasi yang cocok'
            : 'Alhamdulillah! Semua santri sudah terdaftar biometrik wajah';
        emptySubtitle = hasActiveFilter
            ? 'Coba sesuaikan filter kelas atau jenis kelamin yang aktif.'
            : 'Buka tab "Sudah Registrasi" untuk melihat atau mendaftarkan ulang wajah.';
      } else if (tabType == 2) {
        emptyIcon = hasActiveFilter ? Icons.search_off : Icons.face_retouching_off;
        emptyTitle = hasActiveFilter
            ? 'Tidak ada santri terdaftar yang cocok'
            : 'Belum ada santri dengan data wajah terdaftar';
        emptySubtitle = hasActiveFilter
            ? 'Coba sesuaikan filter kelas atau jenis kelamin yang aktif.'
            : 'Buka tab "Belum Registrasi" untuk mendaftarkan santri.';
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                emptyIcon,
                size: 64,
                color: tabType == 1 ? AppColors.emerald700 : AppColors.textSec,
              ),
              const SizedBox(height: 16),
              Text(
                emptyTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textMain),
              ),
              const SizedBox(height: 8),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.textSec),
              ),
            ],
          ),
        ),
      );
    }

    final auth = context.read<AuthProvider>();
    final isAdmin = AppConstants.normalizeRole(auth.currentUser?.role) == AppConstants.roleAdmin;
    final santriProv = context.watch<SantriProvider>();
    final liveSantriList = santriProv.santriList;

    return RefreshIndicator(
      color: AppColors.emerald700,
      onRefresh: () async {
        await _fetchData(_searchController.text);
        if (mounted) {
          await context.read<SantriProvider>().fetchSantri(notify: true);
        }
      },
      child: ListView.separated(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 84),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final s = list[i];
          final providerMatch = liveSantriList.firstWhere(
            (item) => item['id'] == s['id'],
            orElse: () => s,
          );
          final bool hasFace = providerMatch['face_registered'] == true || s['face_registered'] == true;

          return Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 1,
            child: InkWell(
              onTap: () => _showDetailSheet(s),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: hasFace ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7),
                      child: Text(
                        (s['nama_lengkap'] ?? 'S')[0].toUpperCase(),
                        style: TextStyle(
                          color: hasFace ? AppColors.emerald700 : const Color(0xFFD97706),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            s['nama_lengkap'] ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'NIS: ${s['nis']}${s['jenjang_kode'] != null ? ' • [${s['jenjang_kode']}]' : ''} • ${s['kelas_nama'] ?? 'Belum ada kelas'}',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSec),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: hasFace ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: hasFace ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  hasFace ? Icons.check_circle : Icons.face_retouching_off,
                                  size: 11,
                                  color: hasFace ? AppColors.emerald700 : AppColors.error,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  hasFace ? 'Wajah Terdaftar' : 'Belum Terdaftar',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: hasFace ? AppColors.emerald700 : AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!hasFace && isAdmin) ...[
                          ElevatedButton.icon(
                            onPressed: () => _navigateToEnrollment(s),
                            icon: const Icon(Icons.camera_front, size: 13),
                            label: const Text('Daftarkan', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.emerald700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 0,
                            ),
                          ),
                          const SizedBox(width: 2),
                        ],
                        if (isAdmin)
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.more_vert, color: AppColors.textSec, size: 20),
                            onSelected: (val) {
                              if (val == 'detail') _showDetailSheet(s);
                              if (val == 'enroll') _navigateToEnrollment(s);
                              if (val == 'edit') _showFormDialog(editItem: s);
                              if (val == 'delete') _deleteSantri(s);
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(value: 'detail', child: Text('Lihat Detail')),
                              PopupMenuItem(
                                value: 'enroll',
                                child: Text(hasFace ? 'Registrasi Ulang Wajah' : 'Daftarkan Wajah AI'),
                              ),
                              const PopupMenuItem(value: 'edit', child: Text('Ubah Data')),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Hapus Santri', style: TextStyle(color: AppColors.error)),
                              ),
                            ],
                          )
                        else
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.info_outline, color: AppColors.emerald700, size: 20),
                            tooltip: 'Lihat Detail',
                            onPressed: () => _showDetailSheet(s),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final liveSantriList = context.watch<SantriProvider>().santriList;
    final role = AppConstants.normalizeRole(auth.currentUser?.role);
    final isAdmin = role == AppConstants.roleAdmin;
    final isGuru = role == AppConstants.roleGuru;

    String pageTitle = 'Data Santri & Kelas';
    String pageSubtitle = 'Status Registrasi Biometrik AI';
    if (isAdmin) {
      pageTitle = 'Master Data Santri';
      pageSubtitle = 'Tab Status Registrasi Wajah AI';
    } else if (isGuru) {
      pageTitle = 'Data Santri Binaan';
      pageSubtitle = 'Santri Tingkat/Jenjang yang Anda Bimbing';
    }

    // Filter santri berdasarkan query pencarian, filter kelas, dan filter jenis kelamin
    final query = _searchController.text.trim().toLowerCase();
    final filteredList = _santriList.where((s) {
      if (query.isNotEmpty) {
        final name = (s['nama_lengkap'] ?? '').toString().toLowerCase();
        final nis = (s['nis'] ?? '').toString().toLowerCase();
        final kelas = (s['kelas_nama'] ?? '').toString().toLowerCase();
        if (!name.contains(query) && !nis.contains(query) && !kelas.contains(query)) {
          return false;
        }
      }

      if (_selectedKelasFilter != 'all') {
        final sKelasId = s['kelas_id']?.toString();
        if (sKelasId != _selectedKelasFilter) {
          return false;
        }
      }

      if (_selectedGenderFilter != 'all') {
        final gender = (s['jenis_kelamin'] ?? '').toString().toLowerCase();
        if (_selectedGenderFilter == 'laki-laki') {
          if (gender != 'laki-laki' && gender != 'l' && !gender.startsWith('laki')) {
            return false;
          }
        } else if (_selectedGenderFilter == 'perempuan') {
          if (gender != 'perempuan' && gender != 'p' && !gender.startsWith('perem')) {
            return false;
          }
        }
      }

      return true;
    }).toList();

    // Pisahkan menjadi 3 Kategori Tab: Semua Santri (Default), Belum Registrasi, & Sudah Registrasi
    final allList = filteredList;

    final unregList = filteredList.where((s) {
      final providerMatch = liveSantriList.firstWhere(
        (item) => item['id'] == s['id'],
        orElse: () => s,
      );
      final hasFace = providerMatch['face_registered'] == true || s['face_registered'] == true;
      return !hasFace;
    }).toList();

    final regList = filteredList.where((s) {
      final providerMatch = liveSantriList.firstWhere(
        (item) => item['id'] == s['id'],
        orElse: () => s,
      );
      final hasFace = providerMatch['face_registered'] == true || s['face_registered'] == true;
      return hasFace;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        showBackButton: widget.showBackButton ?? Navigator.of(context).canPop(),
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        title: pageTitle,
        subtitle: pageSubtitle,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Sinkronisasi Data',
            onPressed: () {
              _fetchData(_searchController.text);
              context.read<SantriProvider>().fetchSantri(notify: true);
            },
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showFormDialog(),
              backgroundColor: AppColors.emerald700,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add, color: AppColors.gold400),
              label: const Text('Tambah Santri', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      body: Column(
        children: [
          // Search Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama atau NIS santri...',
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
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              onSubmitted: (val) => _fetchData(val),
              onChanged: (val) => setState(() {}),
            ),
          ),

          // FILTER BAR (Kelas & Gender Dropdown + Reset Filter)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            color: Colors.white,
            child: Row(
              children: [
                // Filter Dropdown: Kelas
                Expanded(
                  flex: 5,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.bgApp,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _selectedKelasFilter != 'all' ? AppColors.emerald700 : AppColors.border,
                        width: _selectedKelasFilter != 'all' ? 1.5 : 1.0,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _kelasList.any((k) => k['id']?.toString() == _selectedKelasFilter)
                            ? _selectedKelasFilter
                            : 'all',
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down, size: 20, color: AppColors.textSec),
                        style: const TextStyle(fontSize: 12, color: AppColors.textMain, fontWeight: FontWeight.w600),
                        items: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('Semua Kelas', overflow: TextOverflow.ellipsis),
                          ),
                          ..._kelasList.map((k) {
                            final kId = k['id']?.toString() ?? '';
                            final kNama = k['nama_kelas'] ?? 'Kelas $kId';
                            return DropdownMenuItem<String>(
                              value: kId,
                              child: Text(kNama, overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedKelasFilter = val);
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Filter Dropdown: Gender (Putra/Putri)
                Expanded(
                  flex: 4,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.bgApp,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _selectedGenderFilter != 'all' ? AppColors.emerald700 : AppColors.border,
                        width: _selectedGenderFilter != 'all' ? 1.5 : 1.0,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedGenderFilter,
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down, size: 20, color: AppColors.textSec),
                        style: const TextStyle(fontSize: 12, color: AppColors.textMain, fontWeight: FontWeight.w600),
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('Semua Gender', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'laki-laki',
                            child: Text('Putra (L)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'perempuan',
                            child: Text('Putri (P)', overflow: TextOverflow.ellipsis),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedGenderFilter = val);
                          }
                        },
                      ),
                    ),
                  ),
                ),

                // Tombol Reset Filter jika ada filter yang aktif
                if (_selectedKelasFilter != 'all' || _selectedGenderFilter != 'all') ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Reset Filter',
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedKelasFilter = 'all';
                          _selectedGenderFilter = 'all';
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 38,
                        width: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: const Icon(Icons.filter_alt_off, size: 18, color: AppColors.error),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // TAB STATUS REGISTRASI WAJAH (Semua Santri, Belum Registrasi, Sudah Registrasi)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.bgApp,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: TabBar(
                controller: _tabController,
                labelColor: Colors.white,
                unselectedLabelColor: AppColors.textSec,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: _tabController.index == 0
                      ? AppColors.emerald700
                      : _tabController.index == 1
                          ? const Color(0xFFD97706)
                          : const Color(0xFF059669),
                ),
                tabs: [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.people_alt_outlined, size: 14),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Semua (${allList.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.face_retouching_off, size: 14),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Belum (${unregList.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_outline, size: 14),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Sudah (${regList.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // List Body per Tab
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(_error!, style: const TextStyle(color: AppColors.error)),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () => _fetchData(),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildSantriListView(allList, tabType: 0),
                          _buildSantriListView(unregList, tabType: 1),
                          _buildSantriListView(regList, tabType: 2),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

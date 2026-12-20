// lib/presentation/crud/guru_crud_page.dart
// Halaman CRUD Master Data Dewan Guru Lengkap di Mobile (Create, Read, Update, Delete)

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';
import '../home/views/admin_beranda_view.dart';

class GuruCrudPage extends StatefulWidget {
  final bool? showBackButton;

  const GuruCrudPage({super.key, this.showBackButton});

  @override
  State<GuruCrudPage> createState() => _GuruCrudPageState();
}

class _GuruCrudPageState extends State<GuruCrudPage> {
  final _searchController = TextEditingController();
  List<dynamic> _guruList = [];
  List<dynamic> _jenjangList = [];
  String _selectedGenderFilter = 'all'; // 'all', 'laki-laki', 'perempuan'
  String _selectedStatusFilter = 'all'; // 'all', 'active', 'inactive'
  String _selectedBidangFilter = 'all'; // 'all' or specific bidang studi
  bool _isLoading = true;
  bool _isDeleting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchData([String? query, bool silent = false]) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final dio = DioClient();
      final token = await DioClient.getToken();
      final options = (token != null && token.isNotEmpty)
          ? Options(headers: {'Authorization': token.startsWith('Bearer ') ? token : 'Bearer $token'})
          : null;

      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }

      final res = await dio.get('/guru/', queryParameters: params, options: options);
      dynamic jenjangRes;
      try {
        jenjangRes = await dio.get('/jenjang/', options: options);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _guruList = res.data['data'] ?? [];
          if (jenjangRes?.data != null) {
            _jenjangList = jenjangRes.data['data'] ?? [];
          }
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      print("ERROR FETCH GURU: ${e.response?.statusCode} - ${e.response?.data}");
      if (mounted && !silent) {
        setState(() {
          _error = 'Gagal memuat data: ${e.response?.data?['detail'] ?? e.message ?? e.toString()}';
          _isLoading = false;
        });
      }
    } catch (e) {
      print("ERROR FETCH GURU: $e");
      if (mounted && !silent) {
        setState(() {
          _error = 'Gagal memuat data: $e';
          _isLoading = false;
        });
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

  Future<void> _deleteGuru(dynamic id, String nama) async {
    if (id == null || _isDeleting) return;
    final guruId = id.toString();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Data Guru'),
        content: Text(
          'Apakah Anda yakin ingin menghapus guru ini?\n\n'
          'Nama: $nama\n'
          'Seluruh jadwal mengajar dan riwayat absensi terkait akan ikut terhapus.',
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
      final res = await DioClient().delete('/guru/$guruId');
      if (res.statusCode == 200 || res.statusCode == 204 || res.statusCode == 404) {
        if (mounted) {
          setState(() {
            _guruList.removeWhere((u) => u['id'].toString() == guruId);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Guru berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
            ),
          );
          AdminBerandaView.refresh();
          await _fetchData(_searchController.text, true);
        }
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        if (mounted) {
          setState(() {
            _guruList.removeWhere((u) => u['id'].toString() == guruId);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Guru berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
            ),
          );
          AdminBerandaView.refresh();
          await _fetchData(_searchController.text, true);
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus guru: ${_extractErrorMessage(e)}'),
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
    final nipCtrl = TextEditingController(text: editItem?['nip'] ?? '');
    final namaCtrl = TextEditingController(text: editItem?['nama_lengkap'] ?? '');
    final passCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool obscurePass = true;
    bool obscureConfirmPass = true;
    final tempatLahirCtrl = TextEditingController(text: editItem?['tempat_lahir'] ?? '');
    final tglLahirCtrl = TextEditingController(text: editItem?['tanggal_lahir'] ?? '');
    final alamatCtrl = TextEditingController(text: editItem?['alamat'] ?? '');
    final mapelCtrl = TextEditingController(text: editItem?['bidang_studi'] ?? editItem?['spesialisasi'] ?? '');
    final telpCtrl = TextEditingController(text: editItem?['no_telepon'] ?? '');
    final emailCtrl = TextEditingController(text: editItem?['email'] ?? '');
    String gender = editItem?['jenis_kelamin'] ?? 'laki-laki';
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
                  isEdit ? 'Ubah Data Guru' : 'Tambah Guru Baru',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nipCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nomor Induk Pegawai (NIP)*',
                      hintText: 'NIP-19800101-001',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: namaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap Beserta Gelar*',
                      hintText: 'Ustadz Ahmad Fauzi, S.Pd.I',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passCtrl,
                    obscureText: obscurePass,
                    decoration: InputDecoration(
                      labelText: isEdit ? 'Kata Sandi Baru (Opsional)' : 'Kata Sandi Akun Guru *',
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
                      hintText: isEdit ? 'Ulangi kata sandi baru jika diubah' : 'Ulangi kata sandi akun guru',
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
                  TextField(
                    controller: mapelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Bidang Studi / Spesialisasi',
                      hintText: 'Bahasa Arab / Fiqih',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedJenjangId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Penugasan Jenjang Pendidikan'),
                    items: _jenjangList.map<DropdownMenuItem<int>>((j) {
                      return DropdownMenuItem<int>(
                        value: j['id'],
                        child: Text('${j['nama']} (${j['kode']})', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) => setDialogState(() => selectedJenjangId = val),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: gender,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Jenis Kelamin *'),
                    items: const [
                      DropdownMenuItem(value: 'laki-laki', child: Text('Laki-laki (Ustadz)')),
                      DropdownMenuItem(value: 'perempuan', child: Text('Perempuan (Ustadzah)')),
                    ],
                    onChanged: (val) => setDialogState(() => gender = val ?? 'laki-laki'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tempatLahirCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tempat Lahir *',
                      hintText: 'Contoh: Jombang',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: tglLahirCtrl,
                    readOnly: true,
                    onTap: () async {
                      DateTime initialDate = DateTime(1985, 1, 1);
                      if (tglLahirCtrl.text.isNotEmpty) {
                        final parsed = DateTime.tryParse(tglLahirCtrl.text);
                        if (parsed != null) initialDate = parsed;
                      }
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: initialDate,
                        firstDate: DateTime(1950),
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
                      labelText: 'Nomor WhatsApp / HP *',
                      hintText: '081311111111',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Email',
                      hintText: 'ahmad@pesantren.ac.id',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: alamatCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Domisili / Tempat Tinggal *',
                      hintText: 'Jl. Pesantren No. 5, Kediaman Asatidz',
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
                  if (nipCtrl.text.trim().isEmpty || namaCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('NIP dan Nama Guru wajib diisi!')),
                    );
                    return;
                  }

                  if (!isEdit && passCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Kata Sandi akun guru wajib diisi (minimal 6 karakter)!')),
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

                  final Map<String, dynamic> payload = {
                    'nip': nipCtrl.text.trim(),
                    'nama_lengkap': namaCtrl.text.trim(),
                    'jenis_kelamin': gender.toLowerCase(),
                  };

                  if (tempatLahirCtrl.text.trim().isNotEmpty) {
                    payload['tempat_lahir'] = tempatLahirCtrl.text.trim();
                  }
                  if (normalizedTglLahir != null && normalizedTglLahir.isNotEmpty) {
                    payload['tanggal_lahir'] = normalizedTglLahir;
                  }
                  if (mapelCtrl.text.trim().isNotEmpty) {
                    payload['bidang_studi'] = mapelCtrl.text.trim();
                    payload['spesialisasi'] = mapelCtrl.text.trim();
                  }
                  if (telpCtrl.text.trim().isNotEmpty) {
                    payload['no_telepon'] = telpCtrl.text.trim();
                  }
                  if (emailCtrl.text.trim().isNotEmpty) {
                    payload['email'] = emailCtrl.text.trim();
                  }
                  if (alamatCtrl.text.trim().isNotEmpty) {
                    payload['alamat'] = alamatCtrl.text.trim();
                  }
                  if (selectedJenjangId != null && selectedJenjangId! > 0) {
                    payload['jenjang_id'] = selectedJenjangId;
                  }
                  if (passCtrl.text.trim().isNotEmpty) {
                    payload['password'] = passCtrl.text.trim();
                  }

                  try {
                    if (isEdit) {
                      await DioClient().put('/guru/${editItem['id']}', data: payload);
                    } else {
                      await DioClient().post('/guru/', data: payload);
                    }
                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isEdit ? 'Data guru berhasil diubah' : 'Guru baru berhasil didaftarkan'),
                          backgroundColor: AppColors.emerald700,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      _fetchData(_searchController.text);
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

  void _showDetailSheet(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.gold100,
                  child: Text(
                    (item['nama_lengkap'] ?? 'G')[0].toUpperCase(),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.gold700),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['nama_lengkap'] ?? '-',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'NIP: ${item['nip'] ?? '-'} • ${item['spesialisasi'] ?? 'Guru Bidang Studi'}',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 32),
            _buildDetailRow('Jenjang Tugas', item['jenjang_nama'] != null ? '${item['jenjang_nama']} (${item['jenjang_kode'] ?? '-'})' : 'Semua Jenjang'),
            _buildDetailRow('Jenis Kelamin', (item['jenis_kelamin'] ?? '-').toString().toUpperCase()),
            _buildDetailRow('No WhatsApp', item['no_telepon'] ?? '-'),
            _buildDetailRow('Email', item['email'] ?? '-'),
            _buildDetailRow('Spesialisasi', item['spesialisasi'] ?? '-'),
            const SizedBox(height: 24),
            Builder(
              builder: (innerCtx) {
                final auth = context.read<AuthProvider>();
                final isAdmin = AppConstants.normalizeRole(auth.currentUser?.role) == AppConstants.roleAdmin;

                if (!isAdmin) {
                  return SizedBox(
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
                  );
                }

                return Row(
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
                          _deleteGuru(item['id'], item['nama_lengkap'] ?? 'Guru');
                        },
                        icon: const Icon(Icons.delete_outline, size: 18),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                        label: const Text('Hapus'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isAdmin = AppConstants.normalizeRole(auth.currentUser?.role) == AppConstants.roleAdmin;

    // Ekstraksi opsi bidang studi yang unik dari data
    final bidangOptions = _guruList
        .map((g) => (g['bidang_studi'] ?? g['spesialisasi'] ?? '').toString().trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList();
    bidangOptions.sort();

    // Logika Filtering Lokal (Search, Gender, Status, Bidang Studi)
    final query = _searchController.text.trim().toLowerCase();
    final filteredGuruList = _guruList.where((g) {
      if (query.isNotEmpty) {
        final nama = (g['nama_lengkap'] ?? '').toString().toLowerCase();
        final nip = (g['nip'] ?? '').toString().toLowerCase();
        final bidang = (g['bidang_studi'] ?? g['spesialisasi'] ?? '').toString().toLowerCase();
        if (!nama.contains(query) && !nip.contains(query) && !bidang.contains(query)) {
          return false;
        }
      }

      if (_selectedGenderFilter != 'all') {
        final gender = (g['jenis_kelamin'] ?? '').toString().toLowerCase();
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

      if (_selectedStatusFilter != 'all') {
        final bool isActive = g['is_active'] == true || g['is_active'] == 1 || g['is_active'] == 'true';
        if (_selectedStatusFilter == 'active' && !isActive) {
          return false;
        } else if (_selectedStatusFilter == 'inactive' && isActive) {
          return false;
        }
      }

      if (_selectedBidangFilter != 'all') {
        final bidang = (g['bidang_studi'] ?? g['spesialisasi'] ?? '').toString().trim();
        if (bidang != _selectedBidangFilter) {
          return false;
        }
      }

      return true;
    }).toList();

    final bool hasActiveFilter = query.isNotEmpty ||
        _selectedGenderFilter != 'all' ||
        _selectedStatusFilter != 'all' ||
        _selectedBidangFilter != 'all';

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
        title: isAdmin ? 'Master Data Dewan Guru' : 'Daftar Dewan Guru & Mapel',
        subtitle: isAdmin ? 'Manajemen Asatidz & Tenaga Pendidik' : 'Informasi Asatidz & Mata Pelajaran',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Muat Ulang',
            onPressed: () => _fetchData(_searchController.text),
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showFormDialog(),
              backgroundColor: AppColors.emerald700,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.school, color: AppColors.gold400),
              label: const Text('Tambah Guru', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      body: Column(
        children: [
          // 1. Search Bar Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama, NIP, atau mapel guru...',
                prefixIcon: const Icon(Icons.search, color: AppColors.emerald700),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              onChanged: (val) => setState(() {}),
              onSubmitted: (val) => _fetchData(val),
            ),
          ),

          // 2. FILTER BAR (Gender & Status Dropdown + Tombol Reset)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            color: Colors.white,
            child: Row(
              children: [
                // Filter Dropdown: Gender (Ustadz / Ustadzah)
                Expanded(
                  flex: 5,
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
                            child: Text('Ustadz (L)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'perempuan',
                            child: Text('Ustadzah (P)', overflow: TextOverflow.ellipsis),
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
                const SizedBox(width: 8),

                // Filter Dropdown: Status (Aktif / Nonaktif)
                Expanded(
                  flex: 5,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.bgApp,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _selectedStatusFilter != 'all' ? AppColors.emerald700 : AppColors.border,
                        width: _selectedStatusFilter != 'all' ? 1.5 : 1.0,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedStatusFilter,
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down, size: 20, color: AppColors.textSec),
                        style: const TextStyle(fontSize: 12, color: AppColors.textMain, fontWeight: FontWeight.w600),
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('Semua Status', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'active',
                            child: Text('Aktif Mengajar', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'inactive',
                            child: Text('Nonaktif', overflow: TextOverflow.ellipsis),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedStatusFilter = val);
                          }
                        },
                      ),
                    ),
                  ),
                ),

                // Tombol Reset Filter jika ada filter yang aktif
                if (hasActiveFilter) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Reset Seluruh Filter',
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _searchController.clear();
                          _selectedGenderFilter = 'all';
                          _selectedStatusFilter = 'all';
                          _selectedBidangFilter = 'all';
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

          // 3. Horizontal Chip Bar untuk Bidang Studi (jika ada data bidang studi)
          if (bidangOptions.isNotEmpty)
            Container(
              height: 38,
              color: Colors.white,
              padding: const EdgeInsets.only(bottom: 8),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: bidangOptions.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    final isSelected = _selectedBidangFilter == 'all';
                    return ChoiceChip(
                      label: const Text('Semua Bidang'),
                      selected: isSelected,
                      selectedColor: AppColors.emerald700,
                      backgroundColor: AppColors.bgApp,
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : AppColors.textSec,
                      ),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      showCheckmark: false,
                      onSelected: (_) {
                        setState(() => _selectedBidangFilter = 'all');
                      },
                    );
                  }

                  final bidang = bidangOptions[index - 1];
                  final isSelected = _selectedBidangFilter == bidang;
                  return ChoiceChip(
                    label: Text(bidang),
                    selected: isSelected,
                    selectedColor: AppColors.emerald700,
                    backgroundColor: AppColors.bgApp,
                    labelStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : AppColors.textSec,
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() {
                        _selectedBidangFilter = isSelected ? 'all' : bidang;
                      });
                    },
                  );
                },
              ),
            ),

          // 4. Counter & Paritas Info Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    hasActiveFilter
                        ? 'Menampilkan: ${filteredGuruList.length} dari ${_guruList.length} Guru'
                        : 'Total Asatidz: ${_guruList.length} Guru',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSec, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    '100% Paritas Web',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.gold600, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),

          // 5. List Dewan Guru dengan Dynamic Filtering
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
                    : filteredGuruList.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    hasActiveFilter ? Icons.search_off : Icons.school_outlined,
                                    size: 64,
                                    color: AppColors.textSec,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    hasActiveFilter
                                        ? 'Data Dewan Guru tidak ditemukan'
                                        : 'Belum ada data Dewan Guru',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: AppColors.textMain,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    hasActiveFilter
                                        ? 'Coba sesuaikan kata kunci pencarian, filter gender, status, atau bidang studi.'
                                        : 'Silakan tambahkan data guru / asatidz baru melalui tombol Tambah Guru.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                                  ),
                                  if (hasActiveFilter) ...[
                                    const SizedBox(height: 16),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _searchController.clear();
                                          _selectedGenderFilter = 'all';
                                          _selectedStatusFilter = 'all';
                                          _selectedBidangFilter = 'all';
                                        });
                                      },
                                      icon: const Icon(Icons.filter_alt_off, size: 16),
                                      label: const Text('Reset Seluruh Filter'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            color: AppColors.emerald700,
                            onRefresh: () async => await _fetchData(_searchController.text),
                            child: ListView.separated(
                              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 84),
                              itemCount: filteredGuruList.length,
                              separatorBuilder: (_, index) => const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final g = filteredGuruList[i];
                                final bool isActive = g['is_active'] == true || g['is_active'] == 1 || g['is_active'] == 'true';
                                final String genderStr = (g['jenis_kelamin'] ?? '').toString().toLowerCase();
                                final bool isLaki = genderStr == 'laki-laki' || genderStr == 'l' || genderStr.startsWith('laki');

                                return Card(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  elevation: 1,
                                  child: ListTile(
                                    onTap: () => _showDetailSheet(g),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    horizontalTitleGap: 10,
                                    leading: CircleAvatar(
                                      backgroundColor: isLaki ? const Color(0xFFEFF6FF) : const Color(0xFFFDF2F8),
                                      child: Text(
                                        () {
                                          final raw = (g['nama_lengkap'] ?? 'G').toString().trim();
                                          return raw.isNotEmpty ? raw[0].toUpperCase() : 'G';
                                        }(),
                                        style: TextStyle(
                                          color: isLaki ? const Color(0xFF1D4ED8) : const Color(0xFFBE185D),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      g['nama_lengkap'] ?? '-',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const SizedBox(height: 2),
                                        Text(
                                          'NIP: ${g['nip'] ?? '-'}${g['jenjang_kode'] != null ? ' • [${g['jenjang_kode']}]' : ''} • Mapel: ${g['bidang_studi'] ?? g['spesialisasi'] ?? 'Guru Pondok'}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            // Badge Status Aktif / Nonaktif
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isActive ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: isActive ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    isActive ? Icons.check_circle : Icons.cancel_outlined,
                                                    size: 11,
                                                    color: isActive ? AppColors.emerald700 : AppColors.error,
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Flexible(
                                                    child: Text(
                                                      isActive ? 'Aktif Mengajar' : 'Nonaktif',
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        color: isActive ? AppColors.emerald700 : AppColors.error,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            // Badge Gender (Ustadz / Ustadzah)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isLaki ? const Color(0xFFEFF6FF) : const Color(0xFFFDF2F8),
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: isLaki ? const Color(0xFFBFDBFE) : const Color(0xFFFBCFE8),
                                                ),
                                              ),
                                              child: Text(
                                                isLaki ? 'Ustadz (L)' : 'Ustadzah (P)',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: isLaki ? const Color(0xFF1D4ED8) : const Color(0xFFBE185D),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    trailing: isAdmin
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                width: 30,
                                                height: 32,
                                                child: IconButton(
                                                  icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 19),
                                                  tooltip: 'Hapus Guru',
                                                  padding: EdgeInsets.zero,
                                                  visualDensity: VisualDensity.compact,
                                                  constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
                                                  onPressed: _isDeleting
                                                      ? null
                                                      : () => _deleteGuru(g['id'], (g['nama_lengkap'] ?? 'Guru').toString()),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 28,
                                                height: 32,
                                                child: PopupMenuButton<String>(
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 140),
                                                  iconSize: 19,
                                                  onSelected: (val) {
                                                    if (val == 'detail') _showDetailSheet(g);
                                                    if (val == 'edit') _showFormDialog(editItem: g);
                                                    if (val == 'delete') _deleteGuru(g['id'], (g['nama_lengkap'] ?? 'Guru').toString());
                                                  },
                                                  itemBuilder: (ctx) => [
                                                    const PopupMenuItem(value: 'detail', child: Text('Lihat Detail')),
                                                    const PopupMenuItem(value: 'edit', child: Text('Ubah Data')),
                                                    const PopupMenuItem(
                                                      value: 'delete',
                                                      child: Text('Hapus Data', style: TextStyle(color: AppColors.error)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          )
                                        : IconButton(
                                            icon: const Icon(Icons.info_outline, color: AppColors.emerald700, size: 20),
                                            tooltip: 'Lihat Detail',
                                            onPressed: () => _showDetailSheet(g),
                                          ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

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
  bool _isLoading = true;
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

  Future<void> _fetchData([String? query]) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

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
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat data: ${e.response?.data?['detail'] ?? e.message ?? e.toString()}';
          _isLoading = false;
        });
      }
    } catch (e) {
      print("ERROR FETCH GURU: $e");
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat data: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteGuru(int id, String nama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Data Guru'),
        content: Text('Yakin ingin menghapus guru "$nama"? Seluruh jadwal mengajar terkait akan ikut terhapus.'),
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
      final res = await DioClient().delete('/guru/$id');
      if (res.statusCode == 200 || res.statusCode == 204 || res.statusCode == 404) {
        if (mounted) {
          setState(() {
            _guruList.removeWhere((u) => u['id'] == id || u['id'].toString() == id.toString());
          });
          AdminBerandaView.refresh();
          _fetchData();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Guru $nama berhasil dihapus'),
              backgroundColor: AppColors.emerald700,
            ),
          );
        }
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        if (mounted) {
          setState(() {
            _guruList.removeWhere((u) => u['id'] == id || u['id'].toString() == id.toString());
          });
          AdminBerandaView.refresh();
          _fetchData();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Guru $nama berhasil dihapus (sudah terhapus di backend)'),
              backgroundColor: AppColors.emerald700,
            ),
          );
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus: $e'), backgroundColor: AppColors.error),
        );
      }
    }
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
                  TextField(
                    controller: tglLahirCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Lahir (YYYY-MM-DD)',
                      hintText: '1985-05-15',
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

                  final payload = {
                    'nip': nipCtrl.text.trim(),
                    'nama_lengkap': namaCtrl.text.trim(),
                    'jenis_kelamin': gender,
                    'tempat_lahir': tempatLahirCtrl.text.trim().isEmpty ? null : tempatLahirCtrl.text.trim(),
                    'tanggal_lahir': tglLahirCtrl.text.trim().isEmpty ? null : tglLahirCtrl.text.trim(),
                    'bidang_studi': mapelCtrl.text.trim().isEmpty ? null : mapelCtrl.text.trim(),
                    'spesialisasi': mapelCtrl.text.trim().isEmpty ? null : mapelCtrl.text.trim(),
                    'no_telepon': telpCtrl.text.trim().isEmpty ? null : telpCtrl.text.trim(),
                    'email': emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                    'alamat': alamatCtrl.text.trim().isEmpty ? null : alamatCtrl.text.trim(),
                    'jenjang_id': selectedJenjangId,
                    if (passCtrl.text.trim().isNotEmpty) 'password': passCtrl.text.trim(),
                  };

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
                        ),
                      );
                      _fetchData(_searchController.text);
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Gagal menyimpan: $e'), backgroundColor: AppColors.error),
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
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama atau NIP guru...',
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
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Asatidz: ${_guruList.length} Guru',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSec, fontSize: 12),
                ),
                Text(
                  '100% Paritas Web',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.gold600, fontSize: 11),
                ),
              ],
            ),
          ),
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
                    : _guruList.isEmpty
                        ? const Center(child: Text('Belum ada data', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textMain)))
                        : ListView.separated(
                            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 84),
                            itemCount: _guruList.length,
                            separatorBuilder: (_, index) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final g = _guruList[i];
                              return Card(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 1,
                                child: ListTile(
                                  onTap: () => _showDetailSheet(g),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.gold50,
                                    child: Text(
                                      (g['nama_lengkap'] ?? 'G')[0].toUpperCase(),
                                      style: const TextStyle(
                                        color: AppColors.gold700,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    g['nama_lengkap'] ?? '-',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  subtitle: Text(
                                    'NIP: ${g['nip'] ?? '-'}${g['jenjang_kode'] != null ? ' • [${g['jenjang_kode']}]' : ''} • Mapel: ${g['bidang_studi'] ?? g['spesialisasi'] ?? 'Guru Pondok'}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                                  ),
                                  trailing: isAdmin
                                      ? PopupMenuButton<String>(
                                          onSelected: (val) {
                                            if (val == 'detail') _showDetailSheet(g);
                                            if (val == 'edit') _showFormDialog(editItem: g);
                                            if (val == 'delete') _deleteGuru(g['id'], g['nama_lengkap'] ?? 'Guru');
                                          },
                                          itemBuilder: (ctx) => [
                                            const PopupMenuItem(value: 'detail', child: Text('Lihat Detail')),
                                            const PopupMenuItem(value: 'edit', child: Text('Ubah Data')),
                                            const PopupMenuItem(
                                              value: 'delete',
                                              child: Text('Hapus Data', style: TextStyle(color: AppColors.error)),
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
        ],
      ),
    );
  }
}

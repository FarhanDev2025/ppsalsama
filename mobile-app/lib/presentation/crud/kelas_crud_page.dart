// lib/presentation/crud/kelas_crud_page.dart
// Halaman Manajemen Data Rombel Kelas & Mata Pelajaran (2 Tab Sesuai Web KelasMapelPage)

import 'package:flutter/material.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';
import '../home/views/admin_beranda_view.dart';

class KelasCrudPage extends StatefulWidget {
  final bool? showBackButton;

  const KelasCrudPage({super.key, this.showBackButton});

  @override
  State<KelasCrudPage> createState() => _KelasCrudPageState();
}

class _KelasCrudPageState extends State<KelasCrudPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Kelas state
  final _searchKelasController = TextEditingController();
  List<dynamic> _kelasList = [];
  bool _isLoadingKelas = true;
  String _selectedTingkat = 'Semua';

  // Mapel state
  final _searchMapelController = TextEditingController();
  List<dynamic> _mapelList = [];
  bool _isLoadingMapel = true;

  // Jenjang state
  final _searchJenjangController = TextEditingController();
  List<dynamic> _jenjangList = [];
  bool _isLoadingJenjang = true;

  final DioClient _dio = DioClient();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _fetchKelas();
    _fetchMapel();
    _fetchJenjang();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchKelasController.dispose();
    _searchMapelController.dispose();
    _searchJenjangController.dispose();
    super.dispose();
  }

  // ── KELAS API METHODS ──
  Future<void> _fetchKelas([String? query]) async {
    setState(() => _isLoadingKelas = true);
    try {
      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }
      final res = await _dio.get('/kelas/', queryParameters: params);
      if (mounted) {
        setState(() {
          _kelasList = res.data['data'] ?? [];
          _isLoadingKelas = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingKelas = false);
    }
  }

  List<dynamic> get _filteredKelas {
    return _kelasList.where((k) {
      final q = _searchKelasController.text.toLowerCase();
      final nama = (k['nama_kelas'] ?? '').toString().toLowerCase();
      final ruang = (k['ruangan'] ?? '').toString().toLowerCase();
      final matchQuery = q.isEmpty || nama.contains(q) || ruang.contains(q);
      final tingkat = (k['tingkat'] ?? '').toString();
      final matchTingkat = _selectedTingkat == 'Semua' || tingkat == _selectedTingkat;
      return matchQuery && matchTingkat;
    }).toList();
  }

  Future<void> _deleteKelas(int id, String nama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Rombel Kelas?'),
        content: Text('Yakin ingin menghapus "$nama"? Seluruh santri dan jadwal terkait kelas ini akan terpengaruh.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _dio.delete('/kelas/$id');
      if (mounted) {
        setState(() {
          _kelasList.removeWhere((k) => k['id'] == id);
        });
        AdminBerandaView.refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kelas $nama berhasil dihapus'), backgroundColor: AppColors.emerald700),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus kelas: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showFormKelas({Map<String, dynamic>? item}) {
    final isEdit = item != null;
    final id = item?['id'];
    int? selectedJenjangId = item?['jenjang_id'];
    final namaC = TextEditingController(text: item?['nama_kelas'] ?? '');
    final tingkatC = TextEditingController(text: item?['tingkat'] ?? '');
    final kapasitasC = TextEditingController(text: item?['kapasitas']?.toString() ?? '');
    final ruanganC = TextEditingController(text: item?['ruangan'] ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEdit ? 'Edit Data Rombel Kelas' : 'Tambah Rombel Kelas Baru',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const SizedBox(height: 4),
                const Text('Data pengelompokan kelas santri tersimpan ke PostgreSQL', style: TextStyle(color: AppColors.textSec, fontSize: 12)),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  value: selectedJenjangId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Jenjang / Tingkatan Pendidikan *'),
                  items: _jenjangList.map<DropdownMenuItem<int>>((j) {
                    return DropdownMenuItem<int>(
                      value: j['id'],
                      child: Text('${j['nama']} (${j['kode']})', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) => selectedJenjangId = val,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: namaC,
                  decoration: const InputDecoration(labelText: 'Nama Rombel Kelas * (Contoh: Kelas X-A)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tingkatC,
                  decoration: const InputDecoration(
                    labelText: 'Tingkat Pendidikan',
                    hintText: 'Contoh: Kelas X / VII / Semester 1',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: kapasitasC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Kapasitas Kursi Santri',
                    hintText: 'Contoh: 30',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ruanganC,
                  decoration: const InputDecoration(
                    labelText: 'Alokasi Ruangan Gedung',
                    hintText: 'Contoh: Gedung A Ruang 101',
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      final nama = namaC.text.trim();
                      if (nama.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Nama kelas wajib diisi!'), backgroundColor: AppColors.error),
                        );
                        return;
                      }

                      Navigator.pop(ctx);
                      final payload = {
                        'nama_kelas': nama,
                        'tingkat': tingkatC.text.trim(),
                        'jenjang_id': selectedJenjangId,
                        'kapasitas': int.tryParse(kapasitasC.text.trim()) ?? 30,
                        'ruangan': ruanganC.text.trim(),
                      };

                      try {
                        if (isEdit) {
                          await _dio.put('/kelas/$id', data: payload);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Kelas $nama berhasil diperbarui'), backgroundColor: AppColors.emerald700),
                          );
                        } else {
                          await _dio.post('/kelas/', data: payload);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Kelas $nama berhasil ditambahkan!'), backgroundColor: AppColors.emerald700),
                          );
                        }
                        _fetchKelas();
                        AdminBerandaView.refresh();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal menyimpan kelas: $e'), backgroundColor: AppColors.error),
                        );
                      }
                    },
                    child: Text(isEdit ? 'Simpan Perubahan' : 'Tambahkan Kelas', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  // ── MAPEL API METHODS ──
  Future<void> _fetchMapel([String? query]) async {
    setState(() => _isLoadingMapel = true);
    try {
      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }
      final res = await _dio.get('/mata-pelajaran/', queryParameters: params);
      if (mounted) {
        setState(() {
          _mapelList = res.data['data'] ?? [];
          _isLoadingMapel = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMapel = false);
    }
  }

  Future<void> _deleteMapel(int id, String nama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Mata Pelajaran?'),
        content: Text('Yakin ingin menghapus mapel "$nama"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _dio.delete('/mata-pelajaran/$id');
      if (mounted) {
        setState(() {
          _mapelList.removeWhere((m) => m['id'] == id);
        });
        AdminBerandaView.refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mapel $nama berhasil dihapus'), backgroundColor: AppColors.emerald700),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus mapel: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showFormMapel({Map<String, dynamic>? item}) {
    final isEdit = item != null;
    final id = item?['id'];
    final kodeC = TextEditingController(text: item?['kode'] ?? '');
    final namaC = TextEditingController(text: item?['nama'] ?? '');
    final deskripsiC = TextEditingController(text: item?['deskripsi'] ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEdit ? 'Edit Mata Pelajaran' : 'Tambah Mata Pelajaran Baru',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const SizedBox(height: 4),
                const Text('Data kurikulum & mata pelajaran tersimpan ke PostgreSQL', style: TextStyle(color: AppColors.textSec, fontSize: 12)),
                const SizedBox(height: 16),
                TextField(
                  controller: kodeC,
                  decoration: const InputDecoration(labelText: 'Kode Mapel * (Contoh: MP-ARB, MP-FIQ, MP-MTK)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: namaC,
                  decoration: const InputDecoration(labelText: 'Nama Mata Pelajaran * (Contoh: Bahasa Arab)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: deskripsiC,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Deskripsi / Silabus Ringkas'),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      final kode = kodeC.text.trim().toUpperCase();
                      final nama = namaC.text.trim();
                      if (kode.isEmpty || nama.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Kode dan nama mapel wajib diisi!'), backgroundColor: AppColors.error),
                        );
                        return;
                      }

                      Navigator.pop(ctx);
                      final payload = {
                        'kode': kode,
                        'nama': nama,
                        'deskripsi': deskripsiC.text.trim(),
                      };

                      try {
                        if (isEdit) {
                          await _dio.put('/mata-pelajaran/$id', data: payload);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Mapel $nama berhasil diperbarui'), backgroundColor: AppColors.emerald700),
                          );
                        } else {
                          await _dio.post('/mata-pelajaran/', data: payload);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Mapel $nama berhasil ditambahkan!'), backgroundColor: AppColors.emerald700),
                          );
                        }
                        _fetchMapel();
                        AdminBerandaView.refresh();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal menyimpan mapel: $e'), backgroundColor: AppColors.error),
                        );
                      }
                    },
                    child: Text(isEdit ? 'Simpan Perubahan' : 'Tambahkan Mapel', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── JENJANG API METHODS ──
  Future<void> _fetchJenjang() async {
    setState(() => _isLoadingJenjang = true);
    try {
      final res = await _dio.get('/jenjang/');
      if (mounted) {
        setState(() {
          _jenjangList = res.data['data'] ?? [];
          _isLoadingJenjang = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingJenjang = false);
    }
  }

  List<dynamic> get _filteredJenjang {
    return _jenjangList.where((j) {
      final q = _searchJenjangController.text.toLowerCase();
      final nama = (j['nama'] ?? '').toString().toLowerCase();
      final kode = (j['kode'] ?? '').toString().toLowerCase();
      return q.isEmpty || nama.contains(q) || kode.contains(q);
    }).toList();
  }

  Future<void> _deleteJenjang(int id, String nama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jenjang Pendidikan?'),
        content: Text('Yakin ingin menghapus jenjang "$nama"? Seluruh kelas dan santri yang terhubung akan disesuaikan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _dio.delete('/jenjang/$id');
      if (mounted) {
        setState(() {
          _jenjangList.removeWhere((j) => j['id'] == id);
        });
        AdminBerandaView.refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Jenjang $nama berhasil dihapus'), backgroundColor: AppColors.emerald700),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus jenjang: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showFormJenjang({Map<String, dynamic>? item}) {
    final isEdit = item != null;
    final id = item?['id'];
    final kodeC = TextEditingController(text: item?['kode'] ?? '');
    final namaC = TextEditingController(text: item?['nama'] ?? '');
    final urutanC = TextEditingController(text: item?['urutan']?.toString() ?? '1');
    final ketC = TextEditingController(text: item?['keterangan'] ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEdit ? 'Edit Jenjang Pendidikan' : 'Tambah Jenjang Baru',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const SizedBox(height: 4),
                const Text('Entitas jenjang tingkatan santri (contoh: SMK, MA, SMA, MTs)', style: TextStyle(color: AppColors.textSec, fontSize: 12)),
                const SizedBox(height: 16),
                TextField(
                  controller: kodeC,
                  decoration: const InputDecoration(labelText: 'Kode Jenjang * (Contoh: SMK, MA, MTs)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: namaC,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap Jenjang * (Contoh: SMK TI)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urutanC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Urutan Tingkatan (1, 2, 3...)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ketC,
                  decoration: const InputDecoration(labelText: 'Keterangan Tambahan (Opsional)'),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      final kode = kodeC.text.trim();
                      final nama = namaC.text.trim();
                      if (kode.isEmpty || nama.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Kode dan Nama jenjang wajib diisi!'), backgroundColor: AppColors.error),
                        );
                        return;
                      }

                      Navigator.pop(ctx);
                      final payload = {
                        'kode': kode,
                        'nama': nama,
                        'urutan': int.tryParse(urutanC.text.trim()) ?? 1,
                        'keterangan': ketC.text.trim(),
                      };

                      try {
                        if (isEdit) {
                          await _dio.put('/jenjang/$id', data: payload);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Jenjang $nama berhasil diperbarui'), backgroundColor: AppColors.emerald700),
                          );
                        } else {
                          await _dio.post('/jenjang/', data: payload);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Jenjang $nama berhasil ditambahkan!'), backgroundColor: AppColors.emerald700),
                          );
                        }
                        _fetchJenjang();
                        AdminBerandaView.refresh();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal menyimpan jenjang: $e'), backgroundColor: AppColors.error),
                        );
                      }
                    },
                    child: Text(isEdit ? 'Simpan Perubahan' : 'Tambahkan Jenjang', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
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
    final activeTab = _tabController.index;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Kelas, Mapel, & Jenjang',
        subtitle: 'Manajemen Rombel, Kurikulum & Tingkatan',
        showBackButton: widget.showBackButton ?? true,
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.emerald700,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(
          activeTab == 2 ? 'Tambah Jenjang' : (activeTab == 1 ? 'Tambah Mapel' : 'Tambah Kelas'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        onPressed: () {
          if (activeTab == 2) {
            _showFormJenjang();
          } else if (activeTab == 1) {
            _showFormMapel();
          } else {
            _showFormKelas();
          }
        },
      ),
      body: Column(
        children: [
          // TabBar Sesuai Web KelasMapelPage
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.emerald700,
              unselectedLabelColor: Colors.grey.shade600,
              indicatorColor: AppColors.emerald700,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              tabs: const [
                Tab(
                  icon: Icon(Icons.meeting_room_outlined),
                  text: 'Rombel Kelas',
                ),
                Tab(
                  icon: Icon(Icons.menu_book_outlined),
                  text: 'Mata Pelajaran',
                ),
                Tab(
                  icon: Icon(Icons.account_tree_outlined),
                  text: 'Jenjang / Tingkat',
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // TabBarView Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // ── TAB 1: ROMBEL KELAS ──
                RefreshIndicator(
                  onRefresh: () => _fetchKelas(_searchKelasController.text),
                  child: Column(
                    children: [
                      // Filter & Search Header
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Column(
                          children: [
                            TextField(
                              controller: _searchKelasController,
                              decoration: InputDecoration(
                                hintText: 'Cari nama kelas atau ruangan...',
                                hintStyle: const TextStyle(fontSize: 12),
                                prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.emerald700),
                                isDense: true,
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                ),
                              ),
                              onChanged: (val) => _fetchKelas(val),
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: ['Semua', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'].map((t) {
                                  final active = _selectedTingkat == t;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: active ? Colors.white : AppColors.textMain)),
                                      selected: active,
                                      selectedColor: AppColors.emerald700,
                                      backgroundColor: const Color(0xFFF1F5F9),
                                      onSelected: (val) {
                                        if (val) setState(() => _selectedTingkat = t);
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),

                      // List Kelas
                      Expanded(
                        child: _isLoadingKelas
                            ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                            : _filteredKelas.isEmpty
                                ? const Center(child: Text('Tidak ada data kelas'))
                                : ListView.separated(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: _filteredKelas.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                                    itemBuilder: (ctx, i) {
                                      final item = _filteredKelas[i];
                                      final id = item['id'];
                                      final nama = item['nama_kelas'] ?? '-';
                                      final tingkat = item['tingkat'] ?? '-';
                                      final kapasitas = item['kapasitas'] ?? 30;
                                      final ruangan = item['ruangan'] ?? '-';
                                      final santriCount = item['jumlah_santri'] ?? 0;

                                      return Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                          boxShadow: [BoxStyle.subtle()],
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 44,
                                              height: 44,
                                              decoration: BoxDecoration(
                                                color: AppColors.emerald50,
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(color: AppColors.emerald200),
                                              ),
                                              child: const Center(
                                                child: Icon(Icons.meeting_room, color: AppColors.emerald700, size: 22),
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(
                                                        nama,
                                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textMain),
                                                      ),
                                                      if (item['jenjang_kode'] != null) ...[
                                                        const SizedBox(width: 6),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: AppColors.emerald50,
                                                            borderRadius: BorderRadius.circular(6),
                                                            border: Border.all(color: AppColors.emerald200),
                                                          ),
                                                          child: Text(
                                                            item['jenjang_kode'],
                                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.emerald800),
                                                          ),
                                                        ),
                                                      ],
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFFF1F5F9),
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Text(
                                                          'Tingkat $tingkat',
                                                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSec),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    'Ruang: $ruangan • $santriCount / $kapasitas Santri',
                                                    style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.emerald700),
                                              onPressed: () => _showFormKelas(item: item),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                                              onPressed: () => _deleteKelas(id, nama),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                ),

                // ── TAB 2: MATA PELAJARAN ──
                RefreshIndicator(
                  onRefresh: () => _fetchMapel(_searchMapelController.text),
                  child: Column(
                    children: [
                      // Search Header
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: TextField(
                          controller: _searchMapelController,
                          decoration: InputDecoration(
                            hintText: 'Cari kode atau nama mata pelajaran...',
                            hintStyle: const TextStyle(fontSize: 12),
                            prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.emerald700),
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          onChanged: (val) => _fetchMapel(val),
                        ),
                      ),
                      const Divider(height: 1),

                      // List Mapel
                      Expanded(
                        child: _isLoadingMapel
                            ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                            : _mapelList.isEmpty
                                ? const Center(child: Text('Tidak ada data mata pelajaran'))
                                : ListView.separated(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: _mapelList.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                                    itemBuilder: (ctx, i) {
                                      final item = _mapelList[i];
                                      final id = item['id'];
                                      final kode = item['kode'] ?? '-';
                                      final nama = item['nama'] ?? '-';
                                      final deskripsi = item['deskripsi'] ?? '-';

                                      return Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                          boxShadow: [BoxStyle.subtle()],
                                        ),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEEF2FF),
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(color: const Color(0xFFC7D2FE)),
                                              ),
                                              child: const Icon(Icons.book_outlined, color: Color(0xFF4F46E5), size: 22),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: AppColors.emerald50,
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(color: AppColors.emerald200),
                                                        ),
                                                        child: Text(
                                                          kode,
                                                          style: const TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.bold,
                                                            color: AppColors.emerald800,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Text(
                                                          nama,
                                                          style: const TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 15,
                                                            color: AppColors.textMain,
                                                          ),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    deskripsi.isNotEmpty ? deskripsi : 'Tanpa deskripsi tambahan',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: deskripsi.isNotEmpty ? AppColors.textSec : Colors.grey.shade400,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.emerald700),
                                              onPressed: () => _showFormMapel(item: item),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                                              onPressed: () => _deleteMapel(id, nama),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                ),

                // ── TAB 3: JENJANG / TINGKATAN PENDIDIKAN ──
                RefreshIndicator(
                  onRefresh: () => _fetchJenjang(),
                  child: Column(
                    children: [
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: TextField(
                          controller: _searchJenjangController,
                          decoration: InputDecoration(
                            hintText: 'Cari kode atau nama jenjang (SMK, MA...)...',
                            hintStyle: const TextStyle(fontSize: 12),
                            prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.emerald700),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: _isLoadingJenjang
                            ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
                            : _filteredJenjang.isEmpty
                                ? const Center(child: Text('Belum ada data jenjang pendidikan'))
                                : ListView.separated(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: _filteredJenjang.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                                    itemBuilder: (ctx, i) {
                                      final item = _filteredJenjang[i];
                                      final id = item['id'];
                                      final kode = item['kode'] ?? '-';
                                      final nama = item['nama'] ?? '-';
                                      final urutan = item['urutan'] ?? 1;
                                      final ket = item['keterangan'] ?? '';

                                      return Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                          boxShadow: [BoxStyle.subtle()],
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                              decoration: BoxDecoration(
                                                color: AppColors.emerald50,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: AppColors.emerald200),
                                              ),
                                              child: Text(
                                                kode,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w900,
                                                  color: AppColors.emerald800,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          nama,
                                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textMain),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFFF1F5F9),
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Text(
                                                          'Urutan $urutan',
                                                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSec),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    ket.isNotEmpty ? ket : 'Jenjang tingkat resmi pesantren',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: ket.isNotEmpty ? AppColors.textSec : Colors.grey.shade400,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.emerald700),
                                              onPressed: () => _showFormJenjang(item: item),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                                              onPressed: () => _deleteJenjang(id, nama),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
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
  }
}

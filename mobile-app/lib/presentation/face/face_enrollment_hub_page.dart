// lib/presentation/face/face_enrollment_hub_page.dart
// LAYAR 1: Hub Pemilihan Santri Sebelum Kamera Biometrik e-KYC Dijalankan
// Dilengkapi Fetch API Terintegrasi Langsung (GET /api/v1/santri/) + Provider Fallback

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/santri_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';
import 'face_enrollment_mobile_page.dart';

class FaceEnrollmentHubPage extends StatefulWidget {
  final VoidCallback? onBack;

  const FaceEnrollmentHubPage({super.key, this.onBack});

  @override
  State<FaceEnrollmentHubPage> createState() => _FaceEnrollmentHubPageState();
}

class _FaceEnrollmentHubPageState extends State<FaceEnrollmentHubPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Local State untuk menjamin data langsung termuat & reaktif
  List<dynamic> _localSantriList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);

    // Ambil data santri saat widget diinisialisasi
    _fetchSantriData();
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
    if (state == AppLifecycleState.resumed && mounted) {
      _fetchSantriData(_searchQuery);
    }
  }

  /// Fungsi Pemanggilan Data Santri (Fetch API GET /api/v1/santri/)
  /// Sama persis dengan yang dipanggil di Data Santri (CRUD)
  Future<void> _fetchSantriData([String? query]) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dio = DioClient();
      final Map<String, dynamic> params = {'per_page': 100};
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }

      final res = await dio.get('/santri/', queryParameters: params);
      List<dynamic> list = [];
      if (res.data is Map && res.data['data'] is List) {
        list = res.data['data'];
      } else if (res.data is List) {
        list = res.data;
      }

      if (mounted) {
        setState(() {
          _localSantriList = list;
          _isLoading = false;
        });
      }

      // Sinkronkan ke SantriProvider di latar belakang
      try {
        if (mounted) {
          context.read<SantriProvider>().fetchSantri(query: query, notify: false);
        }
      } catch (_) {}
    } catch (e) {
      debugPrint('[FaceEnrollmentHub] Gagal fetch santri: $e');
      if (mounted) {
        // Fallback ke SantriProvider jika provider sudah memiliki cache
        final provList = context.read<SantriProvider>().santriList;
        if (provList.isNotEmpty) {
          setState(() {
            _localSantriList = provList;
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage = 'Gagal memuat data santri dari server: $e';
            _isLoading = false;
          });
        }
      }
    }
  }

  Future<void> _navigateToCamera(Map<String, dynamic> santri, {bool isReenroll = false}) async {
    if (isReenroll) {
      final bool? proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.sync, color: AppColors.gold600),
              SizedBox(width: 8),
              Text('Registrasi Ulang Wajah', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            'Santri ${santri['nama_lengkap']} sudah memiliki data biometrik. Pendaftaran baru akan MENIMPA data sebelumnya.\n\nLanjutkan?',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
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
    }

    if (!mounted) return;

    // Pindah ke Layar 2: Kamera Liveness 4-Tahap e-KYC
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FaceEnrollmentMobilePage(
          santri: santri,
          initialSantriId: santri['id'],
          showBackButton: true,
        ),
      ),
    );

    // Jika sukses enroll, sinkronkan ulang daftar santri segera
    if (result == true && mounted) {
      await _fetchSantriData(_searchQuery);
    }
  }

  Future<void> _confirmDeleteFace(Map<String, dynamic> santri) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: AppColors.error),
            SizedBox(width: 8),
            Text('Hapus Data Biometrik', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Yakin ingin menghapus seluruh data biometrik wajah santri ${santri['nama_lengkap']}?',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus Wajah'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await context.read<SantriProvider>().deleteFace(santri['id']);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Data biometrik ${santri['nama_lengkap']} berhasil dihapus'),
            backgroundColor: AppColors.emerald700,
          ),
        );
        _fetchSantriData(_searchQuery);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final role = AppConstants.normalizeRole(auth.currentUser?.role);
    final canEnroll = role == AppConstants.roleAdmin || role == AppConstants.roleGuru;

    final santriProv = context.watch<SantriProvider>();
    // Prioritaskan local list hasil fetch langsung, fallback ke provider
    final rawList = _localSantriList.isNotEmpty ? _localSantriList : santriProv.santriList;

    // Filter pencarian
    final filteredList = rawList.where((item) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final name = (item['nama_lengkap'] ?? '').toString().toLowerCase();
      final nis = (item['nis'] ?? '').toString().toLowerCase();
      final kelas = (item['kelas_nama'] ?? '').toString().toLowerCase();
      return name.contains(q) || nis.contains(q) || kelas.contains(q);
    }).toList();

    // Pisahkan menjadi 2 Kategori: Belum Registrasi & Sudah Registrasi
    final unregList = filteredList.where((s) => s['face_registered'] != true).toList();
    final regList = filteredList.where((s) => s['face_registered'] == true).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        showBackButton: widget.onBack != null || Navigator.of(context).canPop(),
        onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
        title: 'Registrasi Wajah AI',
        subtitle: 'Pilih Santri Sebelum Menyalakan Kamera',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Muat Ulang',
            onPressed: () => _fetchSantriData(_searchQuery),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Search & Filter Box ───────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                setState(() => _searchQuery = val.trim());
              },
              decoration: InputDecoration(
                hintText: 'Cari nama, NIS, atau kelas santri...',
                hintStyle: const TextStyle(fontSize: 13, color: AppColors.textSec),
                prefixIcon: const Icon(Icons.search, color: AppColors.emerald700, size: 20),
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
                fillColor: AppColors.bgApp,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // ── 2 Tab Header: "Belum Registrasi" & "Sudah Registrasi" ─────
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.emerald800,
              unselectedLabelColor: AppColors.textSec,
              indicatorColor: AppColors.emerald700,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.face_retouching_off, size: 17),
                      const SizedBox(width: 6),
                      Text('Belum Registrasi (${unregList.length})'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_outline, size: 17),
                      const SizedBox(width: 6),
                      Text('Sudah Registrasi (${regList.length})'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Konten Per Tab (Loading, Error, atau ListView) ────────────
          Expanded(
            child: _isLoading && rawList.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.emerald700),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Memuat data santri dari server...',
                          style: TextStyle(fontSize: 13, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  )
                : _errorMessage != null && rawList.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 13, color: AppColors.error),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: () => _fetchSantriData(_searchQuery),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Coba Lagi'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.emerald700,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          // Tab 1: Belum Registrasi
                          _buildSantriListView(
                            santriList: unregList,
                            isRegisteredTab: false,
                            canEnroll: canEnroll,
                          ),
                          // Tab 2: Sudah Registrasi (Registrasi Ulang)
                          _buildSantriListView(
                            santriList: regList,
                            isRegisteredTab: true,
                            canEnroll: canEnroll,
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSantriListView({
    required List<dynamic> santriList,
    required bool isRegisteredTab,
    required bool canEnroll,
  }) {
    if (santriList.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _fetchSantriData(_searchQuery),
        color: AppColors.emerald700,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isRegisteredTab ? Icons.verified_user_outlined : Icons.how_to_reg_outlined,
                    size: 56,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isRegisteredTab
                        ? 'Belum ada santri dengan data wajah terdaftar'
                        : 'Semua santri telah memiliki data biometrik wajah',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMain),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isRegisteredTab
                        ? 'Pilih tab "Belum Registrasi" untuk mendaftarkan wajah santri.'
                        : 'Buka tab "Sudah Registrasi" untuk melihat atau registrasi ulang.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _fetchSantriData(_searchQuery),
      color: AppColors.emerald700,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: santriList.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (ctx, i) {
          final s = santriList[i];
          final String name = s['nama_lengkap'] ?? '-';
          final String nis = s['nis'] ?? '-';
          final String kelas = s['kelas_nama'] ?? 'Belum ada kelas';

          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isRegisteredTab ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
              ),
            ),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  // Avatar Inisial
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: isRegisteredTab ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'S',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isRegisteredTab ? AppColors.emerald700 : const Color(0xFFD97706),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Informasi Santri
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textMain),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'NIS: $nis • $kelas',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSec),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isRegisteredTab ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isRegisteredTab ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                            ),
                          ),
                          child: Text(
                            isRegisteredTab ? 'Status: Terdaftar AI' : 'Status: Belum Terdaftar',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isRegisteredTab ? AppColors.emerald700 : AppColors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Aksi Navigasi ke Layar 2 (Kamera e-KYC)
                  if (canEnroll)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _navigateToCamera(s, isReenroll: isRegisteredTab),
                          icon: Icon(
                            isRegisteredTab ? Icons.refresh : Icons.camera_alt,
                            size: 15,
                          ),
                          label: Text(
                            isRegisteredTab ? 'Registrasi Ulang' : 'Daftarkan',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isRegisteredTab ? const Color(0xFF2563EB) : AppColors.emerald700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                        ),
                        if (isRegisteredTab) ...[
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _confirmDeleteFace(s),
                            borderRadius: BorderRadius.circular(6),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Text(
                                'Hapus Wajah',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

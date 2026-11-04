// lib/presentation/face/face_enrollment_mobile_page.dart
// Halaman Pendaftaran Wajah AI ArcFace di Mobile (Face Enrollment)

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common/pesantren_app_bar.dart';

class FaceEnrollmentMobilePage extends StatefulWidget {
  final VoidCallback? onBack;
  final bool? showBackButton;
  const FaceEnrollmentMobilePage({super.key, this.onBack, this.showBackButton});

  @override
  State<FaceEnrollmentMobilePage> createState() => _FaceEnrollmentMobilePageState();
}

class _FaceEnrollmentMobilePageState extends State<FaceEnrollmentMobilePage> {
  final _picker = ImagePicker();
  List<dynamic> _santriList = [];
  int? _selectedSantriId;
  File? _imageFile;
  bool _isLoading = true;
  bool _isUploading = false;
  String? _uploadSuccessMsg;

  @override
  void initState() {
    super.initState();
    _fetchSantri();
  }

  Future<void> _fetchSantri() async {
    setState(() => _isLoading = true);
    try {
      final res = await DioClient().get('/santri/', queryParameters: {'per_page': 100});
      if (mounted) {
        setState(() {
          _santriList = res.data['data'] ?? [];
          if (_santriList.isNotEmpty) {
            _selectedSantriId = _santriList[0]['id'];
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _imageFile = File(picked.path);
          _uploadSuccessMsg = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil gambar: $e')),
      );
    }
  }

  Future<void> _uploadFace() async {
    if (_selectedSantriId == null || _imageFile == null) return;

    setState(() => _isUploading = true);
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          _imageFile!.path,
          filename: 'face_enrollment_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      });

      await DioClient().post(
        '/face-enrollment/$_selectedSantriId/upload',
        data: formData,
      );

      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadSuccessMsg = 'Wajah berhasil didaftarkan ke sistem ArcFace AI!';
          _imageFile = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pendaftaran wajah AI berhasil!'),
            backgroundColor: AppColors.emerald700,
          ),
        );
        _fetchSantri();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mendaftarkan wajah: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: PesantrenAppBar(
        title: 'Pendaftaran Wajah AI',
        subtitle: 'Perekaman Biometrik Wajah ArcFace',
        showBackButton: widget.showBackButton ?? true,
        onBack: widget.onBack ?? () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        },
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: _fetchSantri),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.emerald700))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Form Enrollment
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.face_retouching_natural, color: AppColors.emerald700, size: 24),
                              SizedBox(width: 8),
                              Text('Perekaman Wajah Santri', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Pilih santri dan foto tampak depan wajah dengan pencahayaan cukup.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSec),
                          ),
                          const Divider(height: 24),

                          // Pilih Santri
                          DropdownButtonFormField<int>(
                            value: _selectedSantriId,
                            decoration: const InputDecoration(labelText: 'Pilih Santri Target*'),
                            items: _santriList.map<DropdownMenuItem<int>>((s) {
                              final registered = s['face_registered'] == true;
                              return DropdownMenuItem<int>(
                                value: s['id'],
                                child: Text(
                                  '${s['nama_lengkap']} (${s['nis']}) ${registered ? '✓' : '⚠️'}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) => setState(() => _selectedSantriId = val),
                          ),

                          const SizedBox(height: 18),

                          // Preview Box
                          Center(
                            child: Container(
                              width: 180,
                              height: 180,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _imageFile != null ? AppColors.emerald600 : AppColors.border,
                                  width: 2,
                                ),
                              ),
                              child: _imageFile != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: Image.file(_imageFile!, fit: BoxFit.cover),
                                    )
                                  : Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: const [
                                        Icon(Icons.camera_alt_outlined, size: 48, color: AppColors.textMuted),
                                        SizedBox(height: 8),
                                        Text('Belum ada foto', style: TextStyle(color: AppColors.textSec, fontSize: 12)),
                                      ],
                                    ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Buttons Take Photo
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.camera),
                                  icon: const Icon(Icons.photo_camera, size: 18),
                                  label: const Text('Buka Kamera'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_library, size: 18),
                                  label: const Text('Dari Galeri'),
                                ),
                              ),
                            ],
                          ),

                          if (_imageFile != null) ...[
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: _isUploading ? null : _uploadFace,
                                icon: _isUploading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : const Icon(Icons.cloud_upload_outlined),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.emerald700,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                label: Text(
                                  _isUploading ? 'Mengekstrak ArcFace...' : 'Daftarkan Wajah ke AI',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],

                          if (_uploadSuccessMsg != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFA7F3D0)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle, color: AppColors.emerald700, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _uploadSuccessMsg!,
                                      style: const TextStyle(color: AppColors.emerald700, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text('Daftar Status Biometrik Santri', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 10),

                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _santriList.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = _santriList[i];
                      final isEnrolled = s['face_registered'] == true;

                      return Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: isEnrolled ? AppColors.emerald50 : const Color(0xFFFEF2F2),
                            child: Icon(
                              isEnrolled ? Icons.face : Icons.face_retouching_off,
                              size: 18,
                              color: isEnrolled ? AppColors.emerald700 : AppColors.error,
                            ),
                          ),
                          title: Text(s['nama_lengkap'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('NIS: ${s['nis']} • ${s['kelas_nama'] ?? '-'}'),
                          trailing: Text(
                            isEnrolled ? 'AKTIF' : 'BELUM',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isEnrolled ? AppColors.emerald700 : AppColors.error,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

// lib/presentation/face/face_enrollment_mobile_page.dart
// Halaman Registrasi Wajah AI ArcFace Mobile (Banking-Grade Liveness Auto-Capture)
// 100% Selaras dengan Standar eKYC Perbankan & Web Dashboard Pesantren AI

import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/santri_provider.dart';
import '../../core/services/mlkit_face_service.dart';
import 'widgets/banking_oval_overlay.dart';
import 'widgets/stage_stepper_panel.dart';

class FaceEnrollmentMobilePage extends StatefulWidget {
  final VoidCallback? onBack;
  final bool? showBackButton;
  final int? initialSantriId;
  final dynamic santri;
  final bool isReenroll;
  final String? customTitle;

  const FaceEnrollmentMobilePage({
    super.key,
    this.onBack,
    this.showBackButton,
    this.initialSantriId,
    this.santri,
    this.isReenroll = false,
    this.customTitle,
  });

  @override
  State<FaceEnrollmentMobilePage> createState() => _FaceEnrollmentMobilePageState();
}

class _FaceEnrollmentMobilePageState extends State<FaceEnrollmentMobilePage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  // Camera & ML Kit
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  bool _isCameraInitialized = false;
  bool _isStreaming = false;
  bool _isProcessingFrame = false;
  bool _isTorchOn = false;
  String? _cameraErrorMessage;

  late final MLKitFaceService _faceService;

  // Liveness Detection & Strict Frontal Biometric State
  int _currentStage = 0; // Tahap Frontal Presisi Tinggi (Euler ±5°, Mata >0.85, Proximity ≥60%, Hold 3.0s)
  int _completedStagesCount = 0;
  FaceEvaluationResult? _lastEvaluation;

  // Auto-Capture Timer (3.0 detik / 3000 ms penahanan pose lurus tanpa bergerak)
  static const int _kHoldDurationMs = MLKitFaceService.kRequiredHoldDurationMs; // 3000 ms
  DateTime? _poseMatchedStartTime;
  double _holdProgress = 0.0;
  bool _isCapturing = false;
  final List<File> _capturedFiles = [];

  // Multi-Sample Upload State
  bool _isUploading = false;
  String _uploadStatusText = '';

  // Data Santri
  int? _selectedSantriId;
  dynamic _selectedSantri;

  // Shutter Flash Animation
  late AnimationController _flashController;
  late Animation<double> _flashAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _faceService = MLKitFaceService();

    // Shutter flash animation (putih kilat 0.0 -> 0.85 -> 0.0)
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _flashAnimation = Tween<double>(begin: 0.0, end: 0.85).animate(
      CurvedAnimation(parent: _flashController, curve: Curves.easeInOut),
    );
    _flashController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _flashController.reverse();
      }
    });

    if (widget.initialSantriId != null) {
      _selectedSantriId = widget.initialSantriId;
    }

    // Inisialisasi data & kamera
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadSantriData();
      await _initializeCamera();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flashController.dispose();
    _stopImageStreamSync();
    _cameraController?.dispose();
    _faceService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController? cameraController = _cameraController;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _stopImageStreamSync();
      cameraController.dispose();
      _cameraController = null;
      if (mounted) setState(() => _isCameraInitialized = false);
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // INISIALISASI DATA SANTRI & STATUS ENROLLMENT
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _loadSantriData() async {
    if (widget.santri != null) {
      if (mounted) {
        setState(() {
          _selectedSantri = widget.santri;
          _selectedSantriId = widget.santri['id'];
        });
      }
      return;
    }

    if (widget.initialSantriId != null) {
      _selectedSantriId = widget.initialSantriId;
    }

    final santriProvider = context.read<SantriProvider>();
    try {
      await santriProvider.fetchSantri(notify: false);
    } catch (_) {}

    final list = santriProvider.santriList;
    if (mounted && list.isNotEmpty) {
      setState(() {
        if (_selectedSantriId != null) {
          _selectedSantri = list.firstWhere(
            (s) => s['id'] == _selectedSantriId,
            orElse: () => list.first,
          );
        } else {
          _selectedSantriId = list.first['id'];
          _selectedSantri = list.first;
        }
      });
      return;
    }

    // Jika santriList kosong (misal login sebagai role santri), ambil data dari endpoint /me/status atau AuthProvider
    try {
      final res = await DioClient().get('/face-enrollment/me/status');
      if (res.data != null && mounted) {
        final d = res.data;
        setState(() {
          _selectedSantriId = d['santri_id'] ?? _selectedSantriId;
          _selectedSantri = {
            'id': _selectedSantriId,
            'nama_lengkap': d['santri_nama'] ?? 'Pengguna',
            'face_registered': d['face_registered'] ?? true,
          };
        });
        return;
      }
    } catch (_) {}

    final user = context.read<AuthProvider>().currentUser;
    if (user != null && mounted) {
      setState(() {
        _selectedSantriId ??= int.tryParse(user.id) ?? 1;
        _selectedSantri = {
          'id': _selectedSantriId,
          'nama_lengkap': user.displayName,
          'face_registered': true,
        };
      });
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // INISIALISASI KAMERA & STREAMING ML KIT
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _initializeCamera() async {
    try {
      // 1. Minta izin akses kamera secara eksplisit sebelum inisialisasi controller
      final permissionStatus = await Permission.camera.request();
      if (!permissionStatus.isGranted) {
        if (mounted) {
          setState(() {
            _cameraErrorMessage = permissionStatus.isPermanentlyDenied
                ? 'Izin kamera ditolak secara permanen. Harap aktifkan izin kamera di Pengaturan HP untuk melakukan pendaftaran wajah biometrik.'
                : 'Izin kamera ditolak. Aplikasi memerlukan izin kamera untuk mendeteksi dan merekam wajah santri.';
          });
        }
        return;
      }

      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _cameraErrorMessage = 'Tidak ada sensor kamera yang terdeteksi di perangkat ini.';
          });
        }
        return;
      }

      // Utamakan Kamera Depan (Front-Facing) untuk Auto-Capture Selfie Santri
      int frontCameraIndex = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _selectedCameraIndex = frontCameraIndex != -1 ? frontCameraIndex : 0;

      await _setupCameraController(_cameras[_selectedCameraIndex]);
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraErrorMessage = 'Gagal mengakses kamera: $e';
        });
      }
    }
  }

  Future<void> _setupCameraController(CameraDescription description) async {
    await _cameraController?.dispose();

    final controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );

    _cameraController = controller;

    try {
      await controller.initialize();
      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _cameraErrorMessage = null;
        });
        await _startImageStream();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraErrorMessage = 'Gagal menginisialisasi kamera: $e';
        });
      }
    }
  }

  Future<void> _startImageStream() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || _isStreaming) {
      return;
    }

    _isStreaming = true;
    _isProcessingFrame = false;

    try {
      await controller.startImageStream((CameraImage image) {
        if (_isProcessingFrame || !_isStreaming || _isCapturing || _isUploading) {
          return;
        }
        _processCameraFrame(image);
      });
    } catch (e) {
      debugPrint('Error starting image stream: $e');
    }
  }

  void _stopImageStreamSync() {
    if (_isStreaming && _cameraController != null && _cameraController!.value.isInitialized) {
      _isStreaming = false;
      try {
        _cameraController!.stopImageStream();
      } catch (_) {}
    }
  }

  Future<void> _stopImageStream() async {
    if (_isStreaming && _cameraController != null && _cameraController!.value.isInitialized) {
      _isStreaming = false;
      try {
        await _cameraController!.stopImageStream();
      } catch (_) {}
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PIPELINE EVALUASI REAL-TIME & AUTO-CAPTURE (4 ATURAN KETAT + HOLD 3.0 DETIK)
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _processCameraFrame(CameraImage image) async {
    _isProcessingFrame = true;

    try {
      final camera = _cameras[_selectedCameraIndex];
      final deviceOrientation = _cameraController!.value.deviceOrientation;

      final inputImage = _faceService.inputImageFromCameraImage(
        image: image,
        camera: camera,
        deviceOrientation: deviceOrientation,
      );

      if (inputImage == null) {
        _isProcessingFrame = false;
        return;
      }

      final previewSize = Size(image.width.toDouble(), image.height.toDouble());
      final result = await _faceService.evaluateStage(
        inputImage: inputImage,
        currentStage: _currentStage,
        previewSize: previewSize,
        isFrontCamera: camera.lensDirection == CameraLensDirection.front,
      );

      if (!mounted || !_isStreaming || _isCapturing) {
        _isProcessingFrame = false;
        return;
      }

      // Validasi Eksplisit 4 Aturan Ketat Biometrik (Sinkron dengan Web FaceEnrollmentPage.tsx):
      // 1. Sudut Kepala Lurus (Euler Angles): rotX, rotY, rotZ wajib di rentang [-5°, 5°]
      final bool isEulerStrictOk = result.eulerX.abs() <= MLKitFaceService.kMaxEulerAngleDeg &&
          result.eulerY.abs() <= MLKitFaceService.kMaxEulerAngleDeg &&
          result.eulerZ.abs() <= MLKitFaceService.kMaxEulerAngleDeg;

      // 2. Mata Terbuka: Probabilitas mata kiri dan kanan wajib > 0.85
      final bool isEyesStrictOk = result.leftEyeOpenProbability > MLKitFaceService.kMinEyeOpenProb &&
          result.rightEyeOpenProbability > MLKitFaceService.kMinEyeOpenProb;

      // 3. Jarak Wajah ke Kamera (Proximity): Bounding box wajah wajib menutupi >= 60% area oval
      final bool isProximityStrictOk =
          result.faceSizeRatio >= MLKitFaceService.kMinProximityCoverage;

      final bool allStrictRulesMet = result.isPoseMatched &&
          isEulerStrictOk &&
          isEyesStrictOk &&
          isProximityStrictOk;

      // 4. Hold Timer 3 Detik (3000 ms): Wajib bertahan tanpa bergerak selama 3 detik penuh
      if (allStrictRulesMet) {
        _poseMatchedStartTime ??= DateTime.now();
        final elapsedMs = DateTime.now().difference(_poseMatchedStartTime!).inMilliseconds;
        final progress = (elapsedMs / _kHoldDurationMs).clamp(0.0, 1.0);
        final remainingSec = ((_kHoldDurationMs - elapsedMs).clamp(0, _kHoldDurationMs) / 1000.0);

        final updatedResult = FaceEvaluationResult(
          hasFace: result.hasFace,
          isInsideOval: result.isInsideOval,
          isPoseMatched: true,
          isEulerValid: isEulerStrictOk,
          isEyesOpenValid: isEyesStrictOk,
          isProximityValid: isProximityStrictOk,
          feedbackMessage:
              'Tahan posisi lurus & jangan bergerak... ${remainingSec.toStringAsFixed(1)} dtk',
          eulerX: result.eulerX,
          eulerY: result.eulerY,
          eulerZ: result.eulerZ,
          smilingProbability: result.smilingProbability,
          leftEyeOpenProbability: result.leftEyeOpenProbability,
          rightEyeOpenProbability: result.rightEyeOpenProbability,
          faceSizeRatio: result.faceSizeRatio,
        );

        setState(() {
          _lastEvaluation = updatedResult;
          _holdProgress = progress;
        });

        // Trigger Auto-Capture hanya saat penahanan mencapai 3.0 detik (3000 ms) penuh!
        if (elapsedMs >= _kHoldDurationMs && !_isCapturing) {
          _isProcessingFrame = false;
          await _executeAutoCapture();
          return;
        }
      } else {
        // Jika salah satu dari 4 aturan gagal (bergerak/miring/kedip/jauh), langsung reset timer ke 0!
        if (_poseMatchedStartTime != null || _holdProgress > 0.0) {
          setState(() {
            _poseMatchedStartTime = null;
            _holdProgress = 0.0;
            _lastEvaluation = result;
          });
        } else {
          setState(() {
            _lastEvaluation = result;
          });
        }
      }
    } catch (e) {
      debugPrint('Error processing frame: $e');
    } finally {
      _isProcessingFrame = false;
    }
  }

  Future<void> _executeAutoCapture() async {
    if (_isCapturing || _cameraController == null) return;
    _isCapturing = true;

    try {
      // 1. Audio Shutter & Efek Getar Haptic
      try {
        SystemSound.play(SystemSoundType.click);
        HapticFeedback.heavyImpact();
      } catch (_) {}

      // 2. Animasi Shutter Flash Layar
      _flashController.forward(from: 0.0);

      // 3. Hentikan image stream sebelum memanggil takePicture
      await _stopImageStream();

      // 4. Ambil citra foto resolusi tinggi
      final XFile photo = await _cameraController!.takePicture();
      final savedFile = File(photo.path);
      _capturedFiles.add(savedFile);

      // 5. Update status pencentangan tahap
      final completedIndex = _currentStage;
      setState(() {
        _completedStagesCount = _capturedFiles.length;
        _holdProgress = 0.0;
        _poseMatchedStartTime = null;
      });

      // Tampilkan feedback toast mini sukses tahap
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF34D399), size: 18),
                const SizedBox(width: 8),
                Text(
                  'Tahap ${completedIndex + 1} (${kFaceStages[completedIndex].shortTitle}) Berhasil!',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF065F46),
            duration: const Duration(milliseconds: 1200),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      // Jeda sejenak (600ms) agar santri melihat centang hijau & bersiap ke tahap berikutnya
      await Future.delayed(const Duration(milliseconds: 650));

      if (_completedStagesCount < kFaceStages.length && mounted) {
        // Lanjut ke tahap berikutnya
        setState(() {
          _currentStage = _completedStagesCount;
          _lastEvaluation = null;
        });
        await _startImageStream();
      } else if (_completedStagesCount >= kFaceStages.length && mounted) {
        // Jepret selesai! Eksekusi upload 4 sampel biometrik wajah ke backend
        await _uploadAllSamplesToBackend();
      }
    } catch (e) {
      debugPrint('Gagal mengeksekusi auto-capture: $e');
      if (mounted && _completedStagesCount < kFaceStages.length) {
        await _startImageStream();
      }
    } finally {
      _isCapturing = false;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PENGIRIMAN MULTI-SAMPEL (4 FOTO) KE BACKEND API
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _uploadAllSamplesToBackend() async {
    if (_selectedSantriId == null || _capturedFiles.isEmpty) return;

    setState(() {
      _isUploading = true;
      _uploadStatusText = 'Mempersiapkan ${_capturedFiles.length} sampel biometrik wajah...';
    });

    try {
      for (int i = 0; i < _capturedFiles.length; i++) {
        final file = _capturedFiles[i];
        final stageTitle = i < kFaceStages.length ? kFaceStages[i].shortTitle : 'Tahap ${i + 1}';

        if (mounted) {
          setState(() {
            _uploadStatusText = 'Mengunggah Sampel ${i + 1} dari ${_capturedFiles.length} ($stageTitle)...';
          });
        }

        final formData = FormData.fromMap({
          'file': await MultipartFile.fromFile(
            file.path,
            filename: 'face_angle_${i}_${DateTime.now().millisecondsSinceEpoch}.jpg',
          ),
        });

        Response res;
        try {
          res = await DioClient().post(
            '/face-enrollment/$_selectedSantriId/upload?overwrite=true',
            data: formData,
          );
        } catch (postErr) {
          try {
            res = await DioClient().put(
              '/users/$_selectedSantriId/face',
              data: formData,
            );
          } catch (_) {
            rethrow;
          }
        }

        if (res.statusCode != 200 && res.statusCode != 201) {
          throw Exception('Gagal mengunggah $stageTitle');
        }
      }

      // Sinkronkan status ke SantriProvider lokal & fetch ulang
      if (mounted) {
        try {
          context.read<SantriProvider>().updateFaceRegistered(_selectedSantriId!, true);
          await context.read<SantriProvider>().fetchSantri(notify: true);
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _isUploading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF34D399), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.isReenroll
                        ? 'Alhamdulillah! Data biometrik wajah ${_selectedSantri?['nama_lengkap'] ?? ''} berhasil diperbarui (overwritten).'
                        : 'Alhamdulillah! 4 Sampel biometrik wajah ${_selectedSantri?['nama_lengkap'] ?? ''} berhasil disimpan.',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF065F46),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        _showUploadErrorDialog(e.toString());
      }
    }
  }

  Future<void> _uploadSingleSampleToBackend() => _uploadAllSamplesToBackend();

  // ═══════════════════════════════════════════════════════════════════════════
  // DIALOG SELESAI (BANKING STYLE) & ERROR HANDLER
  // ═══════════════════════════════════════════════════════════════════════════

  void _showSuccessEnrollmentDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF10B981), width: 1.5),
        ),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Shield & Check Animated Icon
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF34D399), width: 2),
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: Color(0xFF34D399),
                size: 40,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Pendaftaran Biometrik Selesai',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Alhamdulillah! Foto wajah santri ${_selectedSantri?['nama_lengkap'] ?? ''} berhasil diverifikasi di dalam area oval & disimpan ke AI ArcFace Engine.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            // Badge AI Enrolled
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF065F46),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF34D399)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF34D399), size: 16),
                  SizedBox(width: 6),
                  Text(
                    'STATUS: AI FACE ENROLLED',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx); // Tutup dialog
                  if (widget.onBack != null) {
                    widget.onBack!();
                  } else if (Navigator.canPop(context)) {
                    Navigator.pop(context, true);
                  } else {
                    Navigator.of(context).pushReplacementNamed('/home');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                child: const Text(
                  'Selesai & Kembali ke Profil',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showUploadErrorDialog(String errorMsg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.redAccent),
        ),
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.redAccent, size: 24),
            SizedBox(width: 8),
            Text('Gagal Mengunggah', style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: Text(
          'Terjadi kendala saat mengirim sampel wajah ke server:\n$errorMsg\n\nPastikan koneksi internet stabil lalu coba lagi.',
          style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _uploadAllSamplesToBackend();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
            child: const Text('Coba Lagi', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SWITCH CAMERA & TORCH
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    _selectedCameraIndex = nextIndex;
    await _setupCameraController(_cameras[nextIndex]);
  }

  Future<void> _toggleTorch() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    try {
      if (_isTorchOn) {
        await controller.setFlashMode(FlashMode.off);
        setState(() => _isTorchOn = false);
      } else {
        await controller.setFlashMode(FlashMode.torch);
        setState(() => _isTorchOn = true);
      }
    } catch (_) {}
  }

  void _showSantriPickerBottomSheet() {
    final santriList = context.read<SantriProvider>().santriList;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih Santri Target Enrollment',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: santriList.length,
                separatorBuilder: (context, index) => const Divider(color: Colors.white12),
                itemBuilder: (_, index) {
                  final s = santriList[index];
                  final isSelected = s['id'] == _selectedSantriId;
                  final isReg = s['face_registered'] == true;

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    leading: CircleAvatar(
                      backgroundColor: isReg ? const Color(0xFF065F46) : Colors.white12,
                      child: Icon(
                        isReg ? Icons.verified : Icons.person_outline,
                        color: isReg ? const Color(0xFF34D399) : Colors.white70,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      s['nama_lengkap'] ?? '-',
                      style: TextStyle(
                        color: isSelected ? const Color(0xFF34D399) : Colors.white,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      'NIS: ${s['nis'] ?? '-'} • Kelas: ${s['kelas_nama'] ?? '-'}',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    trailing: isReg
                        ? const Text('Terdaftar', style: TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold))
                        : const Text('Belum', style: TextStyle(color: Color(0xFFF59E0B), fontSize: 11)),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _selectedSantriId = s['id'];
                        _selectedSantri = s;
                        _currentStage = 0;
                        _completedStagesCount = 0;
                        _capturedFiles.clear();
                        _holdProgress = 0.0;
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BUILD UTAMA UI
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── 1. KAMERA PREVIEW FULLSCREEN ───────────────────────────────────
          _buildCameraPreview(),

          // ── 2. OVAL OVERLAY BANKING-STYLE (DIMMED OUTER + PROGRESS RING) ───
          if (_isCameraInitialized && _cameraErrorMessage == null)
            BankingOvalOverlay(
              evaluation: _lastEvaluation,
              holdProgress: _holdProgress,
              isStreaming: _isStreaming,
              onSwitchCamera: _cameras.length > 1 ? _switchCamera : null,
              onToggleTorch: _toggleTorch,
              isTorchOn: _isTorchOn,
            ),

          // ── 3. SHUTTER FLASH OVERLAY (Animasi Kilat Jepretan Otomatis) ──────
          AnimatedBuilder(
            animation: _flashAnimation,
            builder: (context, child) {
              if (_flashAnimation.value <= 0.01) return const SizedBox.shrink();
              return Container(
                color: Colors.white.withValues(alpha: _flashAnimation.value),
              );
            },
          ),

          // ── 4. TOP APP BAR TRANSPARAN (TOMBOL KEMBALI & TITLE) ─────────────
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            right: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 22),
                    onPressed: widget.onBack ?? () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        Navigator.of(context).pushReplacementNamed('/home');
                      }
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: widget.isReenroll
                          ? const Color(0xFF3B82F6).withValues(alpha: 0.6)
                          : const Color(0xFF10B981).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 4,
                        backgroundColor: widget.isReenroll ? const Color(0xFF3B82F6) : const Color(0xFF10B981),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.customTitle ??
                            (widget.isReenroll
                                ? 'EDIT WAJAH • DAFTAR ULANG BIOMETRIK'
                                : 'AI AUTO-CAPTURE • BANKING STYLE'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 44), // Balancer layout
              ],
            ),
          ),

          // ── 5. PANEL PANDUAN 4-TAHAP DI BAGIAN BAWAH LAYAR ──────────────────
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: StageStepperPanel(
                currentStage: _currentStage,
                completedStagesCount: _completedStagesCount,
                selectedSantri: _selectedSantri,
                onChangeSantri: _showSantriPickerBottomSheet,
              ),
            ),
          ),

          // ── 6. OVERLAY SAAT MENGUNGGAH MULTI-SAMPEL KE SERVER ──────────────
          if (_isUploading)
            Container(
              color: Colors.black.withValues(alpha: 0.85),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF10B981)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Mengekstrak AI Biometrik...',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _uploadStatusText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ── 7. PESAN ERROR JIKA KAMERA TIDAK TERSEDIA ──────────────────────
          if (_cameraErrorMessage != null)
            Center(
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.redAccent),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off, color: Colors.redAccent, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Kamera Tidak Dapat Diakses',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _cameraErrorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _initializeCamera,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => openAppSettings(),
                          icon: const Icon(Icons.settings, color: Colors.white, size: 16),
                          label: const Text('Buka Pengaturan', style: TextStyle(color: Colors.white)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white38),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraPreview() {
    if (_cameraController == null || !_isCameraInitialized) {
      return Container(
        color: const Color(0xFF020617),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF10B981)),
              SizedBox(height: 16),
              Text(
                'Menyiapkan Kamera AI Biometrik...',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final size = MediaQuery.of(context).size;
    var scale = size.aspectRatio * _cameraController!.value.aspectRatio;
    if (scale < 1) scale = 1 / scale;

    return Transform.scale(
      scale: scale,
      child: Center(
        child: CameraPreview(_cameraController!),
      ),
    );
  }
}

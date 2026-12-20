// lib/core/services/mlkit_face_service.dart
// Service deteksi wajah on-device menggunakan Google ML Kit Face Detection
// Menerapkan 4 Aturan Biometrik Ketat (Sinkron Web & Mobile):
// 1. Sudut Kepala Lurus (Euler Angles): rotX, rotY, dan rotZ wajib dalam rentang -5° s/d +5°.
// 2. Mata Terbuka: leftEyeOpenProbability > 0.85 dan rightEyeOpenProbability > 0.85.
// 3. Jarak Wajah ke Kamera (Proximity): Bounding box wajah wajib menutupi minimal 60% area oval/frame.
// 4. Hold Timer 3.0 Detik: Dipertahankan tanpa bergerak selama 3000 ms sebelum auto-capture.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Konstanta ambang batas biometrik ketat (Top-level alias ke MLKitFaceService)
const double kMaxEulerAngleDeg = MLKitFaceService.kMaxEulerAngleDeg;
const double kMinEyeOpenProb = MLKitFaceService.kMinEyeOpenProb;
const double kMinProximityCoverage = MLKitFaceService.kMinProximityCoverage;
const int kRequiredHoldDurationMs = MLKitFaceService.kRequiredHoldDurationMs;

/// Hasil evaluasi liveness & pose wajah untuk satu frame
class FaceEvaluationResult {
  final bool hasFace;
  final bool isMultipleFaces;
  final Face? face;
  final double eulerX; // rotX / Pitch (dongak / tunduk)
  final double eulerY; // rotY / Yaw (kiri / kanan)
  final double eulerZ; // rotZ / Roll (miring kepala)
  final double leftEyeOpenProbability;
  final double rightEyeOpenProbability;
  final double smilingProbability;
  final double faceSizeRatio; // Proporsi cakupan wajah terhadap oval/frame (Proximity)
  final bool isInsideOval;
  final bool isPoseMatched;
  final String feedbackMessage;

  final bool? _isEulerValid;
  final bool? _isEyesOpenValid;
  final bool? _isProximityValid;

  const FaceEvaluationResult({
    required this.hasFace,
    this.isMultipleFaces = false,
    this.face,
    this.eulerX = 0.0,
    this.eulerY = 0.0,
    this.eulerZ = 0.0,
    this.leftEyeOpenProbability = 0.0,
    this.rightEyeOpenProbability = 0.0,
    this.smilingProbability = 0.0,
    this.faceSizeRatio = 0.0,
    this.isInsideOval = false,
    bool? isEulerValid,
    bool? isEyesOpenValid,
    bool? isProximityValid,
    bool? isEulerStraight,
    bool? isEyesOpen,
    required this.isPoseMatched,
    required this.feedbackMessage,
  })  : _isEulerValid = isEulerValid ?? isEulerStraight,
        _isEyesOpenValid = isEyesOpenValid ?? isEyesOpen,
        // ignore: prefer_initializing_formals
        _isProximityValid = isProximityValid;

  /// Getter isEulerValid: true jika |rotX|, |rotY|, dan |rotZ| <= kMaxEulerAngleDeg (±5.0°)
  bool get isEulerValid =>
      _isEulerValid ??
      (eulerX.abs() <= MLKitFaceService.kMaxEulerAngleDeg &&
          eulerY.abs() <= MLKitFaceService.kMaxEulerAngleDeg &&
          eulerZ.abs() <= MLKitFaceService.kMaxEulerAngleDeg);

  /// Alias getter isEulerStraight untuk kompatibilitas kode lama
  bool get isEulerStraight => isEulerValid;

  /// Getter isEyesOpenValid: true jika kedua mata terbuka > kMinEyeOpenProb (0.85)
  bool get isEyesOpenValid =>
      _isEyesOpenValid ??
      (leftEyeOpenProbability > MLKitFaceService.kMinEyeOpenProb &&
          rightEyeOpenProbability > MLKitFaceService.kMinEyeOpenProb);

  /// Alias getter isEyesOpen untuk kompatibilitas kode lama
  bool get isEyesOpen => isEyesOpenValid;

  /// Getter isProximityValid: true jika wajah di dalam oval dan coverage >= kMinProximityCoverage (0.60)
  bool get isProximityValid =>
      _isProximityValid ??
      (isInsideOval &&
          faceSizeRatio >= MLKitFaceService.kMinProximityCoverage &&
          faceSizeRatio <= 1.35);

  factory FaceEvaluationResult.noFace([String message = 'Posisikan wajah di dalam oval']) {
    return FaceEvaluationResult(
      hasFace: false,
      isMultipleFaces: false,
      isPoseMatched: false,
      isInsideOval: false,
      feedbackMessage: message,
    );
  }

  factory FaceEvaluationResult.multipleFaces() {
    return const FaceEvaluationResult(
      hasFace: true,
      isMultipleFaces: true,
      isPoseMatched: false,
      isInsideOval: false,
      feedbackMessage: 'Hanya boleh 1 wajah dalam kamera',
    );
  }
}

class MLKitFaceService {
  /// 4 Aturan Biometrik Ketat (Wajib Sinkron Web & Mobile)
  static const int kRequiredHoldDurationMs = 3000;
  static const double kMaxEulerAngleDeg = 5.0;
  static const double kMinEyeOpenProb = 0.85;
  static const double kMinProximityCoverage = 0.60;

  FaceDetector? _detector;

  MLKitFaceService() {
    _initDetector();
  }

  void _initDetector() {
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true, // Wajib untuk leftEyeOpenProbability & rightEyeOpenProbability
        enableLandmarks: true,
        enableTracking: false,
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: 0.25,
      ),
    );
  }

  static final Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// Mengonversi CameraImage dari stream CameraController ke InputImage ML Kit
  InputImage? inputImageFromCameraImage({
    required CameraImage image,
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    final sensorOrientation = camera.sensorOrientation;
    InputImageRotation? rotation;

    if (Platform.isAndroid) {
      var rotationCompensation = _orientations[deviceOrientation] ?? 0;
      if (camera.lensDirection == CameraLensDirection.front) {
        rotationCompensation = (sensorOrientation + rotationCompensation) % 360;
      } else {
        rotationCompensation = (sensorOrientation - rotationCompensation + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(rotationCompensation);
    } else if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    }

    if (rotation == null) return null;

    InputImageFormat? format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) {
      if (Platform.isAndroid) {
        format = InputImageFormat.nv21;
      } else if (Platform.isIOS) {
        format = InputImageFormat.bgra8888;
      }
    }
    if (format == null) return null;

    final builder = BytesBuilder();
    for (final plane in image.planes) {
      builder.add(plane.bytes);
    }
    final bytes = builder.toBytes();

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.isNotEmpty ? image.planes[0].bytesPerRow : image.width,
      ),
    );
  }

  /// Evaluasi frame wajah berdasarkan 4 aturan biometrik ketat:
  /// 1. Sudut Euler (rotX, rotY, rotZ) dalam [-5°, +5°].
  /// 2. Mata kiri & kanan terbuka > 0.85.
  /// 3. Proximity bounding box wajah >= 60% dari area oval/frame.
  Future<FaceEvaluationResult> evaluateStage({
    required InputImage inputImage,
    required int currentStage,
    required Size previewSize,
    bool isFrontCamera = true,
  }) async {
    if (_detector == null) {
      return FaceEvaluationResult.noFace('Memulai engine AI deteksi wajah...');
    }

    try {
      final faces = await _detector!.processImage(inputImage);

      if (faces.isEmpty) {
        return FaceEvaluationResult.noFace('Arahkan wajah ke dalam oval hijau');
      }

      if (faces.length > 1) {
        return FaceEvaluationResult.multipleFaces();
      }

      final face = faces.first;
      final double rotX = face.headEulerAngleX ?? 99.0; // Pitch
      final double rotY = face.headEulerAngleY ?? 99.0; // Yaw
      final double rotZ = face.headEulerAngleZ ?? 99.0; // Roll
      final double leftEyeOpen = face.leftEyeOpenProbability ?? 0.0;
      final double rightEyeOpen = face.rightEyeOpenProbability ?? 0.0;
      final double smile = face.smilingProbability ?? 0.0;

      final rawW = inputImage.metadata?.size.width ?? previewSize.width;
      final rawH = inputImage.metadata?.size.height ?? previewSize.height;
      final rotation = inputImage.metadata?.rotation;
      final bool isRotated = (rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg);

      final double logicalW = isRotated
          ? (rawW > rawH ? rawH : rawW)
          : (rawW < rawH ? rawW : rawH);
      final double logicalH = isRotated
          ? (rawW > rawH ? rawW : rawH)
          : (rawW < rawH ? rawH : rawW);

      // Hitung cakupan Proximity wajah terhadap area oval panduan (72% lebar x 55% tinggi frame)
      final double ovalWidth = math.max(1.0, logicalW * 0.72);
      final double ovalHeight = math.max(1.0, logicalH * 0.55);
      final double ovalArea = math.pi * (ovalWidth / 2.0) * (ovalHeight / 2.0);
      final double faceArea = face.boundingBox.width * face.boundingBox.height;

      final double widthCoverage = face.boundingBox.width / ovalWidth;
      final double heightCoverage = face.boundingBox.height / ovalHeight;
      final double areaCoverage = ovalArea > 0 ? (faceArea / ovalArea) : 0.0;
      final double proximityRatio = math.max(
        areaCoverage,
        math.min(widthCoverage, heightCoverage * 1.1),
      );

      // ── VALIDASI POSISI DI TENGAH OVAL ──
      final bool insideOval = _isFaceCenteredInOval(
        face: face,
        imageWidth: logicalW,
        imageHeight: logicalH,
      );

      // ── ATURAN 1: Sudut Kepala Lurus (rotX, rotY, rotZ dalam -5° s/d +5°) ──
      final bool eulerOk = rotX.abs() <= kMaxEulerAngleDeg &&
          rotY.abs() <= kMaxEulerAngleDeg &&
          rotZ.abs() <= kMaxEulerAngleDeg;

      // ── ATURAN 2: Mata Kiri & Kanan Terbuka (> 0.85) ──
      final bool eyesOk =
          leftEyeOpen > kMinEyeOpenProb && rightEyeOpen > kMinEyeOpenProb;

      // ── ATURAN 3: Proximity Wajah (>= 60% dari area oval/frame) ──
      final bool proximityOk =
          insideOval && proximityRatio >= kMinProximityCoverage && proximityRatio <= 1.35;

      if (!insideOval) {
        return FaceEvaluationResult(
          hasFace: true,
          isMultipleFaces: false,
          face: face,
          eulerX: rotX,
          eulerY: rotY,
          eulerZ: rotZ,
          leftEyeOpenProbability: leftEyeOpen,
          rightEyeOpenProbability: rightEyeOpen,
          smilingProbability: smile,
          faceSizeRatio: proximityRatio,
          isInsideOval: false,
          isEulerValid: eulerOk,
          isEyesOpenValid: eyesOk,
          isProximityValid: false,
          isPoseMatched: false,
          feedbackMessage: 'Posisikan wajah tepat di tengah oval.',
        );
      }

      if (proximityRatio < kMinProximityCoverage) {
        return FaceEvaluationResult(
          hasFace: true,
          isMultipleFaces: false,
          face: face,
          eulerX: rotX,
          eulerY: rotY,
          eulerZ: rotZ,
          leftEyeOpenProbability: leftEyeOpen,
          rightEyeOpenProbability: rightEyeOpen,
          smilingProbability: smile,
          faceSizeRatio: proximityRatio,
          isInsideOval: true,
          isEulerValid: eulerOk,
          isEyesOpenValid: eyesOk,
          isProximityValid: false,
          isPoseMatched: false,
          feedbackMessage:
              'Wajah terlalu jauh (${(proximityRatio * 100).toInt()}%). Dekatkan minimal 60% area oval!',
        );
      }

      if (proximityRatio > 1.35) {
        return FaceEvaluationResult(
          hasFace: true,
          isMultipleFaces: false,
          face: face,
          eulerX: rotX,
          eulerY: rotY,
          eulerZ: rotZ,
          leftEyeOpenProbability: leftEyeOpen,
          rightEyeOpenProbability: rightEyeOpen,
          smilingProbability: smile,
          faceSizeRatio: proximityRatio,
          isInsideOval: true,
          isEulerValid: eulerOk,
          isEyesOpenValid: eyesOk,
          isProximityValid: false,
          isPoseMatched: false,
          feedbackMessage: 'Wajah terlalu dekat, mundurkan sedikit.',
        );
      }

      if (!eulerOk) {
        String angleMsg = 'Tegakkan kepala lurus sempurna (maks ±5°)';
        if (rotY.abs() > kMaxEulerAngleDeg) {
          angleMsg = 'Hadapkan wajah lurus ke depan (rotY: ${rotY.toStringAsFixed(1)}°, maks ±5°)';
        } else if (rotX.abs() > kMaxEulerAngleDeg) {
          angleMsg = rotX > 0
              ? 'Turunkan dagu sedikit (rotX: ${rotX.toStringAsFixed(1)}°, maks ±5°)'
              : 'Angkat dagu sedikit (rotX: ${rotX.toStringAsFixed(1)}°, maks ±5°)';
        } else if (rotZ.abs() > kMaxEulerAngleDeg) {
          angleMsg = 'Luruskan kemiringan kepala (rotZ: ${rotZ.toStringAsFixed(1)}°, maks ±5°)';
        }

        return FaceEvaluationResult(
          hasFace: true,
          isMultipleFaces: false,
          face: face,
          eulerX: rotX,
          eulerY: rotY,
          eulerZ: rotZ,
          leftEyeOpenProbability: leftEyeOpen,
          rightEyeOpenProbability: rightEyeOpen,
          smilingProbability: smile,
          faceSizeRatio: proximityRatio,
          isInsideOval: true,
          isEulerValid: false,
          isEyesOpenValid: eyesOk,
          isProximityValid: true,
          isPoseMatched: false,
          feedbackMessage: angleMsg,
        );
      }

      if (!eyesOk) {
        return FaceEvaluationResult(
          hasFace: true,
          isMultipleFaces: false,
          face: face,
          eulerX: rotX,
          eulerY: rotY,
          eulerZ: rotZ,
          leftEyeOpenProbability: leftEyeOpen,
          rightEyeOpenProbability: rightEyeOpen,
          smilingProbability: smile,
          faceSizeRatio: proximityRatio,
          isInsideOval: true,
          isEulerValid: true,
          isEyesOpenValid: false,
          isProximityValid: true,
          isPoseMatched: false,
          feedbackMessage:
              'Buka kedua mata lebar (Kiri: ${(leftEyeOpen * 100).toInt()}%, Kanan: ${(rightEyeOpen * 100).toInt()}%, wajib > 85%)',
        );
      }

      return FaceEvaluationResult(
        hasFace: true,
        isMultipleFaces: false,
        face: face,
        eulerX: rotX,
        eulerY: rotY,
        eulerZ: rotZ,
        leftEyeOpenProbability: leftEyeOpen,
        rightEyeOpenProbability: rightEyeOpen,
        smilingProbability: smile,
        faceSizeRatio: proximityRatio,
        isInsideOval: true,
        isEulerValid: true,
        isEyesOpenValid: true,
        isProximityValid: proximityOk,
        isPoseMatched: true,
        feedbackMessage: 'Sempurna! Tahan posisi tanpa bergerak selama 3.0 detik...',
      );
    } catch (e) {
      return FaceEvaluationResult.noFace('Menganalisis frame wajah...');
    }
  }

  /// Memeriksa apakah titik pusat Bounding Box wajah berada tepat di tengah area oval panduan
  bool _isFaceCenteredInOval({
    required Face face,
    required double imageWidth,
    required double imageHeight,
  }) {
    if (imageWidth <= 0 || imageHeight <= 0) return true;

    final box = face.boundingBox;
    final normCx = (box.center.dx / imageWidth).clamp(0.0, 1.0);
    final normCy = (box.center.dy / imageHeight).clamp(0.0, 1.0);

    const ovalCx = 0.50;
    const ovalCy = 0.40;
    const ovalRx = 0.28;
    const ovalRy = 0.22;

    final dx = (normCx - ovalCx) / ovalRx;
    final dy = (normCy - ovalCy) / ovalRy;
    final centerDistSq = (dx * dx) + (dy * dy);

    if (centerDistSq > 1.0) {
      return false;
    }

    return true;
  }

  void dispose() {
    _detector?.close();
    _detector = null;
  }
}

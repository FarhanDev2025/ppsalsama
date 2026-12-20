// lib/presentation/face/widgets/banking_oval_overlay.dart
// Custom overlay kamera dengan Cutout Oval (Dimmed Outer) bergaya Mobile Banking KYC
// Dilengkapi animasi cincin progres penahanan (Hold Ring) dan badge feedback real-time

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/services/mlkit_face_service.dart';

class BankingOvalOverlay extends StatelessWidget {
  final FaceEvaluationResult? evaluation;
  final double holdProgress; // 0.0 sampai 1.0 (1.5 detik penahanan)
  final bool isStreaming;
  final VoidCallback? onSwitchCamera;
  final VoidCallback? onToggleTorch;
  final bool isTorchOn;

  const BankingOvalOverlay({
    super.key,
    required this.evaluation,
    required this.holdProgress,
    this.isStreaming = true,
    this.onSwitchCamera,
    this.onToggleTorch,
    this.isTorchOn = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMatched = evaluation?.isPoseMatched == true;
    final feedbackText = evaluation?.feedbackMessage ?? 'Posisikan wajah di dalam oval';

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;

        // Proporsi oval adaptif terhadap layar
        final ovalWidth = math.min(screenWidth * 0.72, 270.0);
        final ovalHeight = ovalWidth * 1.35;
        // Posisi sedikit di atas tengah layar agar harmonis dengan panel bawah
        final ovalCenter = Offset(screenWidth / 2, screenHeight * 0.40);
        final ovalRect = Rect.fromCenter(
          center: ovalCenter,
          width: ovalWidth,
          height: ovalHeight,
        );

        return Stack(
          children: [
            // ── 1. CUSTOM PAINTER: Dimmed Background & Oval Cutout ─────────────
            CustomPaint(
              size: Size(screenWidth, screenHeight),
              painter: _BankingCutoutPainter(
                ovalRect: ovalRect,
                isMatched: isMatched,
                holdProgress: holdProgress,
              ),
            ),

            // ── 2. ANIMATED FEEDBACK BADGE DI ATAS OVAL ───────────────────────
            Positioned(
              top: math.max(ovalRect.top - 70, 20),
              left: 20,
              right: 20,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: isMatched
                        ? const Color(0xFF065F46).withValues(alpha: 0.95) // Emerald pekat saat matched
                        : const Color(0xFF0F172A).withValues(alpha: 0.88), // Slate navy gelap
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: isMatched
                          ? const Color(0xFF34D399)
                          : Colors.white.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isMatched
                            ? const Color(0xFF10B981).withValues(alpha: 0.45)
                            : Colors.black.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isMatched) ...[
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ] else ...[
                        Icon(
                          _getFeedbackIcon(feedbackText),
                          color: const Color(0xFFFDE68A),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          feedbackText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isMatched ? Colors.white : const Color(0xFFF1F5F9),
                            fontSize: 13,
                            fontWeight: isMatched ? FontWeight.bold : FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── 3. TELEMETRI HUD REAL-TIME DI BAWAH OVAL ───────────────────────
            if (evaluation?.hasFace == true)
              Positioned(
                top: ovalRect.bottom + 12,
                left: 16,
                right: 16,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.hub_outlined, color: Color(0xFF34D399), size: 13),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'rotX: ${evaluation!.eulerX.toStringAsFixed(1)}° | rotY: ${evaluation!.eulerY.toStringAsFixed(1)}° | rotZ: ${evaluation!.eulerZ.toStringAsFixed(1)}° (±5°)',
                                style: TextStyle(
                                  color: evaluation!.isEulerValid
                                      ? const Color(0xFFA7F3D0)
                                      : const Color(0xFFFDE68A),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Mata L/R: ${(evaluation!.leftEyeOpenProbability * 100).toInt()}%/${(evaluation!.rightEyeOpenProbability * 100).toInt()}% (>85%) | Jarak: ${(evaluation!.faceSizeRatio * 100).toInt()}% (≥60%)',
                          style: TextStyle(
                            color: (evaluation!.isEyesOpenValid && evaluation!.isProximityValid)
                                ? const Color(0xFFA7F3D0)
                                : const Color(0xFFFDE68A),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // ── 4. QUICK ACTION CONTROLS (SWITCH CAMERA & TORCH) ──────────────
            Positioned(
              top: 16,
              right: 16,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onToggleTorch != null)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24),
                      ),
                      child: IconButton(
                        icon: Icon(
                          isTorchOn ? Icons.flash_on : Icons.flash_off,
                          color: isTorchOn ? const Color(0xFFF59E0B) : Colors.white,
                          size: 20,
                        ),
                        onPressed: onToggleTorch,
                        tooltip: 'Flash Kamera',
                      ),
                    ),
                  if (onSwitchCamera != null)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 20),
                        onPressed: onSwitchCamera,
                        tooltip: 'Ganti Kamera',
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  IconData _getFeedbackIcon(String message) {
    if (message.contains('lingkaran') || message.contains('oval')) return Icons.filter_center_focus;
    if (message.contains('kiri')) return Icons.turn_left;
    if (message.contains('kanan')) return Icons.turn_right;
    if (message.contains('senyum')) return Icons.sentiment_satisfied_alt;
    if (message.contains('dagu') || message.contains('dongak')) return Icons.arrow_upward;
    if (message.contains('jauh') || message.contains('dekat')) return Icons.zoom_in;
    if (message.contains('banyak')) return Icons.warning_amber_rounded;
    return Icons.face;
  }
}

/// Custom painter menggambar latar gelap dengan lubang oval bening & cincin progres
class _BankingCutoutPainter extends CustomPainter {
  final Rect ovalRect;
  final bool isMatched;
  final double holdProgress;

  _BankingCutoutPainter({
    required this.ovalRect,
    required this.isMatched,
    required this.holdProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Area Luar Gelap (Dimmed Background dengan EvenOdd fill)
    final outerPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(ovalRect);
    outerPath.fillType = PathFillType.evenOdd;

    final dimPaint = Paint()
      ..color = const Color(0xD0020617) // 81% deep dark navy
      ..style = PaintingStyle.fill;
    canvas.drawPath(outerPath, dimPaint);

    // 2. Garis Batas Oval Dasar (Reticle)
    final borderPaint = Paint()
      ..color = isMatched
          ? const Color(0xFF10B981) // Hijau menyala
          : const Color(0xFF34D399).withValues(alpha: 0.55) // Hijau emerald tenang
      ..style = PaintingStyle.stroke
      ..strokeWidth = isMatched ? 3.0 : 2.0;
    canvas.drawOval(ovalRect, borderPaint);

    // 3. Efek Glow saat Matched
    if (isMatched) {
      final glowPaint = Paint()
        ..color = const Color(0xFF10B981).withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawOval(ovalRect, glowPaint);
    }

    // 4. Cincin Progres Penahanan (Hold Progress Ring) jika sedang countdown 1.5s
    if (holdProgress > 0.0) {
      final sweepAngle = 2 * math.pi * holdProgress.clamp(0.0, 1.0);
      final progressPaint = Paint()
        ..color = const Color(0xFFF59E0B) // Amber gold cerah penanda capture progres
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        ovalRect.inflate(3),
        -math.pi / 2, // Mulai dari atas oval (jam 12)
        sweepAngle,
        false,
        progressPaint,
      );
    }

    // 5. Garis Siku Akses Point (Corner Accents) khas Mobile Banking
    _drawCornerAccents(canvas, ovalRect, isMatched);
  }

  void _drawCornerAccents(Canvas canvas, Rect rect, bool active) {
    final accentPaint = Paint()
      ..color = active ? const Color(0xFF34D399) : const Color(0xFF10B981)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final cx = rect.center.dx;
    final cy = rect.center.dy;
    final rx = rect.width / 2;
    final ry = rect.height / 2;

    // Garis bantu penunjuk titik pusat (center dot)
    final dotPaint = Paint()
      ..color = (active ? const Color(0xFF34D399) : const Color(0xFF10B981)).withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), 3.0, dotPaint);

    // Titik aksen di 4 kuadran oval
    const angles = [-math.pi / 4, math.pi / 4, 3 * math.pi / 4, -3 * math.pi / 4];
    for (final a in angles) {
      final px = cx + rx * math.cos(a);
      final py = cy + ry * math.sin(a);
      canvas.drawCircle(Offset(px, py), 4.0, accentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BankingCutoutPainter oldDelegate) {
    return oldDelegate.ovalRect != ovalRect ||
        oldDelegate.isMatched != isMatched ||
        oldDelegate.holdProgress != holdProgress;
  }
}


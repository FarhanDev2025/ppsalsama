// lib/presentation/cctv/cctv_monitoring_page.dart
// Halaman Live Monitoring CCTV Real-time (YOLOv8 + ArcFace Detection) untuk Mobile Flutter

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../guru/jadwal_page.dart';
import '../widgets/common/active_schedule_status_banner.dart';

class CctvMonitoringPage extends StatefulWidget {
  final dynamic initialCameraId; // Mendukung String ('1') maupun int (1)
  final String? initialCameraName;
  final bool showBackButton;

  const CctvMonitoringPage({
    super.key,
    this.initialCameraId,
    this.initialCameraName,
    this.showBackButton = true,
  });

  @override
  State<CctvMonitoringPage> createState() => _CctvMonitoringPageState();
}

class _CctvMonitoringPageState extends State<CctvMonitoringPage> with WidgetsBindingObserver {
  final DioClient _dio = DioClient();

  // State Kamera & Stream
  List<Map<String, dynamic>> _kameras = [];
  Map<String, dynamic>? _selectedKamera;
  bool _isLoadingCameras = true;
  bool _isPlaying = true;
  bool _isFullscreen = false;
  int _skipFrames = 2;
  double _confThreshold = 0.50;
  int _streamKey = DateTime.now().millisecondsSinceEpoch;

  // State Kontrol CV Lab (Start/Stop + Mode Lab Aktif / Monitoring via Proxy 8000)
  bool _cvLabReachable = false;
  bool _cvLabRunning = false;
  String _cvLabMode = 'lab_active';
  bool _cvActionBusy = false;

  // Real-time Detection Logs (YOLO + ArcFace Presensi)
  List<Map<String, dynamic>> _detectionLogs = [];
  List<Map<String, dynamic>> _heldRecognitionLogs = [];
  Map<String, dynamic>? _scheduleStatus;
  bool _isLoadingLogs = false;
  Timer? _logPollingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadCameras();
    _startLogPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _logPollingTimer?.cancel();
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Hemat bandwidth & CPU saat aplikasi di-minimize/background
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (_isPlaying) {
        setState(() => _isPlaying = false);
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!_isPlaying) {
        setState(() {
          _isPlaying = true;
          _streamKey = DateTime.now().millisecondsSinceEpoch;
        });
      }
    }
  }

  Future<void> _loadCameras() async {
    setState(() => _isLoadingCameras = true);
    try {
      final res = await _dio.get('/kamera/?per_page=50');
      List<Map<String, dynamic>> items = [];
      Map<String, dynamic>? cvLive;
      if (res.data != null) {
        if (res.data is Map && res.data['data'] is List) {
          items = List<Map<String, dynamic>>.from(res.data['data']);
          if (res.data['cv_lab_live'] is Map) {
            cvLive = Map<String, dynamic>.from(res.data['cv_lab_live']);
          }
        } else if (res.data is List) {
          items = List<Map<String, dynamic>>.from(res.data);
        }
      }

      Map<String, dynamic>? scheduleStatus;
      try {
        final liveRes = await _dio.get('/kamera/live-status');
        if (liveRes.data is Map) {
          if (cvLive == null && liveRes.data['cv_lab'] is Map) {
            cvLive = Map<String, dynamic>.from(liveRes.data['cv_lab']);
          }
          if (liveRes.data['schedule_status'] is Map) {
            scheduleStatus = Map<String, dynamic>.from(liveRes.data['schedule_status']);
          }
        }
      } catch (_) {}

      if (scheduleStatus == null) {
        try {
          final schedRes = await _dio.get('/jadwal/aktif-sekarang');
          if (schedRes.data is Map) {
            scheduleStatus = Map<String, dynamic>.from(schedRes.data);
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          if (scheduleStatus != null) {
            _scheduleStatus = scheduleStatus;
          }
          if (cvLive != null) {
            _cvLabReachable = cvLive['reachable'] == true;
            _cvLabRunning = cvLive['running'] == true;
            final rawMode = (cvLive['mode'] ?? '').toString();
            if (rawMode == 'lab_active' || rawMode == 'monitoring') {
              _cvLabMode = rawMode;
            }
          }
          _kameras = items;
          if (_kameras.isNotEmpty) {
            if (widget.initialCameraId != null) {
              final targetIdStr = widget.initialCameraId.toString();
              _selectedKamera = _kameras.firstWhere(
                (c) => c['id']?.toString() == targetIdStr,
                orElse: () => _kameras.first,
              );
            } else {
              _selectedKamera = _kameras.firstWhere(
                (c) => c['is_active'] == true,
                orElse: () => _kameras.first,
              );
            }
          } else {
            // Fallback kamera virtual / default server
            _selectedKamera = {
              'id': 1,
              'nama': widget.initialCameraName ?? 'Kamera AI Utama',
              'lokasi': 'Pintu Masuk / Gerbang',
              'is_active': true,
              'status': 'active',
            };
          }
          if (_cvLabReachable && !_cvLabRunning) {
            _isPlaying = false;
          } else if (_cvLabRunning) {
            _isPlaying = true;
          }
          _streamKey = DateTime.now().millisecondsSinceEpoch;
          _isLoadingCameras = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _selectedKamera = {
            'id': widget.initialCameraId ?? 1,
            'nama': widget.initialCameraName ?? 'Kamera AI Utama (Default)',
            'lokasi': 'Server Live Proxy',
            'is_active': true,
            'status': 'active',
          };
          _isLoadingCameras = false;
        });
      }
    }
  }

  Future<void> _toggleCvLabCameraPower() async {
    if (_cvActionBusy) return;
    setState(() => _cvActionBusy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (_cvLabRunning) {
        final res = await _dio.post('/kamera/cv-lab/stop');
        final msg = (res.data is Map ? res.data['message'] : null)?.toString() ?? 'Kamera berhasil dimatikan.';
        if (!mounted) return;
        setState(() {
          _cvLabReachable = true;
          _cvLabRunning = false;
          _isPlaying = false;
        });
        messenger.showSnackBar(SnackBar(content: Text(msg), backgroundColor: AppColors.gold700, behavior: SnackBarBehavior.floating));
      } else {
        final res = await _dio.post('/kamera/cv-lab/start');
        final msg = (res.data is Map ? res.data['message'] : null)?.toString() ?? 'Kamera berhasil dinyalakan.';
        if (!mounted) return;
        setState(() {
          _cvLabReachable = true;
          _cvLabRunning = res.data is Map ? (res.data['running'] == true || res.data['state'] == 'opening') : true;
          if (res.data is Map && (res.data['mode'] == 'lab_active' || res.data['mode'] == 'monitoring')) {
            _cvLabMode = res.data['mode'];
          }
          _isPlaying = true;
          _streamKey = DateTime.now().millisecondsSinceEpoch;
        });
        messenger.showSnackBar(SnackBar(content: Text(msg), backgroundColor: AppColors.emerald700, behavior: SnackBarBehavior.floating));
      }
      await _loadCameras();
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Gagal mengendalikan kamera: $e'), backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _cvActionBusy = false);
    }
  }

  Future<void> _switchCvLabMode(String nextMode) async {
    if (_cvActionBusy || _cvLabMode == nextMode) return;
    setState(() => _cvActionBusy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await _dio.post('/kamera/cv-lab/mode', data: {'mode': nextMode});
      final resolvedMode = (res.data is Map ? res.data['mode'] : null)?.toString() ?? nextMode;
      final msg = (res.data is Map ? res.data['message'] : null)?.toString() ??
          'Mode kamera diubah ke ${resolvedMode == 'lab_active' ? 'Lab Aktif' : 'Monitoring'}.';
      if (!mounted) return;
      setState(() {
        _cvLabReachable = true;
        _cvLabMode = resolvedMode;
      });
      messenger.showSnackBar(SnackBar(content: Text(msg), backgroundColor: AppColors.emerald700, behavior: SnackBarBehavior.floating));
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Gagal mengubah mode kamera: $e'), backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _cvActionBusy = false);
    }
  }

  void _startLogPolling() {
    _fetchDetectionLogs();
    _logPollingTimer = Timer.periodic(const Duration(milliseconds: 3500), (_) {
      if (_isPlaying && mounted) {
        _fetchDetectionLogs();
      }
    });
  }

  Future<void> _fetchDetectionLogs() async {
    if (_isLoadingLogs) return;
    try {
      _isLoadingLogs = true;
      final res = await _dio.get('/presensi-santri/?per_page=12');
      List<Map<String, dynamic>> heldLogs = _heldRecognitionLogs;
      Map<String, dynamic>? nextSched = _scheduleStatus;

      try {
        final recRes = await _dio.get('/presensi-santri/recognition-events?per_page=8&is_matched=true');
        if (recRes.data is Map && recRes.data['data'] is List) {
          heldLogs = (recRes.data['data'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((e) => (e['event_type'] ?? '').toString().startsWith('rejected_'))
              .take(5)
              .toList();
        }
      } catch (_) {}

      try {
        final liveRes = await _dio.get('/kamera/live-status');
        if (liveRes.data is Map && liveRes.data['schedule_status'] is Map) {
          nextSched = Map<String, dynamic>.from(liveRes.data['schedule_status']);
        }
      } catch (_) {}

      if (res.data != null && mounted) {
        List<Map<String, dynamic>> logs = [];
        if (res.data is Map && res.data['data'] is List) {
          logs = List<Map<String, dynamic>>.from(res.data['data']);
        } else if (res.data is List) {
          logs = List<Map<String, dynamic>>.from(res.data);
        }
        setState(() {
          _detectionLogs = logs;
          _heldRecognitionLogs = heldLogs;
          if (nextSched != null) _scheduleStatus = nextSched;
        });
      } else if (mounted) {
        setState(() {
          _heldRecognitionLogs = heldLogs;
          if (nextSched != null) _scheduleStatus = nextSched;
        });
      }
    } catch (_) {
      // Abaikan transient network polling error
    } finally {
      if (mounted) _isLoadingLogs = false;
    }
  }

  String _buildStreamUrl() {
    final base = _dio.currentBaseUrl.isNotEmpty ? _dio.currentBaseUrl : AppConstants.apiBaseUrl;
    final camId = _selectedKamera?['id'];
    final token = _dio.currentToken ?? '';
    final tokenParam = token.isNotEmpty ? '&token=${Uri.encodeComponent(token)}' : '';

    if (camId != null) {
      return '$base/kamera/$camId/live-feed?skip_frames=$_skipFrames&conf=$_confThreshold$tokenParam&t=$_streamKey';
    }
    return '$base/kamera/live-feed?skip_frames=$_skipFrames&conf=$_confThreshold$tokenParam&t=$_streamKey';
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying) {
        _streamKey = DateTime.now().millisecondsSinceEpoch;
      }
    });
  }

  void _reloadStream() {
    setState(() {
      _streamKey = DateTime.now().millisecondsSinceEpoch;
      _isPlaying = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Menyambungkan ulang live stream Kamera...'),
        duration: Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _toggleFullscreen() {
    setState(() {
      _isFullscreen = !_isFullscreen;
      if (_isFullscreen) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = AppConstants.normalizeRole(context.watch<AuthProvider>().currentUser?.role);
    final isAdmin = activeRole == AppConstants.roleAdmin;

    if (_isFullscreen) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Center(child: _buildVideoView(isFull: true)),
            // Top HUD Overlay
            Positioned(
              top: 16,
              left: 20,
              right: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildLiveStatusBadge(),
                  IconButton(
                    icon: const Icon(Icons.fullscreen_exit, color: Colors.white, size: 28),
                    onPressed: _toggleFullscreen,
                    tooltip: 'Keluar Layar Penuh',
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: AppBar(
        backgroundColor: AppColors.emerald900,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: widget.showBackButton,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Live Monitoring Kamera AI',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF34D399),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'YOLOv8n + Deep SORT + ArcFace CPU',
                  style: TextStyle(fontSize: 10.5, color: Color(0xFFD1FAE5), fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            tooltip: 'Segarkan Stream',
            onPressed: _reloadStream,
          ),
          IconButton(
            icon: Icon(_isPlaying ? Icons.pause_circle_outline : Icons.play_circle_outline, size: 22),
            tooltip: _isPlaying ? 'Jeda Stream' : 'Lanjutkan Stream',
            onPressed: _togglePlayPause,
          ),
        ],
      ),
      body: _isLoadingCameras
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.emerald700),
                  SizedBox(height: 12),
                  Text('Memuat daftar kamera...', style: TextStyle(color: AppColors.textSec, fontSize: 12)),
                ],
              ),
            )
          : RefreshIndicator(
              color: AppColors.emerald700,
              onRefresh: () async {
                await _loadCameras();
                await _fetchDetectionLogs();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── 1. Pemilih Kamera (Horizontal Chips / Dropdown) ──
                    _buildCameraSelector(),

                    if (_scheduleStatus != null) ...[
                      const SizedBox(height: 12),
                      ActiveScheduleStatusBanner(
                        scheduleStatus: _scheduleStatus,
                        onManageScheduleTap: isAdmin
                            ? () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => const JadwalPage(showBackButton: true)),
                                );
                                if (mounted) _loadCameras();
                              }
                            : null,
                      ),
                    ],

                    const SizedBox(height: 12),

                    // ── 2. Player Live MJPEG Stream ──
                    _buildVideoContainer(isAdmin: isAdmin),

                    if (isAdmin) ...[
                      const SizedBox(height: 14),
                      _buildAdminCvLabControlPanel(),
                      const SizedBox(height: 14),
                      // ── 3. Panel Kontrol Streaming (Skip Frame & Confidence) ──
                      _buildStreamControls(),
                    ],

                    const SizedBox(height: 18),

                    // ── 4. Log Hasil Deteksi AI Presensi Terkini ──
                    _buildDetectionLogsSection(),
                  ],
                ),
              ),
            ),
    );
  }

  // ── 1. Widget Pemilih Kamera ──
  Widget _buildCameraSelector() {
    final activeRole = context.read<AuthProvider>().currentUser?.role ?? '';
    final isAdmin = activeRole == AppConstants.roleAdmin;
    if (_kameras.isEmpty) {
      if (isAdmin) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: const [
            Icon(Icons.videocam_off_outlined, color: AppColors.textMuted, size: 22),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Saat ini tidak ada jadwal mengajar aktif atau kelas binaan dengan kamera yang tersedia.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSec, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Pilih Sumber Kamera:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMain),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.emerald50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.emerald200),
              ),
              child: Text(
                '${_kameras.length} Kamera Terdaftar',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.emerald800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _kameras.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final cam = _kameras[index];
              final isSelected = _selectedKamera?['id'] == cam['id'];
              final isOnline = cam['is_active'] == true && cam['status'] != 'error';

              return ChoiceChip(
                selected: isSelected,
                onSelected: (val) {
                  if (val) {
                    setState(() {
                      _selectedKamera = cam;
                      _streamKey = DateTime.now().millisecondsSinceEpoch;
                      _isPlaying = true;
                    });
                  }
                },
                avatar: Icon(
                  isOnline ? Icons.videocam : Icons.videocam_off_outlined,
                  size: 16,
                  color: isSelected ? Colors.white : (isOnline ? AppColors.emerald700 : AppColors.error),
                ),
                label: Text(
                  !isAdmin && (cam['access_reason'] ?? '').toString().isNotEmpty
                      ? '${cam['nama'] ?? 'Kamera ${cam['id']}'} (${cam['access_reason']})'
                      : (cam['nama'] ?? 'Kamera ${cam['id']}'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected ? Colors.white : AppColors.textMain,
                  ),
                ),
                selectedColor: AppColors.emerald700,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isSelected ? AppColors.emerald700 : const Color(0xFFCBD5E1),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── 2. Container Layar Video Player ──
  Widget _buildVideoContainer({bool isAdmin = false}) {
    final camName = _selectedKamera?['nama'] ?? 'Kamera Pesantren';
    final camLocation = _selectedKamera?['lokasi'] ?? 'Area Utama';

    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Header Bar Video
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF0F172A),
            child: Row(
              children: [
                _buildLiveStatusBadge(),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        camName,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        camLocation,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.fullscreen, color: Colors.white, size: 22),
                  tooltip: 'Layar Penuh',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _toggleFullscreen,
                ),
              ],
            ),
          ),

          // Area Tampilan Video MJPEG
          AspectRatio(
            aspectRatio: 1.0, // 720x720 Square Aspect Ratio AI System
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildVideoView(isFull: false, isAdmin: isAdmin),
                // HUD Overlay Info (Bawah Video)
                Positioned(
                  bottom: 8,
                  left: 10,
                  right: 10,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.speed, size: 12, color: Color(0xFFFBBF24)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Skip: $_skipFrames | Conf: ${(_confThreshold * 100).toInt()}%',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          DateFormat('HH:mm:ss').format(DateTime.now()),
                          style: const TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Tombol Aksi Player di Bawah Video
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            color: const Color(0xFF1E293B),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: TextButton.icon(
                    onPressed: _togglePlayPause,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      _isPlaying ? Icons.pause : Icons.play_arrow,
                      color: _isPlaying ? const Color(0xFFFBBF24) : const Color(0xFF34D399),
                      size: 17,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _isPlaying ? 'Jeda' : 'Mulai',
                        style: TextStyle(
                          color: _isPlaying ? const Color(0xFFFBBF24) : const Color(0xFF34D399),
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: TextButton.icon(
                    onPressed: _reloadStream,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.sync, color: Colors.white70, size: 15),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Refresh Feed', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                    ),
                  ),
                ),
                Flexible(
                  child: TextButton.icon(
                    onPressed: _toggleFullscreen,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.fullscreen, color: Colors.white70, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Layar Penuh', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Video Stream Renderer Menggunakan MJPEG Stream Screen ──
  Widget _buildVideoView({required bool isFull, bool isAdmin = false}) {
    if (_cvLabReachable && !_cvLabRunning) {
      return Container(
        color: const Color(0xFF0F172A),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_rounded, color: Color(0xFFFBBF24), size: 52),
              const SizedBox(height: 10),
              const Text(
                'Kamera Nonaktif',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 4),
              const Text(
                'Kamera CV Lab saat ini dimatikan melalui kontrol sistem.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 11.5),
              ),
              if (isAdmin) ...[
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _cvActionBusy ? null : _toggleCvLabCameraPower,
                  icon: _cvActionBusy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.power_settings_new, size: 18),
                  label: Text(_cvActionBusy ? 'Memproses...' : 'Nyalakan Kamera', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (!_isPlaying) {
      return Container(
        color: const Color(0xFF0F172A),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.play_circle_fill, color: Colors.white54, size: 56),
              const SizedBox(height: 10),
              const Text(
                'Live Stream Dijeda',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 6),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _togglePlayPause,
                icon: const Icon(Icons.play_arrow, size: 18),
                label: const Text('Lanjutkan Streaming', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    final streamUrl = _buildStreamUrl();

    // Pemutar MJPEG berperforma tinggi dengan buffer manajemen anti-lag & gapless playback
    return _NativeMjpegStreamPlayer(
      key: ValueKey(streamUrl),
      streamUrl: streamUrl,
      fit: BoxFit.contain,
      onRetry: _reloadStream,
    );
  }

  Widget _buildLiveStatusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _isPlaying ? const Color(0xFFDC2626) : const Color(0xFF475569),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            _isPlaying ? 'LIVE AI' : 'STANDBY',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 10,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  // ── Panel Kontrol Kamera & Mode CV Lab (Khusus Admin) ──
  Widget _buildAdminCvLabControlPanel() {
    final isLabActive = _cvLabMode == 'lab_active';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.power_settings_new, size: 18, color: AppColors.emerald800),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Kontrol Kamera & Mode Engine',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMain),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isLabActive ? AppColors.emerald50 : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isLabActive ? AppColors.emerald300 : const Color(0xFFFDE68A)),
                ),
                child: Text(
                  isLabActive ? 'LAB AKTIF' : 'MONITORING',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isLabActive ? AppColors.emerald800 : const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _cvActionBusy ? null : _toggleCvLabCameraPower,
              style: ElevatedButton.styleFrom(
                backgroundColor: _cvLabRunning ? AppColors.error : AppColors.emerald700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: _cvActionBusy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(_cvLabRunning ? Icons.stop_circle_outlined : Icons.play_circle_outline, size: 18),
              label: Text(
                _cvActionBusy
                    ? 'Memproses Perintah...'
                    : (_cvLabRunning ? 'Matikan Kamera' : 'Nyalakan Kamera'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Mode Pemrosesan CV Lab:',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSec, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'lab_active', label: Text('Lab Aktif', style: TextStyle(fontSize: 12))),
                ButtonSegment(value: 'monitoring', label: Text('Monitoring', style: TextStyle(fontSize: 12))),
              ],
              selected: {_cvLabMode},
              onSelectionChanged: (_cvActionBusy || !_cvLabReachable)
                  ? null
                  : (val) => _switchCvLabMode(val.first),
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 3. Panel Kontrol Streaming (Skip Frame & Confidence) ──
  Widget _buildStreamControls() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.tune, size: 18, color: AppColors.emerald800),
              SizedBox(width: 8),
              Text(
                'Parameter AI Vision Inferensi',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMain),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Tata letak vertikal agar bebas overflow di layar HP (Infinix X6855)
          const Text('Rasio Skip Frame CPU:', style: TextStyle(fontSize: 11.5, color: AppColors.textSec, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('1:1 (Responsif)', style: TextStyle(fontSize: 11.5))),
                ButtonSegment(value: 2, label: Text('1:2 (Seimbang)', style: TextStyle(fontSize: 11.5))),
              ],
              selected: {_skipFrames},
              onSelectionChanged: (val) {
                setState(() {
                  _skipFrames = val.first;
                  _streamKey = DateTime.now().millisecondsSinceEpoch;
                });
              },
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Min Confidence / Ambang Kemiripan:', style: TextStyle(fontSize: 11.5, color: AppColors.textSec, fontWeight: FontWeight.w600)),
              Text('${(_confThreshold * 100).toInt()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.emerald700)),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: AppColors.emerald700,
              thumbColor: AppColors.emerald700,
            ),
            child: Slider(
              value: _confThreshold,
              min: 0.30,
              max: 0.80,
              divisions: 10,
              onChanged: (val) {
                setState(() => _confThreshold = val);
              },
              onChangeEnd: (_) {
                setState(() => _streamKey = DateTime.now().millisecondsSinceEpoch);
              },
            ),
          ),
        ],
      ),
    );
  }

  // Helper format jam agar tidak overflow saat backend mengirim format ISO
  String _formatJam(dynamic raw) {
    if (raw == null) return '-';
    final str = raw.toString().trim();
    if (str.isEmpty || str == '-') return '-';

    // Jika mengandung tanggal (format ISO misal 2026-11-10T08:35:12.345678)
    if (str.contains('T') || str.contains('-')) {
      final dt = DateTime.tryParse(str);
      if (dt != null) {
        return DateFormat('HH:mm:ss').format(dt);
      }
    }

    // Jika format HH:mm:ss.xxxxxx
    if (str.contains('.')) {
      return str.split('.')[0];
    }

    return str;
  }

  // ── 4. Log Hasil Deteksi AI Presensi Terkini ──
  Widget _buildDetectionLogsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.history_rounded, size: 18, color: AppColors.emerald800),
                SizedBox(width: 6),
                Text(
                  'Aktivitas Deteksi Wajah Hari Ini',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppColors.textMain),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isLoadingLogs)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.emerald700),
                  )
                else
                  Text(
                    '${_detectionLogs.length} Terekam',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSec, fontWeight: FontWeight.w600),
                  ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: _isLoadingLogs
                      ? null
                      : () async {
                          await _fetchDetectionLogs();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Log deteksi presensi diperbarui.'),
                                duration: Duration(seconds: 1),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.emerald50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.emerald200),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded, size: 13, color: AppColors.emerald700),
                        SizedBox(width: 3),
                        Text('Refresh', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.emerald700)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (_detectionLogs.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              children: [
                Icon(Icons.face_retouching_natural_outlined, size: 36, color: Color(0xFF94A3B8)),
                SizedBox(height: 8),
                Text(
                  'Belum ada deteksi presensi terekam hari ini',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSec),
                ),
                SizedBox(height: 3),
                Text(
                  'Deteksi wajah santri otomatis akan muncul di sini secara real-time saat santri melewati kamera.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _detectionLogs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final log = _detectionLogs[index];
              final nama = log['santri_nama'] ?? log['nama_lengkap'] ?? 'Santri Pesantren';
              final nis = log['santri_nis'] ?? log['nis'] ?? '-';
              final jamRaw = log['waktu_masuk'] ?? log['waktu'] ?? log['jam'] ?? '-';
              final jamFormatted = _formatJam(jamRaw);
              final similarity = (log['similarity_score'] != null)
                  ? (log['similarity_score'] as num).toDouble()
                  : (log['confidence_score'] != null ? (log['confidence_score'] as num).toDouble() : null);
              final status = (log['status'] ?? 'hadir').toString().toUpperCase();

              final isTerlambat = status.contains('TERLAMBAT') || status.contains('LATE');
              final isAlfa = status.contains('ALFA') || status.contains('TIDAK') || status.contains('ABSENT');
              final badgeBg = isTerlambat
                  ? const Color(0xFFFEF3C7)
                  : (isAlfa ? const Color(0xFFFEE2E2) : AppColors.emerald50);
              final badgeBorder = isTerlambat
                  ? const Color(0xFFFDE68A)
                  : (isAlfa ? const Color(0xFFFECACA) : AppColors.emerald300);
              final badgeTextColor = isTerlambat
                  ? const Color(0xFFB45309)
                  : (isAlfa ? AppColors.error : AppColors.emerald800);

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: const [
                    BoxShadow(color: Color(0x04000000), blurRadius: 4, offset: Offset(0, 2)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isTerlambat ? const Color(0xFFFEF3C7) : AppColors.emerald50,
                        shape: BoxShape.circle,
                        border: Border.all(color: isTerlambat ? const Color(0xFFFDE68A) : AppColors.emerald200),
                      ),
                      child: Icon(
                        isTerlambat ? Icons.access_time_rounded : Icons.check_circle_rounded,
                        color: isTerlambat ? const Color(0xFFB45309) : AppColors.emerald700,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nama,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMain),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 2,
                            children: [
                              Text(
                                'NIS: $nis',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSec),
                              ),
                              Text(
                                '•',
                                style: TextStyle(fontSize: 10, color: AppColors.textSec.withValues(alpha: 0.6)),
                              ),
                              Text(
                                'Jam: $jamFormatted WIB',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSec,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if ((log['mata_pelajaran_nama'] ?? '').toString().trim().isNotEmpty ||
                              (log['guru_nama'] ?? '').toString().trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${log['mata_pelajaran_nama'] ?? '-'}${(log['guru_nama'] ?? '').toString().trim().isNotEmpty ? ' • ${log['guru_nama']}' : ''}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.emerald700,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          constraints: const BoxConstraints(maxWidth: 100),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: badgeBorder),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: badgeTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (similarity != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Sim: ${(similarity * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(fontSize: 10, color: Color(0xFF059669), fontWeight: FontWeight.w600),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        if (_heldRecognitionLogs.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFB45309)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Deteksi Wajah Ditahan (Prasyarat Akademik):',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._heldRecognitionLogs.map((ev) {
                  final sNama = (ev['santri_nama'] ?? 'Santri').toString();
                  final reason = (ev['reason'] ?? 'Tidak ada jadwal pembelajaran aktif saat ini').toString();
                  return Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '• $sNama: $reason',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFA16207),
                        height: 1.35,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Pemutar MJPEG native Dart berperforma tinggi dengan buffer manajemen non-blocking,
/// auto-reconnect, deteksi boundary JPEG (0xFF, 0xD8 -> 0xFF, 0xD9), dan zero flicker.
class _NativeMjpegStreamPlayer extends StatefulWidget {
  final String streamUrl;
  final BoxFit fit;
  final VoidCallback? onRetry;

  const _NativeMjpegStreamPlayer({
    super.key,
    required this.streamUrl,
    this.fit = BoxFit.contain,
    this.onRetry,
  });

  @override
  State<_NativeMjpegStreamPlayer> createState() => _NativeMjpegStreamPlayerState();
}

class _NativeMjpegStreamPlayerState extends State<_NativeMjpegStreamPlayer> {
  Uint8List? _currentFrame;
  bool _hasError = false;
  String? _errorMessage;
  HttpClient? _client;
  StreamSubscription? _subscription;
  int _fpsCounter = 0;
  int _displayedFps = 0;
  Timer? _fpsTimer;

  @override
  void initState() {
    super.initState();
    _startStream();
    _fpsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _displayedFps = _fpsCounter;
          _fpsCounter = 0;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant _NativeMjpegStreamPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.streamUrl != widget.streamUrl) {
      _stopStream();
      _startStream();
    }
  }

  @override
  void dispose() {
    _stopStream();
    _fpsTimer?.cancel();
    super.dispose();
  }

  void _stopStream() {
    try {
      _subscription?.cancel();
      _subscription = null;
      _client?.close(force: true);
      _client = null;
    } catch (_) {}
  }

  Future<void> _startStream() async {
    _stopStream();
    if (mounted) {
      setState(() {
        _hasError = false;
        _errorMessage = null;
      });
    }

    try {
      _client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8)
        ..badCertificateCallback = (cert, host, port) => true;

      final uri = Uri.parse(widget.streamUrl);
      final request = await _client!.getUrl(uri);
      final response = await request.close();

      if (response.statusCode != 200) {
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = 'Kamera mengembalikan HTTP status ${response.statusCode}';
          });
        }
        return;
      }

      final List<int> buffer = [];

      _subscription = response.listen(
        (data) {
          buffer.addAll(data);

          // Cari batas JPEG: SOI 0xFF, 0xD8 & EOI 0xFF, 0xD9
          int eoiIndex = -1;
          for (int i = 0; i < buffer.length - 1; i++) {
            if (buffer[i] == 0xFF && buffer[i + 1] == 0xD9) {
              eoiIndex = i + 2;
              break;
            }
          }

          if (eoiIndex != -1) {
            int soiIndex = -1;
            for (int i = 0; i < eoiIndex - 1; i++) {
              if (buffer[i] == 0xFF && buffer[i + 1] == 0xD8) {
                soiIndex = i;
                break;
              }
            }

            if (soiIndex != -1) {
              final frame = Uint8List.fromList(buffer.sublist(soiIndex, eoiIndex));
              _fpsCounter++;
              if (mounted) {
                setState(() {
                  _currentFrame = frame;
                  _hasError = false;
                });
              }
            }
            buffer.removeRange(0, eoiIndex);
          }
        },
        onError: (err) {
          if (mounted) {
            setState(() {
              _hasError = true;
              _errorMessage = 'Koneksi terputus: $err';
            });
          }
        },
        onDone: () {
          if (mounted && _currentFrame == null) {
            setState(() {
              _hasError = true;
              _errorMessage = 'Stream ditutup oleh server';
            });
          }
        },
        cancelOnError: false,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = 'Tidak dapat menghubungi server: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: const Color(0xFF0F172A),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_rounded, color: Color(0xFFF87171), size: 48),
              const SizedBox(height: 10),
              const Text(
                'Gagal Menghubungkan Kamera',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
              const SizedBox(height: 4),
              Text(
                _errorMessage ?? 'Pastikan backend aktif dan URL kamera dapat dijangkau.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  _startStream();
                  widget.onRetry?.call();
                },
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Coba Sambungkan Lagi', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    }

    if (_currentFrame == null) {
      return Container(
        color: const Color(0xFF0F172A),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF38BDF8), strokeWidth: 2.5),
              SizedBox(height: 12),
              Text(
                'Menghubungkan ke Stream Proxy Kamera AI...',
                style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          _currentFrame!,
          fit: widget.fit,
          gaplessPlayback: true,
        ),
        if (_displayedFps > 0)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '$_displayedFps FPS',
                style: const TextStyle(
                  color: Color(0xFF34D399),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
      ],
    );
  }
}


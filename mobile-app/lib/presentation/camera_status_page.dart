// lib/presentation/camera_status_page.dart
// Export alias for Camera Status & Monitoring Page

export 'admin/admin_camera_page.dart';

import 'package:flutter/material.dart';
import 'admin/admin_camera_page.dart';

class CameraStatusPage extends StatelessWidget {
  final VoidCallback? onBack;
  const CameraStatusPage({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return AdminCameraPage(onBack: onBack);
  }
}


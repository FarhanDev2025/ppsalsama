// lib/presentation/crud/tambah_wali_page.dart
// Export and alias for Tambah Wali Santri

export 'wali_crud_page.dart';

import 'package:flutter/material.dart';
import 'wali_crud_page.dart';

class TambahWaliPage extends StatelessWidget {
  const TambahWaliPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const WaliCrudPage(showBackButton: true);
  }
}

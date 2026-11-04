// lib/presentation/widgets/common/server_config_dialog.dart
// Modal Pengaturan IP Jaringan Server Backend untuk HP Fisik (Infinix dll)

import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';

class ServerConfigDialog extends StatefulWidget {
  const ServerConfigDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const ServerConfigDialog(),
    );
  }

  @override
  State<ServerConfigDialog> createState() => _ServerConfigDialogState();
}

class _ServerConfigDialogState extends State<ServerConfigDialog> {
  late TextEditingController _hostController;
  late TextEditingController _portController;
  bool _isTesting = false;
  String? _testResult;
  bool? _testSuccess;

  @override
  void initState() {
    super.initState();
    final currentHost = DioClient().currentHost;
    _hostController = TextEditingController(text: currentHost);
    _portController = TextEditingController(text: '8000');
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _handleTest() async {
    final host = _hostController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 8000;

    if (host.isEmpty) {
      setState(() {
        _testResult = 'IP Address tidak boleh kosong';
        _testSuccess = false;
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = null;
      _testSuccess = null;
    });

    final success = await DioClient().testConnection(host, port: port);

    if (mounted) {
      setState(() {
        _isTesting = false;
        _testSuccess = success;
        _testResult = success
            ? '✅ Berhasil terhubung ke Backend (http://$host:$port)'
            : '❌ Gagal terhubung. Pastikan laptop & HP terhubung ke Wi-Fi yang sama.';
      });
    }
  }

  Future<void> _handleSave() async {
    final host = _hostController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 8000;

    if (host.isEmpty) return;

    await DioClient().setServerHost(host, port: port);

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('IP Server berhasil diubah ke: http://$host:$port/api/v1'),
          backgroundColor: AppColors.emerald700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.emerald50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.wifi_tethering_rounded, color: AppColors.emerald700, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Konfigurasi IP Server',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textMain),
                        ),
                        Text(
                          'Koneksi HP Fisik ke Laptop',
                          style: TextStyle(fontSize: 12, color: AppColors.textSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              const Text(
                'IP Address Laptop (Wi-Fi):',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMain),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _hostController,
                decoration: InputDecoration(
                  hintText: 'Contoh: 127.0.0.1 atau 192.168.1.10',
                  prefixIcon: const Icon(Icons.computer_rounded, size: 20),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.restore, size: 18),
                    tooltip: 'Reset ke default (127.0.0.1)',
                    onPressed: () {
                      _hostController.text = AppConstants.defaultHost;
                    },
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                keyboardType: TextInputType.text,
              ),

              const SizedBox(height: 12),
              const Text(
                'Port Backend:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMain),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _portController,
                decoration: InputDecoration(
                  hintText: '8000',
                  prefixIcon: const Icon(Icons.numbers_rounded, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                keyboardType: TextInputType.number,
              ),

              const SizedBox(height: 12),
              // Preset chips
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('Wi-Fi LAN (10.10.1.72)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.emerald800)),
                    backgroundColor: AppColors.emerald100,
                    side: const BorderSide(color: AppColors.emerald600),
                    onPressed: () {
                      _hostController.text = '10.10.1.72';
                    },
                  ),
                  ActionChip(
                    label: const Text('USB adb reverse (127.0.0.1)', style: TextStyle(fontSize: 11)),
                    backgroundColor: AppColors.emerald50,
                    side: const BorderSide(color: AppColors.emerald200),
                    onPressed: () {
                      _hostController.text = '127.0.0.1';
                    },
                  ),
                  ActionChip(
                    label: const Text('Localhost', style: TextStyle(fontSize: 11)),
                    backgroundColor: AppColors.emerald50,
                    side: const BorderSide(color: AppColors.emerald200),
                    onPressed: () {
                      _hostController.text = 'localhost';
                    },
                  ),
                ],
              ),

              if (_testResult != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _testSuccess == true ? AppColors.emerald50 : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _testSuccess == true ? AppColors.emerald300 : Colors.red.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _testSuccess == true ? Icons.check_circle : Icons.error_outline,
                        color: _testSuccess == true ? AppColors.emerald700 : Colors.red,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _testResult!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _testSuccess == true ? AppColors.emerald700 : Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isTesting ? null : _handleTest,
                      icon: _isTesting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.network_check_rounded, size: 18),
                      label: Text(_isTesting ? 'Menguji...' : 'Tes Koneksi'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _handleSave,
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Simpan'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

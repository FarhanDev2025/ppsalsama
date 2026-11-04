// lib/presentation/ai_assistant/ai_assistant_page.dart
// Halaman Asisten AI Interaktif Pesantren dengan Batasan Hak Akses (RBAC)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/providers/auth_provider.dart';

class ChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final Map<String, dynamic>? data;
  final DateTime timestamp;

  ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.data,
    required this.timestamp,
  });
}

class AIAssistantPage extends StatefulWidget {
  const AIAssistantPage({super.key});

  @override
  State<AIAssistantPage> createState() => _AIAssistantPageState();
}

class _AIAssistantPageState extends State<AIAssistantPage> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  List<String> _suggestions = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _initChat() {
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.currentUser;
    final role = AppConstants.normalizeRole(user?.role);

    String roleTitle = 'Pengguna';
    String scopeBadge = 'Akses Terbatas';

    switch (role) {
      case AppConstants.roleAdmin:
        roleTitle = 'Admin';
        scopeBadge = 'Akses Penuh Seluruh Sistem';
        _suggestions = [
          'Bagaimana rekap kehadiran santri hari ini?',
          'Berapa jumlah total santri dan guru aktif?',
          'Bagaimana status kamera CCTV AI saat ini?',
          'Siapa saja santri yang belum hadir hari ini?',
        ];
        break;
      case AppConstants.roleGuru:
        roleTitle = 'Dewan Guru';
        scopeBadge = 'Akses Kelas & Jadwal Mengajar';
        _suggestions = [
          'Apa jadwal mengajar saya hari ini?',
          'Bagaimana kehadiran santri di kelas saya hari ini?',
          'Berapa santri di kelas binaan saya?',
          'Apakah presensi guru saya hari ini sudah tercatat?',
        ];
        break;
      case AppConstants.roleSantri:
        roleTitle = 'Santri';
        scopeBadge = 'Akses Privat Personal';
        _suggestions = [
          'Bagaimana status presensi saya hari ini?',
          'Jam berapa saya terdeteksi hadir oleh kamera AI?',
          'Apa jadwal belajar dan halaqah saya hari ini?',
          'Apakah data biometrik wajah saya sudah terdaftar?',
        ];
        break;
      case AppConstants.roleWali:
      case AppConstants.roleWaliSantri:
        roleTitle = 'Wali Santri';
        scopeBadge = 'Monitoring Putra/Putri';
        _suggestions = [
          'Apakah anak saya sudah masuk pondok hari ini?',
          'Jam berapa anak saya terdeteksi oleh kamera AI?',
          'Apa jadwal pelajaran anak saya hari ini?',
        ];
        break;
    }

    _messages.add(
      ChatMessage(
        id: 'welcome',
        isUser: false,
        text: 'Assalamu\'alaikum **${user?.namaLengkap ?? roleTitle}**!\n\n'
            'Saya adalah **Asisten AI Pesantren**. Anda saat ini terhubung dengan **Mode $roleTitle** ($scopeBadge).\n\n'
            'Ada yang bisa saya bantu seputar informasi presensi, jadwal, atau aktivitas pondok hari ini?',
        timestamp: DateTime.now(),
      ),
    );

    _fetchServerSuggestions();
  }

  Future<void> _fetchServerSuggestions() async {
    try {
      final res = await DioClient().get('/ai-assistant/suggestions');
      if (res.data != null && res.data['suggestions'] != null) {
        final list = List<String>.from(res.data['suggestions']);
        if (list.isNotEmpty && mounted) {
          setState(() {
            _suggestions = list;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _textController.text).trim();
    if (text.isEmpty || _isLoading) return;

    _textController.clear();
    final userMsg = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      isUser: true,
      text: text,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMsg);
      _isLoading = true;
    });
    _scrollToBottom();

    try {
      final response = await DioClient().post(
        '/ai-assistant/ask',
        data: {'pertanyaan': text},
      );

      final data = response.data;
      final aiAnswer = data['jawaban'] ?? 'Tidak ada respon yang diterima.';
      final structuredData = data['data'] is Map<String, dynamic> ? data['data'] as Map<String, dynamic> : null;

      if (data['suggested_questions'] is List) {
        _suggestions = List<String>.from(data['suggested_questions']);
      }

      final aiMsg = ChatMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        isUser: false,
        text: aiAnswer,
        data: structuredData,
        timestamp: DateTime.now(),
      );

      if (mounted) {
        setState(() {
          _messages.add(aiMsg);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            ChatMessage(
              id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
              isUser: false,
              text: '⚠️ Terjadi kendala saat memproses pertanyaan Anda: ${e.toString()}.\nPastikan server backend aktif.',
              timestamp: DateTime.now(),
            ),
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _resetChat() {
    setState(() {
      _messages.clear();
      _initChat();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final role = AppConstants.normalizeRole(user?.role);

    String roleBadge = 'Admin';
    if (role == AppConstants.roleGuru) roleBadge = 'Dewan Guru';
    if (role == AppConstants.roleSantri) roleBadge = 'Santri';
    if (role == AppConstants.roleWali || role == AppConstants.roleWaliSantri) roleBadge = 'Wali Santri';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B3B24),
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.5), width: 1),
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
            padding: EdgeInsets.zero,
            tooltip: 'Kembali ke Beranda',
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.of(context).pushReplacementNamed('/home');
              }
            },
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [Color(0xFF135C35), Color(0xFF062E1B)],
                ),
                border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
              ),
              child: const Icon(Icons.auto_awesome, color: Color(0xFFFDE68A), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Asisten AI Pesantren',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFFF7D6),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$roleBadge • Online RBAC',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFD4AF37),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFFAF6EA)),
            tooltip: 'Reset Percakapan',
            onPressed: _resetChat,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── RBAC Security Notice Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFFEBF3ED),
              border: Border(bottom: BorderSide(color: Color(0xFFC5E0CC))),
            ),
            child: Row(
              children: [
                const Icon(Icons.security, size: 15, color: Color(0xFF0B3B24)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mode $roleBadge: Data difilter ketat berdasarkan hak akses profil Anda.',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF0B3B24), fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),

          // ── Chat Messages Stream
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                return _buildMessageItem(msg);
              },
            ),
          ),

          // ── Loading Typing Indicator
          if (_isLoading)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3EC),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFC5E0CC)),
                    ),
                    child: const Icon(Icons.psychology, size: 16, color: Color(0xFF0B3B24)),
                  ),
                  const SizedBox(width: 10),
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0B3B24)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Asisten AI sedang memproses kueri database...',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),

          // ── Suggested Prompt Chips
          if (_suggestions.isNotEmpty)
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _suggestions.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final sug = _suggestions[i];
                  return ActionChip(
                    label: Text(
                      sug,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0B3B24),
                      ),
                    ),
                    backgroundColor: const Color(0xFFEAF3EC),
                    side: const BorderSide(color: Color(0xFFC5E0CC)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onPressed: _isLoading ? null : () => _sendMessage(sug),
                  );
                },
              ),
            ),

          // ── Input Field Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: TextField(
                        controller: _textController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: const InputDecoration(
                          hintText: 'Tanyakan presensi, jadwal, CCTV...',
                          hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0B3B24), Color(0xFF062E1B)],
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x330B3B24),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded, color: Color(0xFFFDE68A), size: 18),
                      onPressed: _isLoading ? null : () => _sendMessage(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(ChatMessage msg) {
    if (msg.isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0B3B24), Color(0xFF0F4D30)],
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  msg.text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF0B3B24),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
            ),
            child: const Icon(Icons.smart_toy, color: Color(0xFFFDE68A), size: 15),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(2),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    msg.text,
                    style: const TextStyle(
                      color: Color(0xFF1E293B),
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

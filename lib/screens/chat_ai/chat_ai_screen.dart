// lib/screens/chat_ai/chat_ai_screen.dart
// Chat AI screen — ported from app/chat-ai/ChatAiClient.tsx
// Features: AI debate with 3 personas (Ambis/Strategis/Realistis), session history,
//           typing animation, final voting report.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../models/chat_session.dart';
import '../../models/competition.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../services/competition_service.dart';
import '../../core/utils/date_format_utils.dart' as date_utils;
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/config/app_config.dart';

class ChatAiScreen extends StatefulWidget {
  final String? competitionId;

  const ChatAiScreen({super.key, this.competitionId});

  @override
  State<ChatAiScreen> createState() => _ChatAiScreenState();
}

class _ChatAiScreenState extends State<ChatAiScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _competitionService = CompetitionService();

  bool _isSidebarOpen = false;

  // Competition picker
  List<CompetitionListItem> _allCompetitions = [];
  bool _isFetchingCompetitions = false;
  String _pickerSearch = '';

  @override
  void initState() {
    super.initState();
    // If competitionId is provided in URL, load that competition
    if (widget.competitionId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadInitialCompetition();
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialCompetition() async {
    if (widget.competitionId == null) return;

    try {
      final comp = await _competitionService.getCompetitionById(
        int.tryParse(widget.competitionId!) ?? 0,
      );
      if (comp != null && mounted) {
        final chatComp = ChatCompetition(
          id: comp.id,
          title: comp.title,
          image: comp.image,
          format: comp.format,
          dateRange: comp.dateRange,
          targetAudience: comp.targetAudience,
          registrationFee: comp.registrationFee,
          category: comp.category,
          description: comp.description,
          registrationLink: comp.registrationLink,
        );
        await context.read<ChatProvider>().createSessionWithCompetition(chatComp);
      }
    } catch (_) {}
  }

  Future<void> _fetchCompetitions() async {
    setState(() => _isFetchingCompetitions = true);
    try {
      final list = await _competitionService.getAllForChatPicker();
      if (mounted) setState(() => _allCompetitions = list);
    } catch (_) {}
    if (mounted) setState(() => _isFetchingCompetitions = false);
  }

  void _showCompetitionPicker() {
    _fetchCompetitions();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _buildCompetitionPicker(ctx),
    );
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

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final auth = context.watch<AuthProvider>();
    final activeSession = chat.activeSession;

    // Auto scroll on new messages
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: Stack(
        children: [
          Column(
            children: [
              // Header
              _buildHeader(auth, chat, activeSession),
              // Chat messages
              Expanded(
                child: _buildChatFeed(chat, activeSession, auth),
              ),
              // Input bar
              _buildInputBar(chat, activeSession),
            ],
          ),
          // Sidebar overlay
          if (_isSidebarOpen) ...[
            GestureDetector(
              onTap: () => setState(() => _isSidebarOpen = false),
              child: Container(color: Colors.black54),
            ),
            _buildSidebar(chat),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(AuthProvider auth, ChatProvider chat, ChatSession? session) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 8,
        16,
        12,
      ),
      decoration: const BoxDecoration(
        color: AppColors.navy,
      ),
      child: Row(
        children: [
          // Menu button
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.white70),
            onPressed: () => setState(() => _isSidebarOpen = !_isSidebarOpen),
          ),
          // Brain icon
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.gavel_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Debate AI',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '3 konsultan aktif · ${session?.competition?.title ?? 'Diskusi Kasual'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          // Back button
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70, size: 18),
            onPressed: () => context.pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(ChatProvider chat) {
    return Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      width: MediaQuery.of(context).size.width * 0.78,
      child: Container(
        color: AppColors.surface,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Active competition info
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kompetisi Aktif',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.textMut,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (chat.activeSession?.competition != null)
                      _buildActiveCompCard(chat.activeSession!.competition!)
                    else
                      _buildGeneralChatCard(),
                  ],
                ),
              ),
              const Divider(color: AppColors.border),
              // History
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Text(
                  'Riwayat Diskusi',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.textMut,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              // New chat button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() => _isSidebarOpen = false);
                    _showCompetitionPicker();
                  },
                  icon: const Icon(Icons.add, color: AppColors.textSec, size: 16),
                  label: const Text('Diskusi Baru', style: TextStyle(color: AppColors.textSec, fontFamily: 'Inter')),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size(double.infinity, 40),
                  ),
                ),
              ),
              // Session list
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: chat.sessions.length,
                  itemBuilder: (_, i) {
                    final session = chat.sessions[i];
                    final isActive = session.id == chat.activeSessionId;
                    return _buildHistoryItem(chat, session, isActive);
                  },
                ),
              ),
              // Reset button
              Padding(
                padding: const EdgeInsets.all(12),
                child: OutlinedButton.icon(
                  onPressed: () {
                    chat.resetChat();
                    setState(() => _isSidebarOpen = false);
                  },
                  icon: const Icon(Icons.restart_alt, color: AppColors.error, size: 16),
                  label: const Text('Reset Diskusi', style: TextStyle(color: AppColors.error, fontFamily: 'Inter', fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error, width: 0.5),
                    minimumSize: const Size(double.infinity, 40),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryItem(ChatProvider chat, ChatSession session, bool isActive) {
    final msgCount = session.messages.where((m) => m.sender != ChatSender.finalReportJson).length;
    return ListTile(
      dense: true,
      selected: isActive,
      selectedTileColor: AppColors.bgHov,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Text(session.historyIcon, style: const TextStyle(fontSize: 20)),
      title: Text(
        session.competition?.title ?? 'Kasual / Lomba Luar',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: 'Inter',
          color: AppColors.textPri,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        '${date_utils.AppDateUtils.formatRelativeDate(session.createdAt)} · $msgCount pesan',
        style: const TextStyle(color: AppColors.textMut, fontSize: 11, fontFamily: 'Inter'),
      ),
      trailing: chat.sessions.length > 1
          ? IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.textMut, size: 18),
              onPressed: () => chat.deleteSession(session.id),
            )
          : null,
      onTap: () {
        chat.selectSession(session.id);
        setState(() => _isSidebarOpen = false);
      },
    );
  }

  Widget _buildActiveCompCard(ChatCompetition comp) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D3055), Color(0xFF1565C0)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white24),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              comp.category ?? 'Umum',
              style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'Inter'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            comp.title,
            style: const TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            comp.dateRange ?? 'Sesuai info deskripsi',
            style: const TextStyle(color: Colors.white54, fontSize: 11, fontFamily: 'Inter'),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralChatCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF152B47), Color(0xFF1C3654)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Konsultasi Lomba Eksternal',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Tulis info lomba luar di obrolan',
            style: TextStyle(color: Colors.white54, fontSize: 11, fontFamily: 'Inter'),
          ),
        ],
      ),
    );
  }

  Widget _buildChatFeed(ChatProvider chat, ChatSession? session, AuthProvider auth) {
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final messages = session.messages;

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      itemCount: messages.length + (chat.typingPersona != null ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == messages.length && chat.typingPersona != null) {
          return _buildTypingIndicator(chat.typingPersona!);
        }
        return _buildMessageBubble(messages[i], chat, session, auth);
      },
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, ChatProvider chat, ChatSession session, AuthProvider auth) {
    if (msg.sender == ChatSender.user) {
      return _buildUserBubble(msg, auth);
    }
    if (msg.sender == ChatSender.finalReportJson) {
      return _buildFinalReport(msg, chat, session);
    }
    return _buildAiBubble(msg);
  }

  Widget _buildUserBubble(ChatMessage msg, AuthProvider auth) {
    final user = auth.user;

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: Container(
                margin: const EdgeInsets.only(left: 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(4),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(color: AppColors.navy.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4)),
                  ],
                ),
                child: Text(
                  msg.text,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _buildUserAvatarCircle(user),
          ],
        ),
      ),
    );
  }

  Widget _buildUserAvatarCircle(PublicUser? user, {double radius = 18}) {
    final avatarUrl = user?.avatarUrl;
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white12,
        backgroundImage: CachedNetworkImageProvider(avatarUrl),
      );
    }
    final initial = user?.initial ?? '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.navy,
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: 'Inter',
          color: Colors.white,
          fontSize: radius - 3,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildAiBubble(ChatMessage msg) {
    final (name, color, avatarAsset) = _getPersonaInfo(msg.sender);

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16, right: 48),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: color.withValues(alpha: 0.2),
                  backgroundImage: avatarAsset.isNotEmpty ? CachedNetworkImageProvider(avatarAsset) : null,
                  child: avatarAsset.isEmpty 
                      ? const Icon(Icons.smart_toy_outlined, size: 18, color: Colors.white) 
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2)),
                  ],
                ),
                child: Text(
                  _stripHtmlTags(msg.text),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.textPri,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _stripHtmlTags(String html) {
    return html.replaceAll(RegExp(r'<[^>]*>'), '');
  }

  Widget _buildTypingIndicator(ChatSender persona) {
    final (name, color, avatarAsset) = _getPersonaInfo(persona);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: color.withValues(alpha: 0.2),
                  backgroundImage: avatarAsset.isNotEmpty ? CachedNetworkImageProvider(avatarAsset) : null,
                  child: avatarAsset.isEmpty 
                      ? const Icon(Icons.smart_toy_outlined, size: 18, color: Colors.white) 
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const _TypingDots(),
            ),
          ],
        ),
      ),
    );
  }

  String _repairJson(String jsonStr) {
    jsonStr = jsonStr.trim();
    if (jsonStr.startsWith('```')) {
      final lines = jsonStr.split('\n');
      if (lines.first.startsWith('```')) lines.removeAt(0);
      if (lines.isNotEmpty && lines.last.startsWith('```')) lines.removeLast();
      jsonStr = lines.join('\n').trim();
    }
    try {
      jsonDecode(jsonStr);
      return jsonStr;
    } catch (_) {}

    int openBraces = 0;
    int openBrackets = 0;
    bool inString = false;
    bool escape = false;
    StringBuffer repaired = StringBuffer();

    for (int i = 0; i < jsonStr.length; i++) {
      var char = jsonStr[i];
      repaired.write(char);
      if (escape) {
        escape = false;
        continue;
      }
      if (char == '\\') {
        escape = true;
        continue;
      }
      if (char == '"') {
        inString = !inString;
        continue;
      }
      if (!inString) {
        if (char == '{') openBraces++;
        if (char == '}') openBraces--;
        if (char == '[') openBrackets++;
        if (char == ']') openBrackets--;
      }
    }
    if (inString) repaired.write('"');
    while (openBrackets > 0) {
      repaired.write(']');
      openBrackets--;
    }
    while (openBraces > 0) {
      repaired.write('}');
      openBraces--;
    }
    return repaired.toString();
  }

  Widget _buildFinalReport(ChatMessage msg, ChatProvider chat, ChatSession session) {
    try {
      final repairedText = _repairJson(msg.text);
      final report = jsonDecode(repairedText) as Map<String, dynamic>;
      final score = (report['score'] as num?)?.toInt() ?? 0;
      final pros = (report['pros'] as List?)?.map((e) => e.toString()).toList() ?? [];
      final cons = (report['cons'] as List?)?.map((e) => e.toString()).toList() ?? [];
      final nextSteps = (report['nextSteps'] as List?)?.map((e) => e.toString()).toList() ?? [];

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.summarize_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Laporan Konsultasi Final', style: TextStyle(fontFamily: 'Inter', color: AppColors.textPri, fontWeight: FontWeight.w700, fontSize: 14)),
                        Text('Kesimpulan dari 3 perspektif AI', style: TextStyle(fontFamily: 'Inter', color: AppColors.textMut, fontSize: 11)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Text('$score%', style: const TextStyle(fontFamily: 'Inter', color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                        const Text('Skor', style: TextStyle(fontFamily: 'Inter', color: Colors.white70, fontSize: 10)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Vote pills
              Row(
                children: [
                  _buildVotePill(chat, ChatSender.ambis, 'Tiara'),
                  const SizedBox(width: 8),
                  _buildVotePill(chat, ChatSender.strategis, 'Raka'),
                  const SizedBox(width: 8),
                  _buildVotePill(chat, ChatSender.realistis, 'Karin'),
                ],
              ),
              const SizedBox(height: 16),
              // Pros/Cons
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildReportColumn('👍 Keuntungan', pros, Colors.green)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildReportColumn('⚠️ Hambatan', cons, Colors.orange)),
                ],
              ),
              const SizedBox(height: 12),
              _buildReportColumn('📋 Rencana Aksi', nextSteps, AppColors.accent),
            ],
          ),
        ),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  Widget _buildVotePill(ChatProvider chat, ChatSender persona, String name) {
    final vote = chat.getPersonaVote(persona);
    final isYes = vote == 'IKUT';
    final isNo = vote == 'TIDAK IKUT';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isYes
            ? Colors.green.withValues(alpha: 0.15)
            : isNo
                ? Colors.red.withValues(alpha: 0.15)
                : AppColors.bgMain,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isYes
              ? Colors.green.withValues(alpha: 0.4)
              : isNo
                  ? Colors.red.withValues(alpha: 0.4)
                  : AppColors.border,
        ),
      ),
      child: Text(
        isYes ? '$name: Ikut! ✅' : isNo ? '$name: Tidak ⚠️' : '$name: Abstain',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isYes ? Colors.green : isNo ? Colors.red : AppColors.textMut,
        ),
      ),
    );
  }

  Widget _buildReportColumn(String title, List<String> items, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontFamily: 'Inter', color: color, fontWeight: FontWeight.w700, fontSize: 11)),
          const SizedBox(height: 8),
          ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                    Expanded(
                      child: Text(item, style: const TextStyle(color: AppColors.textSec, fontSize: 11, fontFamily: 'Inter', height: 1.4)),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildInputBar(ChatProvider chat, ChatSession? session) {
    final canSend = !chat.isFetching && session != null && !(session.isVotingDone);
    final hasEnoughMessages = (session?.messages.length ?? 0) >= 3;

    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Vote button
          if (!session!.isVotingDone && hasEnoughMessages)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: chat.isFetching ? null : () => chat.requestVote(),
                  icon: const Icon(Icons.how_to_vote_outlined, size: 16, color: Colors.amber),
                  label: const Text('Minta Vote & Laporan Final', style: TextStyle(color: Colors.amber, fontFamily: 'Inter', fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.amber, width: 0.5),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
          // Message input
          if (!session.isVotingDone)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    enabled: canSend,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    style: const TextStyle(color: AppColors.textPri, fontFamily: 'Inter', fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Ketik pesan...',
                      hintStyle: const TextStyle(color: AppColors.textMut, fontFamily: 'Inter'),
                      filled: true,
                      fillColor: AppColors.bgMain,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: AppColors.accent),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onSubmitted: (v) async {
                      if (canSend && v.trim().isNotEmpty) {
                        await chat.sendMessage(v.trim());
                        _textController.clear();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: canSend
                      ? () async {
                          final text = _textController.text.trim();
                          if (text.isNotEmpty) {
                            await chat.sendMessage(text);
                            _textController.clear();
                          }
                        }
                      : null,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: canSend ? AppColors.primaryGradient : null,
                      color: canSend ? null : Colors.black12,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      Icons.send_rounded,
                      color: canSend ? Colors.white : Colors.black26,
                      size: 20,
                    ),
                  ),
                ),
              ],
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: const Text(
                'Diskusi telah selesai! Lihat laporan final di atas.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.amber, fontFamily: 'Inter', fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompetitionPicker(BuildContext ctx) {
    return StatefulBuilder(
      builder: (ctx, setModalState) {
        final filtered = _allCompetitions.where((c) {
          if (_pickerSearch.isEmpty) return true;
          return c.title.toLowerCase().contains(_pickerSearch.toLowerCase());
        }).toList();

        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      style: const TextStyle(color: AppColors.textPri, fontFamily: 'Inter'),
                      decoration: InputDecoration(
                        hintText: 'Cari lomba...',
                        hintStyle: const TextStyle(color: AppColors.textMut, fontFamily: 'Inter'),
                        filled: true,
                        fillColor: AppColors.bgMain,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        prefixIcon: const Icon(Icons.search, color: AppColors.textMut, size: 20),
                      ),
                      onChanged: (v) => setModalState(() => _pickerSearch = v),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.read<ChatProvider>().startNewGeneralChat();
                      },
                      icon: const Icon(Icons.language_outlined),
                      label: const Text(
                        'Konsultasi Lomba Luar (Eksternal)',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _isFetchingCompetitions
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final comp = filtered[i];
                              return ListTile(
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.bgMain,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.emoji_events_outlined, color: AppColors.textMut, size: 20),
                                ),
                                title: Text(comp.title, style: const TextStyle(color: AppColors.textPri, fontFamily: 'Inter', fontSize: 13)),
                                subtitle: Text(comp.category, style: const TextStyle(color: AppColors.textSec, fontFamily: 'Inter', fontSize: 11)),
                                onTap: () async {
                                  Navigator.pop(ctx);
                                  final chatComp = ChatCompetition(
                                    id: comp.id,
                                    title: comp.title,
                                    image: comp.image,
                                    format: comp.format,
                                    dateRange: comp.dateRange,
                                    targetAudience: comp.targetAudience,
                                    registrationFee: comp.registrationFee,
                                    category: comp.category,
                                  );
                                  await context.read<ChatProvider>().createSessionWithCompetition(chatComp);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  (String, Color, String) _getPersonaInfo(ChatSender sender) {
    switch (sender) {
      case ChatSender.ambis:
        return ('Tiara', const Color(0xFFFF6B9D), '${AppConfig.websiteUrl}/avatar-ambis.png');
      case ChatSender.strategis:
        return ('Raka', const Color(0xFF64B5F6), '${AppConfig.websiteUrl}/avatar-strategis.png');
      case ChatSender.realistis:
        return ('Karin', const Color(0xFFFFB74D), '${AppConfig.websiteUrl}/avatar-realistis.png');
      default:
        return ('AI', AppColors.accent, '');
    }
  }
}

/// Animated typing dots indicator
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) => AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ));
    _animations = _controllers.map((c) => CurvedAnimation(parent: c, curve: Curves.easeInOut)).toList();

    for (int i = 0; i < 3; i++) {
      Future.delayed(Duration(milliseconds: i * 150), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        return AnimatedBuilder(
          animation: _animations[i],
          builder: (_, _) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: 6,
            height: 6 + _animations[i].value * 6,
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.4 + _animations[i].value * 0.6),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        );
      }),
    );
  }
}

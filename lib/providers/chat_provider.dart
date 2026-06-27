// lib/providers/chat_provider.dart
// Chat AI state provider — ported from ChatAiClient.tsx state management
// Replaces localStorage with shared_preferences

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_session.dart';
import '../services/ai_service.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ChatProvider extends ChangeNotifier {
  final AiService _aiService = AiService();

  List<ChatSession> _sessions = [];
  String? _activeSessionId;
  bool _isFetching = false;
  ChatSender? _typingPersona;

  List<ChatSession> get sessions => _sessions;
  String? get activeSessionId => _activeSessionId;
  bool get isFetching => _isFetching;
  ChatSender? get typingPersona => _typingPersona;

  ChatSession? get activeSession =>
      _sessions.firstWhere((s) => s.id == _activeSessionId,
          orElse: () => _sessions.isEmpty ? _createDefaultSession() : _sessions.first);

  ChatProvider() {
    _loadFromStorage();
  }

  ChatSession _createDefaultSession() {
    final id = '${DateTime.now().millisecondsSinceEpoch}${DateTime.now().microsecondsSinceEpoch}';
    return ChatSession(
      id: id,
      competition: null,
      messages: [
        const ChatMessage(
          sender: ChatSender.ambis,
          text: 'Halo! Ada info lomba seru dari luar ya? Coba ceritain di sini dong nama lomba, biaya, dan hadiahnya, biar kita berdebat kelayakanmu!',
        )
      ],
      createdAt: DateTime.now(),
    );
  }

  Future<void> _loadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('pasti_info_chat_history');

    if (stored != null) {
      try {
        final list = jsonDecode(stored) as List;
        _sessions = list.map((s) => ChatSession.fromJson(s as Map<String, dynamic>)).toList();
      } catch (_) {
        _sessions = [];
      }
    }

    if (_sessions.isEmpty) {
      final initial = _createDefaultSession();
      _sessions = [initial];
      await _saveToStorage();
    }

    _activeSessionId = _sessions.first.id;
    notifyListeners();
  }

  Future<void> _saveToStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonEncode(_sessions.map((s) => s.toJson()).toList());
    await prefs.setString('pasti_info_chat_history', json);
  }

  void _updateActiveSession(ChatSession Function(ChatSession) updater) {
    _sessions = _sessions.map((s) {
      if (s.id == _activeSessionId) return updater(s);
      return s;
    }).toList();
    _saveToStorage();
    notifyListeners();
  }

  /// Create new session with competition
  Future<void> createSessionWithCompetition(ChatCompetition competition) async {
    final id = '${DateTime.now().millisecondsSinceEpoch}${DateTime.now().microsecondsSinceEpoch}';
    final initialMsg = ChatMessage(
      sender: ChatSender.strategis,
      text: 'Halo! Kita lihat kamu tertarik sama <strong>${competition.title}</strong>. Yuk kita bedah kesiapanmu dari berbagai sudut pandang! 🎯',
    );

    final newSession = ChatSession(
      id: id,
      competition: competition,
      messages: [initialMsg],
      createdAt: DateTime.now(),
    );

    _sessions = [newSession, ..._sessions];
    _activeSessionId = id;
    await _saveToStorage();
    notifyListeners();

    // Trigger first AI response
    await _triggerFirstAiResponse(newSession, competition);
  }

  /// Create new general chat session
  void startNewGeneralChat() {
    final id = '${DateTime.now().millisecondsSinceEpoch}${DateTime.now().microsecondsSinceEpoch}';
    final newSession = ChatSession(
      id: id,
      competition: null,
      messages: [
        const ChatMessage(
          sender: ChatSender.ambis,
          text: 'Halo! Ada info lomba seru dari luar ya? Coba ceritain di sini dong nama lomba, biaya, dan hadiahnya, biar kita berdebat kelayakanmu!',
        )
      ],
      createdAt: DateTime.now(),
    );

    _sessions = [newSession, ..._sessions];
    _activeSessionId = id;
    _saveToStorage();
    notifyListeners();
  }

  /// Select a session by ID
  void selectSession(String id) {
    _activeSessionId = id;
    notifyListeners();
  }

  /// Delete a session
  void deleteSession(String id) {
    _sessions = _sessions.where((s) => s.id != id).toList();
    if (_sessions.isEmpty) {
      startNewGeneralChat();
      return;
    }
    if (_activeSessionId == id) {
      _activeSessionId = _sessions.first.id;
    }
    _saveToStorage();
    notifyListeners();
  }

  /// Reset current session
  void resetChat() {
    final current = activeSession;
    if (current == null) return;

    final initialMsg = current.competition != null
        ? ChatMessage(
            sender: ChatSender.strategis,
            text: 'Halo! Kita lihat kamu tertarik sama <strong>${current.competition!.title}</strong>. Yuk kita bedah kesiapanmu dari berbagai sudut pandang! 🎯',
          )
        : const ChatMessage(
            sender: ChatSender.ambis,
            text: 'Halo! Ada info lomba seru dari luar ya? Coba ceritain di sini dong nama lomba, biaya, dan hadiahnya, biar kita berdebat kelayakanmu!',
          );

    _updateActiveSession((s) => s.copyWith(
          messages: [initialMsg],
          isVotingDone: false,
        ));
    _isFetching = false;
    _typingPersona = null;
    notifyListeners();
  }

  /// Send user message and get AI response
  Future<void> sendMessage(String text) async {
    final current = activeSession;
    if (current == null || text.trim().isEmpty || _isFetching || current.isVotingDone) return;

    final userMsg = ChatMessage(sender: ChatSender.user, text: text.trim());
    final updatedMessages = [...current.messages, userMsg];

    _updateActiveSession((s) => s.copyWith(messages: updatedMessages));
    _isFetching = true;
    _typingPersona = ChatSender.realistis;
    notifyListeners();

    final result = await _aiService.sendDebateMessage(
      competition: current.competition,
      messages: updatedMessages,
    );

    if (result['success'] == true) {
      final parsed = _aiService.parseAiResponse(result['text'] as String);
      if (parsed.isNotEmpty) {
        await _queueMessages(parsed, current.id);
      } else {
        Fluttertoast.showToast(msg: 'Gagal memproses format jawaban AI.');
        _isFetching = false;
        _typingPersona = null;
        notifyListeners();
      }
    } else {
      final errMsg = result['error']?.toString() ?? 'Gagal menghubungi AI.';
      Fluttertoast.showToast(msg: errMsg.contains('429') ? 'Batas kuota Gemini terlampaui (429). Silakan coba lagi nanti.' : errMsg);
      _isFetching = false;
      _typingPersona = null;
      notifyListeners();
    }
  }

  /// Request vote from AI
  Future<void> requestVote() async {
    final current = activeSession;
    if (current == null || _isFetching || _typingPersona != null || current.isVotingDone || current.messages.length < 3) return;

    _isFetching = true;
    _typingPersona = ChatSender.realistis;
    notifyListeners();

    final result = await _aiService.sendDebateMessage(
      competition: current.competition,
      messages: current.messages,
      voteRequested: true,
    );

    if (result['success'] == true) {
      final parsed = _aiService.parseAiResponse(result['text'] as String);
      if (parsed.isNotEmpty) {
        _updateActiveSession((s) => s.copyWith(isVotingDone: true));
        await _queueMessages(parsed, current.id);
      } else {
        Fluttertoast.showToast(msg: 'Gagal memproses format voting AI.');
        _isFetching = false;
        _typingPersona = null;
        notifyListeners();
      }
    } else {
      final errMsg = result['error']?.toString() ?? 'Gagal menghubungi AI.';
      Fluttertoast.showToast(msg: errMsg.contains('429') ? 'Batas kuota Gemini terlampaui (429). Silakan coba lagi nanti.' : errMsg);
      _isFetching = false;
      _typingPersona = null;
      notifyListeners();
    }
  }

  Future<void> _triggerFirstAiResponse(ChatSession session, ChatCompetition comp) async {
    _isFetching = true;
    _typingPersona = ChatSender.realistis;
    notifyListeners();

    final result = await _aiService.sendDebateMessage(
      competition: comp,
      messages: session.messages,
    );

    if (result['success'] == true) {
      final parsed = _aiService.parseAiResponse(result['text'] as String);
      if (parsed.isNotEmpty) {
        await _queueMessages(parsed, session.id);
        return;
      } else {
        Fluttertoast.showToast(msg: 'Gagal memproses format diskusi awal.');
      }
    } else {
      final errMsg = result['error']?.toString() ?? 'Gagal memulai diskusi AI.';
      Fluttertoast.showToast(msg: errMsg.contains('429') ? 'Batas kuota Gemini terlampaui (429). Silakan coba lagi nanti.' : errMsg);
    }

    _isFetching = false;
    _typingPersona = null;
    notifyListeners();
  }

  /// Queue messages with typing animation delay (ported from queueMessages in ChatAiClient)
  Future<void> _queueMessages(List<ChatMessage> messages, String targetSessionId) async {
    for (int i = 0; i < messages.length; i++) {
      final msg = messages[i];
      _typingPersona = msg.sender;
      notifyListeners();

      await Future.delayed(const Duration(milliseconds: 1500));

      // Add message to session
      _sessions = _sessions.map((s) {
        if (s.id == targetSessionId) {
          final exists = s.messages.any((m) => m.sender == msg.sender && m.text == msg.text);
          if (exists) return s;
          return s.copyWith(messages: [...s.messages, msg]);
        }
        return s;
      }).toList();
      _saveToStorage();

      _typingPersona = null;
      notifyListeners();

      if (i < messages.length - 1) {
        await Future.delayed(const Duration(milliseconds: 850));
      }
    }

    _isFetching = false;
    _typingPersona = null;
    notifyListeners();
  }

  /// Get persona vote from active session
  String? getPersonaVote(ChatSender persona) {
    final current = activeSession;
    if (current == null) return null;

    final msg = current.messages.firstWhere(
      (m) => m.sender == persona && m.text.contains('VOTE:'),
      orElse: () => const ChatMessage(sender: ChatSender.user, text: ''),
    );

    if (msg.text.isEmpty) return null;
    if (msg.text.contains('VOTE: IKUT')) return 'IKUT';
    if (msg.text.contains('VOTE: TIDAK IKUT')) return 'TIDAK IKUT';
    return null;
  }
}

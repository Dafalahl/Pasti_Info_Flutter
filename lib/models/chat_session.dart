// lib/models/chat_session.dart
// Chat AI session models — ported from ChatAiClient.tsx

enum ChatSender { user, realistis, ambis, strategis, finalReportJson }

extension ChatSenderExtension on ChatSender {
  String get label {
    switch (this) {
      case ChatSender.user:
        return 'USER';
      case ChatSender.realistis:
        return 'REALISTIS';
      case ChatSender.ambis:
        return 'AMBIS';
      case ChatSender.strategis:
        return 'STRATEGIS';
      case ChatSender.finalReportJson:
        return 'FINAL_REPORT_JSON';
    }
  }

  static ChatSender fromString(String s) {
    switch (s.toUpperCase()) {
      case 'USER':
        return ChatSender.user;
      case 'REALISTIS':
      case 'KARIN':
        return ChatSender.realistis;
      case 'AMBIS':
      case 'TIARA':
        return ChatSender.ambis;
      case 'STRATEGIS':
      case 'RAKA':
        return ChatSender.strategis;
      case 'FINAL_REPORT_JSON':
        return ChatSender.finalReportJson;
      default:
        return ChatSender.user;
    }
  }
}

class ChatMessage {
  final ChatSender sender;
  final String text;

  const ChatMessage({
    required this.sender,
    required this.text,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      sender: ChatSenderExtension.fromString(json['sender']?.toString() ?? 'USER'),
      text: json['text']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'sender': sender.label,
        'text': text,
      };
}

class ChatCompetition {
  final dynamic id;
  final String title;
  final String? image;
  final String? format;
  final String? dateRange;
  final String? targetAudience;
  final double? registrationFee;
  final String? category;
  final String? description;
  final String? registrationLink;

  const ChatCompetition({
    required this.id,
    required this.title,
    this.image,
    this.format,
    this.dateRange,
    this.targetAudience,
    this.registrationFee,
    this.category,
    this.description,
    this.registrationLink,
  });

  factory ChatCompetition.fromJson(Map<String, dynamic> json) {
    return ChatCompetition(
      id: json['id'],
      title: json['title']?.toString() ?? '',
      image: json['image']?.toString(),
      format: json['format']?.toString(),
      dateRange: json['date_range']?.toString(),
      targetAudience: json['target_audience']?.toString(),
      registrationFee: (json['registration_fee'] as num?)?.toDouble(),
      category: json['category']?.toString(),
      description: json['description']?.toString(),
      registrationLink: json['registration_link']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'image': image,
        'format': format,
        'date_range': dateRange,
        'target_audience': targetAudience,
        'registration_fee': registrationFee,
        'category': category,
        'description': description,
        'registration_link': registrationLink,
      };
}

class ChatSession {
  final String id;
  final ChatCompetition? competition;
  final List<ChatMessage> messages;
  final bool isVotingDone;
  final DateTime createdAt;

  const ChatSession({
    required this.id,
    this.competition,
    required this.messages,
    this.isVotingDone = false,
    required this.createdAt,
  });

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    return ChatSession(
      id: json['id']?.toString() ?? '',
      competition: json['competition'] != null
          ? ChatCompetition.fromJson(json['competition'] as Map<String, dynamic>)
          : null,
      messages: (json['messages'] as List?)
              ?.map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
              .toList() ??
          [],
      isVotingDone: json['isVotingDone'] as bool? ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'competition': competition?.toJson(),
        'messages': messages.map((m) => m.toJson()).toList(),
        'isVotingDone': isVotingDone,
        'createdAt': createdAt.toIso8601String(),
      };

  ChatSession copyWith({
    String? id,
    ChatCompetition? competition,
    List<ChatMessage>? messages,
    bool? isVotingDone,
    DateTime? createdAt,
  }) {
    return ChatSession(
      id: id ?? this.id,
      competition: competition ?? this.competition,
      messages: messages ?? this.messages,
      isVotingDone: isVotingDone ?? this.isVotingDone,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Get emoji icon based on competition category
  String get historyIcon {
    if (competition == null) return '🤖';
    final cat = competition!.category?.toLowerCase() ?? '';
    if (cat.contains('desain') || cat.contains('poster') || cat.contains('seni') || cat.contains('art')) return '🎨';
    if (cat.contains('hackathon') || cat.contains('teknologi') || cat.contains('programming') || cat.contains('web') || cat.contains('coding')) return '💻';
    if (cat.contains('esai') || cat.contains('akademik') || cat.contains('ilmiah') || cat.contains('tulis') || cat.contains('paper')) return '📝';
    if (cat.contains('video') || cat.contains('film') || cat.contains('fotografi') || cat.contains('photo')) return '🎬';
    if (cat.contains('bisnis') || cat.contains('business') || cat.contains('plan') || cat.contains('marketing')) return '📊';
    return '🏆';
  }
}

/// AI Final Report structure (parsed from FINAL_REPORT_JSON message)
class AiFinalReport {
  final int score;
  final List<String> pros;
  final List<String> cons;
  final List<String> nextSteps;

  const AiFinalReport({
    required this.score,
    required this.pros,
    required this.cons,
    required this.nextSteps,
  });

  factory AiFinalReport.fromJson(Map<String, dynamic> json) {
    return AiFinalReport(
      score: (json['score'] as num?)?.toInt() ?? 0,
      pros: (json['pros'] as List?)?.map((e) => e.toString()).toList() ?? [],
      cons: (json['cons'] as List?)?.map((e) => e.toString()).toList() ?? [],
      nextSteps: (json['nextSteps'] as List?)?.map((e) => e.toString()).toList() ?? [],
    );
  }
}

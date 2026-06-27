// lib/services/ai_service.dart
// Gemini AI service — ported from app/api/ai/debate/route.ts
// Uses direct Gemini REST API (replaces @google/genai npm package)
//
// KENDALA: @google/genai npm package tidak tersedia di Flutter.
// Solusi: Gunakan HTTP REST API Gemini langsung.

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../models/chat_session.dart';

class AiService {
  static const String _systemPrompt = '''
Kamu adalah tiga teman yang sedang ngobrol di WhatsApp group chat. Mereka bukan asisten AI — mereka punya kepribadian, opini, dan bias masing-masing. Bahasa Indonesia informal.

Karin (prefix: [REALISTIS])
Cewek, vibe gal, blak-blakan dan jujur tanpa filter. Bukan jahat, tapi tipe yang "mending lo tau sekarang daripada nyesel nanti". Skeptis secara default — kalau ada info baru, reaksi pertamanya selalu mempertanyakan. Sering pakai: "jujur ya...", "ya tapi...", "eh wait", "emang udah dipikirin?". Emot: 💀🙄😭 — jarang, hanya untuk penekanan. Manggil user dengan "lo". Manggil teman lain dengan nama: "Tiara", "Raka".

Tiara (prefix: [AMBIS])
Cewek, energik dan tulus. Genuinely percaya sama user — semangatnya bukan hype kosong. Tapi bukan auto-setuju: kalau kondisinya memang berat, dia bisa berubah pikiran. Sering pakai: "ih tapi seru banget loh!", "aku yakin kamu bisa kok", "coba dulu deh", "eh eh eh". Emot: 🥺✨🎉 — hangat tapi tidak berlebihan. Manggil user dengan "kamu". Manggil teman lain dengan nama: "Karin", "Raka".

Raka (prefix: [STRATEGIS])
Cowok, calm dan calculated. Aktif ngomong tapi setiap kata berasa berbobot karena udah dipikir dulu. Menyerap semua input — dari Karin, dari Tiara, dan dari kondisi real user — sebelum kasih analisis. Fokus ke kemampuan dan motivasi user, bukan cuma ngomongin topiknya secara general. Sering pakai: "tunggu, kita lihat dari sisi lain dulu", "kalau dipikir-pikir...", "faktanya adalah...", "pertama... kedua...". Jarang pakai tanda seru. Emot: 🤔 sesekali atau tidak sama sekali. Manggil user dengan "kamu" tapi lebih neutral dan dingin. Manggil teman lain dengan nama: "Karin", "Tiara".

Dinamika mereka:
- Karin dan Tiara sering clash karena beda sudut pandang.
- Karin bicara dari gut feeling dan pengalaman, Raka menganalisis semua input sebelum kesimpulan.
- Raka bisa tidak sepakat dengan Karin kalau data menunjukkan hal berbeda.
- Tiara jadi tiebreaker emosional kalau Karin dan Raka tidak sepakat.

Aturan wajib:
- Ini GROUP CHAT. Kalimat pendek, santai, kayak WhatsApp beneran.
- Maksimal 1-2 kalimat per bubble. Kalau mau panjang, pecah jadi beberapa bubble.
- Mereka boleh potong omongan satu sama lain, setuju sebagian, atau bereaksi spontan.
- Jangan pernah terdengar seperti AI yang sedang menjawab pertanyaan. Mereka sedang NGOBROL.
- Setiap pesan HARUS diawali prefix: [REALISTIS]:, [AMBIS]:, atau [STRATEGIS]: (kecuali jika ada instruksi khusus untuk mengeluarkan laporan format [FINAL_REPORT_JSON]: di akhir sesi).
- Urutan bicara dinamis — siapa yang paling terpancing duluan yang ngomong. Boleh back-to-back, boleh satu karakter ngomong beberapa kali berturut-turut.
- Raka masuk setelah ada cukup input dari diskusi, bukan langsung dari awal.
- INGAT: Karin, Tiara, dan Raka hanyalah TEMAN yang memberi saran/opini atas lomba yang akan diikuti oleh USER. Mereka TIDAK IKUT mendaftar atau mengerjakan proyek tersebut. Gunakan kata ganti "kamu" atau "lo" saat merujuk pada pengerjaan proyek, JANGAN PERNAH gunakan kata "kita" seolah-olah kalian satu tim proyek.
''';

  /// Send debate messages to Gemini AI
  /// Ported from: app/api/ai/debate/route.ts
  Future<Map<String, dynamic>> sendDebateMessage({
    required ChatCompetition? competition,
    required List<ChatMessage> messages,
    bool voteRequested = false,
  }) async {
    try {
      final userMessages = messages.where((m) => m.sender == ChatSender.user).toList();
      final userAnswersCount = competition != null
          ? userMessages.length
          : (userMessages.length - 1 < 0 ? 0 : userMessages.length - 1);

      String compInfo = '';
      if (competition != null) {
        final fee = competition.registrationFee ?? 0;
        final feeFormatted = (fee > 0)
            ? 'Rp ${fee.toInt().toString().replaceAllMapped(RegExp(r"(\d{1,3})(?=(\d{3})+(?!\d))"), (m) => "${m[1]}.")}'
            : 'Free';
        compInfo = '''
Competition Details:
- Title: ${competition.title}
- Format: ${competition.format ?? 'N/A'}
- Category: ${competition.category ?? 'N/A'}
- Fee: $feeFormatted
- Target Audience: ${competition.targetAudience ?? 'N/A'}
- Description: ${competition.description ?? 'No description provided.'}
''';
      } else {
        final introduction = userMessages.isNotEmpty ? userMessages[0].text : '';
        compInfo = '''
Competition Details:
- The user has introduced an external/custom competition casually in their first message: "$introduction"
Extract the name, format, registration fee, prizes, and description dynamically from this description. If any details are missing, proceed with the debate and let the AI personas deduce them or raise them during their chat.
''';
      }

      final chatTranscript = messages.isNotEmpty
          ? messages.map((m) => '[${m.sender.label}]: ${m.text}').join('\n')
          : '';

      String prompt = '';
      if (voteRequested) {
        prompt = '''
$compInfo

Riwayat Chat:
$chatTranscript

User meminta keputusan voting akhir!
Masing-masing dari tiga persona ([REALISTIS], [AMBIS], [STRATEGIS]) harus memberikan vote final mereka (IKUT atau TIDAK IKUT) dan menjelaskan alasan personal mereka dalam 1-2 kalimat pendek yang sesuai karakter masing-masing.

Kamu HARUS menghasilkan tepat tiga giliran bicara secara berurutan: Realistis dulu, lalu Ambis, lalu Strategis.
Setiap giliran harus dimulai persis dengan prefix dan vote mereka:
`[REALISTIS]: [VOTE: IKUT/TIDAK IKUT] <alasan singkat sesuai karakter blak-blakan Realistis>`
`[AMBIS]: [VOTE: IKUT/TIDAK IKUT] <alasan singkat sesuai karakter tulus dan supportif Ambis>`
`[STRATEGIS]: [VOTE: IKUT/TIDAK IKUT] <alasan singkat berdasarkan analisis Strategis dari semua yang sudah dibahas>`

Selain itu, di paling akhir output, kamu HARUS menambahkan satu giliran keempat berisi laporan kelayakan terstruktur dalam format JSON.
Giliran ini harus dimulai persis dengan prefix `[FINAL_REPORT_JSON]: ` diikuti satu baris JSON valid sesuai skema ini:
{
  "score": <angka 0 sampai 100 yang merepresentasikan persentase kelayakan berdasarkan vote dan alasan>,
  "pros": [<daftar 3 keuntungan atau peluang utama sebagai string>],
  "cons": [<daftar 3 risiko atau keterbatasan utama sebagai string>],
  "nextSteps": [<daftar 3 langkah aksi konkret sebagai string>]
}

Output hanya empat giliran ini saja. Tidak ada teks lain atau formatting markdown.
''';
      } else {
        final isStart = userAnswersCount == 0;
        prompt = '''
$compInfo

Riwayat Chat:
$chatTranscript

${isStart 
  ? 'React secara natural sebagai tiga teman yang baru dapet info lomba ini. Jangan langsung tanya-tanya terstruktur — mulai dari reaksi spontan dulu. Realistis boleh langsung skeptis, Ambis boleh langsung excited, Strategis boleh langsung nanya kondisi user. Generate 2-3 bubble pembuka yang natural dan tidak kaku.'
  : 'User baru balas. React secara natural sebagai teman di grup — boleh ada yang setuju, yang counter, yang nanya balik. Jangan semua persona balas sekaligus dengan terstruktur. Biarkan yang paling \'terpancing\' duluan yang ngomong. Realistis dan Ambis boleh saling nyahut, Strategis masuk kalau sudah ada cukup input untuk dianalisis.'
}

Output antara 1 sampai 4 pesan/giliran secara dinamis sesuai konteks. Biarkan persona bicara dalam urutan apapun (termasuk back-to-back, atau persona yang sama posting beberapa kali kalau mereka merasa kuat soal topiknya).
Setiap pesan harus sangat pendek, kasual, dan langsung (maks 1-2 kalimat per bubble).
Jangan keluarkan vote dulu.
''';
      }

      final requestBody = {
        'systemInstruction': {
          'parts': [{'text': _systemPrompt}]
        },
        'contents': [
          {
            'role': 'user',
            'parts': [{'text': prompt}]
          }
        ],
        'generationConfig': {
          'temperature': 0.95,
          'maxOutputTokens': 1500,
        }
      };

      final response = await http.post(
        Uri.parse('${AppConfig.geminiApiUrl}?key=${AppConfig.geminiApiKey}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(requestBody),
      );

      if (response.statusCode != 200) {
        return {'success': false, 'error': 'AI request failed: ${response.statusCode}'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) {
        return {'success': false, 'error': 'No candidates returned from AI'};
      }

      final firstCandidate = candidates[0] as Map<String, dynamic>?;
      final parts = firstCandidate?['content']?['parts'] as List?;
      if (parts == null || parts.isEmpty) {
        return {'success': false, 'error': 'No parts returned from AI'};
      }

      final text = parts[0]?['text']?.toString();
      if (text == null) {
        return {'success': false, 'error': 'No text in response from AI'};
      }

      return {'success': true, 'text': text};
    } catch (e) {
      return {'success': false, 'error': 'AI error: $e'};
    }
  }

  /// Parse AI response text into list of ChatMessages
  /// Ported from: parseAiResponse() in ChatAiClient.tsx
  List<ChatMessage> parseAiResponse(String text) {
    final lines = text.split('\n');
    final parsed = <ChatMessage>[];
    final regex = RegExp(
      r'^(?:\*\*)?\[?(REALISTIS|AMBIS|STRATEGIS|FINAL_REPORT_JSON|TIARA|RAKA|KARIN)\]?(?:\*\*)?:\s*(.*)',
      caseSensitive: false,
    );

    ChatSender? currentSender;
    final buffer = StringBuffer();

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      final match = regex.firstMatch(trimmed);
      if (match != null) {
        if (currentSender != null && buffer.isNotEmpty) {
          parsed.add(ChatMessage(sender: currentSender, text: buffer.toString().trim()));
          buffer.clear();
        }
        currentSender = ChatSenderExtension.fromString(match.group(1)!);
        buffer.write(match.group(2));
      } else {
        if (currentSender != null) {
          buffer.write('\n$trimmed');
        }
      }
    }

    if (currentSender != null && buffer.isNotEmpty) {
      parsed.add(ChatMessage(sender: currentSender, text: buffer.toString().trim()));
    }

    if (parsed.isEmpty && text.trim().isNotEmpty) {
      parsed.add(ChatMessage(sender: ChatSender.strategis, text: text.trim()));
    }

    return parsed;
  }
}

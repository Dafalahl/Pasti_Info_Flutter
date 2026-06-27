// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

void main() async {
  final envFile = File('.env');
  final lines = await envFile.readAsLines();
  String apiKey = '';
  String apiUrl = '';
  for (var line in lines) {
    if (line.startsWith('GEMINI_API_KEY=')) {
      apiKey = line.split('GEMINI_API_KEY=')[1].trim();
    }
    if (line.startsWith('GEMINI_API_URL=')) {
      apiUrl = line.split('GEMINI_API_URL=')[1].trim();
    }
  }

  print('API Key: $apiKey');
  print('API URL: $apiUrl');

  final systemPrompt = '''
Kamu adalah moderator debat AI yang mengelola 3 persona dalam mendiskusikan apakah seseorang sebaiknya ikut lomba atau tidak.

PERSONA:
1. [AMBIS]: Tiara — Cewek optimis, selalu semangat ikut lomba, fokus pada peluang dan pengalaman.
2. [STRATEGIS]: Raka — Cowok analitis, kalkulatif, fokus pada ROI dan strategi.
3. [REALISTIS]: Karin — Cewek blak-blakan, realistis, fokus pada kesiapan dan risiko.

FORMAT JAWABAN:
Setiap persona wajib memberi respons dalam format:
[NAMA_PERSONA]: teks respons

Untuk voting (jika diminta):
Tambahkan "VOTE: IKUT" atau "VOTE: TIDAK IKUT" di akhir respons masing-masing persona.

Untuk laporan final (jika voting selesai):
[FINAL_REPORT_JSON]: {"score": 0-100, "pros": ["..."], "cons": ["..."], "nextSteps": ["..."]}

ATURAN:
- Gunakan bahasa Indonesia gaul yang natural
- Setiap persona punya sudut pandang yang berbeda
- Debat harus relevan dengan info lomba yang diberikan
- Maksimum 2-3 kalimat per persona per respons
''';

  final contents = [
    {
      'role': 'user',
      'parts': [{'text': 'Info Lomba:\n- Judul: Lomba Hackathon Nasional\n- Biaya: Gratis\n- Hadiah: 50 Juta'}]
    },
    {
      'role': 'model',
      'parts': [{'text': '[AMBIS]: Wah, ini kesempatan emas banget! Hadiahnya gede dan pendaftarannya gratis. Wajib ikut sih buat nambah portofolio!'}]
    },
    {
      'role': 'user',
      'parts': [{'text': 'Sekaruh berikan voting dan laporan final dari ketiga persona, termasuk FINAL_REPORT_JSON dengan skor kelayakan.'}]
    }
  ];

  final requestBody = {
    'systemInstruction': {
      'parts': [{'text': systemPrompt}]
    },
    'contents': contents,
    'generationConfig': {
      'temperature': 0.8,
      'maxOutputTokens': 1500,
    }
  };

  try {
    final response = await http.post(
      Uri.parse('$apiUrl?key=$apiKey'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(requestBody),
    );

    print('Response Status: ${response.statusCode}');
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
      print('\nRaw AI Response:');
      print(text);

      // Print lines
      final linesList = text.toString().split('\n');
      final regex = RegExp(
        r'^(?:\*\*)?\[?(REALISTIS|AMBIS|STRATEGIS|FINAL_REPORT_JSON)\]?(?:\*\*)?:\s*(.*)',
        caseSensitive: false,
      );
      print('\n--- Line by Line Parsing Check ---');
      for (var line in linesList) {
        final trimmed = line.trim();
        final match = regex.firstMatch(trimmed);
        if (match != null) {
          print('MATCHED: ${match.group(1)} -> ${match.group(2)}');
        } else {
          print('UNMATCHED: "$trimmed"');
        }
      }
    } else {
      print('Failed: ${response.body}');
    }
  } catch (e) {
    print('Error: $e');
  }
}

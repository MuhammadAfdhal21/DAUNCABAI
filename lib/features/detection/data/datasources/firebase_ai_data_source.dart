import 'package:firebase_ai/firebase_ai.dart';

import '../../domain/entities/detection_result.dart';

class FirebaseAiDataSource {
  FirebaseAiDataSource({GenerativeModel? model})
    : _model = model ?? _createModel();

  final GenerativeModel _model;

  static GenerativeModel _createModel() =>
      FirebaseAI.googleAI().generativeModel(
        model: 'gemini-3.5-flash-lite',
        generationConfig: GenerationConfig(
          maxOutputTokens: 2048,
          temperature: 0.4,
        ),
      );

  Future<String> generate(DetectionResult prediction) async {
    final knowledge = prediction.knowledge;
    final severity = prediction.severityLabel ?? 'Sehat';
    final prompt =
        '''
Anda adalah asisten informasi pertanian yang membantu petani memahami hasil
klasifikasi daun cabai. Gunakan data yang diberikan sebagai sumber utama.

HASIL KLASIFIKASI
Penyakit: ${knowledge.condition} (${prediction.diseaseLabel})
Confidence penyakit: ${prediction.diseaseConfidence.toStringAsFixed(2)}%
Keparahan dominan Random Forest: $severity
Probabilitas kelas dominan: ${prediction.severityConfidence?.toStringAsFixed(2) ?? '100.00'}%

KNOWLEDGE BASE
Penyebab: ${knowledge.cause}
Gejala: ${knowledge.symptoms}
Penanganan: ${knowledge.treatment}
Pencegahan: ${knowledge.prevention}
Batasan informasi: ${knowledge.limitation}
Sumber: ${knowledge.source} (${knowledge.sourceUrl})

INSTRUKSI
- Jangan mengklasifikasi ulang penyakit atau keparahan.
- Jangan menyatakan hasil sebagai diagnosis pasti.
- Jangan mengarang dosis pestisida, pupuk, atau tindakan di luar Knowledge Base.
- Sesuaikan urgensi saran dengan keparahan dominan.
- Jelaskan pemantauan tanaman dalam bahasa Indonesia yang mudah dipahami.
- Cantumkan sumber dan tegaskan bahwa hasil foto bukan diagnosis laboratorium.

FORMAT
A. Hasil klasifikasi
B. Penjelasan kondisi dan keparahan
C. Kemungkinan penyebab dan gejala
D. Rekomendasi penanganan dan pencegahan
E. Pemantauan dan batasan
F. Sumber referensi
''';

    final response = await _model
        .generateContent([Content.text(prompt)])
        .timeout(const Duration(seconds: 45));
    final text = response.text?.trim() ?? '';
    if (text.isEmpty) {
      throw const FormatException('Firebase AI Logic returned empty text.');
    }
    return text;
  }
}

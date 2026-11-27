import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/disease_knowledge.dart';

class GeminiService {
  GeminiService({
    required this.apiKey,
    this.model = 'gemini-3.5-flash-lite',
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _http;

  static const int _maxRetries = 3;
  static const Duration _requestTimeout = Duration(seconds: 60);

  // Membuat jeda retry secara bertahap.
  // Jika server mengirim Retry-After, nilai tersebut diprioritaskan.
  Duration _retryDelay(int attempt, [String? retryAfter]) {
    final value = retryAfter?.trim();

    if (value != null && value.isNotEmpty) {
      final seconds = int.tryParse(value);

      if (seconds != null) {
        return Duration(seconds: seconds.clamp(1, 30).toInt());
      }

      try {
        final retryDate = HttpDate.parse(value);
        final milliseconds = retryDate
            .difference(DateTime.now())
            .inMilliseconds;

        if (milliseconds > 0) {
          return Duration(
            milliseconds: milliseconds.clamp(1000, 30000).toInt(),
          );
        }
      } catch (_) {
        // Gunakan exponential backoff jika Retry-After tidak valid.
      }
    }

    final exponentialMilliseconds = 1000 * (1 << attempt);
    final jitterMilliseconds = Random().nextInt(350);

    return Duration(milliseconds: exponentialMilliseconds + jitterMilliseconds);
  }

  // Status yang memungkinkan permintaan dicoba kembali.
  bool _isRetryableStatus(int statusCode) {
    return statusCode == 408 ||
        statusCode == 429 ||
        (statusCode >= 500 && statusCode <= 599);
  }

  // Mengirim permintaan Gemini dengan maksimal 3 kali percobaan ulang.
  Future<http.Response> _postWithRetry({
    required Uri uri,
    required String body,
  }) async {
    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        final response = await _http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(_requestTimeout);

        if (!_isRetryableStatus(response.statusCode) ||
            attempt == _maxRetries) {
          return response;
        }

        final delay = _retryDelay(attempt, response.headers['retry-after']);

        // Retry otomatis untuk gangguan sementara dari layanan Gemini.
        await Future.delayed(delay);
      } on TimeoutException {
        if (attempt == _maxRetries) {
          throw GeminiApiException(
            'Permintaan Gemini melewati batas waktu setelah '
            'beberapa percobaan.',
          );
        }

        await Future.delayed(_retryDelay(attempt));
      } on SocketException {
        if (attempt == _maxRetries) {
          throw GeminiApiException(
            'Koneksi internet ke layanan Gemini gagal '
            'setelah beberapa percobaan.',
          );
        }

        await Future.delayed(_retryDelay(attempt));
      } on http.ClientException {
        if (attempt == _maxRetries) {
          throw GeminiApiException(
            'Terjadi gangguan koneksi saat menghubungi Gemini.',
          );
        }

        await Future.delayed(_retryDelay(attempt));
      }
    }

    throw GeminiApiException('Permintaan Gemini tidak dapat diselesaikan.');
  }

  // Mengubah respons JSON menjadi Map.
  Map<String, dynamic> _decodeResponse(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);

      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Respons bukan JSON yang valid.
    }

    return {};
  }

  // Mengambil pesan error dari respons Gemini.
  String _getErrorMessage(Map<String, dynamic> body) {
    final error = body['error'];

    if (error is Map) {
      final message = error['message']?.toString();

      if (message != null && message.isNotEmpty) {
        return message;
      }
    }

    return 'Gemini mengembalikan respons yang tidak valid.';
  }

  // Memeriksa status HTTP dan mengambil teks jawaban.
  String _extractAnswer(http.Response response) {
    final body = _decodeResponse(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GeminiApiException(
        'HTTP ${response.statusCode}: ${_getErrorMessage(body)}',
      );
    }

    final candidates = body['candidates'];

    if (candidates is! List || candidates.isEmpty) {
      throw GeminiApiException('Gemini tidak menghasilkan kandidat jawaban.');
    }

    final firstCandidate = candidates.first;

    if (firstCandidate is! Map) {
      throw GeminiApiException('Format jawaban Gemini tidak valid.');
    }

    final content = firstCandidate['content'];

    if (content is! Map) {
      throw GeminiApiException('Isi jawaban Gemini tidak ditemukan.');
    }

    final parts = content['parts'];

    if (parts is! List) {
      throw GeminiApiException('Bagian teks jawaban Gemini tidak ditemukan.');
    }

    final answerParts = <String>[];

    for (final part in parts) {
      if (part is Map) {
        final text = part['text'];

        if (text is String && text.trim().isNotEmpty) {
          answerParts.add(text.trim());
        }
      }
    }

    final answer = answerParts.join('\n').trim();

    if (answer.isEmpty) {
      throw GeminiApiException('Gemini mengembalikan jawaban kosong.');
    }

    return answer;
  }

  Future<String> generateRecommendation({
    required String predictedLabel,
    required double diseaseConfidence,
    required String predictedSeverity,
    required DiseaseKnowledge knowledge,
    double? severityScore,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw GeminiApiException(
        'GEMINI_API_KEY belum diatur. '
        'Jalankan aplikasi dengan --dart-define.',
      );
    }

    final severityInformation = predictedLabel == 'Healthy_Leaf'
        ? 'Tidak berlaku karena model mengklasifikasikan daun sebagai Healthy Leaf.'
        : predictedSeverity +
              (severityScore != null
                  ? ' (skor model: ${severityScore.toStringAsFixed(2)}%)'
                  : '');

    final prompt =
        '''
Anda adalah asisten informasi pertanian
yang membantu petani memahami kondisi tanaman cabai.

HASIL CNN:
Nama penyakit: ${knowledge.condition}
Label penyakit: $predictedLabel
Skor keluaran CNN: ${diseaseConfidence.toStringAsFixed(2)}%

HASIL RANDOM FOREST:
Tingkat keparahan: $severityInformation

KNOWLEDGE BASE:
Penyebab:
${knowledge.cause}

Gejala:
${knowledge.symptoms}

Penanganan:
${knowledge.treatment}

Pencegahan:
${knowledge.prevention}

Batasan informasi:
${knowledge.limitation}

Sumber:
${knowledge.source}

URL:
${knowledge.sourceUrl}

INSTRUKSI:
1. Gunakan hasil CNN sebagai informasi penyakit.
2. Gunakan hasil Random Forest sebagai tingkat keparahan.
3. Jangan melakukan klasifikasi ulang.
4. Jelaskan hubungan kondisi penyakit dengan tingkat keparahan.
5. Sesuaikan urgensi penanganan dengan tingkat keparahan.
6. Gunakan Knowledge Base sebagai sumber utama.
7. Jangan membuat diagnosis pasti.
8. Jangan mengarang dosis pestisida atau pupuk.
9. Jangan memberikan pengobatan yang tidak didukung Knowledge Base.
10. Jika informasi penanganan khusus tingkat keparahan belum tersedia,
    nyatakan keterbatasan tersebut.
11. Cantumkan sumber referensi dan URL.
12. Gunakan bahasa Indonesia yang mudah dipahami petani.

FORMAT JAWABAN:
A. Hasil Klasifikasi
B. Penjelasan Kondisi dan Tingkat Keparahan
C. Kemungkinan Penyebab
D. Gejala
E. Rekomendasi Penanganan
F. Pencegahan
G. Pemantauan Tanaman
H. Sumber Referensi
I. Catatan

Buat jawaban yang jelas, informatif, dan tidak berulang.
''';

    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
      {'key': apiKey},
    );

    final response = await _postWithRetry(
      uri: uri,
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {'maxOutputTokens': 2048, 'temperature': 0.4},
      }),
    );

    return _extractAnswer(response);
  }

  Future<String> chat({
    required String question,
    required String contextText,
    required List<Map<String, String>> conversation,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw GeminiApiException(
        'GEMINI_API_KEY belum diatur. '
        'Jalankan aplikasi dengan --dart-define.',
      );
    }

    if (question.trim().isEmpty) {
      throw GeminiApiException('Pertanyaan tidak boleh kosong.');
    }

    final systemContext =
        'Anda adalah asisten informasi budidaya cabai ChiliCare. '
        'Jawab dalam bahasa Indonesia yang mudah dipahami. '
        'Utamakan konteks hasil deteksi dan Knowledge Base berikut. '
        'Jangan mengubah hasil klasifikasi, jangan mengarang dosis '
        'pestisida/pupuk, dan jelaskan keterbatasan sumber.\n'
        'KONTEKS:\n$contextText';

    final contents = <Map<String, dynamic>>[
      ...conversation.map((message) {
        return {
          'role': message['role'] == 'assistant' ? 'model' : 'user',
          'parts': [
            {'text': message['text'] ?? ''},
          ],
        };
      }),
    ];

    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
      {'key': apiKey},
    );

    final response = await _postWithRetry(
      uri: uri,
      body: jsonEncode({
        'systemInstruction': {
          'parts': [
            {'text': systemContext},
          ],
        },
        'contents': contents,
        'generationConfig': {'maxOutputTokens': 1200, 'temperature': 0.4},
      }),
    );

    return _extractAnswer(response);
  }

  void close() {
    _http.close();
  }
}

class GeminiApiException implements Exception {
  GeminiApiException(this.message);

  final String message;

  @override
  String toString() {
    return 'GeminiApiException: $message';
  }
}

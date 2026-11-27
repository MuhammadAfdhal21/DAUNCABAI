
import 'dart:async';
import 'dart:math';

import 'package:firebase_ai/firebase_ai.dart';

import '../models/disease_knowledge.dart';

class GeminiService {
  GeminiService({
    this.model = 'gemini-3.5-flash-lite',
  });

  final String model;

  static const int _maxRetries = 3;
  static const Duration _requestTimeout = Duration(seconds: 60);

  final Random _random = Random();

  // Membuat model Gemini melalui Firebase AI Logic.
  GenerativeModel _createModel({
    required int maxOutputTokens,
    required double temperature,
    Content? systemInstruction,
  }) {
    return FirebaseAI.googleAI().generativeModel(
      model: model,
      generationConfig: GenerationConfig(
        maxOutputTokens: maxOutputTokens,
        temperature: temperature,
      ),
      systemInstruction: systemInstruction,
    );
  }

  // Memeriksa apakah error memungkinkan permintaan dicoba kembali.
  bool _isRetryableError(Object error) {
    final message = _rawError(error).toLowerCase();

    return message.contains('408') ||
        message.contains('429') ||
        message.contains('500') ||
        message.contains('502') ||
        message.contains('503') ||
        message.contains('504') ||
        message.contains('timeout') ||
        message.contains('timed out') ||
        message.contains('socket') ||
        message.contains('network') ||
        message.contains('unavailable');
  }

  // Mengambil pesan asli dari error Firebase AI Logic.
  String _rawError(Object error) {
    if (error is FirebaseAIException) {
      return error.message;
    }

    return error.toString();
  }

  // Mengubah error menjadi pesan yang mudah dipahami.
  String _friendlyError(Object error) {
    final message = _rawError(error);
    final lowerMessage = message.toLowerCase();

    if (lowerMessage.contains('app check') ||
        lowerMessage.contains('appcheck') ||
        lowerMessage.contains('attestation')) {
      return 'Permintaan Gemini ditolak oleh Firebase App Check. '
          'Periksa konfigurasi App Check dan token debug perangkat.';
    }

    if (lowerMessage.contains('quota') ||
        lowerMessage.contains('429')) {
      return 'Kuota penggunaan Gemini telah tercapai. '
          'Silakan coba kembali nanti.';
    }

    if (lowerMessage.contains('service api not enabled') ||
        lowerMessage.contains('api not enabled')) {
      return 'Firebase AI Logic belum diaktifkan pada proyek ChiliCare.';
    }

    if (lowerMessage.contains('permission denied') ||
        lowerMessage.contains('403')) {
      return 'Akses Firebase AI Logic ditolak. '
          'Periksa App Check dan konfigurasi Firebase.';
    }

    if (lowerMessage.contains('network') ||
        lowerMessage.contains('socket') ||
        lowerMessage.contains('timeout')) {
      return 'Koneksi ke Firebase AI Logic terganggu. '
          'Periksa jaringan internet.';
    }

    return message.isEmpty
        ? 'Firebase AI Logic gagal menghasilkan jawaban.'
        : 'Firebase AI Logic: $message';
  }

  // Jeda retry secara bertahap dengan jitter.
  Duration _retryDelay(int attempt) {
    final milliseconds = 1000 * (1 << attempt);

    return Duration(
      milliseconds: milliseconds + _random.nextInt(350),
    );
  }

  // Mengirim permintaan dan mengambil teks jawaban.
  Future<String> _generateText(
    Future<GenerateContentResponse> Function() request,
  ) async {
    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      late GenerateContentResponse response;

      try {
        response = await request().timeout(_requestTimeout);
      } on TimeoutException {
        if (attempt == _maxRetries) {
          throw GeminiApiException(
            'Permintaan Gemini melewati batas waktu '
            'setelah beberapa percobaan.',
          );
        }
        
        await Future.delayed(_retryDelay(attempt));
        continue;

      } catch (e) {
        if (!_isRetryableError(e) || attempt == _maxRetries) {
          throw GeminiApiException(_friendlyError(e));
        }

        await Future.delayed(_retryDelay(attempt));
        continue;
      }

      final answer = response.text?.trim() ?? '';

      if (answer.isEmpty) {
        throw GeminiApiException(
          'Gemini tidak menghasilkan jawaban teks.',
        );
      }

      return answer;
    }

    throw GeminiApiException(
      'Permintaan Gemini tidak dapat diselesaikan.',
    );
  }

  // Menghasilkan rekomendasi penanganan penyakit cabai.
  Future<String> generateRecommendation({
    required String predictedLabel,
    required double diseaseConfidence,
    required String predictedSeverity,
    required DiseaseKnowledge knowledge,
    double? severityScore,
  }) async {
    final severityInformation =
        predictedLabel == 'Healthy_Leaf'
            ? 'Tidak berlaku karena model mengklasifikasikan '
                'daun sebagai Healthy Leaf.'
            : predictedSeverity +
                (severityScore != null
                    ? ' (skor model: '
                        '${severityScore.toStringAsFixed(2)}%)'
                    : '');

    final prompt = '''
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

    final modelClient = _createModel(
      maxOutputTokens: 2048,
      temperature: 0.4,
    );

    return _generateText(
      () => modelClient.generateContent([
        Content.text(prompt),
      ]),
    );
  }

  // Chat asisten informasi budidaya cabai.
  Future<String> chat({
    required String question,
    required String contextText,
    required List<Map<String, String>> conversation,
  }) async {
    if (question.trim().isEmpty) {
      throw GeminiApiException(
        'Pertanyaan tidak boleh kosong.',
      );
    }

    final systemContext =
        'Anda adalah asisten informasi budidaya cabai ChiliCare. '
        'Jawab dalam bahasa Indonesia yang mudah dipahami. '
        'Utamakan konteks hasil deteksi dan Knowledge Base berikut. '
        'Jangan mengubah hasil klasifikasi, jangan mengarang dosis '
        'pestisida/pupuk, dan jelaskan keterbatasan sumber.\n'
        'KONTEKS:\n$contextText';

    // Mengubah percakapan aplikasi menjadi format Firebase AI Logic.
    final history = <Content>[];

    for (final message in conversation) {
      final text = message['text']?.trim() ?? '';

      if (text.isEmpty) continue;

      final role = message['role'];

      if (role == 'assistant' || role == 'model') {
        history.add(
          Content.model([
            TextPart(text),
          ]),
        );
      } else {
        history.add(Content.text(text));
      }
    }

    final modelClient = _createModel(
      maxOutputTokens: 1200,
      temperature: 0.4,
      systemInstruction: Content.text(systemContext),
    );

    final chatSession = modelClient.startChat(
      history: history,
    );

    return _generateText(
      () => chatSession.sendMessage(
        Content.text(question.trim()),
      ),
    );
  }

  // Firebase AI Logic mengelola koneksi SDK.
  // Method ini dipertahankan agar pemanggil lama tidak rusak.
  void close() {}
}

class GeminiApiException implements Exception {
  GeminiApiException(this.message);

  final String message;

  @override
  String toString() {
    return 'GeminiApiException: $message';
  }
}

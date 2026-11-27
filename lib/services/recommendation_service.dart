import 'package:flutter/foundation.dart';

import '../models/disease_knowledge.dart';
import 'gemini_service.dart';
import 'knowledge_base_service.dart';

class RecommendationResult {
  const RecommendationResult({
    required this.knowledge,
    required this.text,
    required this.fromGemini,
    this.warning,
  });

  final DiseaseKnowledge knowledge;
  final String text;
  final bool fromGemini;
  final String? warning;
}

class RecommendationService {
  RecommendationService({required this.knowledgeBase, required this.gemini});

  final KnowledgeBaseService knowledgeBase;
  final GeminiService gemini;

  Future<RecommendationResult> getRecommendation({
    required String predictedLabel,
    required double diseaseConfidence,
    required String predictedSeverity,
    double? severityScore,
  }) async {
    final kb = knowledgeBase.getByLabel(predictedLabel);

    try {
      final answer = await gemini.generateRecommendation(
        predictedLabel: predictedLabel,
        diseaseConfidence: diseaseConfidence,
        predictedSeverity: predictedSeverity,
        severityScore: severityScore,
        knowledge: kb,
      );

      return RecommendationResult(
        knowledge: kb,
        text: answer,
        fromGemini: true,
      );
    } catch (e, stackTrace) {
      // Error hanya dicatat untuk debugging.
      // Pesan teknis tidak dimasukkan ke rekomendasi pengguna.
      debugPrint('Gemini gagal memberikan rekomendasi: $e');
      debugPrintStack(stackTrace: stackTrace);

      final severityText = predictedLabel == 'Healthy_Leaf'
          ? 'Tidak dilakukan untuk kelas Healthy_Leaf.'
          : predictedSeverity;

      final fallback =
          '''
Panduan Penanganan dari Knowledge Base ChiliCare

Kondisi: ${kb.condition}

Penyebab: ${kb.cause}

Gejala: ${kb.symptoms}

Penanganan: ${kb.treatment}

Pencegahan: ${kb.prevention}

Batasan informasi: ${kb.limitation}

Tingkat keparahan: $severityText

Sumber: ${kb.source}

URL: ${kb.sourceUrl}

Ikuti panduan budidaya dan ketentuan pertanian setempat.
''';

      return RecommendationResult(
        knowledge: kb,
        text: fallback,
        fromGemini: false,
        warning: 'Panduan penanganan menggunakan Knowledge Base lokal.',
      );
    }
  }
}

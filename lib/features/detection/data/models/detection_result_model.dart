import '../../../../services/chili_classifier.dart';

import '../../domain/entities/detection_result.dart';
import '../../domain/entities/disease_knowledge_entity.dart';

class DetectionResultModel {
  const DetectionResultModel({required this.apiResult});

  final ChiliApiResult apiResult;

  factory DetectionResultModel.fromApiResult(ChiliApiResult apiResult) {
    return DetectionResultModel(apiResult: apiResult);
  }

  DetectionResult toEntity() {
    final knowledge = DiseaseKnowledgeEntity(
      label: apiResult.diseaseLabel,
      condition: apiResult.condition,
      cause: apiResult.cause,
      symptoms: apiResult.symptoms,
      treatment: apiResult.treatment,
      prevention: apiResult.prevention,
      limitation: apiResult.limitation,
      source: apiResult.source,
      sourceUrl: apiResult.sourceUrl,
    );

    return DetectionResult(
      diseaseLabel: apiResult.diseaseLabel,
      diseaseConfidence: apiResult.diseaseConfidence,
      severityLabel: apiResult.severityLabel,
      severityConfidence: _severityConfidence(),
      severityProbabilities: _severityProbabilities(),
      knowledge: knowledge,
      recommendationText: apiResult.geminiRecommendation,
      recommendationFromGemini: apiResult.explanationSource
          .toLowerCase()
          .contains('gemini'),
      explanationSource: apiResult.explanationSource,
      status: apiResult.status,
      message: apiResult.message,
    );
  }

  Map<String, double> _severityProbabilities() {
    final probabilities = <String, double>{};

    for (final entry in apiResult.severityProbabilities.entries) {
      final score = entry.value;

      if (score is! num || !score.isFinite || score < 0 || score > 100) {
        throw const FormatException(
          'Probabilitas severity dari server tidak valid.',
        );
      }

      probabilities[entry.key] = score <= 1
          ? score.toDouble() * 100
          : score.toDouble();
    }

    return probabilities;
  }

  double? _severityConfidence() {
    final label = apiResult.severityLabel;

    if (label == null) return null;

    final score = apiResult.severityProbabilities[label];

    if (score is! num || !score.isFinite) {
      return null;
    }

    return score <= 1 ? score.toDouble() * 100 : score.toDouble();
  }
}

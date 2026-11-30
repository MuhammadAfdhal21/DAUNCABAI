
import '../../../../models/disease_knowledge.dart';
import '../../../../services/chili_classifier.dart';
import '../../../../services/knowledge_base_service.dart';
import '../../../../services/recommendation_service.dart';

class RecommendationDataSource {
  final KnowledgeBaseService knowledgeBase;
  final RecommendationService recommendationService;

  Future<void>? _initialization;

  RecommendationDataSource({
    required this.knowledgeBase,
    required this.recommendationService,
  });

  Future<void> initialize() async {
    if (knowledgeBase.all.isNotEmpty) return;

    final existingInitialization = _initialization;

    if (existingInitialization != null) {
      return existingInitialization;
    }

    final initialization = knowledgeBase.load();
    _initialization = initialization;

    try {
      await initialization;

      if (knowledgeBase.all.isEmpty) {
        throw StateError('Knowledge Base tidak memiliki data.');
      }
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<RecommendationResult> getRecommendation({
    required ChiliPrediction prediction,
  }) async {
    await initialize();

    final severity = prediction.severityLabel ??
        'Tidak berlaku (daun terdeteksi sehat)';

    return recommendationService.getRecommendation(
      predictedLabel: prediction.diseaseLabel,
      diseaseConfidence: prediction.diseaseConfidence,
      predictedSeverity: severity,
      severityScore: prediction.severityConfidence,
    );
  }

  DiseaseKnowledge getKnowledge(String label) {
    return knowledgeBase.getByLabel(label);
  }
}

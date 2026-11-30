import '../entities/detection_result.dart';
import '../repositories/explanation_repository.dart';

class GenerateExplanation {
  const GenerateExplanation(this._repository);

  final ExplanationRepository _repository;

  Future<DetectionResult> call(DetectionResult prediction) async {
    try {
      final explanation = (await _repository.generate(prediction)).trim();
      if (explanation.isEmpty) {
        throw const FormatException('Firebase AI Logic returned empty text.');
      }

      return prediction.copyWith(
        recommendationText: explanation,
        recommendationFromGemini: true,
        explanationSource: 'Firebase AI Logic (Gemini)',
        clearWarning: true,
      );
    } catch (_) {
      return prediction.copyWith(
        recommendationFromGemini: false,
        explanationSource: prediction.explanationSource.isNotEmpty
            ? prediction.explanationSource
            : 'Knowledge Base',
        warning:
            'Firebase AI Logic tidak tersedia. Menampilkan penjelasan '
            'dari Knowledge Base.',
      );
    }
  }
}

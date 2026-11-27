import 'package:dauncabai/services/chili_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChiliApiResult', () {
    test('rejects a response without detection data', () {
      expect(
        () => ChiliApiResult.fromJson({'hasil_deteksi': null}),
        throwsFormatException,
      );
    });

    test('can represent a local prediction without server-only data', () {
      const prediction = ChiliPrediction(
        diseaseLabel: 'Powdery_Mildew',
        diseaseConfidence: 92.5,
        severityLabel: 'Sedang',
        severityConfidence: 81.0,
      );

      final result = ChiliApiResult.fromLocalPrediction(prediction);

      expect(result.diseaseLabel, prediction.diseaseLabel);
      expect(result.diseaseConfidence, prediction.diseaseConfidence);
      expect(result.severityLabel, prediction.severityLabel);
      expect(result.severityProbabilities, isEmpty);
      expect(result.knowledgeBase, isEmpty);
      expect(result.geminiRecommendation, contains('model lokal'));
    });
  });
}

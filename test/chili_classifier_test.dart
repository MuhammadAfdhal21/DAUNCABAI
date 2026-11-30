import 'package:dauncabai/services/chili_classifier.dart';
import 'package:dauncabai/features/detection/data/models/detection_result_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChiliApiResult', () {
    test(
      'rejects a response without proposal status and prediction fields',
      () {
        expect(
          () => ChiliApiResult.fromJson({'status': 'ok'}),
          throwsFormatException,
        );
      },
    );

    test(
      'normalizes fractional confidence and applies the 70 percent gate',
      () {
        final uncertain = DetectionResultModel.fromApiResult(
          ChiliApiResult.fromJson(_successfulResponse(0.6999)),
        ).toEntity();
        final accepted = DetectionResultModel.fromApiResult(
          ChiliApiResult.fromJson(_successfulResponse(0.7)),
        ).toEntity();

        expect(uncertain.diseaseConfidence, 69.99);
        expect(uncertain.isLowConfidence, isTrue);
        expect(accepted.diseaseConfidence, 70);
        expect(accepted.isLowConfidence, isFalse);
      },
    );

    test('accepts proposal uncertain response and its retry message', () {
      final result = ChiliApiResult.fromJson({
        'status': 'ragu',
        'disease': 'Powdery_Mildew',
        'confidence': 0.62,
        'message': 'Ambil ulang foto dengan fokus yang lebih baik.',
      });

      expect(result.isUncertain, isTrue);
      expect(result.message, contains('Ambil ulang'));
      expect(result.severityProbabilities, isEmpty);
    });

    test('rejects a confidence outside supported ranges', () {
      expect(
        () => ChiliApiResult.fromJson(_successfulResponse(101)),
        throwsFormatException,
      );
    });

    test('can represent a local prediction with local disease guidance', () {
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

      // Panduan penyakit berasal dari data lokal.
      expect(result.knowledgeBase, isNotEmpty);
      expect(result.knowledgeBase['penyebab'], isNotEmpty);
      expect(result.knowledgeBase['gejala'], isNotEmpty);
      expect(result.knowledgeBase['penanganan'], isNotEmpty);
      expect(result.knowledgeBase['pencegahan'], isNotEmpty);

      // Rekomendasi fallback berasal dari panduan lokal.
      expect(result.geminiRecommendation, isNotEmpty);
      expect(result.geminiRecommendation, contains('lapisan putih'));

      expect(result.isLocalResult, isTrue);
    });
  });
}

Map<String, dynamic> _successfulResponse(double confidence) {
  return {
    'status': 'ok',
    'disease': 'Powdery_Mildew',
    'confidence': confidence,
    'severity': 'Sedang',
    'severity_probs': {
      'Sehat': 0.0,
      'Ringan': 0.2,
      'Sedang': 0.7,
      'Berat': 0.1,
    },
    'explanation': 'Panduan berbasis knowledge base.',
    'explanation_source': 'Knowledge Base',
  };
}

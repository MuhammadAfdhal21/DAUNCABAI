import 'package:dauncabai/features/detection/data/models/api_prediction_response.dart';
import 'package:dauncabai/features/detection/data/models/detection_result_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiPredictionResponse', () {
    test(
      'rejects a response without proposal status and prediction fields',
      () {
        expect(
          () => ApiPredictionResponse.fromJson({'status': 'ok'}),
          throwsFormatException,
        );
      },
    );

    test(
      'normalizes fractional confidence and applies the 70 percent gate',
      () {
        final uncertain = DetectionResultModel.fromApiResult(
          ApiPredictionResponse.fromJson(_successfulResponse(0.6999)),
        ).toEntity();
        final accepted = DetectionResultModel.fromApiResult(
          ApiPredictionResponse.fromJson(_successfulResponse(0.7)),
        ).toEntity();

        expect(uncertain.diseaseConfidence, 69.99);
        expect(uncertain.isLowConfidence, isTrue);
        expect(uncertain.severityConfidence, 70);
        expect(uncertain.severityProbabilities, {'Sedang': 70});
        expect(accepted.diseaseConfidence, 70);
        expect(accepted.isLowConfidence, isFalse);
      },
    );

    test('accepts proposal uncertain response and its retry message', () {
      final result = ApiPredictionResponse.fromJson({
        'status': 'ragu',
        'disease': 'Powdery_Mildew',
        'confidence': 0.62,
        'message': 'Ambil ulang foto dengan fokus yang lebih baik.',
      });

      expect(result.isUncertain, isTrue);
      expect(result.message, contains('Ambil ulang'));
      expect(result.severityProbabilities, isEmpty);
    });

    test('rejects severity response containing non-dominant classes', () {
      final response = _successfulResponse(0.92);
      response['severity_probs'] = {
        'Sehat': 0.0,
        'Ringan': 0.2,
        'Sedang': 0.7,
        'Berat': 0.1,
      };

      expect(
        () => ApiPredictionResponse.fromJson(response),
        throwsFormatException,
      );
    });

    test('rejects a confidence outside supported ranges', () {
      expect(
        () => ApiPredictionResponse.fromJson(_successfulResponse(101)),
        throwsFormatException,
      );
    });
  });
}

Map<String, dynamic> _successfulResponse(double confidence) {
  return {
    'status': 'ok',
    'disease': 'Powdery_Mildew',
    'confidence': confidence,
    'severity': 'Sedang',
    'severity_probs': {'Sedang': 0.7},
    'explanation': 'Panduan berbasis knowledge base.',
    'explanation_source': 'Knowledge Base',
  };
}

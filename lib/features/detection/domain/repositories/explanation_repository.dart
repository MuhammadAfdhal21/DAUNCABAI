import '../entities/detection_result.dart';

abstract interface class ExplanationRepository {
  Future<String> generate(DetectionResult prediction);
}

import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';

import '../entities/detection_result.dart';
import '../repositories/detection_history_repository.dart';

class SaveDetectionHistory {
  final DetectionHistoryRepository repository;

  const SaveDetectionHistory(this.repository);

  Future<Either<Failure, Unit>> call({
    required String imagePath,
    required DetectionResult result,
  }) async {
    return repository.save(
      imagePath: imagePath,
      result: result,
    );
  }
}
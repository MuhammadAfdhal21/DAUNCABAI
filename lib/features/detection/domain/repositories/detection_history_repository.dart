import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../entities/detection_result.dart';

abstract class DetectionHistoryRepository {
  Future<Either<Failure, Unit>> save({
    required String imagePath,
    required DetectionResult result,
  });
}

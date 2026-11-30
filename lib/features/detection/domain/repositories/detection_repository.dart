import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../entities/detection_result.dart';

abstract class DetectionRepository {
  Future<Either<Failure, DetectionResult>> analyzeLeaf(
    String imagePath,
  );
}
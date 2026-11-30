import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../entities/detection_result.dart';
import '../repositories/detection_repository.dart';

class AnalyzeLeaf {
  final DetectionRepository repository;

  const AnalyzeLeaf(this.repository);

  Future<Either<Failure, DetectionResult>> call(
    String imagePath,
  ) async {
    return await repository.analyzeLeaf(imagePath);
  }
}
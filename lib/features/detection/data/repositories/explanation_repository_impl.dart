import '../../domain/entities/detection_result.dart';
import '../../domain/repositories/explanation_repository.dart';
import '../datasources/firebase_ai_data_source.dart';

class ExplanationRepositoryImpl implements ExplanationRepository {
  const ExplanationRepositoryImpl(this._dataSource);

  final FirebaseAiDataSource _dataSource;

  @override
  Future<String> generate(DetectionResult prediction) =>
      _dataSource.generate(prediction);
}

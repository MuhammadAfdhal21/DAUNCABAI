import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:dauncabai/core/error/failure.dart';
import 'package:dauncabai/features/detection/domain/entities/detection_result.dart';
import 'package:dauncabai/features/detection/domain/entities/disease_knowledge_entity.dart';
import 'package:dauncabai/features/detection/domain/repositories/detection_history_repository.dart';
import 'package:dauncabai/features/detection/domain/repositories/detection_repository.dart';
import 'package:dauncabai/features/detection/domain/repositories/explanation_repository.dart';
import 'package:dauncabai/features/detection/domain/usecases/analyze_leaf.dart';
import 'package:dauncabai/features/detection/domain/usecases/generate_explanation.dart';
import 'package:dauncabai/features/detection/domain/usecases/save_detection_history.dart';
import 'package:dauncabai/features/detection/presentation/cubit/scan_cubit.dart';
import 'package:dauncabai/features/detection/presentation/cubit/scan_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeDetectionRepository detectionRepository;
  late _FakeExplanationRepository explanationRepository;
  late _FakeHistoryRepository historyRepository;
  late Directory tempDirectory;
  late File image;

  setUp(() async {
    detectionRepository = _FakeDetectionRepository();
    explanationRepository = _FakeExplanationRepository();
    historyRepository = _FakeHistoryRepository();
    tempDirectory = await Directory.systemTemp.createTemp('scan_cubit_test');
    image = File('${tempDirectory.path}${Platform.pathSeparator}leaf.jpg');
    await image.writeAsBytes([1, 2, 3]);
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  ScanCubit createCubit() => ScanCubit(
    analyzeLeaf: AnalyzeLeaf(detectionRepository),
    generateExplanation: GenerateExplanation(explanationRepository),
    saveDetectionHistory: SaveDetectionHistory(historyRepository),
  );

  test('starts initial, then emits selected image', () async {
    final cubit = createCubit();
    expect(cubit.state, isA<ScanInitial>());

    cubit.selectImage(image);

    expect(cubit.state, isA<ScanImageSelected>());
    expect((cubit.state as ScanImageSelected).image.path, image.path);
    await cubit.close();
  });

  test('reset clears selected image and returns to initial', () async {
    final cubit = createCubit();
    cubit.selectImage(image);

    cubit.reset();

    expect(cubit.state, isA<ScanInitial>());
    await cubit.analyze();
    expect(cubit.state, isA<ScanFailure>());
    await cubit.close();
  });

  test('analyze without a selected image emits failure', () async {
    final cubit = createCubit();

    await cubit.analyze();

    expect(cubit.state, isA<ScanFailure>());
    expect((cubit.state as ScanFailure).message, contains('Pilih gambar'));
    expect(detectionRepository.calls, 0);
    await cubit.close();
  });

  test('successful analysis saves history and emits success', () async {
    detectionRepository.result = Right(_result(confidence: 92));
    final cubit = createCubit();
    cubit.selectImage(image);

    await cubit.analyze();

    expect(cubit.state, isA<ScanSuccess>());
    expect((cubit.state as ScanSuccess).historySaved, isTrue);
    expect(historyRepository.calls, 1);
    expect(explanationRepository.calls, 1);
    expect(
      (cubit.state as ScanSuccess).result.recommendationFromGemini,
      isTrue,
    );
    expect(
      (cubit.state as ScanSuccess).result.explanationSource,
      'Firebase AI Logic (Gemini)',
    );
    await cubit.close();
  });

  test(
    'Firebase AI failure keeps the backend knowledge-base explanation',
    () async {
      detectionRepository.result = Right(_result(confidence: 92));
      explanationRepository.failure = Exception('Firebase AI offline');
      final cubit = createCubit();
      cubit.selectImage(image);

      await cubit.analyze();

      expect(cubit.state, isA<ScanSuccess>());
      final result = (cubit.state as ScanSuccess).result;
      expect(result.recommendationText, 'Pantau tanaman.');
      expect(result.recommendationFromGemini, isFalse);
      expect(result.warning, contains('Knowledge Base'));
      expect(historyRepository.calls, 1);
      await cubit.close();
    },
  );

  test('history failure does not discard a successful analysis', () async {
    detectionRepository.result = Right(_result(confidence: 92));
    historyRepository.result = const Left(UnexpectedFailure('Firestore gagal'));
    final cubit = createCubit();
    cubit.selectImage(image);

    await cubit.analyze();

    expect(cubit.state, isA<ScanSuccess>());
    expect((cubit.state as ScanSuccess).historySaved, isFalse);
    await cubit.close();
  });

  test('uncertain result skips history and asks for a better image', () async {
    detectionRepository.result = Right(
      _result(confidence: 62, status: 'ragu', message: 'Foto ulang.'),
    );
    final cubit = createCubit();
    cubit.selectImage(image);

    await cubit.analyze();

    expect(cubit.state, isA<ScanUncertain>());
    expect((cubit.state as ScanUncertain).message, 'Foto ulang.');
    expect(historyRepository.calls, 0);
    expect(explanationRepository.calls, 0);
    await cubit.close();
  });

  test(
    'uncertain result uses default guidance when message is empty',
    () async {
      detectionRepository.result = Right(_result(confidence: 65));
      final cubit = createCubit();
      cubit.selectImage(image);

      await cubit.analyze();

      expect(cubit.state, isA<ScanUncertain>());
      expect((cubit.state as ScanUncertain).message, contains('foto'));
      await cubit.close();
    },
  );

  test('repository failure emits failure state', () async {
    detectionRepository.result = const Left(DetectionFailure('API gagal'));
    final cubit = createCubit();
    cubit.selectImage(image);

    await cubit.analyze();

    expect(cubit.state, isA<ScanFailure>());
    expect((cubit.state as ScanFailure).message, 'API gagal');
    await cubit.close();
  });

  test('unexpected exception emits a user-facing failure', () async {
    detectionRepository.throwOnAnalyze = true;
    final cubit = createCubit();
    cubit.selectImage(image);

    await cubit.analyze();

    expect(cubit.state, isA<ScanFailure>());
    expect((cubit.state as ScanFailure).message, 'network unavailable');
    await cubit.close();
  });

  test('detection entity exposes healthy and uncertain flags', () {
    final healthy = _result(confidence: 80, disease: 'Healthy_Leaf');
    final uncertain = _result(confidence: 69);

    expect(healthy.isHealthy, isTrue);
    expect(healthy.isLowConfidence, isFalse);
    expect(uncertain.isHealthy, isFalse);
    expect(uncertain.isUncertain, isTrue);
  });
}

DetectionResult _result({
  required double confidence,
  String disease = 'Powdery_Mildew',
  String status = 'ok',
  String message = '',
}) => DetectionResult(
  diseaseLabel: disease,
  diseaseConfidence: confidence,
  severityLabel: 'Ringan',
  severityConfidence: 78,
  knowledge: const DiseaseKnowledgeEntity(
    label: 'Powdery_Mildew',
    condition: 'Embun tepung',
    cause: 'Jamur',
    symptoms: 'Lapisan putih',
    treatment: 'Buang daun terinfeksi',
    prevention: 'Jaga sirkulasi udara',
    limitation: 'Perlu pemeriksaan langsung',
    source: 'Sumber uji',
    sourceUrl: 'https://example.com',
  ),
  recommendationText: 'Pantau tanaman.',
  recommendationFromGemini: true,
  status: status,
  message: message,
);

class _FakeDetectionRepository implements DetectionRepository {
  Either<Failure, DetectionResult> result = Right(_result(confidence: 92));
  int calls = 0;
  bool throwOnAnalyze = false;

  @override
  Future<Either<Failure, DetectionResult>> analyzeLeaf(String imagePath) async {
    calls++;
    if (throwOnAnalyze) throw Exception('network unavailable');
    return result;
  }
}

class _FakeHistoryRepository implements DetectionHistoryRepository {
  int calls = 0;
  Either<Failure, Unit> result = const Right(unit);

  @override
  Future<Either<Failure, Unit>> save({
    required String imagePath,
    required DetectionResult result,
  }) async {
    calls++;
    return this.result;
  }
}

class _FakeExplanationRepository implements ExplanationRepository {
  int calls = 0;
  Object? failure;

  @override
  Future<String> generate(DetectionResult prediction) async {
    calls++;
    if (failure != null) throw failure!;
    return 'Penjelasan Firebase.';
  }
}

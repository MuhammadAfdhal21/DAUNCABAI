import 'package:get_it/get_it.dart';
import 'package:dio/dio.dart';

// ============================================================
// CORE SERVICES
// ============================================================

import '../../features/auth/data/datasources/firebase_auth_data_source.dart';
import '../../features/history/data/datasources/history_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_use_cases.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/home/presentation/cubit/home_cubit.dart';
import '../../features/history/data/repositories/history_repository_impl.dart';
import '../../features/history/domain/repositories/history_repository.dart';
import '../../features/history/presentation/cubit/history_cubit.dart';
import '../../features/history/domain/usecases/history_use_cases.dart';

// ============================================================
// DETECTION DATA LAYER
// ============================================================

import '../../features/detection/data/datasources/detection_api_data_source.dart';
import '../../features/detection/data/datasources/firebase_ai_data_source.dart';

import '../../features/detection/data/repositories/detection_repository_impl.dart';
import '../../features/detection/data/repositories/explanation_repository_impl.dart';
import '../../features/detection/data/repositories/detection_history_repository_impl.dart';

// ============================================================
// DETECTION DOMAIN LAYER
// ============================================================

import '../../features/detection/domain/repositories/detection_repository.dart';
import '../../features/detection/domain/repositories/detection_history_repository.dart';
import '../../features/detection/domain/repositories/explanation_repository.dart';

import '../../features/detection/domain/usecases/analyze_leaf.dart';
import '../../features/detection/domain/usecases/generate_explanation.dart';
import '../../features/detection/domain/usecases/save_detection_history.dart';

// ============================================================
// DETECTION PRESENTATION LAYER
// ============================================================

import '../../features/detection/presentation/cubit/scan_cubit.dart';

/// Global Dependency Injection Container.
final sl = GetIt.instance;

/// Menginisialisasi seluruh dependency aplikasi ChiliCare.
Future<void> configureDependencies() async {
  if (!sl.isRegistered<AuthRepository>()) {
    sl.registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(sl<FirebaseAuthDataSource>()),
    );
  }
  if (!sl.isRegistered<AuthCubit>()) {
    sl.registerFactory<AuthCubit>(() => AuthCubit(sl<AuthUseCases>()));
  }
  if (!sl.isRegistered<AuthUseCases>()) {
    sl.registerLazySingleton<AuthUseCases>(
      () => AuthUseCases(sl<AuthRepository>()),
    );
  }
  if (!sl.isRegistered<HomeCubit>()) {
    sl.registerFactory<HomeCubit>(HomeCubit.new);
  }
  if (!sl.isRegistered<HistoryRepository>()) {
    sl.registerLazySingleton<HistoryRepository>(
      () => HistoryRepositoryImpl(sl<HistoryDataSource>()),
    );
  }
  if (!sl.isRegistered<HistoryCubit>()) {
    sl.registerFactory<HistoryCubit>(() => HistoryCubit(sl<HistoryUseCases>()));
  }
  if (!sl.isRegistered<HistoryUseCases>()) {
    sl.registerLazySingleton<HistoryUseCases>(
      () => HistoryUseCases(sl<HistoryRepository>()),
    );
  }
  // ==========================================================
  // 1. AUTHENTICATION SERVICE
  // ==========================================================

  if (!sl.isRegistered<FirebaseAuthDataSource>()) {
    sl.registerLazySingleton<FirebaseAuthDataSource>(
      FirebaseAuthDataSource.new,
    );
  }

  // ==========================================================
  // 2. HISTORY SERVICE
  // ==========================================================

  if (!sl.isRegistered<HistoryDataSource>()) {
    sl.registerLazySingleton<HistoryDataSource>(HistoryDataSource.new);
  }

  // Pastikan Hive dan data source riwayat sudah siap.
  final historyService = sl<HistoryDataSource>();

  if (!historyService.isInitialized) {
    await historyService.init();
  }

  // ==========================================================
  // 3. BACKEND API
  // ==========================================================

  if (!sl.isRegistered<DetectionApiDataSource>()) {
    sl.registerLazySingleton<DetectionApiDataSource>(
      () => DetectionApiDataSource(
        dio: Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 120),
            receiveTimeout: const Duration(seconds: 120),
          ),
        ),
        baseUrl: const String.fromEnvironment('CHILICARE_API_BASE_URL'),
      ),
    );
  }
  if (!sl.isRegistered<FirebaseAiDataSource>()) {
    sl.registerLazySingleton<FirebaseAiDataSource>(FirebaseAiDataSource.new);
  }

  // ==========================================================
  // 4. DETECTION REPOSITORY
  // ==========================================================

  if (!sl.isRegistered<DetectionRepository>()) {
    sl.registerLazySingleton<DetectionRepository>(
      () =>
          DetectionRepositoryImpl(apiDataSource: sl<DetectionApiDataSource>()),
    );
  }

  // ==========================================================
  // 5. ANALYZE LEAF USE CASE
  // ==========================================================

  if (!sl.isRegistered<AnalyzeLeaf>()) {
    sl.registerLazySingleton<AnalyzeLeaf>(
      () => AnalyzeLeaf(sl<DetectionRepository>()),
    );
  }
  if (!sl.isRegistered<ExplanationRepository>()) {
    sl.registerLazySingleton<ExplanationRepository>(
      () => ExplanationRepositoryImpl(sl<FirebaseAiDataSource>()),
    );
  }
  if (!sl.isRegistered<GenerateExplanation>()) {
    sl.registerLazySingleton<GenerateExplanation>(
      () => GenerateExplanation(sl<ExplanationRepository>()),
    );
  }

  // ==========================================================
  // 6. DETECTION HISTORY REPOSITORY
  // ==========================================================

  if (!sl.isRegistered<DetectionHistoryRepository>()) {
    sl.registerLazySingleton<DetectionHistoryRepository>(
      () => DetectionHistoryRepositoryImpl(
        historyRepository: sl<HistoryRepository>(),
      ),
    );
  }

  // ==========================================================
  // 7. SAVE DETECTION HISTORY USE CASE
  // ==========================================================

  if (!sl.isRegistered<SaveDetectionHistory>()) {
    sl.registerLazySingleton<SaveDetectionHistory>(
      () => SaveDetectionHistory(sl<DetectionHistoryRepository>()),
    );
  }

  // ==========================================================
  // 8. SCAN CUBIT
  // ==========================================================

  // Factory digunakan agar setiap halaman deteksi
  // mendapatkan instance Cubit tersendiri.
  if (!sl.isRegistered<ScanCubit>()) {
    sl.registerFactory<ScanCubit>(
      () => ScanCubit(
        analyzeLeaf: sl<AnalyzeLeaf>(),
        generateExplanation: sl<GenerateExplanation>(),
        saveDetectionHistory: sl<SaveDetectionHistory>(),
      ),
    );
  }
}

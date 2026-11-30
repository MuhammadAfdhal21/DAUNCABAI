import 'package:get_it/get_it.dart';
import 'package:dio/dio.dart';

// ============================================================
// CORE SERVICES
// ============================================================

import '../../services/auth_service.dart';
import '../../services/history_service.dart';

// ============================================================
// DETECTION DATA LAYER
// ============================================================

import '../../features/detection/data/datasources/detection_api_data_source.dart';

import '../../features/detection/data/repositories/detection_repository_impl.dart';
import '../../features/detection/data/repositories/detection_history_repository_impl.dart';

// ============================================================
// DETECTION DOMAIN LAYER
// ============================================================

import '../../features/detection/domain/repositories/detection_repository.dart';
import '../../features/detection/domain/repositories/detection_history_repository.dart';

import '../../features/detection/domain/usecases/analyze_leaf.dart';
import '../../features/detection/domain/usecases/save_detection_history.dart';

// ============================================================
// DETECTION PRESENTATION LAYER
// ============================================================

import '../../features/detection/presentation/cubit/scan_cubit.dart';

/// Global Dependency Injection Container.
final sl = GetIt.instance;

/// Menginisialisasi seluruh dependency aplikasi ChiliCare.
Future<void> configureDependencies() async {
  // ==========================================================
  // 1. AUTHENTICATION SERVICE
  // ==========================================================

  if (!sl.isRegistered<AuthService>()) {
    sl.registerLazySingleton<AuthService>(() => AuthService());
  }

  // ==========================================================
  // 2. HISTORY SERVICE
  // ==========================================================

  if (!sl.isRegistered<HistoryService>()) {
    sl.registerLazySingleton<HistoryService>(() => HistoryService());
  }

  // Pastikan Hive dan HistoryService sudah siap.
  final historyService = sl<HistoryService>();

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

  // ==========================================================
  // 6. DETECTION HISTORY REPOSITORY
  // ==========================================================

  if (!sl.isRegistered<DetectionHistoryRepository>()) {
    sl.registerLazySingleton<DetectionHistoryRepository>(
      () =>
          DetectionHistoryRepositoryImpl(historyService: sl<HistoryService>()),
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
        saveDetectionHistory: sl<SaveDetectionHistory>(),
      ),
    );
  }
}

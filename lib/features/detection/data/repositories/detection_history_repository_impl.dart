import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../../../history/domain/entities/history_draft.dart';
import '../../../history/domain/repositories/history_repository.dart';

import '../../domain/entities/detection_result.dart';
import '../../domain/repositories/detection_history_repository.dart';

class DetectionHistoryRepositoryImpl implements DetectionHistoryRepository {
  final HistoryRepository historyRepository;

  DetectionHistoryRepositoryImpl({required this.historyRepository});

  @override
  Future<Either<Failure, Unit>> save({
    required String imagePath,
    required DetectionResult result,
  }) async {
    try {
      await historyRepository.save(
        HistoryDraft(
          imagePath: imagePath,
          diseaseLabel: result.diseaseLabel,
          diseaseConfidence: result.diseaseConfidence,
          severityLabel:
              result.severityLabel ?? 'Tidak berlaku (daun terdeteksi sehat)',
          recommendation: result.recommendationText,
          knowledge: {
            'penyebab': result.knowledge.cause,
            'gejala': result.knowledge.symptoms,
            'penanganan': result.knowledge.treatment,
            'pencegahan': result.knowledge.prevention,
            'batasan_informasi': result.knowledge.limitation,
            'sumber': result.knowledge.source,
            'url_sumber': result.knowledge.sourceUrl,
          },
        ),
      );

      return const Right(unit);
    } catch (e) {
      return Left(
        UnexpectedFailure('Gagal menyimpan riwayat: ${e.toString()}'),
      );
    }
  }
}

import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';

import '../../domain/entities/detection_result.dart';
import '../../domain/usecases/analyze_leaf.dart';
import '../../domain/usecases/generate_explanation.dart';
import '../../domain/usecases/save_detection_history.dart';

import 'scan_state.dart';

class ScanCubit extends Cubit<ScanState> {
  final AnalyzeLeaf analyzeLeaf;
  final GenerateExplanation generateExplanation;
  final SaveDetectionHistory saveDetectionHistory;

  File? _selectedImage;
  bool _isProcessing = false;

  ScanCubit({
    required this.analyzeLeaf,
    required this.generateExplanation,
    required this.saveDetectionHistory,
  }) : super(const ScanInitial());

  bool get isProcessing => _isProcessing;

  // Memilih gambar untuk dianalisis.
  void selectImage(File image) {
    if (_isProcessing || isClosed) return;

    _selectedImage = image;

    emit(ScanImageSelected(image: image));
  }

  // Menghapus gambar dan hasil sebelumnya.
  void reset() {
    if (_isProcessing || isClosed) return;

    _selectedImage = null;

    emit(const ScanInitial());
  }

  // Memproses gambar melalui AnalyzeLeaf.
  Future<void> analyze() async {
    if (_isProcessing || isClosed) return;

    final image = _selectedImage;

    if (image == null) {
      emit(
        const ScanFailure(message: 'Pilih gambar daun cabai terlebih dahulu.'),
      );
      return;
    }

    _isProcessing = true;

    emit(ScanLoading(image: image));

    try {
      // Analisis gambar dijalankan oleh backend ChiliCare.
      final analysisResult = await analyzeLeaf(image.path);

      if (isClosed) return;

      Failure? analysisFailure;
      DetectionResult? detectionResult;

      analysisResult.fold(
        (failure) {
          analysisFailure = failure;
        },
        (result) {
          detectionResult = result;
        },
      );

      if (analysisFailure != null || detectionResult == null) {
        emit(
          ScanFailure(
            image: image,
            message:
                analysisFailure?.message ?? 'Hasil analisis tidak tersedia.',
          ),
        );
        return;
      }

      if (detectionResult!.isUncertain) {
        emit(
          ScanUncertain(
            image: image,
            message: detectionResult!.message.isNotEmpty
                ? detectionResult!.message
                : 'Foto belum dapat dikenali sebagai daun cabai, sehingga '
                      'deteksi tidak dapat dilanjutkan. Jika objek yang '
                      'diunggah bukan daun cabai, ChiliCare tidak dapat '
                      'menganalisisnya. Jika ini foto daun cabai, ambil ulang '
                      'dari jarak dekat dengan fokus dan pencahayaan baik.',
          ),
        );
        return;
      }

      detectionResult = await generateExplanation(detectionResult!);
      if (isClosed) return;

      // 2. Menyimpan riwayat secara terpisah.
      // Kegagalan riwayat tidak membatalkan hasil deteksi.
      final saveResult = await saveDetectionHistory(
        imagePath: image.path,
        result: detectionResult!,
      );

      if (isClosed) return;

      final historySaved = saveResult.isRight();

      // 3. Mengirim hasil akhir ke Presentation.
      emit(
        ScanSuccess(
          image: image,
          result: detectionResult!,
          historySaved: historySaved,
        ),
      );
    } catch (e) {
      if (isClosed) return;

      emit(
        ScanFailure(
          image: image,
          message: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    } finally {
      _isProcessing = false;
    }
  }
}

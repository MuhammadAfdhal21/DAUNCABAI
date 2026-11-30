import 'dart:io';

import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';

import '../../domain/entities/detection_result.dart';
import '../../domain/repositories/detection_repository.dart';

import '../datasources/detection_api_data_source.dart';
import '../models/detection_result_model.dart';

class DetectionRepositoryImpl implements DetectionRepository {
  final DetectionApiDataSource apiDataSource;

  DetectionRepositoryImpl({required this.apiDataSource});

  String _errorMessage(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Future<Either<Failure, DetectionResult>> analyzeLeaf(String imagePath) async {
    if (imagePath.trim().isEmpty) {
      return const Left(DetectionFailure('Lokasi gambar tidak boleh kosong.'));
    }

    final imageFile = File(imagePath);

    try {
      if (!await imageFile.exists()) {
        return const Left(DetectionFailure('File gambar tidak ditemukan.'));
      }
    } catch (e) {
      return Left(DetectionFailure(_errorMessage(e)));
    }

    try {
      final apiResult = await apiDataSource.analyze(imageFile);
      final result = DetectionResultModel.fromApiResult(apiResult).toEntity();

      return Right(result);
    } on DetectionApiException catch (e) {
      return Left(DetectionFailure(e.message));
    } on FormatException catch (e) {
      return Left(
        DetectionFailure('Respons backend tidak valid: ${e.message}'),
      );
    } catch (e) {
      return Left(DetectionFailure(_errorMessage(e)));
    }
  }
}

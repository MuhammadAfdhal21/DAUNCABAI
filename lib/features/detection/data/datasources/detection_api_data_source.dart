import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../models/api_prediction_response.dart';

class DetectionApiException implements Exception {
  const DetectionApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DetectionApiDataSource {
  DetectionApiDataSource({required this.dio, required this.baseUrl});

  final Dio dio;
  final String baseUrl;

  Uri _endpoint(String path) {
    final parsedBaseUrl = Uri.tryParse(baseUrl.trim());

    if (parsedBaseUrl == null ||
        !parsedBaseUrl.hasAuthority ||
        parsedBaseUrl.host.isEmpty ||
        (parsedBaseUrl.scheme != 'http' && parsedBaseUrl.scheme != 'https')) {
      throw const DetectionApiException(
        'Alamat backend belum valid. Jalankan aplikasi dengan '
        '--dart-define=CHILICARE_API_BASE_URL=<alamat-backend>.',
      );
    }

    return parsedBaseUrl.resolve(path);
  }

  Future<void> _checkStatus() async {
    try {
      await dio.getUri(_endpoint('/'));
    } on DioException catch (error) {
      throw _requestException(
        'Backend ChiliCare tidak tersedia pada endpoint /.',
        error,
      );
    }
  }

  Future<ApiPredictionResponse> analyze(File imageFile) async {
    await _checkStatus();

    if (!await imageFile.exists()) {
      throw const DetectionApiException('File gambar tidak ditemukan.');
    }

    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          imageFile.path,
          filename: imageFile.uri.pathSegments.last,
        ),
      });

      final response = await dio.postUri(
        _endpoint('/predict'),
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );

      final payload = response.data;
      final Map<String, dynamic> responseJson;

      if (payload is Map) {
        responseJson = Map<String, dynamic>.from(payload);
      } else if (payload is String) {
        final decoded = jsonDecode(payload);

        if (decoded is! Map) {
          throw const FormatException(
            'Respons backend bukan objek JSON yang valid.',
          );
        }

        responseJson = Map<String, dynamic>.from(decoded);
      } else {
        throw const FormatException(
          'Respons backend bukan objek JSON yang valid.',
        );
      }

      return ApiPredictionResponse.fromJson(responseJson);
    } on DioException catch (error) {
      throw _requestException(
        'Permintaan deteksi ke backend ChiliCare gagal.',
        error,
      );
    } on FileSystemException {
      throw const DetectionApiException(
        'File gambar tidak dapat dibaca untuk dikirim ke backend.',
      );
    }
  }

  DetectionApiException _requestException(String context, DioException error) {
    final statusCode = error.response?.statusCode;
    final detail = error.response?.data;
    final serverMessage = detail is Map ? detail['detail']?.toString() : null;

    if (serverMessage != null && serverMessage.trim().isNotEmpty) {
      return DetectionApiException('$context $serverMessage');
    }

    if (statusCode != null) {
      return DetectionApiException('$context Kode HTTP: $statusCode.');
    }

    return DetectionApiException(
      '$context Periksa koneksi dan alamat backend.',
    );
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dauncabai/features/detection/data/datasources/detection_api_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('checks backend status and posts the image as multipart data', () async {
    final adapter = _TestAdapter((request) {
      if (request.uri.path == '/') {
        return _jsonResponse(200, {'status': 'ok'});
      }

      return _jsonResponse(200, {
        'status': 'ok',
        'disease': 'Powdery_Mildew',
        'confidence': 0.92,
        'severity': 'Sedang',
        'severity_probs': {
          'Sehat': 0.0,
          'Ringan': 0.2,
          'Sedang': 0.7,
          'Berat': 0.1,
        },
        'explanation': 'Pantau tanaman.',
        'explanation_source': 'Gemini',
      });
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final api = DetectionApiDataSource(
      dio: dio,
      baseUrl: 'http://localhost:8000',
    );
    final directory = await Directory.systemTemp.createTemp('chilicare');
    final image = File('${directory.path}\\leaf.jpg');

    try {
      await image.writeAsBytes([1, 2, 3]);
      final result = await api.analyze(image);

      expect(adapter.requests.map((request) => request.uri.path), [
        '/',
        '/predict',
      ]);
      expect(adapter.requests.last.method, 'POST');
      expect(
        adapter.requests.last.headers.entries.any(
          (entry) =>
              entry.key.toLowerCase() == 'content-type' &&
              entry.value.toString().contains('multipart/form-data'),
        ),
        isTrue,
      );
      expect(adapter.requestBodies.last, contains('name="file"'));
      expect(result.diseaseLabel, 'Powdery_Mildew');
      expect(result.diseaseConfidence, 92);
    } finally {
      dio.close(force: true);
      await directory.delete(recursive: true);
    }
  });

  test('does not upload when backend status check fails', () async {
    final adapter = _TestAdapter(
      (_) => _jsonResponse(503, {'detail': 'Unavailable'}),
    );
    final dio = Dio()..httpClientAdapter = adapter;
    final api = DetectionApiDataSource(
      dio: dio,
      baseUrl: 'http://localhost:8000',
    );

    try {
      await expectLater(
        api.analyze(File('unused.jpg')),
        throwsA(isA<DetectionApiException>()),
      );
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.uri.path, '/');
    } finally {
      dio.close(force: true);
    }
  });

  test('reports a missing backend URL before making a request', () async {
    final adapter = _TestAdapter((_) => _jsonResponse(200, {'status': 'ok'}));
    final dio = Dio()..httpClientAdapter = adapter;
    final api = DetectionApiDataSource(dio: dio, baseUrl: '');

    try {
      await expectLater(
        api.analyze(File('unused.jpg')),
        throwsA(
          isA<DetectionApiException>().having(
            (error) => error.message,
            'message',
            contains('CHILICARE_API_BASE_URL'),
          ),
        ),
      );
      expect(adapter.requests, isEmpty);
    } finally {
      dio.close(force: true);
    }
  });
}

ResponseBody _jsonResponse(int statusCode, Map<String, Object?> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _TestAdapter implements HttpClientAdapter {
  _TestAdapter(this.respond);

  final ResponseBody Function(RequestOptions request) respond;
  final List<RequestOptions> requests = [];
  final List<String> requestBodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);

    if (requestStream != null) {
      final bytes = await requestStream.expand((chunk) => chunk).toList();
      requestBodies.add(utf8.decode(bytes, allowMalformed: true));
    } else {
      requestBodies.add('');
    }

    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

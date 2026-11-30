
import 'dart:io';

import '../../../../services/chili_classifier.dart';

class ClassifierLocalDataSource {
  final ChiliClassifier classifier;

  Future<void>? _initialization;

  ClassifierLocalDataSource({
    required this.classifier,
  });

  Future<void> initialize() async {
    if (classifier.isReady) return;

    final existingInitialization = _initialization;

    if (existingInitialization != null) {
      return existingInitialization;
    }

    final initialization = classifier.loadModel();
    _initialization = initialization;

    try {
      await initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<ChiliPrediction> predict(File imageFile) async {
    await initialize();

    return classifier.predict(imageFile);
  }

  void close() {
    classifier.close();
    _initialization = null;
  }
}

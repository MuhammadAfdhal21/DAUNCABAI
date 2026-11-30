import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '/models/disease_knowledge.dart';

const Map<String, Map<String, String>> _localDiseaseGuidance = {
  'Bacterial_Spot': {
    'penyebab':
        'Bercak bakteri dapat menyebar melalui percikan air, alat, dan '
        'bahan tanam yang terinfeksi.',
    'gejala':
        'Bercak kecil gelap atau berair dapat muncul pada daun dan '
        'berkembang menjadi jaringan nekrotik.',
    'penanganan':
        'Pisahkan tanaman yang bergejala berat, buang bagian tanaman '
        'yang terinfeksi, hindari membasahi daun, dan bersihkan alat '
        'setelah digunakan.',
    'pencegahan':
        'Gunakan benih sehat, beri jarak tanam yang cukup, dan hindari '
        'bekerja pada tanaman saat daun basah.',
    'rekomendasi':
        'Periksa beberapa daun dan tanaman di sekitarnya. Kurangi '
        'kelembapan pada tajuk, sanitasi alat, dan buang sisa tanaman '
        'yang sakit. Pastikan diagnosis sebelum menggunakan pestisida.',
  },
  'Cercospora_Leaf_Spot': {
    'penyebab':
        'Bercak daun Cercospora disebabkan oleh jamur dan lebih mudah '
        'berkembang pada kondisi lembap.',
    'gejala':
        'Bercak bulat atau tidak beraturan, sering berpusat pucat dengan '
        'tepi lebih gelap, dapat muncul dan menyebar pada daun.',
    'penanganan':
        'Buang daun yang terinfeksi berat, jaga sirkulasi udara, dan '
        'hindari penyiraman yang membasahi daun.',
    'pencegahan':
        'Jaga jarak tanam, siram pangkal tanaman, dan bersihkan sisa '
        'tanaman sakit dari area budidaya.',
    'rekomendasi':
        'Amati apakah bercak serupa muncul pada daun lain. Buang daun '
        'yang terinfeksi berat, tingkatkan sirkulasi udara, dan siram '
        'pangkal tanaman. Konfirmasikan diagnosis sebelum memakai '
        'fungisida.',
  },
  'Curl_Virus': {
    'penyebab':
        'Gejala keriting dapat berkaitan dengan virus yang ditularkan '
        'serangga vektor, tetapi penyebab lain dapat tampak serupa.',
    'gejala':
        'Daun dapat menggulung, menguning, mengecil, atau tanaman '
        'menjadi kerdil.',
    'penanganan':
        'Pisahkan tanaman yang dicurigai sakit, pantau serangga vektor, '
        'dan minta konfirmasi petugas pertanian sebelum mengambil '
        'tindakan pengendalian.',
    'pencegahan':
        'Gunakan bibit sehat, kendalikan gulma di sekitar tanaman, dan '
        'pantau keberadaan serangga vektor secara rutin.',
    'rekomendasi':
        'Periksa pola keriting pada beberapa daun dan cek keberadaan '
        'serangga vektor. Pisahkan tanaman yang dicurigai sambil '
        'memastikan diagnosis; jangan mengandalkan pestisida untuk '
        'menyembuhkan tanaman yang sudah terinfeksi virus.',
  },
  'Healthy_Leaf': {
    'penyebab': 'Model tidak menemukan pola penyakit yang dominan pada gambar.',
    'gejala':
        'Tidak ada gejala penyakit yang dapat dipastikan dari hasil '
        'klasifikasi ini.',
    'penanganan':
        'Lanjutkan perawatan rutin dan pantau perubahan pada daun baru.',
    'pencegahan':
        'Jaga kebersihan area tanam, penyiraman, dan sirkulasi udara.',
    'rekomendasi':
        'Lanjutkan perawatan rutin. Periksa kembali tanaman jika muncul '
        'bercak, perubahan warna, atau keriting; hasil foto tidak '
        'menjamin tanaman bebas penyakit.',
  },
  'Nutrition_Deficiency': {
    'penyebab':
        'Gejala kekurangan unsur hara dapat dipengaruhi ketersediaan '
        'hara, kondisi akar, pH, dan kelembapan tanah.',
    'gejala':
        'Perubahan warna, pola klorosis, atau pertumbuhan terhambat dapat '
        'terjadi, tetapi juga bisa disebabkan faktor lain.',
    'penanganan':
        'Periksa kondisi tanah, drainase, pH, dan riwayat pemupukan '
        'sebelum menambah pupuk.',
    'pencegahan':
        'Gunakan pemupukan berimbang berdasarkan kebutuhan tanaman dan '
        'kondisi tanah.',
    'rekomendasi':
        'Periksa pH, drainase, kondisi akar, dan riwayat pemupukan. '
        'Hindari menambah pupuk hanya berdasarkan foto; bila tersedia, '
        'gunakan uji tanah atau konsultasikan dengan petugas pertanian.',
  },
  'Powdery_Mildew': {
    'penyebab':
        'Embun tepung disebabkan oleh jamur dan dapat menyebar melalui '
        'spora.',
    'gejala':
        'Lapisan putih seperti tepung dapat terlihat pada permukaan '
        'daun, disertai perubahan warna atau daun mengering.',
    'penanganan':
        'Buang daun yang terinfeksi berat, jaga sirkulasi udara, dan '
        'hindari kondisi tajuk terlalu rapat.',
    'pencegahan':
        'Beri jarak tanam yang cukup, pantau daun secara rutin, dan '
        'bersihkan sisa tanaman yang sakit.',
    'rekomendasi':
        'Periksa apakah lapisan putih muncul pada daun lain. Buang '
        'bagian yang terinfeksi berat, tingkatkan sirkulasi udara, dan '
        'konfirmasikan penyakit sebelum menggunakan fungisida.',
  },
};

/// =======================================================
/// HASIL PREDIKSI LOKAL CNN + RANDOM FOREST
/// =======================================================

class ChiliPrediction {
  final String diseaseLabel;
  final double diseaseConfidence;
  final String? severityLabel;
  final double? severityConfidence;

  const ChiliPrediction({
    required this.diseaseLabel,
    required this.diseaseConfidence,
    required this.severityLabel,
    required this.severityConfidence,
  });

  bool get isHealthy => diseaseLabel == 'Healthy_Leaf';
}

/// =======================================================
/// HASIL PREDIKSI
/// =======================================================

class ChiliApiResult {
  final String diseaseLabel;
  final double diseaseConfidence;
  final String? severityLabel;
  final Map<String, dynamic> severityProbabilities;
  final Map<String, dynamic> knowledgeBase;
  final String geminiRecommendation;
  final String explanationSource;
  final String status;
  final String message;
  final bool isLocalResult;

  const ChiliApiResult({
    required this.diseaseLabel,
    required this.diseaseConfidence,
    required this.severityLabel,
    required this.severityProbabilities,
    required this.knowledgeBase,
    required this.geminiRecommendation,
    this.explanationSource = '',
    this.status = 'ok',
    this.message = '',
    this.isLocalResult = false,
  });

  bool get isHealthy => diseaseLabel == 'Healthy_Leaf';
  bool get isUncertain => status == 'ragu' || diseaseConfidence < 70;

  factory ChiliApiResult.fromJson(Map<String, dynamic> json) {
    final status = json['status'];
    final diseaseLabel = json['disease'];
    final confidence = json['confidence'];
    final severityLabel = json['severity'];

    if ((status != 'ok' && status != 'ragu') ||
        diseaseLabel is! String ||
        diseaseLabel.trim().isEmpty ||
        confidence is! num ||
        (severityLabel != null && severityLabel is! String)) {
      throw const FormatException(
        'Status atau data klasifikasi dari server tidak valid.',
      );
    }

    final rawConfidence = confidence.toDouble();

    if (!rawConfidence.isFinite || rawConfidence < 0 || rawConfidence > 100) {
      throw const FormatException(
        'Confidence penyakit dari server harus berada di rentang 0 sampai 100.',
      );
    }

    final confidencePercent = rawConfidence <= 1
        ? rawConfidence * 100
        : rawConfidence;

    final rawKnowledge = json['knowledge_base'];
    final knowledge = rawKnowledge is Map
        ? Map<String, dynamic>.from(rawKnowledge)
        : <String, dynamic>{};

    final rawSeverityProbabilities = json['severity_probs'];
    final Map<String, dynamic> severityProbabilities;
    if (status == 'ok') {
      final explanation = json['explanation'];
      final explanationSource = json['explanation_source'];

      if (severityLabel is! String ||
          rawSeverityProbabilities is! Map ||
          explanation is! String ||
          explanation.trim().isEmpty ||
          explanationSource is! String ||
          explanationSource.trim().isEmpty) {
        throw const FormatException(
          'Respons analisis lengkap dari server tidak valid.',
        );
      }

      severityProbabilities = Map<String, dynamic>.from(
        rawSeverityProbabilities,
      );
      const expectedSeverityClasses = {'Sehat', 'Ringan', 'Sedang', 'Berat'};

      if (!severityProbabilities.keys.toSet().containsAll(
            expectedSeverityClasses,
          ) ||
          !expectedSeverityClasses.contains(severityLabel)) {
        throw const FormatException(
          'Probabilitas severity harus memuat Sehat, Ringan, Sedang, dan Berat.',
        );
      }

      for (final entry in severityProbabilities.entries) {
        final value = entry.value;

        if (value is! num || !value.isFinite || value < 0 || value > 100) {
          throw const FormatException(
            'Probabilitas severity dari server tidak valid.',
          );
        }
      }
    } else {
      severityProbabilities = const <String, dynamic>{};
      final message = json['message'];

      if (message is! String || message.trim().isEmpty) {
        throw const FormatException(
          'Respons ragu dari server harus menyertakan pesan.',
        );
      }
    }

    final explanation = json['explanation'];
    final explanationSource = json['explanation_source'];

    return ChiliApiResult(
      diseaseLabel: diseaseLabel,
      diseaseConfidence: confidencePercent,
      severityLabel: severityLabel as String?,
      severityProbabilities: severityProbabilities,
      knowledgeBase: knowledge,
      geminiRecommendation: explanation?.toString() ?? '',
      explanationSource: explanationSource?.toString() ?? '',
      status: status as String,
      message: json['message']?.toString() ?? '',
    );
  }

  factory ChiliApiResult.fromLocalPrediction(ChiliPrediction prediction) {
    final guidance =
        _localDiseaseGuidance[prediction.diseaseLabel] ??
        const <String, String>{
          'penanganan':
              'Pantau tanaman dan konfirmasikan hasil klasifikasi '
              'sebelum melakukan tindakan.',
          'rekomendasi':
              'Panduan khusus untuk kelas ini belum tersedia. '
              'Konfirmasikan diagnosis kepada petugas pertanian.',
        };

    return ChiliApiResult(
      diseaseLabel: prediction.diseaseLabel,
      diseaseConfidence: prediction.diseaseConfidence,
      severityLabel: prediction.severityLabel,
      severityProbabilities: const {},
      knowledgeBase: guidance,
      geminiRecommendation: guidance['rekomendasi']!,
      isLocalResult: true,
    );
  }

  factory ChiliApiResult.fromLocalPredictionWithKnowledge({
    required ChiliPrediction prediction,
    required DiseaseKnowledge knowledge,
    required String recommendation,
  }) {
    return ChiliApiResult(
      diseaseLabel: prediction.diseaseLabel,
      diseaseConfidence: prediction.diseaseConfidence,
      severityLabel: prediction.severityLabel,
      severityProbabilities: const <String, dynamic>{},
      knowledgeBase: <String, dynamic>{
        'penyebab': knowledge.cause,
        'gejala': knowledge.symptoms,
        'penanganan': knowledge.treatment,
        'pencegahan': knowledge.prevention,
        'batasan_informasi': knowledge.limitation,
        'sumber': knowledge.source,
        'url_sumber': knowledge.sourceUrl,
      },
      geminiRecommendation: recommendation,
      isLocalResult: true,
    );
  }

  String _knowledgeText(List<String> keys, {String fallback = ''}) {
    for (final key in keys) {
      final value = knowledgeBase[key]?.toString().trim();

      if (value != null && value.isNotEmpty) return value;
    }

    return fallback;
  }

  String get condition => _knowledgeText([
    'condition',
    'kondisi',
    'nama_penyakit',
  ], fallback: diseaseLabel);
  String get cause => _knowledgeText(['penyebab', 'cause']);
  String get symptoms => _knowledgeText(['gejala', 'symptoms']);
  String get treatment => _knowledgeText(['penanganan', 'treatment']);
  String get prevention => _knowledgeText(['pencegahan', 'prevention']);
  String get limitation => _knowledgeText(['batasan_informasi', 'limitation']);
  String get source => _knowledgeText(['sumber', 'source']);
  String get sourceUrl => _knowledgeText(['url_sumber', 'source_url', 'url']);
}

/// =======================================================
/// STRUKTUR POHON RANDOM FOREST
/// =======================================================

class _ForestTree {
  final List<int> left;
  final List<int> right;
  final List<int> feature;
  final List<double> threshold;
  final List<List<double>> probabilities;

  const _ForestTree({
    required this.left,
    required this.right,
    required this.feature,
    required this.threshold,
    required this.probabilities,
  });

  factory _ForestTree.fromJson(Map<String, dynamic> json) {
    return _ForestTree(
      left: List<int>.from(json['left'] as List),
      right: List<int>.from(json['right'] as List),
      feature: List<int>.from(json['feature'] as List),
      threshold: (json['threshold'] as List)
          .map((value) => (value as num).toDouble())
          .toList(),
      probabilities: (json['probabilities'] as List)
          .map(
            (row) => (row as List)
                .map((value) => (value as num).toDouble())
                .toList(),
          )
          .toList(),
    );
  }

  void validate(int numberOfClasses) {
    final nodeCount = left.length;

    if (right.length != nodeCount ||
        feature.length != nodeCount ||
        threshold.length != nodeCount ||
        probabilities.length != nodeCount) {
      throw FormatException(
        'Array node pada Random Forest tidak sama panjang.',
      );
    }

    for (final row in probabilities) {
      if (row.length != numberOfClasses) {
        throw FormatException(
          'Panjang probabilitas leaf tidak sesuai jumlah kelas.',
        );
      }
    }
  }
}

/// =======================================================
/// CHILI CLASSIFIER
/// =======================================================

class ChiliClassifier {
  // Lokasi model dan asset lokal.
  static const String _cnnAsset =
      'assets/models/mobilenetv2_cabai_embedding.tflite';

  static const String _classNamesAsset = 'assets/models/class_names.json';

  static const String _forestAsset =
      'assets/models/random_forest_severity_final_flutter.json';

  // Konfigurasi model.
  static const int _inputWidth = 224;
  static const int _inputHeight = 224;
  static const int _embeddingSize = 1280;
  static const int _expectedDiseaseCount = 6;
  static const int _expectedFeatureCount = 1286;

  // Urutan harus sama dengan urutan one-hot saat training.
  static const List<String> expectedDiseaseClasses = [
    'Bacterial_Spot',
    'Cercospora_Leaf_Spot',
    'Curl_Virus',
    'Healthy_Leaf',
    'Nutrition_Deficiency',
    'Powdery_Mildew',
  ];

  Interpreter? _interpreter;

  List<String> _classNames = [];
  List<String> _severityClasses = [];
  List<_ForestTree> _forest = [];

  int? _embeddingOutputIndex;
  int? _diseaseOutputIndex;

  bool get isReady =>
      _interpreter != null &&
      _classNames.length == _expectedDiseaseCount &&
      _severityClasses.length == 3 &&
      _forest.isNotEmpty;

  // =====================================================
  // A. MEMUAT MODEL CNN + RANDOM FOREST LOKAL
  // =====================================================

  Future<void> loadModel() async {
    close();

    try {
      _interpreter = await Interpreter.fromAsset(_cnnAsset);

      final inputTensors = _interpreter!.getInputTensors();

      if (inputTensors.length != 1 ||
          !_sameShape(inputTensors.first.shape, [1, 224, 224, 3])) {
        throw FormatException(
          'Input CNN tidak sesuai. Diharapkan [1,224,224,3], '
          'didapat: ${inputTensors.map((tensor) => tensor.shape).toList()}',
        );
      }

      final outputTensors = _interpreter!.getOutputTensors();

      debugPrint('TFLite output tensors:');

      for (var i = 0; i < outputTensors.length; i++) {
        debugPrint(
          'output[$i] ${outputTensors[i].name}: '
          '${outputTensors[i].shape} '
          '(${outputTensors[i].type})',
        );
      }

      // Temukan output embedding dan klasifikasi.
      for (var i = 0; i < outputTensors.length; i++) {
        final shape = outputTensors[i].shape;
        final elementCount = shape.fold<int>(1, (a, b) => a * b);

        if (elementCount == _embeddingSize) {
          _embeddingOutputIndex = i;
        } else if (elementCount == _expectedDiseaseCount) {
          _diseaseOutputIndex = i;
        }
      }

      if (outputTensors.length != 2 ||
          _embeddingOutputIndex == null ||
          _diseaseOutputIndex == null ||
          _embeddingOutputIndex == _diseaseOutputIndex) {
        throw FormatException(
          'Output CNN harus berisi satu tensor 1280 fitur '
          'dan satu tensor 6 probabilitas penyakit.',
        );
      }

      // Muat nama kelas penyakit.
      final classNamesJson = await rootBundle.loadString(_classNamesAsset);
      _classNames = List<String>.from(jsonDecode(classNamesJson) as List);

      if (!_sameStrings(_classNames, expectedDiseaseClasses)) {
        throw FormatException('Urutan class_names.json tidak sesuai.');
      }

      // Muat Random Forest.
      final forestJsonString = await rootBundle.loadString(_forestAsset);
      final forestJson = jsonDecode(forestJsonString) as Map<String, dynamic>;

      if (forestJson['model_type'] != 'RandomForestClassifier') {
        throw FormatException('Format file Random Forest tidak dikenali.');
      }

      if ((forestJson['n_features'] as num).toInt() != _expectedFeatureCount) {
        throw FormatException(
          'Random Forest harus menerima $_expectedFeatureCount fitur.',
        );
      }

      if ((forestJson['embedding_dim'] as num).toInt() != _embeddingSize) {
        throw FormatException('Dimensi embedding Random Forest tidak sesuai.');
      }

      final jsonDiseaseClasses = List<String>.from(
        forestJson['disease_classes'] as List,
      );

      if (!_sameStrings(jsonDiseaseClasses, expectedDiseaseClasses)) {
        throw FormatException(
          'Urutan disease_classes pada JSON Random Forest tidak cocok.',
        );
      }

      _severityClasses = List<String>.from(forestJson['classes'] as List);

      const expectedSeveritySet = {'Berat', 'Ringan', 'Sedang'};

      if (_severityClasses.length != 3 ||
          _severityClasses.toSet().length != 3 ||
          !_severityClasses.toSet().containsAll(expectedSeveritySet)) {
        throw FormatException(
          'Kelas Random Forest harus Berat, Ringan, dan Sedang.',
        );
      }

      // Muat seluruh pohon Random Forest.
      final treeJsonList = forestJson['trees'] as List;
      final expectedTreeCount = (forestJson['tree_count'] as num).toInt();

      if (treeJsonList.isEmpty || treeJsonList.length != expectedTreeCount) {
        throw FormatException('Jumlah pohon Random Forest tidak cocok.');
      }

      _forest = treeJsonList
          .map((item) {
            final tree = _ForestTree.fromJson(
              Map<String, dynamic>.from(item as Map),
            );

            tree.validate(_severityClasses.length);
            return tree;
          })
          .toList(growable: false);

      debugPrint(
        'ChiliClassifier siap: ${_forest.length} pohon '
        'Random Forest dan ${_severityClasses.length} kelas.',
      );
    } catch (_) {
      close();
      rethrow;
    }
  }

  // =====================================================
  // B. PREDIKSI LOKAL CNN + RANDOM FOREST
  // =====================================================

  Future<ChiliPrediction> predict(File imageFile) async {
    if (!isReady) {
      throw StateError('Model CNN atau Random Forest belum dimuat.');
    }

    final bytes = await imageFile.readAsBytes();
    final decodedImage = img.decodeImage(bytes);

    if (decodedImage == null) {
      throw FormatException('Gambar tidak dapat dibaca.');
    }

    // Koreksi orientasi gambar.
    final orientedImage = img.bakeOrientation(decodedImage);

    final resizedImage = img.copyResize(
      orientedImage,
      width: _inputWidth,
      height: _inputHeight,
      interpolation: img.Interpolation.linear,
    );

    // Input RGB 0..255 sesuai model TFLite yang digunakan.
    final input = <List<List<List<double>>>>[
      List.generate(
        _inputHeight,
        (y) => List.generate(_inputWidth, (x) {
          final pixel = resizedImage.getPixel(x, y);
          return [pixel.r.toDouble(), pixel.g.toDouble(), pixel.b.toDouble()];
        }),
      ),
    ];

    final embeddingOutput = <List<double>>[
      List<double>.filled(_embeddingSize, 0.0),
    ];

    final diseaseOutput = <List<double>>[
      List<double>.filled(_expectedDiseaseCount, 0.0),
    ];

    _interpreter!.runForMultipleInputs(
      [input],
      {
        _embeddingOutputIndex!: embeddingOutput,
        _diseaseOutputIndex!: diseaseOutput,
      },
    );

    final embedding = embeddingOutput.first;
    final diseaseProbabilities = diseaseOutput.first;

    if (embedding.length != _embeddingSize ||
        diseaseProbabilities.length != _expectedDiseaseCount) {
      throw StateError('Ukuran output CNN tidak sesuai.');
    }

    final diseaseIndex = _argmax(diseaseProbabilities);
    final diseaseLabel = _classNames[diseaseIndex];

    final diseaseConfidence = _safeConfidence(
      diseaseProbabilities[diseaseIndex],
    );

    // Healthy tidak menggunakan Random Forest.
    if (diseaseLabel == 'Healthy_Leaf') {
      return ChiliPrediction(
        diseaseLabel: diseaseLabel,
        diseaseConfidence: diseaseConfidence,
        severityLabel: null,
        severityConfidence: null,
      );
    }

    // Bentuk one-hot penyakit.
    final diseaseOneHot = List<double>.filled(_expectedDiseaseCount, 0.0);
    diseaseOneHot[diseaseIndex] = 1.0;

    // Gabungkan embedding 1280 + one-hot 6.
    final features = <double>[...embedding, ...diseaseOneHot];

    if (features.length != _expectedFeatureCount) {
      throw StateError(
        'Random Forest menerima ${features.length} fitur, '
        'seharusnya $_expectedFeatureCount.',
      );
    }

    final severityProbabilities = _predictForestProbabilities(features);
    final severityIndex = _argmax(severityProbabilities);

    return ChiliPrediction(
      diseaseLabel: diseaseLabel,
      diseaseConfidence: diseaseConfidence,
      severityLabel: _severityClasses[severityIndex],
      severityConfidence: _safeConfidence(severityProbabilities[severityIndex]),
    );
  }

  // =====================================================
  // C. PREDIKSI PROBABILITAS RANDOM FOREST
  // =====================================================

  List<double> _predictForestProbabilities(List<double> features) {
    final accumulated = List<double>.filled(_severityClasses.length, 0.0);

    for (final tree in _forest) {
      var node = 0;
      var steps = 0;

      // Anak kiri -1 menandakan leaf.
      while (tree.left[node] != -1) {
        final featureIndex = tree.feature[node];

        if (featureIndex < 0 || featureIndex >= features.length) {
          throw StateError('Indeks fitur pohon Random Forest tidak valid.');
        }

        node = features[featureIndex] <= tree.threshold[node]
            ? tree.left[node]
            : tree.right[node];

        if (node < 0 || node >= tree.left.length) {
          throw StateError('Node pohon Random Forest tidak valid.');
        }

        steps++;

        if (steps > tree.left.length) {
          throw StateError('Traversal pohon Random Forest mengalami loop.');
        }
      }

      final leafProbabilities = tree.probabilities[node];

      for (var classIndex = 0; classIndex < accumulated.length; classIndex++) {
        accumulated[classIndex] += leafProbabilities[classIndex];
      }
    }

    for (var i = 0; i < accumulated.length; i++) {
      accumulated[i] /= _forest.length;
    }

    return accumulated;
  }

  // =====================================================
  // D. FUNGSI BANTU
  // =====================================================

  int _argmax(List<double> values) {
    if (values.isEmpty) {
      throw StateError('Output probabilitas kosong.');
    }

    var best = 0;

    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[best]) {
        best = i;
      }
    }

    return best;
  }

  double _safeConfidence(double value) {
    if (!value.isFinite) return 0.0;
    return value.clamp(0.0, 1.0) * 100.0;
  }

  bool _sameShape(List<int> a, List<int> b) {
    if (a.length != b.length) return false;

    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }

    return true;
  }

  bool _sameStrings(List<String> a, List<String> b) {
    if (a.length != b.length) return false;

    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }

    return true;
  }

  // =====================================================
  // E. MENUTUP MODEL
  // =====================================================

  void close() {
    _interpreter?.close();

    _interpreter = null;
    _classNames = [];
    _severityClasses = [];
    _forest = [];

    _embeddingOutputIndex = null;
    _diseaseOutputIndex = null;
  }
}

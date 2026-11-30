/// Parsed response DTO for the FastAPI `/predict` endpoint.
class ApiPredictionResponse {
  const ApiPredictionResponse({
    required this.diseaseLabel,
    required this.diseaseConfidence,
    required this.severityLabel,
    required this.severityProbabilities,
    required this.knowledgeBase,
    required this.explanation,
    required this.explanationSource,
    required this.status,
    required this.message,
  });

  final String diseaseLabel;
  final double diseaseConfidence;
  final String? severityLabel;
  final Map<String, dynamic> severityProbabilities;
  final Map<String, dynamic> knowledgeBase;
  final String explanation;
  final String explanationSource;
  final String status;
  final String message;
  bool get isUncertain => status == 'ragu' || diseaseConfidence < 70;

  factory ApiPredictionResponse.fromJson(Map<String, dynamic> json) {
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

    final Map<String, dynamic> severityProbabilities;
    if (status == 'ok') {
      final explanation = json['explanation'];
      final explanationSource = json['explanation_source'];
      final rawProbabilities = json['severity_probs'];
      if (severityLabel is! String ||
          rawProbabilities is! Map ||
          explanation is! String ||
          explanation.trim().isEmpty ||
          explanationSource is! String ||
          explanationSource.trim().isEmpty) {
        throw const FormatException(
          'Respons analisis lengkap dari server tidak valid.',
        );
      }

      severityProbabilities = Map<String, dynamic>.from(rawProbabilities);
      if (severityProbabilities.length != 1 ||
          !severityProbabilities.containsKey(severityLabel)) {
        throw const FormatException(
          'Probabilitas severity harus hanya memuat kelas dominan.',
        );
      }
      for (final value in severityProbabilities.values) {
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

    return ApiPredictionResponse(
      diseaseLabel: diseaseLabel,
      diseaseConfidence: confidencePercent,
      severityLabel: severityLabel as String?,
      severityProbabilities: severityProbabilities,
      knowledgeBase: knowledge,
      explanation: json['explanation']?.toString() ?? '',
      explanationSource: json['explanation_source']?.toString() ?? '',
      status: status as String,
      message: json['message']?.toString() ?? '',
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

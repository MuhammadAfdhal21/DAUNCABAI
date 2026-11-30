import 'package:equatable/equatable.dart';

import 'disease_knowledge_entity.dart';

class DetectionResult extends Equatable {
  final String diseaseLabel;
  final double diseaseConfidence;

  final String? severityLabel;
  final double? severityConfidence;
  final Map<String, double> severityProbabilities;

  final DiseaseKnowledgeEntity knowledge;

  final String recommendationText;
  final bool recommendationFromGemini;
  final String explanationSource;
  final String status;
  final String message;
  final String? warning;

  const DetectionResult({
    required this.diseaseLabel,
    required this.diseaseConfidence,
    required this.severityLabel,
    required this.severityConfidence,
    this.severityProbabilities = const <String, double>{},
    required this.knowledge,
    required this.recommendationText,
    required this.recommendationFromGemini,
    this.explanationSource = '',
    this.status = 'ok',
    this.message = '',
    this.warning,
  });

  bool get isHealthy => diseaseLabel == 'Healthy_Leaf';

  bool get isLowConfidence => diseaseConfidence < 70;
  bool get isUncertain => status == 'ragu' || isLowConfidence;

  DetectionResult copyWith({
    String? recommendationText,
    bool? recommendationFromGemini,
    String? explanationSource,
    String? warning,
    bool clearWarning = false,
  }) => DetectionResult(
    diseaseLabel: diseaseLabel,
    diseaseConfidence: diseaseConfidence,
    severityLabel: severityLabel,
    severityConfidence: severityConfidence,
    severityProbabilities: severityProbabilities,
    knowledge: knowledge,
    recommendationText: recommendationText ?? this.recommendationText,
    recommendationFromGemini:
        recommendationFromGemini ?? this.recommendationFromGemini,
    explanationSource: explanationSource ?? this.explanationSource,
    status: status,
    message: message,
    warning: clearWarning ? null : warning ?? this.warning,
  );

  @override
  List<Object?> get props => [
    diseaseLabel,
    diseaseConfidence,
    severityLabel,
    severityConfidence,
    severityProbabilities,
    knowledge,
    recommendationText,
    recommendationFromGemini,
    explanationSource,
    status,
    message,
    warning,
  ];
}

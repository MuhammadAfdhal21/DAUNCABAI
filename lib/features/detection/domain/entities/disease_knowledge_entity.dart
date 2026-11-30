import 'package:equatable/equatable.dart';

class DiseaseKnowledgeEntity extends Equatable {
  final String label;
  final String condition;
  final String cause;
  final String symptoms;
  final String treatment;
  final String prevention;
  final String limitation;
  final String source;
  final String sourceUrl;

  const DiseaseKnowledgeEntity({
    required this.label,
    required this.condition,
    required this.cause,
    required this.symptoms,
    required this.treatment,
    required this.prevention,
    required this.limitation,
    required this.source,
    required this.sourceUrl,
  });

  @override
  List<Object?> get props => [
        label,
        condition,
        cause,
        symptoms,
        treatment,
        prevention,
        limitation,
        source,
        sourceUrl,
      ];
}
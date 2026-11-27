class DiseaseKnowledge {
  final String label;
  final String condition;
  final String cause;
  final String symptoms;
  final String treatment;
  final String prevention;
  final String limitation;
  final String source;
  final String sourceUrl;

  const DiseaseKnowledge({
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

  factory DiseaseKnowledge.fromJson(Map<String, dynamic> json) {
    return DiseaseKnowledge(
      label: json['label'] as String,
      condition: json['condition'] as String,
      cause: json['cause'] as String,
      symptoms: json['symptoms'] as String,
      treatment: json['treatment'] as String,
      prevention: json['prevention'] as String,
      limitation: json['limitation'] as String,
      source: json['source'] as String,
      sourceUrl: json['source_url'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'label': label,
      'condition': condition,
      'cause': cause,
      'symptoms': symptoms,
      'treatment': treatment,
      'prevention': prevention,
      'limitation': limitation,
      'source': source,
      'source_url': sourceUrl,
    };
  }
}

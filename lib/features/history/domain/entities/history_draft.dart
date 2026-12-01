import 'package:equatable/equatable.dart';

/// Data yang dibutuhkan untuk membuat satu entri riwayat baru.
class HistoryDraft extends Equatable {
  const HistoryDraft({
    required this.imagePath,
    required this.diseaseLabel,
    required this.diseaseConfidence,
    required this.severityLabel,
    required this.recommendation,
    required this.knowledge,
  });

  final String imagePath;
  final String diseaseLabel;
  final double diseaseConfidence;
  final String severityLabel;
  final String recommendation;
  final Map<String, dynamic> knowledge;

  @override
  List<Object?> get props => [
    imagePath,
    diseaseLabel,
    diseaseConfidence,
    severityLabel,
    recommendation,
    knowledge,
  ];
}

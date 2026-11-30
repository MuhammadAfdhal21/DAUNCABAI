import 'package:dauncabai/features/auth/domain/entities/auth_user.dart';
import 'package:dauncabai/features/detection/domain/entities/detection_result.dart';
import 'package:dauncabai/features/detection/domain/entities/disease_knowledge_entity.dart';
import 'package:dauncabai/features/history/domain/entities/history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AuthUser exposes provider independent identity fields', () {
    const user = AuthUser(
      id: 'user-1',
      email: 'farmer@example.com',
      displayName: 'Petani',
      photoUrl: 'https://example.com/photo.png',
    );

    expect(user.id, 'user-1');
    expect(user.email, 'farmer@example.com');
    expect(user.displayName, 'Petani');
    expect(user.photoUrl, 'https://example.com/photo.png');
  });

  test('DetectionResult derives healthy and uncertain states', () {
    const knowledge = DiseaseKnowledgeEntity(
      label: 'Healthy_Leaf',
      condition: 'Daun sehat',
      cause: '',
      symptoms: '',
      treatment: '',
      prevention: '',
      limitation: '',
      source: '',
      sourceUrl: '',
    );
    const healthy = DetectionResult(
      diseaseLabel: 'Healthy_Leaf',
      diseaseConfidence: 88,
      severityLabel: 'Sehat',
      severityConfidence: 100,
      knowledge: knowledge,
      recommendationText: 'Perawatan rutin.',
      recommendationFromGemini: false,
    );
    const uncertain = DetectionResult(
      diseaseLabel: 'Powdery_Mildew',
      diseaseConfidence: 62,
      severityLabel: null,
      severityConfidence: null,
      knowledge: knowledge,
      recommendationText: '',
      recommendationFromGemini: false,
      status: 'ragu',
      message: 'Ambil ulang foto.',
    );

    expect(healthy.isHealthy, isTrue);
    expect(healthy.isLowConfidence, isFalse);
    expect(healthy.isUncertain, isFalse);
    expect(uncertain.isHealthy, isFalse);
    expect(uncertain.isLowConfidence, isTrue);
    expect(uncertain.isUncertain, isTrue);
    expect(healthy, equals(healthy));
    expect(knowledge.props, hasLength(9));
  });

  test('HistoryEntry compares its identity, data, and optional image path', () {
    const first = HistoryEntry(
      id: 'scan-1',
      data: {'diseaseLabel': 'Healthy_Leaf'},
      imagePath: '/local/scan.jpg',
    );
    const same = HistoryEntry(
      id: 'scan-1',
      data: {'diseaseLabel': 'Healthy_Leaf'},
      imagePath: '/local/scan.jpg',
    );

    expect(first.id, 'scan-1');
    expect(first.data['diseaseLabel'], 'Healthy_Leaf');
    expect(first.imagePath, '/local/scan.jpg');
    expect(first, equals(same));
  });
}

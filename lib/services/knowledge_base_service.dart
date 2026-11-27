import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/disease_knowledge.dart';

class KnowledgeBaseService {
  List<DiseaseKnowledge>? _items;

  Future<void> load() async {
    final raw = await rootBundle.loadString(
      'assets/knowledge_base/knowledge_base_cabai.json',
    );

    final decoded = jsonDecode(raw) as List<dynamic>;

    _items = decoded
        .map(
          (item) =>
              DiseaseKnowledge.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();

    final labels = _items!.map((item) => item.label).toList();

    if (labels.toSet().length != labels.length) {
      throw StateError('Terdapat label duplikat pada Knowledge Base.');
    }
  }

  DiseaseKnowledge getByLabel(String predictedLabel) {
    final items = _items;

    if (items == null) {
      throw StateError(
        'Knowledge Base belum dimuat. Panggil load() terlebih dahulu.',
      );
    }

    final matches = items
        .where((item) => item.label.trim() == predictedLabel.trim())
        .toList();

    if (matches.isEmpty) {
      throw StateError('Knowledge Base tidak menemukan label: $predictedLabel');
    }

    if (matches.length > 1) {
      throw StateError('Ditemukan label duplikat: $predictedLabel');
    }

    return matches.single;
  }

  List<DiseaseKnowledge> get all {
    return List.unmodifiable(_items ?? const <DiseaseKnowledge>[]);
  }
}

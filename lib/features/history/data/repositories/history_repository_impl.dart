import 'package:cloud_firestore/cloud_firestore.dart';
import '../datasources/history_data_source.dart';
import '../../domain/entities/history_entry.dart';
import '../../domain/entities/history_draft.dart';
import '../../domain/repositories/history_repository.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  HistoryRepositoryImpl(this._service);
  final HistoryDataSource _service;
  @override
  Stream<List<HistoryEntry>> watch() => _service.watchHistory().map(
    (snapshot) => snapshot.docs.map((doc) {
      final data = doc.data();
      final createdAt = data['createdAt'];
      if (createdAt is Timestamp) data['createdAt'] = createdAt.toDate();
      return HistoryEntry(
        id: doc.id,
        data: data,
        imagePath: _service.getLocalImagePath(doc.id),
      );
    }).toList(),
  );
  @override
  Future<void> save(HistoryDraft entry) => _service.save(
    imagePath: entry.imagePath,
    diseaseLabel: entry.diseaseLabel,
    diseaseConfidence: entry.diseaseConfidence,
    severityLabel: entry.severityLabel,
    recommendation: entry.recommendation,
    knowledge: entry.knowledge,
  );
  @override
  Future<void> delete(String id) => _service.deleteAt(id);
}

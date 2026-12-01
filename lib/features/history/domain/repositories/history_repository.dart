import '../entities/history_entry.dart';
import '../entities/history_draft.dart';

abstract interface class HistoryRepository {
  Stream<List<HistoryEntry>> watch();
  Future<void> save(HistoryDraft entry);
  Future<void> delete(String id);
}

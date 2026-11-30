import '../entities/history_entry.dart';

abstract interface class HistoryRepository {
  Stream<List<HistoryEntry>> watch();
  Future<void> delete(String id);
}

import '../entities/history_entry.dart';
import '../repositories/history_repository.dart';

class HistoryUseCases {
  const HistoryUseCases(this._repository);
  final HistoryRepository _repository;
  Stream<List<HistoryEntry>> watch() => _repository.watch();
  Future<void> delete(String id) => _repository.delete(id);
}

import 'package:equatable/equatable.dart';
import '../../domain/entities/history_entry.dart';

enum HistoryStatus { initial, loading, success, failure }

class HistoryState extends Equatable {
  const HistoryState({
    this.status = HistoryStatus.initial,
    this.items = const [],
    this.error,
  });
  final HistoryStatus status;
  final List<HistoryEntry> items;
  final String? error;
  @override
  List<Object?> get props => [status, items, error];
}

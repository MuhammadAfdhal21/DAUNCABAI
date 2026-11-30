import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/history_use_cases.dart';
import 'history_state.dart';

class HistoryCubit extends Cubit<HistoryState> {
  HistoryCubit(this._useCases) : super(const HistoryState());
  final HistoryUseCases _useCases;
  StreamSubscription? _subscription;
  void watch() {
    emit(const HistoryState(status: HistoryStatus.loading));
    _subscription?.cancel();
    _subscription = _useCases.watch().listen(
      (items) {
        emit(HistoryState(status: HistoryStatus.success, items: items));
      },
      onError: (Object error) => emit(
        HistoryState(status: HistoryStatus.failure, error: error.toString()),
      ),
    );
  }

  Future<void> delete(String id) async {
    try {
      await _useCases.delete(id);
    } catch (error) {
      emit(
        HistoryState(
          status: HistoryStatus.failure,
          items: state.items,
          error: error.toString(),
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await super.close();
  }
}

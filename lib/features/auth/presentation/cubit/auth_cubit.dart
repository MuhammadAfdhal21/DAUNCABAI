import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/usecases/auth_use_cases.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._useCases) : super(const AuthState()) {
    _subscription = _useCases.authStateChanges.listen(
      (user) => emit(AuthState(user: user, initialized: true)),
      onError: (Object error) =>
          emit(AuthState(error: error.toString(), initialized: true)),
    );
  }
  final AuthUseCases _useCases;
  AuthUser? get currentUser => _useCases.currentUser;
  late final StreamSubscription<AuthUser?> _subscription;
  Future<void> login(String email, String password) =>
      _run(() => _useCases.login(email, password));
  Future<void> register(String name, String email, String password) =>
      _run(() => _useCases.register(name, email, password));
  Future<void> signInWithGoogle() => _run(_useCases.signInWithGoogle);
  Future<void> logout() => _run(_useCases.logout);
  Future<void> loadProfile() async {
    try {
      emit(state.copyWith(loading: true, clearError: true));
      final profile = await _useCases.getProfile();
      emit(state.copyWith(profile: profile, loading: false));
    } catch (error) {
      emit(state.copyWith(loading: false, error: error.toString()));
    }
  }

  Future<void> updateName(String name) async {
    try {
      emit(state.copyWith(loading: true, clearError: true));
      await _useCases.updateProfileName(name);
      await loadProfile();
    } catch (error) {
      emit(state.copyWith(loading: false, error: error.toString()));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      emit(state.copyWith(loading: true, clearError: true));
      await action();
      emit(state.copyWith(loading: false));
    } catch (error) {
      emit(state.copyWith(loading: false, error: error.toString()));
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    await super.close();
  }
}

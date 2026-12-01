import 'dart:async';

import 'package:dauncabai/features/auth/domain/repositories/auth_repository.dart';
import 'package:dauncabai/features/auth/domain/usecases/auth_use_cases.dart';
import 'package:dauncabai/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:dauncabai/features/auth/presentation/cubit/auth_gate_cubit.dart';
import 'package:dauncabai/features/history/domain/entities/history_entry.dart';
import 'package:dauncabai/features/history/domain/entities/history_draft.dart';
import 'package:dauncabai/features/history/domain/repositories/history_repository.dart';
import 'package:dauncabai/features/history/domain/usecases/history_use_cases.dart';
import 'package:dauncabai/features/history/presentation/cubit/history_cubit.dart';
import 'package:dauncabai/features/history/presentation/cubit/history_state.dart';
import 'package:dauncabai/features/home/presentation/cubit/home_cubit.dart';
import 'package:dauncabai/features/home/presentation/cubit/welcome_cubit.dart';
import 'package:dauncabai/features/auth/domain/entities/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthCubit', () {
    late _FakeAuthRepository repository;
    late StreamController<AuthUser?> authEvents;
    late AuthCubit cubit;

    setUp(() {
      repository = _FakeAuthRepository();
      authEvents = StreamController<AuthUser?>.broadcast();
      repository.events = authEvents.stream;
      cubit = AuthCubit(AuthUseCases(repository));
    });

    tearDown(() async {
      await cubit.close();
      await authEvents.close();
    });

    test(
      'reflects the first auth event as initialized signed-out state',
      () async {
        authEvents.add(null);
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.initialized, isTrue);
        expect(cubit.state.user, isNull);
      },
    );

    test('routes auth actions through use cases and clears loading', () async {
      await cubit.login('a@example.com', 'secret');
      await cubit.register('A', 'a@example.com', 'secret');
      await cubit.signInWithGoogle();
      await cubit.logout();

      expect(repository.actions, ['login', 'register', 'google', 'logout']);
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.error, isNull);
    });

    test('publishes auth errors in state', () async {
      repository.failure = StateError('login failed');

      await cubit.login('a@example.com', 'bad');

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.error, contains('login failed'));
    });

    test('loads and updates profile through the auth use case', () async {
      await cubit.loadProfile();
      expect(cubit.state.profile?['nama'], 'Syaula');

      await cubit.updateName('Nama Baru');

      expect(repository.updatedName, 'Nama Baru');
      expect(cubit.state.profile?['nama'], 'Nama Baru');
      expect(cubit.state.loading, isFalse);
    });
  });

  group('HistoryCubit', () {
    late _FakeHistoryRepository repository;
    late StreamController<List<HistoryEntry>> historyEvents;
    late HistoryCubit cubit;

    setUp(() {
      repository = _FakeHistoryRepository();
      historyEvents = StreamController<List<HistoryEntry>>.broadcast();
      repository.events = historyEvents.stream;
      cubit = HistoryCubit(HistoryUseCases(repository));
    });

    tearDown(() async {
      await cubit.close();
      await historyEvents.close();
    });

    test('watches and publishes history entries', () async {
      cubit.watch();
      expect(cubit.state.status, HistoryStatus.loading);
      historyEvents.add(const [
        HistoryEntry(id: '1', data: {'diseaseLabel': 'Powdery_Mildew'}),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, HistoryStatus.success);
      expect(cubit.state.items.single.id, '1');
    });

    test('publishes stream errors', () async {
      cubit.watch();
      historyEvents.addError(Exception('firestore unavailable'));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, HistoryStatus.failure);
      expect(cubit.state.error, contains('firestore unavailable'));
    });

    test('deletes through use case and reports delete failures', () async {
      await cubit.delete('entry-1');
      expect(repository.deleted, 'entry-1');

      repository.failure = Exception('delete denied');
      await cubit.delete('entry-2');
      expect(cubit.state.status, HistoryStatus.failure);
      expect(cubit.state.error, contains('delete denied'));
    });
  });

  test('HomeCubit selects a typed tab', () async {
    final cubit = HomeCubit();
    cubit.selectTab(HomeTab.history);
    expect(cubit.state, HomeTab.history);
    await cubit.close();
  });

  test('AuthGateCubit switches between welcome and login screens', () async {
    final cubit = AuthGateCubit();
    expect(cubit.state, AuthGateScreen.welcome);
    cubit.showLogin();
    expect(cubit.state, AuthGateScreen.login);
    cubit.showWelcome();
    expect(cubit.state, AuthGateScreen.welcome);
    await cubit.close();
  });

  test('WelcomeCubit advances and ignores out of range pages', () async {
    final cubit = WelcomeCubit();
    expect(cubit.state, WelcomeSlide.brand);
    cubit.nextPage();
    expect(cubit.state, WelcomeSlide.features);
    cubit.nextPage();
    expect(cubit.state, WelcomeSlide.features);
    cubit.setPage(-1);
    expect(cubit.state, WelcomeSlide.features);
    await cubit.close();
  });
}

class _FakeAuthRepository implements AuthRepository {
  Stream<AuthUser?> events = const Stream.empty();
  final List<String> actions = [];
  Object? failure;
  String? updatedName;
  Map<String, dynamic> profile = {'nama': 'Syaula'};

  @override
  Stream<AuthUser?> get authStateChanges => events;
  @override
  AuthUser? get currentUser => null;
  @override
  Future<void> login({required String email, required String password}) async {
    actions.add('login');
    if (failure case final error?) throw error;
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async => actions.add('register');
  @override
  Future<void> signInWithGoogle() async => actions.add('google');
  @override
  Future<void> logout() async => actions.add('logout');
  @override
  Future<Map<String, dynamic>?> getProfile() async => profile;
  @override
  Future<void> updateProfileName(String name) async {
    updatedName = name;
    profile = {'nama': name};
  }
}

class _FakeHistoryRepository implements HistoryRepository {
  Stream<List<HistoryEntry>> events = const Stream.empty();
  String? deleted;
  Object? failure;

  @override
  Stream<List<HistoryEntry>> watch() => events;
  @override
  Future<void> save(HistoryDraft entry) async {}
  @override
  Future<void> delete(String id) async {
    if (failure case final error?) throw error;
    deleted = id;
  }
}

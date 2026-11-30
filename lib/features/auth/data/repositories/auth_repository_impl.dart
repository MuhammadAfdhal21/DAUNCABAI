import 'package:firebase_auth/firebase_auth.dart';

import '../datasources/firebase_auth_data_source.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._service);
  final FirebaseAuthDataSource _service;

  @override
  Stream<AuthUser?> get authStateChanges =>
      _service.authStateChanges.map(_toEntity);
  @override
  AuthUser? get currentUser => _toEntity(_service.currentUser);

  AuthUser? _toEntity(User? user) => user == null
      ? null
      : AuthUser(
          id: user.uid,
          email: user.email,
          displayName: user.displayName,
          photoUrl: user.photoURL,
        );
  @override
  Future<void> login({required String email, required String password}) =>
      _guard(() => _service.login(email: email, password: password));
  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) => _guard(
    () => _service.register(nama: name, email: email, password: password),
  );
  @override
  Future<void> signInWithGoogle() => _guard(_service.signInWithGoogle);
  @override
  Future<void> logout() => _guard(_service.logout);
  @override
  Future<Map<String, dynamic>?> getProfile() async {
    try {
      return await _service.getUserProfile();
    } catch (error) {
      throw Exception(FirebaseAuthDataSource.errorMessage(error));
    }
  }

  @override
  Future<void> updateProfileName(String name) =>
      _guard(() => _service.updateProfileName(name));

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      throw Exception(FirebaseAuthDataSource.errorMessage(error));
    }
  }
}

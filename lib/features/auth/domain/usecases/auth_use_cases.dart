import '../repositories/auth_repository.dart';
import '../entities/auth_user.dart';

class AuthUseCases {
  const AuthUseCases(this._repository);
  final AuthRepository _repository;
  Stream<AuthUser?> get authStateChanges => _repository.authStateChanges;
  AuthUser? get currentUser => _repository.currentUser;
  Future<void> login(String email, String password) =>
      _repository.login(email: email, password: password);
  Future<void> register(String name, String email, String password) =>
      _repository.register(name: name, email: email, password: password);
  Future<void> signInWithGoogle() => _repository.signInWithGoogle();
  Future<void> logout() => _repository.logout();
  Future<Map<String, dynamic>?> getProfile() => _repository.getProfile();
  Future<void> updateProfileName(String name) =>
      _repository.updateProfileName(name);
}

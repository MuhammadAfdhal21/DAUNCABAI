import '../entities/auth_user.dart';

abstract interface class AuthRepository {
  Stream<AuthUser?> get authStateChanges;
  AuthUser? get currentUser;
  Future<void> login({required String email, required String password});
  Future<void> register({
    required String name,
    required String email,
    required String password,
  });
  Future<void> signInWithGoogle();
  Future<void> logout();
  Future<Map<String, dynamic>?> getProfile();
  Future<void> updateProfileName(String name);
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  // Digunakan untuk simulasi status login pada widget test.
  final Stream<User?>? _authStateChangesOverride;

  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Stream<User?>? authStateChangesOverride,
  }) : _auth = auth,
       _firestore = firestore,
       _authStateChangesOverride = authStateChangesOverride;

  FirebaseAuth get _firebaseAuth {
    return _auth ?? FirebaseAuth.instance;
  }

  FirebaseFirestore get _database {
    return _firestore ?? FirebaseFirestore.instance;
  }

  // Memantau perubahan status login.
  Stream<User?> get authStateChanges {
    return _authStateChangesOverride ?? _firebaseAuth.authStateChanges();
  }

  // Mengambil pengguna yang sedang login.
  User? get currentUser => _firebaseAuth.currentUser;

  // Registrasi pengguna baru.
  Future<void> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Registrasi akun gagal.');
    }

    try {
      await user.updateDisplayName(nama.trim());

      // Menyimpan profil ke Cloud Firestore.
      await _database.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'nama': nama.trim(),
        'email': normalizedEmail,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      try {
        await user.delete();
      } catch (_) {
        await _firebaseAuth.signOut();
      }

      rethrow;
    }
  }

  // Login menggunakan email dan password.
  Future<void> login({required String email, required String password}) async {
    await _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  // Logout pengguna.
  Future<void> logout() async {
    await _firebaseAuth.signOut();
  }

  // Mengambil Firebase ID Token berbentuk JWT.
  Future<String?> getIdToken({bool forceRefresh = false}) async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      return null;
    }

    return user.getIdToken(forceRefresh);
  }

  // Mengambil profil pengguna dari Firestore.
  Future<Map<String, dynamic>?> getUserProfile() async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      return null;
    }

    final document = await _database.collection('users').doc(user.uid).get();

    return document.data();
  }

  // Mengubah error Firebase menjadi pesan yang mudah dipahami.
  static String errorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'Email sudah digunakan oleh akun lain.';

        case 'invalid-email':
          return 'Format email tidak valid.';

        case 'weak-password':
          return 'Password terlalu lemah. Gunakan minimal 8 karakter.';

        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email atau password yang dimasukkan salah.';

        case 'user-disabled':
          return 'Akun ini telah dinonaktifkan.';

        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba kembali nanti.';

        case 'network-request-failed':
          return 'Tidak dapat terhubung. Periksa koneksi internet.';

        case 'operation-not-allowed':
          return 'Login Email/Password belum diaktifkan di Firebase.';

        default:
          return 'Autentikasi gagal. Silakan coba kembali.';
      }
    }

    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Akses database ditolak. Periksa Firestore Security Rules.';

        case 'unavailable':
          return 'Database tidak dapat dihubungi. Periksa internet.';

        default:
          return 'Gagal mengakses database pengguna.';
      }
    }

    return 'Terjadi kesalahan. Silakan coba kembali.';
  }
}

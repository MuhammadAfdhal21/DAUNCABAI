import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  // Digunakan untuk simulasi status login pada widget test.
  final Stream<User?>? _authStateChangesOverride;

  // GoogleSignIn menggunakan singleton dan hanya diinisialisasi sekali.
  static Future<void>? _googleSignInInitialization;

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

  // Inisialisasi Google Sign-In satu kali.
  Future<void> _initializeGoogleSignIn() async {
    _googleSignInInitialization ??= GoogleSignIn.instance.initialize();

    await _googleSignInInitialization;
  }

  // Registrasi menggunakan email dan password.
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

  // Login menggunakan akun Google dan Firebase Authentication.
  Future<void> signInWithGoogle() async {
    await _initializeGoogleSignIn();

    // Menampilkan pemilihan akun Google.
    final googleUser = await GoogleSignIn.instance.authenticate();

    // Mengambil Google ID Token.
    final googleAuthentication = googleUser.authentication;

    final idToken = googleAuthentication.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Google ID Token tidak ditemukan.',
      );
    }

    // Mengubah Google ID Token menjadi kredensial Firebase.
    final googleCredential = GoogleAuthProvider.credential(idToken: idToken);

    // Login atau membuat akun Firebase Authentication.
    final userCredential = await _firebaseAuth.signInWithCredential(
      googleCredential,
    );

    final user = userCredential.user;

    if (user == null) {
      throw Exception('Login Google gagal.');
    }

    // Mengambil nama pengguna dari akun Google.
    final displayName = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim()
        : (googleUser.displayName ?? '').trim();

    final nama = displayName.isEmpty ? 'Pengguna' : displayName;

    // Memperbarui nama profil Firebase apabila belum tersedia.
    if ((user.displayName ?? '').trim().isEmpty && displayName.isNotEmpty) {
      await user.updateDisplayName(displayName);
    }

    // Menyimpan profil ke Firestore berdasarkan UID Firebase.
    final userRef = _database.collection('users').doc(user.uid);

    final existingProfile = await userRef.get();

    final profileData = <String, dynamic>{
      'uid': user.uid,
      'nama': nama,
      'email': user.email ?? googleUser.email,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // createdAt hanya ditambahkan untuk pengguna baru.
    if (!existingProfile.exists) {
      profileData['createdAt'] = FieldValue.serverTimestamp();
    }

    await userRef.set(profileData, SetOptions(merge: true));
  }

  // Logout pengguna dari Firebase dan Google.
  Future<void> logout() async {
    await _firebaseAuth.signOut();

    // Keluar dari sesi Google apabila Google Sign-In
    // sebelumnya sudah pernah diinisialisasi.
    final initialization = _googleSignInInitialization;

    if (initialization != null) {
      try {
        await initialization;
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Firebase sudah berhasil mengakhiri sesi pengguna.
      }
    }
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

  // Mengubah error menjadi pesan yang mudah dipahami.
  static String errorMessage(Object error) {
    if (error is GoogleSignInException) {
      switch (error.code) {
        case GoogleSignInExceptionCode.canceled:
          return 'Login Google dibatalkan.';

        case GoogleSignInExceptionCode.clientConfigurationError:
          return 'Konfigurasi Google Sign-In belum benar. Periksa Firebase dan OAuth.';

        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'Layanan Google Sign-In tidak tersedia atau belum dikonfigurasi.';

        case GoogleSignInExceptionCode.uiUnavailable:
          return 'Tampilan login Google tidak dapat dibuka.';

        default:
          return 'Login Google gagal. Silakan coba kembali.';
      }
    }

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
          return 'Email, password, atau kredensial yang dimasukkan tidak valid.';

        case 'account-exists-with-different-credential':
          return 'Email sudah terdaftar menggunakan metode login lain.';

        case 'user-disabled':
          return 'Akun ini telah dinonaktifkan.';

        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba kembali nanti.';

        case 'network-request-failed':
          return 'Tidak dapat terhubung. Periksa koneksi internet.';

        case 'operation-not-allowed':
          return 'Metode login belum diaktifkan di Firebase.';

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

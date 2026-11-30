import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class FirebaseAuthDataSource {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  // Digunakan untuk simulasi status login pada widget test.
  final Stream<User?>? _authStateChangesOverride;

  // Google Sign-In hanya diinisialisasi satu kali.
  static Future<void>? _googleSignInInitialization;

  FirebaseAuthDataSource({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Stream<User?>? authStateChangesOverride,
  }) : _auth = auth,
       _firestore = firestore,
       _authStateChangesOverride = authStateChangesOverride;

  // Firebase Authentication instance.
  FirebaseAuth get _firebaseAuth {
    return _auth ?? FirebaseAuth.instance;
  }

  // Cloud Firestore instance.
  FirebaseFirestore get _database {
    return _firestore ?? FirebaseFirestore.instance;
  }

  // Memantau perubahan status login.
  Stream<User?> get authStateChanges {
    return _authStateChangesOverride ?? _firebaseAuth.authStateChanges();
  }

  // Mengambil pengguna yang sedang login.
  User? get currentUser {
    return _firebaseAuth.currentUser;
  }

  // ============================================================
  // GOOGLE SIGN-IN INITIALIZATION
  // ============================================================

  Future<void> _initializeGoogleSignIn() async {
    _googleSignInInitialization ??= GoogleSignIn.instance.initialize();

    await _googleSignInInitialization;
  }

  // ============================================================
  // REGISTER EMAIL & PASSWORD
  // ============================================================

  Future<void> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    final normalizedName = nama.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Nama tidak boleh kosong.');
    }

    if (normalizedEmail.isEmpty) {
      throw ArgumentError('Email tidak boleh kosong.');
    }

    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Registrasi akun gagal.');
    }

    try {
      // Simpan nama ke Firebase Authentication.
      await user.updateDisplayName(normalizedName);

      // Buat dokumen profil di Firestore.
      await _database.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'nama': normalizedName,
        'email': normalizedEmail,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // Batalkan akun jika proses registrasi profil gagal.
      try {
        await user.delete();
      } catch (_) {
        await _firebaseAuth.signOut();
      }

      rethrow;
    }
  }

  // ============================================================
  // LOGIN EMAIL & PASSWORD
  // ============================================================

  Future<void> login({required String email, required String password}) async {
    await _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  // ============================================================
  // LOGIN GOOGLE
  // ============================================================

  Future<void> signInWithGoogle() async {
    await _initializeGoogleSignIn();

    final googleUser = await GoogleSignIn.instance.authenticate();

    final googleAuthentication = googleUser.authentication;
    final idToken = googleAuthentication.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Google ID Token tidak ditemukan.',
      );
    }

    final googleCredential = GoogleAuthProvider.credential(idToken: idToken);

    final userCredential = await _firebaseAuth.signInWithCredential(
      googleCredential,
    );

    final user = userCredential.user;

    if (user == null) {
      throw Exception('Login Google gagal.');
    }

    final displayName = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim()
        : (googleUser.displayName ?? '').trim();

    final nama = displayName.isNotEmpty ? displayName : 'Pengguna';

    if ((user.displayName ?? '').trim().isEmpty && displayName.isNotEmpty) {
      await user.updateDisplayName(displayName);
    }

    final userRef = _database.collection('users').doc(user.uid);

    final existingProfile = await userRef.get();

    final profileData = <String, dynamic>{
      'uid': user.uid,
      'nama': nama,
      'email': user.email ?? googleUser.email,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // createdAt hanya dibuat ketika dokumen belum tersedia.
    if (!existingProfile.exists) {
      profileData['createdAt'] = FieldValue.serverTimestamp();
    }

    await userRef.set(profileData, SetOptions(merge: true));
  }

  // ============================================================
  // UPDATE PROFILE NAME
  // ============================================================

  Future<void> updateProfileName(String nama) async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      throw StateError('Pengguna belum login.');
    }

    final normalizedName = nama.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Nama tidak boleh kosong.');
    }

    final userRef = _database.collection('users').doc(user.uid);

    final previousName = user.displayName;

    // Perbarui nama di Firebase Authentication.
    await user.updateDisplayName(normalizedName);

    try {
      // Periksa apakah dokumen profil tersedia.
      final existingProfile = await userRef.get();

      final profileData = <String, dynamic>{
        'uid': user.uid,
        'nama': normalizedName,
        'email': user.email,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Buat createdAt hanya jika dokumen belum ada.
      if (!existingProfile.exists) {
        profileData['createdAt'] = FieldValue.serverTimestamp();
      }

      // Simpan perubahan ke Firestore tanpa menghapus
      // field lain yang sudah tersedia.
      await userRef.set(profileData, SetOptions(merge: true));
    } catch (e) {
      // Jika Firestore gagal, coba pulihkan nama
      // Firebase Authentication.
      try {
        await user.updateDisplayName(previousName);
      } catch (_) {
        // Pertahankan error utama.
      }

      rethrow;
    }
  }

  // ============================================================
  // RESET PASSWORD
  // ============================================================

  Future<void> sendPasswordResetEmail() async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      throw StateError('Pengguna belum login.');
    }

    final email = user.email;

    if (email == null || email.isEmpty) {
      throw StateError('Email akun tidak tersedia.');
    }

    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> logout() async {
    await _firebaseAuth.signOut();

    final initialization = _googleSignInInitialization;

    if (initialization != null) {
      try {
        await initialization;

        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Firebase sudah berhasil mengakhiri sesi.
      }
    }
  }

  // ============================================================
  // FIREBASE ID TOKEN
  // ============================================================

  Future<String?> getIdToken({bool forceRefresh = false}) async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      return null;
    }

    return user.getIdToken(forceRefresh);
  }

  // ============================================================
  // GET USER PROFILE FROM FIRESTORE
  // ============================================================

  Future<Map<String, dynamic>?> getUserProfile() async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      return null;
    }

    final document = await _database.collection('users').doc(user.uid).get();

    return document.data();
  }

  // ============================================================
  // ERROR MESSAGE
  // ============================================================

  static String errorMessage(Object error) {
    // Google Sign-In error.
    if (error is GoogleSignInException) {
      switch (error.code) {
        case GoogleSignInExceptionCode.canceled:
          return 'Login Google dibatalkan.';

        case GoogleSignInExceptionCode.clientConfigurationError:
          return 'Konfigurasi Google Sign-In belum benar.';

        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'Layanan Google Sign-In belum dikonfigurasi.';

        case GoogleSignInExceptionCode.uiUnavailable:
          return 'Tampilan login Google tidak dapat dibuka.';

        default:
          return 'Login Google gagal. Silakan coba kembali.';
      }
    }

    // Firebase Authentication error.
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
          return 'Email, password, atau kredensial tidak valid.';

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

    // Cloud Firestore dan Firebase error.
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Akses database ditolak. Periksa Firestore Security Rules.';

        case 'unavailable':
          return 'Database tidak dapat dihubungi. Periksa koneksi internet atau DNS.';

        case 'not-found':
          return 'Data profil pengguna tidak ditemukan.';

        case 'failed-precondition':
          return 'Operasi database belum memenuhi persyaratan.';

        default:
          return 'Gagal mengakses layanan Firebase.';
      }
    }

    // Validasi input.
    if (error is ArgumentError) {
      return error.message?.toString() ?? 'Data yang dimasukkan tidak valid.';
    }

    if (error is StateError) {
      return error.message;
    }

    return 'Terjadi kesalahan. Silakan coba kembali.';
  }
}

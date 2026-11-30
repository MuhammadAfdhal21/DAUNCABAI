import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

class HistoryDataSource {
  // Box baru untuk indeks foto lokal.
  // Box lama chilicare_history tetap dipertahankan sebagai arsip.
  static const String imageBoxName = 'chilicare_history_images_v2';

  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  late Box<Map> _imageBox;

  bool _initialized = false;

  HistoryDataSource({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth,
      _firestore = firestore;

  FirebaseAuth get _firebaseAuth => _auth ?? FirebaseAuth.instance;

  FirebaseFirestore get _database => _firestore ?? FirebaseFirestore.instance;

  String? get currentUserId => _firebaseAuth.currentUser?.uid;

  // Inisialisasi indeks gambar lokal menggunakan Hive.
  Future<void> init() async {
    if (Hive.isBoxOpen(imageBoxName)) {
      _imageBox = Hive.box<Map>(imageBoxName);
    } else {
      _imageBox = await Hive.openBox<Map>(imageBoxName);
    }

    _initialized = true;
  }

  bool get isInitialized => _initialized;

  // Koleksi riwayat khusus UID pengguna.
  CollectionReference<Map<String, dynamic>> _historyCollection(String uid) {
    return _database.collection('users').doc(uid).collection('history');
  }

  // Memantau perubahan riwayat akun secara real-time.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchHistory() {
    final uid = currentUserId;

    if (uid == null) {
      return const Stream.empty();
    }

    return _historyCollection(
      uid,
    ).orderBy('createdAt', descending: true).snapshots();
  }

  // Mengambil seluruh riwayat akun.
  Future<List<Map<String, dynamic>>> getAll() async {
    final uid = currentUserId;

    if (uid == null) {
      return [];
    }

    final snapshot = await _historyCollection(
      uid,
    ).orderBy('createdAt', descending: true).get();

    return snapshot.docs.map((document) {
      return {...document.data(), 'id': document.id};
    }).toList();
  }

  // Mendapatkan lokasi foto lokal berdasarkan UID dan ID riwayat.
  String? getLocalImagePath(String historyId) {
    if (!_initialized) {
      return null;
    }

    final uid = currentUserId;

    if (uid == null) {
      return null;
    }

    final record = _imageBox.get(historyId);

    if (record == null) {
      return null;
    }

    // Pastikan gambar memang milik akun yang sedang login.
    if (record['ownerUid']?.toString() != uid) {
      return null;
    }

    final path = record['imagePath']?.toString();

    if (path == null || path.isEmpty) {
      return null;
    }

    return path;
  }

  // Menyalin foto ke direktori permanen perangkat.
  Future<File> _saveImageLocally({
    required File source,
    required String uid,
    required String historyId,
  }) async {
    final directory = await getApplicationDocumentsDirectory();

    final fileName = source.uri.pathSegments.last;
    final dotIndex = fileName.lastIndexOf('.');

    final extension = dotIndex >= 0
        ? fileName.substring(dotIndex + 1).toLowerCase()
        : 'jpg';

    // Android gallery images can retain camera formats such as HEIC even
    // though the backend successfully decodes and analyzes the image bytes.
    const allowedExtensions = {
      'jpg',
      'jpeg',
      'jpe',
      'jfif',
      'png',
      'webp',
      'gif',
      'bmp',
      'tif',
      'tiff',
      'heic',
      'heif',
      'avif',
    };

    if (!allowedExtensions.contains(extension)) {
      throw Exception('Format gambar tidak didukung.');
    }

    final imageDirectory = Directory(
      '${directory.path}/chilicare_history_images/$uid',
    );

    if (!await imageDirectory.exists()) {
      await imageDirectory.create(recursive: true);
    }

    final savedImage = await source.copy(
      '${imageDirectory.path}/$historyId.$extension',
    );

    return savedImage;
  }

  // Menyimpan informasi hasil deteksi ke Firestore
  // dan foto ke penyimpanan lokal.
  Future<void> save({
    required String imagePath,
    required String diseaseLabel,
    required double diseaseConfidence,
    required String severityLabel,
    required String recommendation,
    required Map<String, dynamic> knowledge,
  }) async {
    if (!_initialized) {
      throw StateError('HistoryDataSource belum diinisialisasi.');
    }

    final user = _firebaseAuth.currentUser;

    if (user == null) {
      throw StateError('Pengguna harus login sebelum menyimpan riwayat.');
    }

    final uid = user.uid;
    final source = File(imagePath);

    if (!await source.exists()) {
      throw FileSystemException('File gambar tidak ditemukan.', imagePath);
    }

    // Membuat ID dokumen sebelum menyimpan foto.
    final historyDocument = _historyCollection(uid).doc();
    final historyId = historyDocument.id;

    File? savedImage;

    try {
      // 1. Salin foto ke penyimpanan lokal permanen.
      savedImage = await _saveImageLocally(
        source: source,
        uid: uid,
        historyId: historyId,
      );

      // 2. Simpan indeks foto di Hive.
      await _imageBox.put(historyId, {
        'ownerUid': uid,
        'imagePath': savedImage.path,
      });

      // 3. Simpan informasi hasil deteksi ke Firestore.
      // File gambar tidak diunggah ke Firestore.
      await historyDocument.set({
        'ownerUid': uid,
        'diseaseLabel': diseaseLabel,
        'diseaseConfidence': diseaseConfidence,
        'severityLabel': severityLabel,
        'recommendation': recommendation,
        'knowledge': knowledge,
        'createdAt': FieldValue.serverTimestamp(),
        'createdAtLocal': DateTime.now().toIso8601String(),
      });

      debugPrint('Riwayat berhasil disimpan untuk UID $uid.');
    } catch (e) {
      // Membersihkan indeks lokal dan salinan foto
      // apabila penyimpanan Firestore gagal.
      try {
        await _imageBox.delete(historyId);
      } catch (_) {}

      try {
        if (savedImage != null && await savedImage.exists()) {
          await savedImage.delete();
        }
      } catch (_) {}

      debugPrint('Gagal menyimpan riwayat: $e');
      rethrow;
    }
  }

  // Menghapus riwayat milik akun yang sedang login.
  Future<void> deleteAt(String historyId) async {
    final uid = currentUserId;

    if (uid == null) {
      throw StateError('Silakan login untuk menghapus riwayat.');
    }

    final documentReference = _historyCollection(uid).doc(historyId);

    final document = await documentReference.get();

    if (document.exists) {
      final data = document.data()!;

      // Pastikan pemilik dokumen sesuai dengan UID.
      if (data['ownerUid'] != uid) {
        throw StateError('Kamu tidak memiliki akses ke riwayat ini.');
      }

      // Hapus dokumen cloud milik pengguna.
      await documentReference.delete();
    }

    // Hapus indeks foto lokal dan file gambar.
    final localRecord = _imageBox.get(historyId);

    if (localRecord != null && localRecord['ownerUid']?.toString() == uid) {
      final imagePath = localRecord['imagePath']?.toString();

      if (imagePath != null && imagePath.isNotEmpty) {
        final imageFile = File(imagePath);

        if (await imageFile.exists()) {
          await imageFile.delete();
        }
      }

      await _imageBox.delete(historyId);
    }

    debugPrint('Riwayat $historyId berhasil dihapus.');
  }

  // Menghapus seluruh riwayat akun yang sedang login.
  Future<void> clearAll() async {
    final uid = currentUserId;

    if (uid == null) {
      throw StateError('Pengguna belum login.');
    }

    final snapshot = await _historyCollection(uid).get();

    for (final document in snapshot.docs) {
      await deleteAt(document.id);
    }
  }

  // Hive box tetap terbuka selama aplikasi berjalan.
  // Jangan menutup box global ketika halaman riwayat ditutup.
  Future<void> close() async {
    // Tidak ada tindakan.
  }
}

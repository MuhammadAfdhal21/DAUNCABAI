import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

class HistoryService {
  static const String boxName = 'chilicare_history';

  late Box<Map> _box;

  // Inisialisasi penyimpanan Hive.
  Future<void> init() async {
    if (Hive.isBoxOpen(boxName)) {
      _box = Hive.box<Map>(boxName);
    } else {
      _box = await Hive.openBox<Map>(boxName);
    }
  }

  // Memeriksa apakah penyimpanan sudah siap.
  bool get isInitialized => Hive.isBoxOpen(boxName);

  // Memantau perubahan riwayat secara otomatis.
  ValueListenable<Box<Map>> get listenable {
    return _box.listenable();
  }

  // Mengambil seluruh data riwayat.
  List<Map<String, dynamic>> getAll() {
    final values = _box.values.map((e) {
      return Map<String, dynamic>.from(e);
    }).toList();

    values.sort((a, b) {
      final dateA = DateTime.tryParse(a['createdAt']?.toString() ?? '');

      final dateB = DateTime.tryParse(b['createdAt']?.toString() ?? '');

      return (dateB ?? DateTime(2000)).compareTo(dateA ?? DateTime(2000));
    });

    return values;
  }

  // Menyimpan hasil deteksi dan gambar ke perangkat.
  Future<void> save({
    required String imagePath,
    required String diseaseLabel,
    required double diseaseConfidence,
    required String severityLabel,
    required String recommendation,
    required Map<String, dynamic> knowledge,
  }) async {
    if (!isInitialized) {
      throw StateError('HistoryService belum diinisialisasi.');
    }

    final source = File(imagePath);

    if (!await source.exists()) {
      throw FileSystemException('File gambar tidak ditemukan.', imagePath);
    }

    // Membuat direktori penyimpanan gambar.
    final directory = await getApplicationDocumentsDirectory();

    final imageDirectory = Directory(
      '${directory.path}/chilicare_history_images',
    );

    if (!await imageDirectory.exists()) {
      await imageDirectory.create(recursive: true);
    }

    // Mengambil ekstensi file gambar.
    final fileName = source.uri.pathSegments.last;
    final dotIndex = fileName.lastIndexOf('.');

    final extension = dotIndex >= 0 ? fileName.substring(dotIndex + 1) : 'jpg';

    // Membuat nama file unik.
    final timestamp = DateTime.now();

    final savedImage = await source.copy(
      '${imageDirectory.path}/'
      '${timestamp.microsecondsSinceEpoch}.$extension',
    );

    try {
      // Menyimpan informasi deteksi ke Hive.
      await _box.add({
        'createdAt': timestamp.toIso8601String(),
        'imagePath': savedImage.path,
        'diseaseLabel': diseaseLabel,
        'diseaseConfidence': diseaseConfidence,
        'severityLabel': severityLabel,
        'recommendation': recommendation,
        'knowledge': knowledge,
      });

      debugPrint('Riwayat ChiliCare berhasil disimpan.');
    } catch (e) {
      // Menghapus salinan gambar jika penyimpanan Hive gagal.
      if (await savedImage.exists()) {
        await savedImage.delete();
      }

      rethrow;
    }
  }

  // Menghapus riwayat berdasarkan key Hive.
  Future<void> deleteAt(int key) async {
    final record = _box.get(key);

    if (record == null) return;

    final imagePath = record['imagePath']?.toString();

    // Menghapus file gambar.
    if (imagePath != null && imagePath.isNotEmpty) {
      final imageFile = File(imagePath);

      if (await imageFile.exists()) {
        await imageFile.delete();
      }
    }

    // Menghapus data riwayat dari Hive.
    await _box.delete(key);

    debugPrint('Riwayat ChiliCare berhasil dihapus.');
  }

  // Menghapus seluruh riwayat.
  Future<void> clearAll() async {
    final keys = _box.keys.toList();

    for (final key in keys) {
      if (key is int) {
        await deleteAt(key);
      }
    }
  }

  // Menutup penyimpanan Hive.
  Future<void> close() async {
    if (Hive.isBoxOpen(boxName)) {
      await _box.close();
    }
  }
}

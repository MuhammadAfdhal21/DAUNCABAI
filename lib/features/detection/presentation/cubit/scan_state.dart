import 'dart:io';

import 'package:equatable/equatable.dart';

import '../../domain/entities/detection_result.dart';

sealed class ScanState extends Equatable {
  const ScanState();

  @override
  List<Object?> get props => [];
}

/// Kondisi awal: belum ada gambar yang dipilih.
final class ScanInitial extends ScanState {
  const ScanInitial();
}

/// Gambar sudah dipilih dan siap dianalisis.
final class ScanImageSelected extends ScanState {
  final File image;

  const ScanImageSelected({required this.image});

  @override
  List<Object?> get props => [image.path];
}

/// Backend sedang menganalisis gambar.
final class ScanLoading extends ScanState {
  final File image;

  const ScanLoading({required this.image});

  @override
  List<Object?> get props => [image.path];
}

/// Analisis berhasil.
final class ScanSuccess extends ScanState {
  final File image;
  final DetectionResult result;
  final bool historySaved;

  const ScanSuccess({
    required this.image,
    required this.result,
    required this.historySaved,
  });

  @override
  List<Object?> get props => [image.path, result, historySaved];
}

/// Confidence rendah; pengguna diminta mengambil ulang foto.
final class ScanUncertain extends ScanState {
  final File image;
  final String message;

  const ScanUncertain({required this.image, required this.message});

  @override
  List<Object?> get props => [image.path, message];
}

/// Analisis gagal.
final class ScanFailure extends ScanState {
  final File? image;
  final String message;

  const ScanFailure({this.image, required this.message});

  @override
  List<Object?> get props => [image?.path, message];
}

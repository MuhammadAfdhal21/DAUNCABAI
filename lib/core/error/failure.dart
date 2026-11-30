import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;

  const Failure(this.message);

  @override
  List<Object?> get props => [message];
}

/// Kegagalan ketika model CNN atau Random Forest digunakan.
class ModelFailure extends Failure {
  const ModelFailure(super.message);
}

/// Kegagalan ketika Knowledge Base dimuat atau dibaca.
class KnowledgeBaseFailure extends Failure {
  const KnowledgeBaseFailure(super.message);
}

/// Kegagalan pada keseluruhan proses deteksi.
class DetectionFailure extends Failure {
  const DetectionFailure(super.message);
}

/// Kegagalan yang tidak termasuk kategori khusus.
class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}
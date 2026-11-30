import 'package:equatable/equatable.dart';

class HistoryEntry extends Equatable {
  const HistoryEntry({required this.id, required this.data, this.imagePath});
  final String id;
  final Map<String, dynamic> data;
  final String? imagePath;
  @override
  List<Object?> get props => [id, data, imagePath];
}

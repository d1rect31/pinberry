import 'package:pocketbase/pocketbase.dart';

class LikeModel {
  final String id;
  final String userId;
  final String pinId;
  final DateTime created;

  const LikeModel({
    required this.id,
    required this.userId,
    required this.pinId,
    required this.created,
  });

  factory LikeModel.fromRecord(RecordModel record) {
    return LikeModel(
      id: record.id,
      userId: record.getStringValue('user'),
      pinId: record.getStringValue('pin'),
      created: DateTime.tryParse(record.getStringValue('created')) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': userId,
      'pin': pinId,
      'created': created.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LikeModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

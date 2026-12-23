import 'package:pocketbase/pocketbase.dart';
import 'user_model.dart';

class CommentModel {
  final String id;
  final String pinId;
  final String userId;
  final UserModel? author;
  final String text;
  final DateTime created;
  final DateTime updated;

  const CommentModel({
    required this.id,
    required this.pinId,
    required this.userId,
    this.author,
    required this.text,
    required this.created,
    required this.updated,
  });

  factory CommentModel.fromRecord(RecordModel record) {
    UserModel? author;
    final userRecord = record.get<RecordModel?>('expand.user');
    if (userRecord != null) {
      author = UserModel.fromRecord(userRecord);
    } else {
      final userList = record.get<List<RecordModel>?>('expand.user');
      if (userList != null && userList.isNotEmpty) {
        author = UserModel.fromRecord(userList.first);
      }
    }

    return CommentModel(
      id: record.id,
      pinId: record.getStringValue('pin'),
      userId: record.getStringValue('user'),
      author: author,
      text: record.getStringValue('text'),
      created: DateTime.tryParse(record.getStringValue('created')) ?? DateTime.now(),
      updated: DateTime.tryParse(record.getStringValue('updated')) ?? DateTime.now(),
    );
  }

  String get formattedRelativeTime {
    final now = DateTime.now();
    final difference = now.difference(created);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${created.day}/${created.month}/${created.year}';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pin': pinId,
      'user': userId,
      'text': text,
      'created': created.toIso8601String(),
      'updated': updated.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CommentModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

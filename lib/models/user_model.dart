import 'package:pocketbase/pocketbase.dart';
import '../core/constants.dart';

class UserModel {
  final String id;
  final String email;
  final String username;
  final String name;
  final String avatar;
  final DateTime? created;

  const UserModel({
    required this.id,
    required this.email,
    this.username = '',
    this.name = '',
    this.avatar = '',
    this.created,
  });

  factory UserModel.fromRecord(RecordModel record) {
    return UserModel(
      id: record.id,
      email: record.getStringValue('email'),
      username: record.getStringValue('username'),
      name: record.getStringValue('name'),
      avatar: record.getStringValue('avatar'),
      created: DateTime.tryParse(record.getStringValue('created')),
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      username: json['username'] as String? ?? '',
      name: json['name'] as String? ?? '',
      avatar: json['avatar'] as String? ?? '',
      created: json['created'] != null ? DateTime.tryParse(json['created'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'username': username,
      'name': name,
      'avatar': avatar,
      'created': created?.toIso8601String(),
    };
  }

  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    if (username.trim().isNotEmpty) return username.trim();
    if (email.isNotEmpty) return email.split('@').first;
    return 'Anonymous';
  }

  String get avatarUrl {
    if (avatar.isEmpty) return '';
    return '${AppConstants.pbBaseUrl}/api/files/${AppConstants.usersCollection}/$id/$avatar?thumb=100x100';
  }
}

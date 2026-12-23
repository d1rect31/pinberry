import 'package:pocketbase/pocketbase.dart';
import '../core/constants.dart';
import 'pin_model.dart';
import 'user_model.dart';

class AlbumModel {
  final String id;
  final String userId;
  final UserModel? author;
  final List<String> pinIds;
  final List<PinModel> pins;
  final String title;
  final String description;
  final DateTime created;
  final DateTime updated;
  final bool hidden;

  const AlbumModel({
    required this.id,
    required this.userId,
    this.author,
    this.pinIds = const [],
    this.pins = const [],
    required this.title,
    this.description = '',
    required this.created,
    required this.updated,
    this.hidden = false,
  });

  factory AlbumModel.fromRecord(RecordModel record) {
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

    final pinIds = record.getListValue<String>('pins');

    final pins = <PinModel>[];
    final expandedPins = record.get<List<RecordModel>?>('expand.pins');
    if (expandedPins != null) {
      for (final p in expandedPins) {
        pins.add(PinModel.fromRecord(p));
      }
    }

    return AlbumModel(
      id: record.id,
      userId: record.getStringValue('user'),
      author: author,
      pinIds: pinIds,
      pins: pins,
      title: record.getStringValue('title'),
      description: record.getStringValue('description'),
      created: DateTime.tryParse(record.getStringValue('created')) ?? DateTime.now(),
      updated: DateTime.tryParse(record.getStringValue('updated')) ?? DateTime.now(),
      hidden: record.getBoolValue('hidden'),
    );
  }

  /// Public edge share URL routed through Cloudflare Worker when available.
  String get shareUrl {
    if (AppConstants.primaryServerUrl.isEmpty) return '';
    return '${AppConstants.primaryServerUrl}/a/$id';
  }

  AlbumModel copyWith({
    String? id,
    String? userId,
    UserModel? author,
    List<String>? pinIds,
    List<PinModel>? pins,
    String? title,
    String? description,
    DateTime? created,
    DateTime? updated,
    bool? hidden,
  }) {
    return AlbumModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      author: author ?? this.author,
      pinIds: pinIds ?? this.pinIds,
      pins: pins ?? this.pins,
      title: title ?? this.title,
      description: description ?? this.description,
      created: created ?? this.created,
      updated: updated ?? this.updated,
      hidden: hidden ?? this.hidden,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': userId,
      'pins': pinIds,
      'title': title,
      'description': description,
      'created': created.toIso8601String(),
      'updated': updated.toIso8601String(),
      'hidden': hidden,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlbumModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

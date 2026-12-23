import 'package:intl/intl.dart';
import 'package:pocketbase/pocketbase.dart';
import '../core/constants.dart';
import 'user_model.dart';

class PinModel {
  final String id;
  final String title;
  final String description;
  final String photo;
  final String userId;
  final UserModel? author;
  final DateTime created;
  final DateTime updated;
  final double? aspectRatio;
  final String dominantColor;
  final String mediaType;
  final String video;
  final String tags;
  final bool hidden;

  const PinModel({
    required this.id,
    required this.title,
    required this.description,
    required this.photo,
    required this.userId,
    this.author,
    required this.created,
    required this.updated,
    this.aspectRatio,
    this.dominantColor = '',
    this.mediaType = 'image',
    this.video = '',
    this.tags = '',
    this.hidden = false,
  });

  factory PinModel.fromRecord(RecordModel record) {
    UserModel? user;
    final userRecord = record.get<RecordModel?>('expand.user');
    if (userRecord != null) {
      user = UserModel.fromRecord(userRecord);
    } else {
      final userList = record.get<List<RecordModel>?>('expand.user');
      if (userList != null && userList.isNotEmpty) {
        user = UserModel.fromRecord(userList.first);
      }
    }

    final mediaTypeVal = record.getStringValue('mediaType');

    return PinModel(
      id: record.id,
      title: record.getStringValue('title'),
      description: record.getStringValue('description'),
      photo: record.getStringValue('photo'),
      userId: record.getStringValue('user'),
      author: user,
      created: DateTime.tryParse(record.getStringValue('created')) ?? DateTime.now(),
      updated: DateTime.tryParse(record.getStringValue('updated')) ?? DateTime.now(),
      aspectRatio: () {
        final val = record.data['aspectRatio'];
        if (val is num && val > 0.0) {
          return val.toDouble();
        }
        return null;
      }(),
      dominantColor: record.getStringValue('dominantColor'),
      mediaType: mediaTypeVal.isNotEmpty ? mediaTypeVal : 'image',
      video: record.getStringValue('video'),
      tags: record.getStringValue('tags'),
      hidden: record.getBoolValue('hidden'),
    );
  }

  bool get isVideo => mediaType == 'video';
  bool get isImage => mediaType == 'image';

  List<String> get tagsList {
    if (tags.trim().isEmpty) return const [];
    return tags
        .split(',')
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  String get thumbnailUrl {
    if (photo.isEmpty) return '';
    return '${AppConstants.pbBaseUrl}/api/files/${AppConstants.pinsCollection}/$id/$photo${AppConstants.thumbnailQuery}';
  }

  String get originalUrl {
    if (photo.isEmpty) return '';
    return '${AppConstants.pbBaseUrl}/api/files/${AppConstants.pinsCollection}/$id/$photo';
  }

  String get videoUrl {
    if (video.isEmpty) return '';
    if (AppConstants.capabilities.supportsEdgeVideo &&
        AppConstants.primaryServerUrl.isNotEmpty) {
      return '${AppConstants.primaryServerUrl}/i/$id/$video';
    }
    return '${AppConstants.pbBaseUrl}/api/files/${AppConstants.pinsCollection}/$id/$video';
  }

  /// Public edge share URL routed through Cloudflare Worker when available.
  String get shareUrl {
    if (AppConstants.primaryServerUrl.isEmpty) return '';
    return '${AppConstants.primaryServerUrl}/p/$id';
  }

  String get formattedDate {
    return DateFormat.yMMMd().format(created);
  }

  String get formattedDateTime {
    return DateFormat('MMM d, y • h:mm a').format(created);
  }

  PinModel copyWith({
    String? id,
    String? title,
    String? description,
    String? photo,
    String? userId,
    UserModel? author,
    DateTime? created,
    DateTime? updated,
    double? aspectRatio,
    String? dominantColor,
    String? mediaType,
    String? video,
    String? tags,
    bool? hidden,
  }) {
    return PinModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      photo: photo ?? this.photo,
      userId: userId ?? this.userId,
      author: author ?? this.author,
      created: created ?? this.created,
      updated: updated ?? this.updated,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      dominantColor: dominantColor ?? this.dominantColor,
      mediaType: mediaType ?? this.mediaType,
      video: video ?? this.video,
      tags: tags ?? this.tags,
      hidden: hidden ?? this.hidden,
    );
  }

  List<String> get tagList =>
      tags.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PinModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}


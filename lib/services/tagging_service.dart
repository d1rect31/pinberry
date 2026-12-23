import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../core/pocketbase_client.dart';

class TaggingService {
  TaggingService._();

  static const String autotagPath = '/api/autotag';
  static const int maxThumbnailDimension = AppConstants.aiTaggingMaxDimension;

  /// Downscales the input image to a maximum dimension of [maxThumbnailDimension]
  /// preserving aspect ratio, to minimize network bandwidth and AI token latency.
  static Future<Uint8List> downscaleForVision(Uint8List imageBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        imageBytes,
        targetWidth: maxThumbnailDimension,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        // Encode scaled image to PNG bytes for transmission
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          return byteData.buffer.asUint8List();
        }
      } finally {
        image.dispose();
        codec.dispose();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TaggingService] Downscale failed ($e), using original bytes.');
      }
    }
    return imageBytes;
  }

  /// Sends downscaled raw binary image bytes to the Cloudflare Workers AI vision endpoint
  /// and returns a list of cleaned, lowercase tags.
  static Future<List<String>> generateTags(Uint8List rawBytes) async {
    if (rawBytes.isEmpty) return const [];
    if (!AppConstants.capabilities.supportsAiTagging ||
        AppConstants.primaryServerUrl.isEmpty) {
      return const [];
    }

    try {
      final optimizedBytes = await downscaleForVision(rawBytes);

      final endpoint =
          Uri.parse('${AppConstants.primaryServerUrl}$autotagPath');
      final headers = <String, String>{
        'Content-Type': 'application/octet-stream',
      };
      if (PocketBaseService.isInitialized) {
        final token = PocketBaseService.instance.pb.authStore.token;
        if (token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
      }

      final response = await http
          .post(
            endpoint,
            headers: headers,
            body: optimizedBytes,
          )
          .timeout(AppConstants.aiTaggingTimeout);

      if (response.statusCode == 200) {
        return parseTagsResponse(response.body);
      } else {
        if (kDebugMode) {
          debugPrint('[TaggingService] Auto-tag endpoint returned HTTP ${response.statusCode}: ${response.body}');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TaggingService] Error generating tags: $e');
      }
    }

    return const [];
  }

  /// Parses diverse response formats from the Cloudflare Worker:
  /// 1. JSON with array: `{ "tags": ["street", "neon", "tokyo"] }`
  /// 2. JSON with string: `{ "tags": "street, neon, tokyo" }`
  /// 3. Raw text: `"street, neon, tokyo"`
  static List<String> parseTagsResponse(String responseBody) {
    final cleanedBody = responseBody.trim();
    if (cleanedBody.isEmpty) return const [];

    try {
      final dynamic decoded = jsonDecode(cleanedBody);
      if (decoded is Map<String, dynamic>) {
        final tagsVal = decoded['tags'];
        if (tagsVal is List) {
          return tagsVal
              .map((e) => cleanTag(e.toString()))
              .where((t) => t.isNotEmpty && t.length > 1)
              .toSet()
              .toList();
        } else if (tagsVal is String) {
          return splitAndCleanTags(tagsVal);
        }
      } else if (decoded is List) {
        return decoded
            .map((e) => cleanTag(e.toString()))
            .where((t) => t.isNotEmpty && t.length > 1)
            .toSet()
            .toList();
      }
    } catch (_) {
      // Not standard JSON, treat as comma-separated or newline-separated text
    }

    return splitAndCleanTags(cleanedBody);
  }

  static List<String> splitAndCleanTags(String rawText, {int limit = 12}) {
    final list = rawText
        .split(RegExp(r'[,;\n]'))
        .map((t) => cleanTag(t))
        .where((t) => t.isNotEmpty && t.length > 1)
        .toSet()
        .toList();
    return list.length > limit ? list.sublist(0, limit) : list;
  }

  static String cleanTag(String tag) {
    return tag
        .replaceAll(RegExp(r'^[#\.\-\*\s]+'), '') // remove leading bullet points, hashtags, dashes
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s\-_]', unicode: true), '') // allow all Unicode letters (Latin, Cyrillic, etc.), numbers, spaces, hyphens
        .trim()
        .toLowerCase();
  }
}

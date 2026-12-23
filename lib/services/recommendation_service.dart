import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../models/pin_model.dart';

class RecommendationService {
  /// Parses a hex color string into a Flutter Color.
  /// Supports `#RRGGBB`, `RRGGBB`, `#RGB`, and `RGB`.
  static Color? parseHexColor(String hex) {
    if (hex.trim().isEmpty) return null;
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return Color(val);
    } else if (clean.length == 3) {
      final r = clean[0], g = clean[1], b = clean[2];
      final val = int.tryParse('FF$r$r$g$g$b$b', radix: 16);
      if (val != null) return Color(val);
    }
    return null;
  }

  /// Computes a normalized similarity score between two dominant colors.
  /// Returns a score between 0.0 (opposite/missing) and 5.0 (identical).
  static double computeColorSimilarity(String hexA, String hexB) {
    final colorA = parseHexColor(hexA);
    final colorB = parseHexColor(hexB);
    if (colorA == null || colorB == null) return 0.0;

    final dr = colorA.r - colorB.r;
    final dg = colorA.g - colorB.g;
    final db = colorA.b - colorB.b;
    // Normalized Euclidean distance (max sqrt(3) ~ 1.73205)
    final distance = math.sqrt(dr * dr + dg * dg + db * db);
    const maxDistance = 1.7320508;
    final similarity = (1.0 - (distance / maxDistance)).clamp(0.0, 1.0);
    return similarity * 5.0; // Up to 5.0 points for color proximity
  }

  /// Computes the relevance score of a candidate pin relative to the current pin.
  /// Scoring weights:
  /// - Shared tags: +10.0 per shared tag
  /// - Same album: +15.0 if in the same album
  /// - Color similarity: up to +5.0 based on Euclidean distance of dominant colors
  /// - Same media type: +1.0
  static double computeRelevanceScore({
    required PinModel currentPin,
    required PinModel candidate,
    Set<String> sameAlbumPinIds = const {},
  }) {
    if (candidate.id == currentPin.id) return -1.0;

    // 1. Shared tags score (+10 per matching tag)
    final currentTags = currentPin.tagsList
        .map((t) => t.toLowerCase().trim())
        .where((t) => t.isNotEmpty)
        .toSet();
    final candidateTags = candidate.tagsList
        .map((t) => t.toLowerCase().trim())
        .where((t) => t.isNotEmpty)
        .toSet();
    final sharedTagsCount = currentTags.intersection(candidateTags).length;
    final tagScore = sharedTagsCount * 10.0;

    // 2. Same album co-occurrence (+15)
    final isSameAlbum = sameAlbumPinIds.contains(candidate.id);
    final albumScore = isSameAlbum ? 15.0 : 0.0;

    // 3. Color similarity (0.0 - 5.0)
    final colorScore = computeColorSimilarity(
      currentPin.dominantColor,
      candidate.dominantColor,
    );

    // 4. Media type continuity (+1.0)
    final mediaScore = currentPin.mediaType == candidate.mediaType ? 1.0 : 0.0;

    return tagScore + albumScore + colorScore + mediaScore;
  }

  /// Ranks candidate pins based on their relevance to the current pin.
  /// Automatically filters out the current pin and deduplicates results.
  static List<PinModel> rankRelatedPins({
    required PinModel currentPin,
    required List<PinModel> candidates,
    Set<String> sameAlbumPinIds = const {},
  }) {
    final seenIds = <String>{currentPin.id};
    final uniqueCandidates = <PinModel>[];

    for (final pin in candidates) {
      if (!seenIds.contains(pin.id)) {
        seenIds.add(pin.id);
        uniqueCandidates.add(pin);
      }
    }

    final scored = uniqueCandidates.map((pin) {
      final score = computeRelevanceScore(
        currentPin: currentPin,
        candidate: pin,
        sameAlbumPinIds: sameAlbumPinIds,
      );
      return MapEntry(pin, score);
    }).toList();

    scored.sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      if (cmp != 0) return cmp;
      return b.key.created.compareTo(a.key.created);
    });

    return scored.map((e) => e.key).toList();
  }

  /// Fetches related pins from PocketBase and combines with cached candidates.
  static Future<List<PinModel>> fetchRelatedPins({
    required PinModel currentPin,
    List<PinModel> cachedPins = const [],
    Set<String> sameAlbumPinIds = const {},
    int limit = 12,
  }) async {
    final pool = <PinModel>[...cachedPins];

    try {
      final tags = currentPin.tagsList
          .take(5)
          .map((t) => t.replaceAll('\\', '\\\\').replaceAll("'", "\\'").trim())
          .where((t) => t.isNotEmpty)
          .toList();

      if (tags.isNotEmpty) {
        final tagConditions = tags.map((t) => "tags ~ '$t'").join(' || ');
        final filter = "id != '${currentPin.id}' && ($tagConditions)";

        final res = await PocketBaseService.instance.executeWithAutoFailover(
          (pb) => pb.collection(AppConstants.pinsCollection).getList(
            page: 1,
            perPage: 16,
            sort: '-created',
            expand: 'user',
            filter: filter,
          ),
        );
        pool.addAll(res.items.map((r) => PinModel.fromRecord(r)));
      }

      // If pool is still small, fetch fallback random/recent pins
      if (pool.length < 8) {
        final fallbackRes = await PocketBaseService.instance.executeWithAutoFailover(
          (pb) => pb.collection(AppConstants.pinsCollection).getList(
            page: 1,
            perPage: 16,
            sort: '@random',
            expand: 'user',
            filter: "id != '${currentPin.id}'",
          ),
        );
        pool.addAll(fallbackRes.items.map((r) => PinModel.fromRecord(r)));
      }
    } catch (_) {
      // Graceful fallback to cached candidates if network fails
    }

    final ranked = rankRelatedPins(
      currentPin: currentPin,
      candidates: pool,
      sameAlbumPinIds: sameAlbumPinIds,
    );

    return ranked.take(limit).toList();
  }
}

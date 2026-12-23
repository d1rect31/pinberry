import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketbase/pocketbase.dart';

import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../models/pin_model.dart';

class LikesState {
  /// Map of pinId -> likeRecordId for the logged-in user
  final Map<String, String> userLikes;

  /// Ordered list of liked [PinModel]s (newest liked first), independent of feed pagination.
  final List<PinModel> likedPins;

  /// Map of pinId -> total like count
  final Map<String, int> likeCounts;

  final bool isLoading;
  final bool isLoadingLikedPins;
  final bool hasLoadedLikedPins;
  final String? errorMessage;

  const LikesState({
    this.userLikes = const {},
    this.likedPins = const [],
    this.likeCounts = const {},
    this.isLoading = false,
    this.isLoadingLikedPins = false,
    this.hasLoadedLikedPins = false,
    this.errorMessage,
  });

  bool isPinLiked(String pinId) => userLikes.containsKey(pinId);

  int getLikeCount(String pinId) => likeCounts[pinId] ?? 0;

  LikesState copyWith({
    Map<String, String>? userLikes,
    List<PinModel>? likedPins,
    Map<String, int>? likeCounts,
    bool? isLoading,
    bool? isLoadingLikedPins,
    bool? hasLoadedLikedPins,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LikesState(
      userLikes: userLikes ?? this.userLikes,
      likedPins: likedPins ?? this.likedPins,
      likeCounts: likeCounts ?? this.likeCounts,
      isLoading: isLoading ?? this.isLoading,
      isLoadingLikedPins: isLoadingLikedPins ?? this.isLoadingLikedPins,
      hasLoadedLikedPins: hasLoadedLikedPins ?? this.hasLoadedLikedPins,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class LikesNotifier extends StateNotifier<LikesState> {
  final PocketBase _pb;
  StreamSubscription? _authSubscription;

  LikesNotifier(this._pb) : super(const LikesState()) {
    _init();
  }

  void _init() {
    if (_pb.authStore.isValid && _pb.authStore.record != null) {
      loadUserLikes();
    }

    _authSubscription = _pb.authStore.onChange.listen((event) {
      if (_pb.authStore.isValid && _pb.authStore.record != null) {
        loadUserLikes(forceRefresh: true);
      } else {
        state = const LikesState();
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  /// Loads all likes created by the current user along with their expanded [PinModel]s
  /// in a single PocketBase query (`expand: 'pin,pin.user'`, sorted newest-liked first).
  Future<void> loadUserLikes({bool forceRefresh = false}) async {
    final userId = _pb.authStore.record?.id;
    if (userId == null || userId.isEmpty) return;
    if (state.isLoadingLikedPins && !forceRefresh) return;

    state = state.copyWith(isLoadingLikedPins: true, clearError: true);

    try {
      final records = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.likesCollection).getFullList(
          filter: 'user = "$userId"',
          sort: '-created',
          expand: 'pin,pin.user',
        ),
      );

      final newUserLikes = <String, String>{};
      final newLikedPins = <PinModel>[];
      final seenPinIds = <String>{};

      for (final r in records) {
        final pinId = r.getStringValue('pin');
        if (pinId.isNotEmpty) {
          newUserLikes[pinId] = r.id;
        }

        RecordModel? pinRecord = r.get<RecordModel?>('expand.pin');
        if (pinRecord == null) {
          final pinList = r.get<List<RecordModel>?>('expand.pin');
          if (pinList != null && pinList.isNotEmpty) {
            pinRecord = pinList.first;
          }
        }

        if (pinRecord != null && seenPinIds.add(pinRecord.id)) {
          newLikedPins.add(PinModel.fromRecord(pinRecord));
        }
      }

      if (!mounted) return;
      state = state.copyWith(
        userLikes: newUserLikes,
        likedPins: newLikedPins,
        isLoadingLikedPins: false,
        hasLoadedLikedPins: true,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[LikesNotifier] Failed loading user likes: $e');
      }
      if (!mounted) return;
      state = state.copyWith(
        isLoadingLikedPins: false,
      );
    }
  }

  /// Keeps cached [likedPins] fresh when a pin is edited elsewhere.
  void syncPinUpdate(PinModel updatedPin) {
    if (!state.likedPins.any((p) => p.id == updatedPin.id)) return;
    state = state.copyWith(
      likedPins: state.likedPins
          .map((p) => p.id == updatedPin.id ? updatedPin : p)
          .toList(),
    );
  }

  /// Removes a deleted pin from [userLikes] and [likedPins].
  void removePin(String pinId) {
    if (!state.userLikes.containsKey(pinId) &&
        !state.likedPins.any((p) => p.id == pinId)) {
      return;
    }
    final nextLikes = Map<String, String>.from(state.userLikes)..remove(pinId);
    final nextPins = state.likedPins.where((p) => p.id != pinId).toList();
    state = state.copyWith(userLikes: nextLikes, likedPins: nextPins);
  }

  /// Fetches the total like count for a specific pin.
  Future<int> fetchPinLikeCount(String pinId) async {
    if (pinId.isEmpty) return 0;
    try {
      final result = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.likesCollection).getList(
          page: 1,
          perPage: 1,
          filter: 'pin = "$pinId"',
        ),
      );

      final total = result.totalItems;
      if (!mounted) return total;
      final newCounts = Map<String, int>.from(state.likeCounts);
      newCounts[pinId] = total;
      state = state.copyWith(likeCounts: newCounts);
      return total;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[LikesNotifier] Failed fetching like count for pin $pinId: $e');
      }
      return state.getLikeCount(pinId);
    }
  }

  /// Optimistically toggles like status for a pin.
  /// Pass [pin] when available so [likedPins] stays instantly complete.
  Future<bool> toggleLike(String pinId, {PinModel? pin}) async {
    final userId = _pb.authStore.record?.id;
    if (userId == null || userId.isEmpty) {
      state = state.copyWith(errorMessage: 'Please sign in to like pins.');
      return false;
    }

    final isCurrentlyLiked = state.isPinLiked(pinId);
    final previousLikeId = state.userLikes[pinId];
    final previousCount = state.getLikeCount(pinId);
    final previousLikedPins = state.likedPins;

    // 1. Optimistic UI update
    final newUserLikes = Map<String, String>.from(state.userLikes);
    final newCounts = Map<String, int>.from(state.likeCounts);
    final newLikedPins = List<PinModel>.from(state.likedPins);

    if (isCurrentlyLiked) {
      newUserLikes.remove(pinId);
      newLikedPins.removeWhere((p) => p.id == pinId);
      newCounts[pinId] = (previousCount - 1).clamp(0, 999999);
    } else {
      newUserLikes[pinId] = 'temp_${DateTime.now().millisecondsSinceEpoch}';
      if (pin != null && !newLikedPins.any((p) => p.id == pinId)) {
        newLikedPins.insert(0, pin);
      }
      newCounts[pinId] = previousCount + 1;
    }

    state = state.copyWith(
      userLikes: newUserLikes,
      likedPins: newLikedPins,
      likeCounts: newCounts,
      clearError: true,
    );

    // 2. Commit to PocketBase
    try {
      if (isCurrentlyLiked) {
        if (previousLikeId != null && !previousLikeId.startsWith('temp_')) {
          await PocketBaseService.instance.execute(
            (pb) => pb.collection(AppConstants.likesCollection).delete(previousLikeId),
          );
        } else {
          final existing = await PocketBaseService.instance.execute(
            (pb) => pb.collection(AppConstants.likesCollection).getFirstListItem(
              'user = "$userId" && pin = "$pinId"',
            ),
          );
          await PocketBaseService.instance.execute(
            (pb) => pb.collection(AppConstants.likesCollection).delete(existing.id),
          );
        }
      } else {
        final record = await PocketBaseService.instance.execute(
          (pb) => pb.collection(AppConstants.likesCollection).create(
            body: {
              'user': userId,
              'pin': pinId,
            },
          ),
        );

        if (!mounted) return true;
        final updatedLikes = Map<String, String>.from(state.userLikes);
        updatedLikes[pinId] = record.id;
        state = state.copyWith(userLikes: updatedLikes);

        // If caller didn't supply the PinModel, refresh expanded likedPins cleanly
        if (pin == null && !state.likedPins.any((p) => p.id == pinId)) {
          loadUserLikes(forceRefresh: true);
        }
      }
      return true;
    } catch (e) {
      // 3. Rollback on failure
      if (kDebugMode) {
        debugPrint('[LikesNotifier] Failed toggling like for pin $pinId: $e');
      }
      if (!mounted) return false;
      final rollbackLikes = Map<String, String>.from(state.userLikes);
      final rollbackCounts = Map<String, int>.from(state.likeCounts);

      if (isCurrentlyLiked) {
        if (previousLikeId != null) rollbackLikes[pinId] = previousLikeId;
        rollbackCounts[pinId] = previousCount;
      } else {
        rollbackLikes.remove(pinId);
        rollbackCounts[pinId] = previousCount;
      }

      state = state.copyWith(
        userLikes: rollbackLikes,
        likedPins: previousLikedPins,
        likeCounts: rollbackCounts,
        errorMessage: 'Failed to update like. Please try again.',
      );
      return false;
    }
  }
}

final likesProvider = StateNotifierProvider<LikesNotifier, LikesState>((ref) {
  final pb = ref.watch(pocketBaseClientProvider);
  return LikesNotifier(pb);
});

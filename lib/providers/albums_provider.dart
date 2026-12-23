import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketbase/pocketbase.dart';
import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../models/album_model.dart';

class AlbumsState {
  final List<AlbumModel> userAlbums;
  final List<AlbumModel> allAlbums;
  final bool isLoading;
  final bool isActionLoading;
  final String? errorMessage;

  const AlbumsState({
    this.userAlbums = const [],
    this.allAlbums = const [],
    this.isLoading = false,
    this.isActionLoading = false,
    this.errorMessage,
  });

  AlbumModel? getAlbum(String id) {
    try {
      return userAlbums.firstWhere((a) => a.id == id);
    } catch (_) {
      try {
        return allAlbums.firstWhere((a) => a.id == id);
      } catch (_) {
        return null;
      }
    }
  }

  AlbumsState copyWith({
    List<AlbumModel>? userAlbums,
    List<AlbumModel>? allAlbums,
    bool? isLoading,
    bool? isActionLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AlbumsState(
      userAlbums: userAlbums ?? this.userAlbums,
      allAlbums: allAlbums ?? this.allAlbums,
      isLoading: isLoading ?? this.isLoading,
      isActionLoading: isActionLoading ?? this.isActionLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AlbumsNotifier extends StateNotifier<AlbumsState> {
  final PocketBase _pb;
  StreamSubscription? _authSubscription;

  AlbumsNotifier(this._pb) : super(const AlbumsState()) {
    _init();
  }

  void _init() {
    if (_pb.authStore.isValid && _pb.authStore.record != null) {
      fetchUserAlbums();
      fetchAllAlbums();
    }

    _authSubscription = _pb.authStore.onChange.listen((event) {
      if (_pb.authStore.isValid && _pb.authStore.record != null) {
        fetchUserAlbums();
        fetchAllAlbums();
      } else {
        state = const AlbumsState();
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  /// Fetches all albums owned by the logged-in user with pins expanded
  Future<void> fetchUserAlbums() async {
    final userId = _pb.authStore.record?.id;
    if (userId == null || userId.isEmpty) return;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final records = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).getFullList(
          filter: 'user = "$userId"',
          sort: '-created',
          expand: 'pins,pins.user,user',
        ),
      );

      final albums = records.map((r) => AlbumModel.fromRecord(r)).toList();
      state = state.copyWith(userAlbums: albums, isLoading: false);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed loading user albums: $e');
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load albums.',
      );
    }
  }

  /// Fetches all public or hidden albums for feed display
  Future<void> fetchAllAlbums({bool showHidden = false}) async {
    try {
      final records = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).getFullList(
          filter: showHidden ? 'hidden = true' : 'hidden != true',
          sort: '-created',
          expand: 'pins,pins.user,user',
        ),
      );

      final albums = records.map((r) => AlbumModel.fromRecord(r)).toList();
      if (showHidden) {
        // Also ensure user's own hidden albums are included if any
        for (final userAlbum in state.userAlbums.where((a) => a.hidden)) {
          if (!albums.any((a) => a.id == userAlbum.id)) {
            albums.add(userAlbum);
          }
        }
      }
      state = state.copyWith(allAlbums: albums);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed loading all albums: $e');
      }
    }
  }

  /// Fetches an album by its ID (checks cache first unless [forceRefresh] or pins are unexpanded).
  Future<AlbumModel?> fetchAlbumById(String id, {bool forceRefresh = false}) async {
    final existing = state.getAlbum(id);
    final isComplete = existing != null &&
        (existing.pinIds.isEmpty || existing.pins.length >= existing.pinIds.length);
    if (!forceRefresh && isComplete) return existing;

    try {
      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).getOne(
          id,
          expand: 'pins,pins.user,user',
        ),
      );
      final album = AlbumModel.fromRecord(record);
      final updatedAll = state.allAlbums.any((a) => a.id == id)
          ? state.allAlbums.map((a) => a.id == id ? album : a).toList()
          : [album, ...state.allAlbums];
      final updatedUser = state.userAlbums.any((a) => a.id == id)
          ? state.userAlbums.map((a) => a.id == id ? album : a).toList()
          : state.userAlbums;
      if (!mounted) return album;
      state = state.copyWith(allAlbums: updatedAll, userAlbums: updatedUser);
      return album;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed fetching album by ID $id: $e');
      }
      return existing;
    }
  }

  /// Creates a new album and prepends to userAlbums
  Future<AlbumModel?> createAlbum({
    required String title,
    String description = '',
    bool hidden = false,
  }) async {
    final userId = _pb.authStore.record?.id;
    if (userId == null || userId.isEmpty) {
      state = state.copyWith(errorMessage: 'Please sign in to create albums.');
      return null;
    }

    state = state.copyWith(isActionLoading: true, clearError: true);

    try {
      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).create(
          body: {
            'user': userId,
            'title': title.trim(),
            'description': description.trim(),
            'pins': [],
            'hidden': hidden,
          },
          expand: 'user',
        ),
      );

      final newAlbum = AlbumModel.fromRecord(record);
      final updatedUserList = [newAlbum, ...state.userAlbums];
      final updatedAllList = [newAlbum, ...state.allAlbums];

      state = state.copyWith(
        userAlbums: updatedUserList,
        allAlbums: updatedAllList,
        isActionLoading: false,
      );
      return newAlbum;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed creating album: $e');
      }
      state = state.copyWith(
        isActionLoading: false,
        errorMessage: 'Failed to create album. Please try again.',
      );
      return null;
    }
  }

  /// Updates album title, description, and hidden visibility
  Future<bool> updateAlbum({
    required String albumId,
    required String title,
    String description = '',
    bool? hidden,
  }) async {
    state = state.copyWith(isActionLoading: true, clearError: true);

    try {
      final body = <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
      };
      if (hidden != null) {
        body['hidden'] = hidden;
      }

      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).update(
          albumId,
          body: body,
          expand: 'pins,pins.user,user',
        ),
      );

      final updatedAlbum = AlbumModel.fromRecord(record);
      final updatedUserList = state.userAlbums.map((a) {
        return a.id == albumId ? updatedAlbum : a;
      }).toList();
      final updatedAllList = state.allAlbums.map((a) {
        return a.id == albumId ? updatedAlbum : a;
      }).toList();

      state = state.copyWith(
        userAlbums: updatedUserList,
        allAlbums: updatedAllList,
        isActionLoading: false,
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed updating album $albumId: $e');
      }
      state = state.copyWith(
        isActionLoading: false,
        errorMessage: 'Failed to update album.',
      );
      return false;
    }
  }

  /// Adds a list of pin IDs to an album (supports any album)
  Future<bool> addPinsToAlbum({
    required String albumId,
    required List<String> pinIds,
  }) async {
    final album = state.getAlbum(albumId);
    if (album == null || pinIds.isEmpty) return false;

    state = state.copyWith(isActionLoading: true, clearError: true);

    try {
      final mergedPinIds = (Set<String>.from(album.pinIds)..addAll(pinIds))
          .take(AppConstants.maxAlbumPinsCount)
          .toList();

      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).update(
          albumId,
          body: {
            'pins': mergedPinIds,
          },
          expand: 'pins,pins.user,user',
        ),
      );

      final updatedAlbum = AlbumModel.fromRecord(record);
      final updatedUserList = state.userAlbums.map((a) {
        return a.id == albumId ? updatedAlbum : a;
      }).toList();
      final updatedAllList = state.allAlbums.map((a) {
        return a.id == albumId ? updatedAlbum : a;
      }).toList();

      state = state.copyWith(
        userAlbums: updatedUserList,
        allAlbums: updatedAllList,
        isActionLoading: false,
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed adding pins to album $albumId: $e');
      }
      state = state.copyWith(
        isActionLoading: false,
        errorMessage: AppStrings.failedToAddPinsToAlbum,
      );
      return false;
    }
  }

  /// Batch removes a list of pin IDs from an album (supports any album)
  Future<bool> removePinsFromAlbum({
    required String albumId,
    required List<String> pinIds,
  }) async {
    final album = state.getAlbum(albumId);
    if (album == null || pinIds.isEmpty) return false;

    final originalUserList = List<AlbumModel>.from(state.userAlbums);
    final originalAllList = List<AlbumModel>.from(state.allAlbums);

    // Optimistic local update
    final remainingPinIds = album.pinIds.where((id) => !pinIds.contains(id)).toList();
    final remainingPins = album.pins.where((p) => !pinIds.contains(p.id)).toList();
    final optimisticallyUpdated = album.copyWith(
      pinIds: remainingPinIds,
      pins: remainingPins,
    );

    state = state.copyWith(
      userAlbums: state.userAlbums.map((a) => a.id == albumId ? optimisticallyUpdated : a).toList(),
      allAlbums: state.allAlbums.map((a) => a.id == albumId ? optimisticallyUpdated : a).toList(),
      clearError: true,
    );

    try {
      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).update(
          albumId,
          body: {
            'pins': remainingPinIds,
          },
          expand: 'pins,pins.user,user',
        ),
      );

      final serverUpdatedAlbum = AlbumModel.fromRecord(record);
      state = state.copyWith(
        userAlbums: state.userAlbums.map((a) => a.id == albumId ? serverUpdatedAlbum : a).toList(),
        allAlbums: state.allAlbums.map((a) => a.id == albumId ? serverUpdatedAlbum : a).toList(),
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed removing pins from album $albumId: $e');
      }
      // Rollback
      state = state.copyWith(
        userAlbums: originalUserList,
        allAlbums: originalAllList,
        errorMessage: AppStrings.failedToRemovePinsFromAlbum,
      );
      return false;
    }
  }

  /// Deletes an album from PocketBase (owner only)
  Future<bool> deleteAlbum(String albumId) async {
    final originalUserList = List<AlbumModel>.from(state.userAlbums);
    final originalAllList = List<AlbumModel>.from(state.allAlbums);

    // Optimistic removal
    state = state.copyWith(
      userAlbums: state.userAlbums.where((a) => a.id != albumId).toList(),
      allAlbums: state.allAlbums.where((a) => a.id != albumId).toList(),
      clearError: true,
    );

    try {
      await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.albumsCollection).delete(albumId),
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AlbumsNotifier] Failed deleting album $albumId: $e');
      }
      state = state.copyWith(
        userAlbums: originalUserList,
        allAlbums: originalAllList,
        errorMessage: 'Failed to delete album.',
      );
      return false;
    }
  }

  /// Toggles a pin's membership in a specific album
  Future<bool> togglePinInAlbum({
    required String albumId,
    required String pinId,
  }) async {
    final album = state.getAlbum(albumId);
    if (album == null) return false;

    if (album.pinIds.contains(pinId)) {
      return await removePinsFromAlbum(albumId: albumId, pinIds: [pinId]);
    } else {
      return await addPinsToAlbum(albumId: albumId, pinIds: [pinId]);
    }
  }

  /// Syncs which user albums a pin belongs to (batch add/remove)
  Future<void> syncPinAlbums({
    required String pinId,
    required Set<String> targetAlbumIds,
  }) async {
    for (final album in state.userAlbums) {
      final shouldContain = targetAlbumIds.contains(album.id);
      final currentlyContains = album.pinIds.contains(pinId);

      if (shouldContain && !currentlyContains) {
        await addPinsToAlbum(albumId: album.id, pinIds: [pinId]);
      } else if (!shouldContain && currentlyContains) {
        await removePinsFromAlbum(albumId: album.id, pinIds: [pinId]);
      }
    }
  }
}

final albumsProvider = StateNotifierProvider<AlbumsNotifier, AlbumsState>((ref) {
  final pb = ref.watch(pocketBaseClientProvider);
  return AlbumsNotifier(pb);
});

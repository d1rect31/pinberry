import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart' as dio_pkg;
import 'package:pocketbase/pocketbase.dart';
import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../models/pin_model.dart';
import 'albums_provider.dart';
import 'auth_provider.dart';
import 'likes_provider.dart';

enum PinSortOrder {
  newest,
  oldest,
}

class FilterConfig {
  final PinSortOrder? sortOrder; // null = default random grid
  final bool filterPhotos;
  final bool filterVideos;
  final bool filterAlbums;
  final bool filterLiked;
  final bool filterHidden;

  const FilterConfig({
    this.sortOrder,
    this.filterPhotos = false,
    this.filterVideos = false,
    this.filterAlbums = false,
    this.filterLiked = false,
    this.filterHidden = false,
  });

  bool get hasActiveFilter {
    final hasSort = sortOrder != null;
    final selectedCount = (filterPhotos ? 1 : 0) + (filterVideos ? 1 : 0) + (filterAlbums ? 1 : 0);
    final hasMediaFilter = selectedCount > 0 && selectedCount < 3;
    return hasSort || hasMediaFilter || filterLiked || filterHidden;
  }

  bool get shouldIncludePhotos {
    final noneSelected = !filterPhotos && !filterVideos && !filterAlbums;
    final allSelected = filterPhotos && filterVideos && filterAlbums;
    return noneSelected || allSelected || filterPhotos;
  }

  bool get shouldIncludeVideos {
    final noneSelected = !filterPhotos && !filterVideos && !filterAlbums;
    final allSelected = filterPhotos && filterVideos && filterAlbums;
    return noneSelected || allSelected || filterVideos;
  }

  bool get shouldIncludeAlbums {
    final noneSelected = !filterPhotos && !filterVideos && !filterAlbums;
    final allSelected = filterPhotos && filterVideos && filterAlbums;
    return noneSelected || allSelected || filterAlbums;
  }

  FilterConfig copyWith({
    PinSortOrder? Function()? sortOrder,
    bool? filterPhotos,
    bool? filterVideos,
    bool? filterAlbums,
    bool? filterLiked,
    bool? filterHidden,
  }) {
    return FilterConfig(
      sortOrder: sortOrder != null ? sortOrder() : this.sortOrder,
      filterPhotos: filterPhotos ?? this.filterPhotos,
      filterVideos: filterVideos ?? this.filterVideos,
      filterAlbums: filterAlbums ?? this.filterAlbums,
      filterLiked: filterLiked ?? this.filterLiked,
      filterHidden: filterHidden ?? this.filterHidden,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sortOrder': sortOrder?.name,
      'filterPhotos': filterPhotos,
      'filterVideos': filterVideos,
      'filterAlbums': filterAlbums,
      'filterLiked': filterLiked,
      'filterHidden': filterHidden,
    };
  }

  factory FilterConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const FilterConfig();
    PinSortOrder? order;
    final sortStr = json['sortOrder'] as String?;
    if (sortStr != null) {
      for (final val in PinSortOrder.values) {
        if (val.name == sortStr) {
          order = val;
          break;
        }
      }
    }
    return FilterConfig(
      sortOrder: order,
      filterPhotos: json['filterPhotos'] == true,
      filterVideos: json['filterVideos'] == true,
      filterAlbums: json['filterAlbums'] == true,
      filterLiked: json['filterLiked'] == true,
      filterHidden: json['filterHidden'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FilterConfig &&
          runtimeType == other.runtimeType &&
          sortOrder == other.sortOrder &&
          filterPhotos == other.filterPhotos &&
          filterVideos == other.filterVideos &&
          filterAlbums == other.filterAlbums &&
          filterLiked == other.filterLiked &&
          filterHidden == other.filterHidden;

  @override
  int get hashCode =>
      sortOrder.hashCode ^
      filterPhotos.hashCode ^
      filterVideos.hashCode ^
      filterAlbums.hashCode ^
      filterLiked.hashCode ^
      filterHidden.hashCode;
}

class PinsState {
  final List<PinModel> pins;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String searchQuery;
  final FilterConfig filterConfig;
  final String? errorMessage;
  final bool isUploading;
  final double uploadProgress;
  final int feedVersion;

  const PinsState({
    this.pins = const [],
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.searchQuery = '',
    this.filterConfig = const FilterConfig(),
    this.errorMessage,
    this.isUploading = false,
    this.uploadProgress = 0.0,
    this.feedVersion = 0,
  });

  bool get hasActiveFilter => filterConfig.hasActiveFilter;

  PinsState copyWith({
    List<PinModel>? pins,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? searchQuery,
    FilterConfig? filterConfig,
    String? errorMessage,
    bool clearError = false,
    bool? isUploading,
    double? uploadProgress,
    int? feedVersion,
  }) {
    return PinsState(
      pins: pins ?? this.pins,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      searchQuery: searchQuery ?? this.searchQuery,
      filterConfig: filterConfig ?? this.filterConfig,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isUploading: isUploading ?? this.isUploading,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      feedVersion: feedVersion ?? this.feedVersion,
    );
  }
}

class PinsNotifier extends StateNotifier<PinsState> {
  final PocketBase _pb;
  final Ref _ref;
  UnsubscribeFunc? _unsubscribeRealtime;
  bool _isSubscribed = false;
  final FlutterSecureStorage _storage;
  final Set<String> _randomSeenIds = {};

  PinsNotifier(this._pb, this._ref, [FlutterSecureStorage? storage])
      : _storage = storage ??
            (PocketBaseService.isInitialized
                ? PocketBaseService.instance.storage
                : const FlutterSecureStorage(
                    aOptions: AndroidOptions(encryptedSharedPreferences: true),
                  )),
        super(const PinsState()) {
    _init();
  }

  Future<void> _init() async {
    await _loadSavedFilter();
    if (!mounted) return;
    await fetchPins();
    if (!mounted) return;
    if (state.filterConfig.filterHidden) {
      _ref.read(albumsProvider.notifier).fetchAllAlbums(showHidden: true);
    }
    subscribeRealtime();
  }

  Future<void> _loadSavedFilter() async {
    try {
      final saved = await _storage.read(key: AppConstants.storageKeyFilterConfig);
      if (saved != null && saved.isNotEmpty) {
        final decoded = jsonDecode(saved);
        if (decoded is Map<String, dynamic>) {
          final config = FilterConfig.fromJson(decoded);
          if (mounted) {
            state = state.copyWith(filterConfig: config);
          }
        }
      }
    } catch (e) {
      debugPrint('[PinsNotifier] Error loading saved filter: $e');
    }
  }

  Future<void> _saveFilter(FilterConfig config) async {
    try {
      if (!config.hasActiveFilter) {
        await _storage.delete(key: AppConstants.storageKeyFilterConfig);
      } else {
        await _storage.write(
          key: AppConstants.storageKeyFilterConfig,
          value: jsonEncode(config.toJson()),
        );
      }
    } catch (e) {
      debugPrint('[PinsNotifier] Error saving filter: $e');
    }
  }

  List<String> _generateCaseVariants(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return [];

    final Set<String> baseTerms = {trimmed};
    // Support Russian/Cyrillic e <-> ё equivalence
    if (trimmed.toLowerCase().contains('ё')) {
      baseTerms.add(trimmed.replaceAll('ё', 'е').replaceAll('Ё', 'Е'));
    }
    if (trimmed.toLowerCase().contains('е')) {
      baseTerms.add(trimmed.replaceAll('е', 'ё').replaceAll('Е', 'Ё'));
      for (int i = 0; i < trimmed.length && baseTerms.length < 4; i++) {
        if (trimmed[i] == 'е' || trimmed[i] == 'Е') {
          final replacement = trimmed.substring(0, i) +
              (trimmed[i] == 'е' ? 'ё' : 'Ё') +
              trimmed.substring(i + 1);
          baseTerms.add(replacement);
        }
      }
    }

    final Set<String> variants = {};
    const int maxVariants = 12;

    // Prioritize exact, lowercase, and capitalized forms across base terms first
    for (final base in baseTerms) {
      if (variants.length >= maxVariants) break;
      variants.add(base);
      if (variants.length < maxVariants) variants.add(base.toLowerCase());
      if (base.length > 1 && variants.length < maxVariants) {
        variants.add(base[0].toUpperCase() + base.substring(1).toLowerCase());
      }
    }
    // Fill remaining budget with uppercase variants
    for (final base in baseTerms) {
      if (variants.length >= maxVariants) break;
      variants.add(base.toUpperCase());
    }

    return variants.toList();
  }

  String _buildFilter(String query, FilterConfig config) {
    final List<String> conditions = [];

    if (query.trim().isNotEmpty) {
      final words = query.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      final List<String> wordConditions = [];

      for (final word in words) {
        final variants = _generateCaseVariants(word);
        final List<String> wordOrs = [];
        for (final v in variants) {
          final sanitized = v.replaceAll('\\', '\\\\').replaceAll("'", "\\'");
          wordOrs.add("title ~ '$sanitized'");
          wordOrs.add("description ~ '$sanitized'");
          wordOrs.add("tags ~ '$sanitized'");
        }
        wordConditions.add("(${wordOrs.join(' || ')})");
      }

      if (wordConditions.isNotEmpty) {
        conditions.add(wordConditions.join(' && '));
      }
    }

    if (config.filterHidden) {
      conditions.add("hidden = true");
    } else {
      // Exclude hidden pins both in main feed and during search unless filterHidden is explicitly on
      conditions.add("hidden != true");
    }

    final incPhotos = config.shouldIncludePhotos;
    final incVideos = config.shouldIncludeVideos;

    if (incPhotos && !incVideos) {
      conditions.add("mediaType = 'image'");
    } else if (incVideos && !incPhotos) {
      conditions.add("mediaType = 'video'");
    } else if (!incPhotos && !incVideos && config.shouldIncludeAlbums) {
      // User only selected Albums! Return no pin records
      conditions.add("id = '__none__'");
    }

    if (config.filterLiked) {
      final userLikes = _ref.read(likesProvider).userLikes;
      if (userLikes.isEmpty) {
        conditions.add("id = '__none__'");
      } else {
        final idConditions = userLikes.keys.map((id) => "id = '$id'").join(' || ');
        conditions.add("($idConditions)");
      }
    }

    return conditions.join(' && ');
  }

  @visibleForTesting
  String buildFilter(String query, FilterConfig config) => _buildFilter(query, config);

  String _getSortString(FilterConfig config) {
    switch (config.sortOrder) {
      case PinSortOrder.newest:
        return '-created';
      case PinSortOrder.oldest:
        return '+created';
      case null:
        return state.searchQuery.isEmpty ? '@random' : '-created';
    }
  }

  /// Fetches a single pin by its unique ID (checks in-memory feed first, then PocketBase).
  Future<PinModel?> fetchPinById(String id) async {
    final existing = state.pins.where((p) => p.id == id).firstOrNull;
    if (existing != null) return existing;

    try {
      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.pinsCollection).getOne(
          id,
          expand: 'user',
        ),
      );
      return PinModel.fromRecord(record);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PinsNotifier] Error fetching pin by ID $id: $e');
      }
      return null;
    }
  }

  /// Fetches multiple pins by ID (returning cached ones and batch-fetching missing ones).
  Future<List<PinModel>> fetchPinsByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final uniqueIds = ids.where((id) => id.isNotEmpty).toSet();
    final cachedById = <String, PinModel>{
      for (final p in state.pins)
        if (uniqueIds.contains(p.id)) p.id: p,
    };
    final missingIds = uniqueIds.where((id) => !cachedById.containsKey(id)).toList();

    if (missingIds.isNotEmpty) {
      const chunkSize = 25;
      for (var i = 0; i < missingIds.length; i += chunkSize) {
        final chunk = missingIds.sublist(
          i,
          (i + chunkSize > missingIds.length) ? missingIds.length : i + chunkSize,
        );
        final filter = chunk
            .map((id) => "id = '${id.replaceAll('\\', '\\\\').replaceAll("'", "\\'")}'")
            .join(' || ');
        try {
          final result = await PocketBaseService.instance.execute(
            (pb) => pb.collection(AppConstants.pinsCollection).getList(
              page: 1,
              perPage: chunk.length,
              filter: filter,
              expand: 'user',
            ),
          );
          for (final r in result.items) {
            final pin = PinModel.fromRecord(r);
            cachedById[pin.id] = pin;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[PinsNotifier] Error batch fetching pins: $e');
          }
        }
      }
    }

    return uniqueIds.map((id) => cachedById[id]).whereType<PinModel>().toList();
  }

  Future<void> fetchPins({bool refresh = false, bool clearExisting = false}) async {
    if (!mounted) return;
    if (refresh) {
      state = state.copyWith(isRefreshing: true, clearError: true);
    } else if (clearExisting) {
      state = state.copyWith(
        pins: const [],
        hasMore: true,
        page: 1,
        isLoading: true,
        clearError: true,
      );
    } else {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      // DEBUG ONLY: Inject simulated network latency if enabled
      await AppConstants.simulateDebugLatency();
      if (!mounted) return;

      if (state.filterConfig.filterLiked && _ref.read(likesProvider).userLikes.isEmpty) {
        await _ref.read(likesProvider.notifier).loadUserLikes();
        if (!mounted) return;
      }

      final pageToFetch = 1;
      final filter = _buildFilter(state.searchQuery, state.filterConfig);
      final sort = _getSortString(state.filterConfig);

      final resultList = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.pinsCollection).getList(
          page: pageToFetch,
          perPage: AppConstants.pinsPerPage,
          sort: sort,
          expand: 'user',
          filter: filter.isNotEmpty ? filter : null,
        ),
      );
      if (!mounted) return;

      final fetchedPins = resultList.items.map((r) => PinModel.fromRecord(r)).toList();

      _randomSeenIds
        ..clear()
        ..addAll(fetchedPins.map((p) => p.id));

      state = state.copyWith(
        pins: fetchedPins,
        page: pageToFetch,
        hasMore: fetchedPins.length < resultList.totalItems,
        isLoading: false,
        isRefreshing: false,
        clearError: true,
        feedVersion: state.feedVersion + 1,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Failed to load feed: ${e.toString()}',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading || state.isRefreshing) {
      return;
    }

    state = state.copyWith(isLoadingMore: true);

    try {
      // DEBUG ONLY: Inject simulated network latency if enabled
      await AppConstants.simulateDebugLatency();

      if (state.filterConfig.filterLiked && _ref.read(likesProvider).userLikes.isEmpty) {
        await _ref.read(likesProvider.notifier).loadUserLikes();
      }

      final nextPage = state.page + 1;
      final existingIds = state.pins.map((p) => p.id).toSet();
      String queryFilter = _buildFilter(state.searchQuery, state.filterConfig);
      final sort = _getSortString(state.filterConfig);

      // For random feed, exclude seen pins so PocketBase selects only unseen pins
      final isRandomFeed = state.filterConfig.sortOrder == null && state.searchQuery.isEmpty;
      if (isRandomFeed && _randomSeenIds.isEmpty && existingIds.isNotEmpty) {
        _randomSeenIds.addAll(existingIds);
      }

      List<PinModel> fetchedPins = const [];
      List<PinModel> newUniquePins = const [];

      if (isRandomFeed) {
        final seenSnapshot = _randomSeenIds.toList();
        final excludeCount = seenSnapshot.length > 60 ? 60 : seenSnapshot.length;
        final recentExclude = seenSnapshot.sublist(seenSnapshot.length - excludeCount);
        String randomFilter = queryFilter;
        if (recentExclude.isNotEmpty) {
          final excludeIds = recentExclude.map((id) => "id != '$id'").join(' && ');
          randomFilter = randomFilter.isNotEmpty ? '($randomFilter) && ($excludeIds)' : excludeIds;
        }

        final resultList = await PocketBaseService.instance.executeWithAutoFailover(
          (pb) => pb.collection(AppConstants.pinsCollection).getList(
            page: 1,
            perPage: AppConstants.pinsPerPage,
            sort: sort,
            expand: 'user',
            filter: randomFilter.isNotEmpty ? randomFilter : null,
          ),
        );
        fetchedPins = resultList.items.map((r) => PinModel.fromRecord(r)).toList();
        newUniquePins = fetchedPins.where((p) => !existingIds.contains(p.id)).toList();

        // Retry once excluding the oldest/first slice if a full page collided with already-seen pins
        if (newUniquePins.isEmpty &&
            fetchedPins.length >= AppConstants.pinsPerPage &&
            seenSnapshot.length > 60) {
          final firstExclude = seenSnapshot.take(60).map((id) => "id != '$id'").join(' && ');
          final retryFilter = queryFilter.isNotEmpty ? '($queryFilter) && ($firstExclude)' : firstExclude;
          final retryResult = await PocketBaseService.instance.executeWithAutoFailover(
            (pb) => pb.collection(AppConstants.pinsCollection).getList(
              page: 1,
              perPage: AppConstants.pinsPerPage,
              sort: sort,
              expand: 'user',
              filter: retryFilter.isNotEmpty ? retryFilter : null,
            ),
          );
          fetchedPins = retryResult.items.map((r) => PinModel.fromRecord(r)).toList();
          newUniquePins = fetchedPins.where((p) => !existingIds.contains(p.id)).toList();
        }
        _randomSeenIds.addAll(newUniquePins.map((p) => p.id));
      } else {
        final resultList = await PocketBaseService.instance.executeWithAutoFailover(
          (pb) => pb.collection(AppConstants.pinsCollection).getList(
            page: nextPage,
            perPage: AppConstants.pinsPerPage,
            sort: sort,
            expand: 'user',
            filter: queryFilter.isNotEmpty ? queryFilter : null,
          ),
        );
        fetchedPins = resultList.items.map((r) => PinModel.fromRecord(r)).toList();
        newUniquePins = fetchedPins.where((p) => !existingIds.contains(p.id)).toList();
      }

      final updatedList = [...state.pins, ...newUniquePins];

      final hasMore = newUniquePins.isNotEmpty && fetchedPins.length >= AppConstants.pinsPerPage;

      state = state.copyWith(
        pins: updatedList,
        page: nextPage,
        hasMore: hasMore,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: 'Failed to load more pins: ${e.toString()}',
      );
    }
  }

  void setSearchQuery(String query) {
    if (state.searchQuery == query) return;
    state = state.copyWith(searchQuery: query);
    fetchPins(clearExisting: true);
  }

  void clearSearch() {
    if (state.searchQuery.isEmpty) return;
    state = state.copyWith(searchQuery: '');
    fetchPins(clearExisting: true);
  }

  Future<void> setFilterConfig(FilterConfig config) async {
    state = state.copyWith(filterConfig: config);
    await _saveFilter(config);
    await fetchPins(clearExisting: true);
    _ref.read(albumsProvider.notifier).fetchAllAlbums(showHidden: config.filterHidden);
  }

  Future<void> resetFilters() async {
    if (!state.hasActiveFilter) return;
    state = state.copyWith(filterConfig: const FilterConfig());
    await _saveFilter(const FilterConfig());
    await fetchPins(clearExisting: true);
    _ref.read(albumsProvider.notifier).fetchAllAlbums(showHidden: false);
  }

  Future<void> subscribeRealtime() async {
    if (_isSubscribed) return;
    try {
      _unsubscribeRealtime = await _pb.collection(AppConstants.pinsCollection).subscribe('*', (e) async {
        final record = e.record;
        if (record == null) return;

        if (e.action == 'create') {
          bool matchesActiveFilters(PinModel newPin) {
            if (state.filterConfig.filterHidden && !newPin.hidden) {
              return false;
            }
            if (!state.filterConfig.filterHidden && newPin.hidden) {
              return false;
            }
            final incPhotos = state.filterConfig.shouldIncludePhotos;
            final incVideos = state.filterConfig.shouldIncludeVideos;
            if (newPin.isVideo && !incVideos) return false;
            if (!newPin.isVideo && !incPhotos) return false;
            if (state.filterConfig.filterLiked &&
                !_ref.read(likesProvider).isPinLiked(newPin.id)) {
              return false;
            }
            return true;
          }

          bool matchesQuery(PinModel pin, String q) {
            if (q.trim().isEmpty) return true;
            final words = q.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
            final text = '${pin.title} ${pin.description} ${pin.tags}'.toLowerCase();
            final normalizedText = text.replaceAll('ё', 'е');
            return words.every((w) {
              final lw = w.toLowerCase();
              return text.contains(lw) || normalizedText.contains(lw.replaceAll('ё', 'е'));
            });
          }

          try {
            // Fetch with expand user for complete display
            final fullRecord = await _pb.collection(AppConstants.pinsCollection).getOne(
              record.id,
              expand: 'user',
            );
            final newPin = PinModel.fromRecord(fullRecord);

            if (!matchesActiveFilters(newPin)) return;

            if (matchesQuery(newPin, state.searchQuery)) {
              if (!state.pins.any((p) => p.id == newPin.id)) {
                state = state.copyWith(pins: [newPin, ...state.pins], feedVersion: state.feedVersion + 1);
              }
            }
          } catch (_) {
            // Fallback to record without expansion
            final newPin = PinModel.fromRecord(record);
            if (!matchesActiveFilters(newPin)) return;
            if (matchesQuery(newPin, state.searchQuery) &&
                !state.pins.any((p) => p.id == newPin.id)) {
              state = state.copyWith(pins: [newPin, ...state.pins], feedVersion: state.feedVersion + 1);
            }
          }
        } else if (e.action == 'update') {
          try {
            final fullRecord = await _pb.collection(AppConstants.pinsCollection).getOne(
              record.id,
              expand: 'user',
            );
            final updatedPin = PinModel.fromRecord(fullRecord);
            List<PinModel> updatedList;
            if (state.filterConfig.filterHidden) {
              if (!updatedPin.hidden) {
                updatedList = state.pins.where((p) => p.id != updatedPin.id).toList();
              } else {
                updatedList = state.pins.map((p) => p.id == updatedPin.id ? updatedPin : p).toList();
              }
            } else if (updatedPin.hidden) {
              updatedList = state.pins.where((p) => p.id != updatedPin.id).toList();
            } else {
              updatedList = state.pins.map((p) => p.id == updatedPin.id ? updatedPin : p).toList();
            }
            state = state.copyWith(pins: updatedList, feedVersion: state.feedVersion + 1);
          } catch (_) {
            final updatedPin = PinModel.fromRecord(record);
            List<PinModel> updatedList;
            if (state.filterConfig.filterHidden) {
              if (!updatedPin.hidden) {
                updatedList = state.pins.where((p) => p.id != updatedPin.id).toList();
              } else {
                updatedList = state.pins.map((p) => p.id == updatedPin.id ? updatedPin : p).toList();
              }
            } else if (updatedPin.hidden) {
              updatedList = state.pins.where((p) => p.id != updatedPin.id).toList();
            } else {
              updatedList = state.pins.map((p) => p.id == updatedPin.id ? updatedPin : p).toList();
            }
            state = state.copyWith(pins: updatedList, feedVersion: state.feedVersion + 1);
          }
        } else if (e.action == 'delete') {
          final updatedList = state.pins.where((p) => p.id != record.id).toList();
          state = state.copyWith(pins: updatedList, feedVersion: state.feedVersion + 1);
        }
      });
      _isSubscribed = true;
    } catch (_) {
      // Realtime subscription error can happen if offline
    }
  }

  Future<void> unsubscribeRealtime() async {
    if (_unsubscribeRealtime != null) {
      await _unsubscribeRealtime!();
      _unsubscribeRealtime = null;
      _isSubscribed = false;
    }
  }

  Future<bool> deletePin(String pinId) async {
    try {
      await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.pinsCollection).delete(pinId),
      );
      final updatedList = state.pins.where((p) => p.id != pinId).toList();
      state = state.copyWith(pins: updatedList, feedVersion: state.feedVersion + 1);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to delete pin: ${e.toString()}');
      return false;
    }
  }

  /// Toggles the pin's visibility globally (owner-only action)
  Future<PinModel?> togglePinVisibility(String pinId, bool hidden) async {
    try {
      final updatedRecord = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.pinsCollection).update(
          pinId,
          body: {
            'hidden': hidden,
          },
          expand: 'user',
        ),
      );

      final updatedPin = PinModel.fromRecord(updatedRecord);
      List<PinModel> updatedList;
      if (state.filterConfig.filterHidden) {
        if (!hidden) {
          updatedList = state.pins.where((p) => p.id != pinId).toList();
        } else {
          updatedList = state.pins.map((p) => p.id == pinId ? updatedPin : p).toList();
        }
      } else if (hidden) {
        updatedList = state.pins.where((p) => p.id != pinId).toList();
      } else {
        updatedList = state.pins.map((p) => p.id == pinId ? updatedPin : p).toList();
      }
      state = state.copyWith(pins: updatedList, feedVersion: state.feedVersion + 1);
      return updatedPin;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PinsNotifier] Failed toggling pin visibility: $e');
      }
      state = state.copyWith(errorMessage: 'Failed to update pin visibility: ${e.toString()}');
      return null;
    }
  }

  Future<PinModel?> updatePin({
    required String pinId,
    required String title,
    required String description,
    required String tags,
    bool? hidden,
  }) async {
    try {
      final body = <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
        'tags': tags.trim(),
      };
      if (hidden != null) {
        body['hidden'] = hidden;
      }

      final updatedRecord = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.pinsCollection).update(
          pinId,
          body: body,
          expand: 'user',
        ),
      );

      final updatedPin = PinModel.fromRecord(updatedRecord);
      List<PinModel> updatedList;
      if (state.filterConfig.filterHidden) {
        if (!updatedPin.hidden) {
          updatedList = state.pins.where((p) => p.id != pinId).toList();
        } else {
          updatedList = state.pins.map((p) => p.id == pinId ? updatedPin : p).toList();
        }
      } else if (updatedPin.hidden) {
        updatedList = state.pins.where((p) => p.id != pinId).toList();
      } else {
        updatedList = state.pins.map((p) => p.id == pinId ? updatedPin : p).toList();
      }
      state = state.copyWith(pins: updatedList, feedVersion: state.feedVersion + 1);
      return updatedPin;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to update pin: ${e.toString()}');
      return null;
    }
  }

  Future<PinModel?> uploadPin({
    required String title,
    required String description,
    required List<int> imageBytes,
    required String filename,
    double? aspectRatio,
    String? dominantColor,
    String mediaType = 'image',
    List<int>? videoBytes,
    String? videoFilename,
    String tags = '',
    bool hidden = false,
    void Function(double progress)? onProgress,
    dio_pkg.CancelToken? cancelToken,
  }) async {
    state = state.copyWith(isUploading: true, uploadProgress: 0.0, clearError: true);
    dio_pkg.Dio? dio;
    try {
      final currentUser = _ref.read(authProvider).user;
      final userId = currentUser?.id ?? _pb.authStore.record?.id ?? '';

      final formMap = <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
        'user': userId,
        'mediaType': mediaType,
        'hidden': hidden.toString(),
        'photo': dio_pkg.MultipartFile.fromBytes(
          imageBytes,
          filename: filename,
        ),
      };

      if (videoBytes != null && videoBytes.isNotEmpty) {
        formMap['video'] = dio_pkg.MultipartFile.fromBytes(
          videoBytes,
          filename: videoFilename ?? 'video.mp4',
        );
      }

      if (tags.trim().isNotEmpty) {
        formMap['tags'] = tags.trim();
      }

      if (aspectRatio != null && aspectRatio > 0) {
        formMap['aspectRatio'] =
            double.parse(aspectRatio.toStringAsFixed(3)).toString();
      }

      if (dominantColor != null && dominantColor.trim().isNotEmpty) {
        formMap['dominantColor'] = dominantColor.trim();
      }

      final baseUrl = _pb.baseURL.replaceAll(RegExp(r'/+$'), '');
      final url =
          '$baseUrl/api/collections/${AppConstants.pinsCollection}/records?expand=user';
      final headers = <String, dynamic>{};
      if (_pb.authStore.token.isNotEmpty) {
        headers['Authorization'] = 'Bearer ${_pb.authStore.token}';
      }

      dio = dio_pkg.Dio(
        dio_pkg.BaseOptions(
          connectTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 90),
          headers: headers,
        ),
      );

      final response = await dio.post<Map<String, dynamic>>(
        url,
        data: dio_pkg.FormData.fromMap(formMap),
        cancelToken: cancelToken,
        onSendProgress: (sent, total) {
          if (total <= 0) return;
          final fraction = (sent / total).clamp(0.0, 1.0);
          state = state.copyWith(uploadProgress: fraction);
          onProgress?.call(fraction);
        },
      );

      final data = response.data;
      if (data == null) {
        throw Exception('Empty server response');
      }
      final record = RecordModel.fromJson(data);
      final newPin = PinModel.fromRecord(record);

      // Add newly created pin to top of list if visible or searching
      if (!hidden || state.searchQuery.isNotEmpty) {
        if (!state.pins.any((p) => p.id == newPin.id)) {
          state = state.copyWith(
            pins: [newPin, ...state.pins],
            feedVersion: state.feedVersion + 1,
          );
        }
      }

      onProgress?.call(1.0);
      state = state.copyWith(isUploading: false, uploadProgress: 1.0);
      return newPin;
    } on dio_pkg.DioException catch (e) {
      if (e.type == dio_pkg.DioExceptionType.cancel) {
        state = state.copyWith(
          isUploading: false,
          uploadProgress: 0.0,
          clearError: true,
        );
        return null;
      }
      state = state.copyWith(
        isUploading: false,
        uploadProgress: 0.0,
        errorMessage: 'Upload failed: ${e.message ?? e.toString()}',
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        uploadProgress: 0.0,
        errorMessage: 'Upload failed: ${e.toString()}',
      );
      return null;
    } finally {
      dio?.close();
    }
  }


  @override
  void dispose() {
    unsubscribeRealtime();
    super.dispose();
  }
}

final pinsProvider = StateNotifierProvider<PinsNotifier, PinsState>((ref) {
  final pb = ref.watch(pocketBaseClientProvider);
  final storage = ref.watch(pocketBaseServiceProvider).storage;
  return PinsNotifier(pb, ref, storage);
});

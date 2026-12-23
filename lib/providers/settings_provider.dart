import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';

class SettingsState {
  final bool isAutoTaggingEnabled;
  final List<String> latestUploadedTags;
  final bool showLikeCounts;
  final String languageCode;

  const SettingsState({
    this.isAutoTaggingEnabled = true,
    this.latestUploadedTags = const [],
    this.showLikeCounts = false,
    this.languageCode = 'en',
  });

  AppLanguage get language => AppLanguage.fromCode(languageCode);

  SettingsState copyWith({
    bool? isAutoTaggingEnabled,
    List<String>? latestUploadedTags,
    bool? showLikeCounts,
    String? languageCode,
  }) {
    return SettingsState(
      isAutoTaggingEnabled: isAutoTaggingEnabled ?? this.isAutoTaggingEnabled,
      latestUploadedTags: latestUploadedTags ?? this.latestUploadedTags,
      showLikeCounts: showLikeCounts ?? this.showLikeCounts,
      languageCode: languageCode ?? this.languageCode,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  SettingsNotifier()
      : super(
          SettingsState(
            languageCode: AppLanguage.resolveDeviceLanguage().code,
          ),
        ) {
    AppStrings.setLanguage(AppLanguage.resolveDeviceLanguage());
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final autoTagStr = await _storage.read(
        key: AppConstants.storageKeyAutoTaggingEnabled,
      );
      // Default is true (enabled)
      final isAutoTagging = autoTagStr != 'false';

      final showLikeCountsStr = await _storage.read(
        key: AppConstants.storageKeyShowLikeCounts,
      );
      // Default is false (experimental feature, off by default)
      final showLikeCounts = showLikeCountsStr == 'true';

      final langCodeStr = await _storage.read(
        key: AppConstants.storageKeyLanguageCode,
      );
      final languageCode =
          langCodeStr ?? AppLanguage.resolveDeviceLanguage().code;
      AppStrings.setLanguageCode(languageCode);

      final latestTagsRaw = await _storage.read(
        key: AppConstants.storageKeyLatestUploadedTags,
      );
      List<String> tags = [];
      if (latestTagsRaw != null && latestTagsRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(latestTagsRaw);
          if (decoded is List) {
            tags = decoded.map((e) => e.toString()).toList();
          }
        } catch (_) {}
      }

      state = state.copyWith(
        isAutoTaggingEnabled: isAutoTagging,
        latestUploadedTags: tags,
        showLikeCounts: showLikeCounts,
        languageCode: languageCode,
      );
    } catch (_) {}
  }

  Future<void> setAutoTaggingEnabled(bool enabled) async {
    state = state.copyWith(isAutoTaggingEnabled: enabled);
    await _storage.write(
      key: AppConstants.storageKeyAutoTaggingEnabled,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<void> setShowLikeCounts(bool enabled) async {
    state = state.copyWith(showLikeCounts: enabled);
    await _storage.write(
      key: AppConstants.storageKeyShowLikeCounts,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<void> setLanguage(AppLanguage language) async {
    AppStrings.setLanguage(language);
    state = state.copyWith(languageCode: language.code);
    await _storage.write(
      key: AppConstants.storageKeyLanguageCode,
      value: language.code,
    );
  }

  Future<void> setLanguageCode(String code) async {
    await setLanguage(AppLanguage.fromCode(code));
  }

  Future<void> saveLatestUploadedTags(List<String> tags) async {
    if (tags.isEmpty) return;
    state = state.copyWith(latestUploadedTags: tags);
    await _storage.write(
      key: AppConstants.storageKeyLatestUploadedTags,
      value: jsonEncode(tags),
    );
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>(
  (ref) {
    return SettingsNotifier();
  },
);

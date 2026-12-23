import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/oklab_color.dart';
import '../core/theme.dart';

class ThemeState {
  final ThemeMode themeMode;
  final ThemePreset preset;
  final bool isGradientEnabled;
  final bool isPatternEnabled;
  final double patternOpacity;
  final Color? customPrimary;
  final Color? customSecondary;

  const ThemeState({
    this.themeMode = ThemeMode.system,
    this.preset = ThemePreset.crimsonBerry,
    this.isGradientEnabled = false,
    this.isPatternEnabled = true,
    this.patternOpacity = 0.08,
    this.customPrimary,
    this.customSecondary,
  });

  Color get primaryColor => customPrimary ?? preset.primary;
  Color get secondaryColor => customSecondary ?? preset.secondary;

  Color get onPrimaryColor => readableOnColor(primaryColor);

  static const int _maxCacheEntries = 16;
  static final Map<String, LinearGradient> _gradientCache = <String, LinearGradient>{};
  static final Map<String, ThemeData> _themeCache = <String, ThemeData>{};

  static LinearGradient _cachedGradient(String key, LinearGradient Function() build) {
    final hit = _gradientCache[key];
    if (hit != null) return hit;
    final created = build();
    if (_gradientCache.length >= _maxCacheEntries) {
      _gradientCache.remove(_gradientCache.keys.first);
    }
    _gradientCache[key] = created;
    return created;
  }

  static ThemeData _cachedTheme(String key, ThemeData Function() build) {
    final hit = _themeCache[key];
    if (hit != null) return hit;
    final created = build();
    if (_themeCache.length >= _maxCacheEntries) {
      _themeCache.remove(_themeCache.keys.first);
    }
    _themeCache[key] = created;
    return created;
  }

  /// Cached OKLAB screen-space gradient respecting [isGradientEnabled].
  LinearGradient get activeGradient {
    final p = primaryColor;
    final s = secondaryColor;
    final key = '${p.toARGB32()}|${s.toARGB32()}|$isGradientEnabled';
    return _cachedGradient(
      key,
      () => isGradientEnabled
          ? OklabGradient.linear(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p, s],
            )
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p, p],
            ),
    );
  }

  /// Cached corner-to-corner OKLAB gradient for background pattern masks (always active).
  LinearGradient get patternGradient {
    final p = primaryColor;
    final s = secondaryColor;
    final key = 'pat|${p.toARGB32()}|${s.toARGB32()}';
    return _cachedGradient(
      key,
      () => OklabGradient.linear(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [p, s],
      ),
    );
  }

  ThemeData get lightTheme {
    final p = primaryColor;
    final s = secondaryColor;
    return _cachedTheme(
      'L|${p.toARGB32()}|${s.toARGB32()}',
      () => AppTheme.createTheme(
        brightness: Brightness.light,
        primaryColor: p,
        secondaryColor: s,
      ),
    );
  }

  ThemeData get darkTheme {
    final p = primaryColor;
    final s = secondaryColor;
    return _cachedTheme(
      'D|${p.toARGB32()}|${s.toARGB32()}',
      () => AppTheme.createTheme(
        brightness: Brightness.dark,
        primaryColor: p,
        secondaryColor: s,
      ),
    );
  }

  ThemeState copyWith({
    ThemeMode? themeMode,
    ThemePreset? preset,
    bool? isGradientEnabled,
    bool? isPatternEnabled,
    double? patternOpacity,
    Color? customPrimary,
    Color? customSecondary,
    bool clearCustomColors = false,
  }) {
    return ThemeState(
      themeMode: themeMode ?? this.themeMode,
      preset: preset ?? this.preset,
      isGradientEnabled: isGradientEnabled ?? this.isGradientEnabled,
      isPatternEnabled: isPatternEnabled ?? this.isPatternEnabled,
      patternOpacity: patternOpacity ?? this.patternOpacity,
      customPrimary: clearCustomColors
          ? null
          : (customPrimary ?? this.customPrimary),
      customSecondary: clearCustomColors
          ? null
          : (customSecondary ?? this.customSecondary),
    );
  }
}

class ThemeNotifier extends StateNotifier<ThemeState> {
  static const String _storageKeyThemeMode = 'app_theme_mode';
  static const String _storageKeyPresetId = 'app_theme_preset_id';
  static const String _storageKeyGradient = 'app_theme_gradient';
  static const String _storageKeyPattern = 'app_theme_pattern';
  static const String _storageKeyPatternOpacity = 'app_theme_pattern_opacity';
  static const String _storageKeyCustomPrimary = 'app_custom_primary';
  static const String _storageKeyCustomSecondary = 'app_custom_secondary';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  ThemeNotifier() : super(const ThemeState()) {
    _loadPersistedTheme();
  }

  Future<void> _loadPersistedTheme() async {
    try {
      final modeStr = await _storage.read(key: _storageKeyThemeMode);
      final presetId = await _storage.read(key: _storageKeyPresetId);
      final gradStr = await _storage.read(key: _storageKeyGradient);
      final patternStr = await _storage.read(key: _storageKeyPattern);
      final opacityStr = await _storage.read(key: _storageKeyPatternOpacity);
      final customPrimStr = await _storage.read(key: _storageKeyCustomPrimary);
      final customSecStr = await _storage.read(key: _storageKeyCustomSecondary);

      ThemeMode mode = ThemeMode.system;
      if (modeStr == 'light') mode = ThemeMode.light;
      if (modeStr == 'dark') mode = ThemeMode.dark;

      final preset = presetId != null
          ? ThemePreset.fromId(presetId)
          : ThemePreset.crimsonBerry;
      final isGradient = gradStr == 'true';
      final isPattern = patternStr == null || patternStr == 'true';
      final opacity = opacityStr != null ? (double.tryParse(opacityStr) ?? 0.08) : 0.08;

      Color? customPrimary;
      Color? customSecondary;
      if (customPrimStr != null && int.tryParse(customPrimStr) != null) {
        customPrimary = Color(int.parse(customPrimStr));
      }
      if (customSecStr != null && int.tryParse(customSecStr) != null) {
        customSecondary = Color(int.parse(customSecStr));
      }

      state = state.copyWith(
        themeMode: mode,
        preset: preset,
        isGradientEnabled: isGradient,
        isPatternEnabled: isPattern,
        patternOpacity: opacity,
        customPrimary: customPrimary,
        customSecondary: customSecondary,
      );
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    String val = 'dark';
    if (mode == ThemeMode.light) val = 'light';
    if (mode == ThemeMode.system) val = 'system';
    await _storage.write(key: _storageKeyThemeMode, value: val);
  }

  Future<void> setPreset(ThemePreset preset) async {
    if (preset.id == 'custom') {
      state = state.copyWith(
        preset: preset,
        customPrimary: state.customPrimary ?? preset.primary,
        customSecondary: state.customSecondary ?? preset.secondary,
      );
      await _storage.write(key: _storageKeyPresetId, value: preset.id);
      return;
    }
    state = state.copyWith(preset: preset, clearCustomColors: true);
    await _storage.write(key: _storageKeyPresetId, value: preset.id);
    await _storage.delete(key: _storageKeyCustomPrimary);
    await _storage.delete(key: _storageKeyCustomSecondary);
  }

  Future<void> toggleGradient(bool enabled) async {
    state = state.copyWith(isGradientEnabled: enabled);
    await _storage.write(
      key: _storageKeyGradient,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<void> togglePattern(bool enabled) async {
    state = state.copyWith(isPatternEnabled: enabled);
    await _storage.write(
      key: _storageKeyPattern,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<void> setPatternOpacity(double opacity) async {
    final clamped = opacity.clamp(0.0, 1.0);
    state = state.copyWith(patternOpacity: clamped);
    await _storage.write(
      key: _storageKeyPatternOpacity,
      value: clamped.toString(),
    );
  }

  Future<void> setCustomColors({
    required Color primary,
    required Color secondary,
  }) async {
    state = state.copyWith(
      preset: ThemePreset.custom,
      customPrimary: primary,
      customSecondary: secondary,
    );
    await _storage.write(
      key: _storageKeyPresetId,
      value: ThemePreset.custom.id,
    );
    await _storage.write(
      key: _storageKeyCustomPrimary,
      value: primary.toARGB32().toString(),
    );
    await _storage.write(
      key: _storageKeyCustomSecondary,
      value: secondary.toARGB32().toString(),
    );
  }
}

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeState>((ref) {
  return ThemeNotifier();
});

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/theme.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/server_config_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/app_confirm_dialog.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/custom_palette_dialog.dart';
import '../widgets/language_selector_sheet.dart';
import '../widgets/pattern_background.dart';
import '../widgets/server_details_sheet.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/glass_surface.dart';
import '../widgets/ui/screen_space_gradient.dart';
import 'login_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _isSavingProfile = false;
  bool _isUploadingAvatar = false;
  Uint8List? _selectedAvatarBytes;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) {
      _nameController.text = user.name;
      _usernameController.text = user.username;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 88,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _selectedAvatarBytes = bytes;
          _isUploadingAvatar = true;
        });

        final success = await ref
            .read(authProvider.notifier)
            .updateProfile(avatarBytes: bytes, avatarFilename: image.name);

        if (!mounted) return;
        setState(() => _isUploadingAvatar = false);
        if (success) {
          AppSnackBar.show(
            context,
            AppStrings.profilePictureUpdated,
            isSuccess: true,
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingAvatar = false);
      AppSnackBar.show(
        context,
        AppStrings.pickAvatarFailed(e.toString()),
        isError: true,
      );
    }
  }

  Future<void> _saveProfileInfo() async {
    setState(() => _isSavingProfile = true);

    final success = await ref.read(authProvider.notifier).updateProfile(
      name: _nameController.text.trim(),
      username: _usernameController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSavingProfile = false);

    if (success) {
      AppSnackBar.show(context, AppStrings.profileSaved, isSuccess: true);
    } else {
      AppSnackBar.show(
        context,
        AppStrings.failedToUpdateProfile,
        isError: true,
      );
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await AppConfirmDialog.show(
      context,
      title: AppStrings.signOut,
      message: AppStrings.signOutConfirmMessage,
      confirmLabel: AppStrings.signOut,
      isDestructive: true,
    );

    if (confirm && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  Widget _buildSectionTitle(String title, IconData icon, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Row(
        children: [
          Icon(
            icon,
            size: AppDimensions.iconSmall,
            color: AppPalette.textSecondary(isDark),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppPalette.textSecondary(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeModeChip({
    required ThemeMode mode,
    required String label,
    required IconData icon,
    required bool active,
    required bool isDark,
    required ThemeState themeState,
  }) {
    final fg = active
        ? themeState.onPrimaryColor
        : AppPalette.textSecondary(isDark);

    final inner = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: AppDimensions.iconSmall, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );

    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          ref.read(themeProvider.notifier).setThemeMode(mode);
        },
        child: active
            ? ScreenSpaceGradientBox(
                borderRadius: AppDimensions.nestedBorderRadius(
                  AppDimensions.cardRadius,
                  4,
                ),
                child: inner,
              )
            : inner,
      ),
    );
  }

  Widget _buildDefaultAvatar(UserModel? user, bool isDark) {
    final letter = user?.displayName.isNotEmpty == true
        ? user!.displayName[0].toUpperCase()
        : AppStrings.userDefault;
    return Container(
      color: AppPalette.raised(isDark),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: AppPalette.textPrimary(isDark),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final themeState = ref.watch(themeProvider);
    final settingsState = ref.watch(settingsProvider);
    final serverState = ref.watch(serverConfigProvider);
    final supportsAi = serverState.capabilities.supportsAiTagging;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = authState.user;
    final topInset = MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(AppStrings.profileAndSettings),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: PatternBackground(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, topInset + 16, 16, 32),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Profile Card (concentric outer 20px with 16px padding -> 12px inner inputs)
              AppSectionCard(
                borderRadius: AppDimensions.cardBorderRadiusExtraLarge,
                padding: AppDimensions.cardPadding,
                child: Column(
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: _isUploadingAvatar ? null : _pickAvatar,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            SizedBox(
                              width: AppDimensions.avatarSizeLarge,
                              height: AppDimensions.avatarSizeLarge,
                              child: ScreenSpaceGradientBox(
                                shape: BoxShape.circle,
                                showSpecularHighlight: false,
                                child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: ClipOval(
                                    child: _selectedAvatarBytes != null
                                        ? Image.memory(
                                            _selectedAvatarBytes!,
                                            fit: BoxFit.cover,
                                          )
                                        : (user != null &&
                                                user.avatarUrl.isNotEmpty)
                                            ? CachedNetworkImage(
                                                imageUrl: user.avatarUrl,
                                                fit: BoxFit.cover,
                                                errorWidget: (_, _, _) =>
                                                    _buildDefaultAvatar(
                                                  user,
                                                  isDark,
                                                ),
                                              )
                                            : _buildDefaultAvatar(user, isDark),
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: AppDimensions.avatarCameraBadgeSize,
                              height: AppDimensions.avatarCameraBadgeSize,
                              decoration: BoxDecoration(
                                color: themeState.primaryColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppPalette.card(isDark),
                                  width: 2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: _isUploadingAvatar
                                  ? SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: themeState.onPrimaryColor,
                                      ),
                                    )
                                  : Icon(
                                      Icons.camera_alt_outlined,
                                      size: 13,
                                      color: themeState.onPrimaryColor,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: AppStrings.displayName,
                        prefixIcon: const Icon(Icons.badge_outlined, size: 18),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _usernameController,
                      decoration: InputDecoration(
                        labelText: AppStrings.username,
                        prefixIcon:
                            const Icon(Icons.alternate_email_rounded, size: 18),
                      ),
                    ),
                    const SizedBox(height: 16),

                    AppButton.primary(
                      label: AppStrings.saveProfileDetails,
                      isLoading: _isSavingProfile,
                      expanded: true,
                      onPressed: _isSavingProfile ? null : _saveProfileInfo,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. Appearance / Theme
              _buildSectionTitle(
                AppStrings.themeSettings,
                Icons.palette_outlined,
                isDark,
              ),

              AppSectionCard(
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    _buildThemeModeChip(
                      mode: ThemeMode.dark,
                      label: AppStrings.themeDark,
                      icon: Icons.dark_mode_outlined,
                      active: themeState.themeMode == ThemeMode.dark,
                      isDark: isDark,
                      themeState: themeState,
                    ),
                    _buildThemeModeChip(
                      mode: ThemeMode.light,
                      label: AppStrings.themeLight,
                      icon: Icons.light_mode_outlined,
                      active: themeState.themeMode == ThemeMode.light,
                      isDark: isDark,
                      themeState: themeState,
                    ),
                    _buildThemeModeChip(
                      mode: ThemeMode.system,
                      label: AppStrings.themeSystem,
                      icon: Icons.settings_brightness_outlined,
                      active: themeState.themeMode == ThemeMode.system,
                      isDark: isDark,
                      themeState: themeState,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppStrings.colorPalettes,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppPalette.textSecondary(isDark),
                      ),
                    ),
                    if (themeState.preset.id == 'custom')
                      AppButton.ghost(
                        label: AppStrings.editColors,
                        icon: Icons.tune_rounded,
                        size: AppButtonSize.small,
                        onPressed: () => CustomPaletteDialog.show(context),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: AppDimensions.gridAspectRatioPreset,
                ),
                itemCount: ThemePreset.presets.length,
                itemBuilder: (context, index) {
                  final preset = ThemePreset.presets[index];
                  final isCustom = preset.id == 'custom';
                  final isSelected = themeState.preset.id == preset.id;

                  final gradient = isCustom
                      ? AppTheme.get45DegreeGradient(
                          themeState.customPrimary ?? preset.primary,
                          themeState.customSecondary ?? preset.secondary,
                        )
                      : preset.gradient45;

                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(themeProvider.notifier).setPreset(preset);
                      if (isCustom) {
                        CustomPaletteDialog.show(context);
                      }
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppPalette.card(isDark),
                        borderRadius: AppDimensions.cardBorderRadius,
                        border: isSelected
                            ? Border.all(
                                color: themeState.primaryColor,
                                width: 1.5,
                              )
                            : null,
                      ),
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: gradient,
                            ),
                            child: isSelected
                                ? Icon(
                                    Icons.check_rounded,
                                    color: themeState.onPrimaryColor,
                                    size: AppDimensions.iconStandard,
                                  )
                                : (isCustom
                                    ? const Icon(
                                        Icons.edit_outlined,
                                        color: Colors.white,
                                        size: 16,
                                      )
                                    : null),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            preset.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: isSelected
                                  ? themeState.primaryColor
                                  : AppPalette.textPrimary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),

              AppSectionCard(
                child: Column(
                  children: [
                    AppCheckRow(
                      title: AppStrings.enableGradient,
                      isChecked: themeState.isGradientEnabled,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(themeProvider.notifier)
                            .toggleGradient(!themeState.isGradientEnabled);
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    AppCheckRow(
                      title: AppStrings.patternBackground,
                      isChecked: themeState.isPatternEnabled,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(themeProvider.notifier)
                            .togglePattern(!themeState.isPatternEnabled);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 3. Pins Section
              _buildSectionTitle(
                AppStrings.pins,
                Icons.push_pin_outlined,
                isDark,
              ),
              AppSectionCard(
                child: Column(
                  children: [
                    AppCheckRow(
                      title: AppStrings.autoTagging,
                      subtitle: supportsAi
                          ? null
                          : AppStrings.requiresCloudflareWorker,
                      enabled: supportsAi,
                      isChecked: supportsAi && settingsState.isAutoTaggingEnabled,
                      onTap: supportsAi
                          ? () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(settingsProvider.notifier)
                                  .setAutoTaggingEnabled(
                                    !settingsState.isAutoTaggingEnabled,
                                  );
                            }
                          : null,
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    AppCheckRow(
                      title: AppStrings.showLikeCounts,
                      isChecked: settingsState.showLikeCounts,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(settingsProvider.notifier)
                            .setShowLikeCounts(!settingsState.showLikeCounts);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 4. Language & Security
              _buildSectionTitle(
                AppStrings.languageAndText,
                Icons.translate_rounded,
                isDark,
              ),
              AppSectionCard(
                child: AppSettingsRow(
                  title: AppStrings.language,
                  valueText: settingsState.language.displayName,
                  onTap: () => LanguageSelectorSheet.show(context),
                ),
              ),

              const SizedBox(height: 24),

              _buildSectionTitle(
                AppStrings.security,
                Icons.shield_outlined,
                isDark,
              ),
              AppSectionCard(
                child: Column(
                  children: [
                    AppSettingsRow(
                      title: AppStrings.serverDetails,
                      icon: Icons.dns_outlined,
                      valueText: serverState.capabilities.isCloudflareWorker
                          ? 'Worker'
                          : 'PocketBase',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ServerDetailsSheet.show(context);
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    AppSettingsRow(
                      title: AppStrings.changePassword,
                      icon: Icons.key_rounded,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ChangePasswordSheet.show(context);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // 5. Sign Out
              AppButton.destructive(
                label: AppStrings.signOut,
                icon: Icons.logout_rounded,
                size: AppButtonSize.large,
                expanded: true,
                onPressed: _handleLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/server_config_provider.dart';
import '../services/deep_link_service.dart';
import '../widgets/pattern_background.dart';
import '../widgets/server_config_sheet.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/screen_space_gradient.dart';
import 'feed_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final bool openAdvancedOnStart;

  const LoginScreen({
    super.key,
    this.openAdvancedOnStart = false,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identityController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    if (widget.openAdvancedOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ServerConfigSheet.show(context);
      });
    }
  }

  @override
  void dispose() {
    _identityController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final serverConfig = ref.read(serverConfigProvider).config;
    if (!serverConfig.hasServerConfigured && !serverConfig.hasLocalUrl) {
      final saved = await ServerConfigSheet.show(
        context,
        notice: AppStrings.serverNotConfigured,
      );
      if (!saved || !mounted) return;
    }

    if (!_formKey.currentState!.validate()) return;

    final success = await ref.read(authProvider.notifier).login(
      _identityController.text,
      _passwordController.text,
    );

    if (success && mounted) {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const FeedScreen()),
      );
      DeepLinkService.instance.processPendingDeepLink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLoading = authState.status == AuthStatus.authenticating;
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);
    final negative = AppPalette.negative(isDark);

    return Scaffold(
      body: PatternBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: SizedBox(
                          width: 96,
                          height: 96,
                          child: ScreenSpaceGradientBox(
                            shape: BoxShape.circle,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: SvgPicture.asset(
                                'assets/images/logo_mono.svg',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      Text(
                        AppStrings.welcomeToApp,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppStrings.signInToAccessFeed,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: secondaryText),
                      ),
                      const SizedBox(height: 24),

                      if (authState.errorMessage != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: negative.withValues(alpha: 0.12),
                            borderRadius: AppDimensions.inputBorderRadius,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: negative,
                                size: AppDimensions.iconStandard,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SelectableText(
                                  authState.errorMessage!,
                                  style: TextStyle(
                                    color: negative,
                                    fontSize: 13,
                                    height: 1.4,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      AppSectionCard(
                        borderRadius: AppDimensions.cardBorderRadiusExtraLarge,
                        padding: AppDimensions.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _identityController,
                              keyboardType: TextInputType.text,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration: InputDecoration(
                                hintText: AppStrings.usernameOrEmail,
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 18,
                                ),
                              ),
                              validator: (value) =>
                                  (value == null || value.trim().isEmpty)
                                      ? AppStrings.usernameOrEmailRequired
                                      : null,
                            ),
                            const SizedBox(height: 12),

                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _handleLogin(),
                              decoration: InputDecoration(
                                hintText: AppStrings.password,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                  size: 18,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                              validator: (value) =>
                                  (value == null || value.isEmpty)
                                      ? AppStrings.passwordRequired
                                      : null,
                            ),
                            const SizedBox(height: 20),

                            AppButton.primary(
                              label: AppStrings.signIn,
                              size: AppButtonSize.large,
                              isLoading: isLoading,
                              expanded: true,
                              pill: true,
                              onPressed: isLoading ? null : _handleLogin,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      Center(
                        child: TextButton(
                          onPressed: () => ServerConfigSheet.show(context),
                          style: TextButton.styleFrom(
                            foregroundColor: AppPalette.textMuted(isDark),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            AppStrings.advanced,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppPalette.textMuted(isDark),
                            ),
                          ),
                        ),
                      ),

                      if (kDebugMode && AppConstants.pbBaseUrl.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.card(isDark),
                            borderRadius: AppDimensions.chipBorderRadius,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.developer_mode_rounded,
                                size: 14,
                                color: AppPalette.textMuted(isDark),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '[DEBUG] ${AppConstants.pbBaseUrl}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AppPalette.textMuted(isDark),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/server_config.dart';
import '../core/theme.dart';
import '../providers/server_config_provider.dart';
import 'ui/app_button.dart';
import 'ui/app_controls.dart';
import 'ui/app_modal_sheet.dart';

/// Clean modal sheet for configuring the primary PocketBase / Cloudflare Worker
/// URL and an optional Local LAN URL for home Wi-Fi direct transfers.
class ServerConfigSheet extends ConsumerStatefulWidget {
  final String? notice;

  const ServerConfigSheet({super.key, this.notice});

  static Future<bool> show(BuildContext context, {String? notice}) async {
    final result = await AppModalSheet.show<bool>(
      context,
      builder: (_) => ServerConfigSheet(notice: notice),
    );
    return result == true;
  }

  @override
  ConsumerState<ServerConfigSheet> createState() => _ServerConfigSheetState();
}

class _ServerConfigSheetState extends ConsumerState<ServerConfigSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _primaryController;
  late final TextEditingController _localController;

  bool _isTesting = false;
  bool _isSaving = false;
  ServerCapabilities? _testResult;

  @override
  void initState() {
    super.initState();
    final config = ref.read(serverConfigProvider).config;
    _primaryController = TextEditingController(text: config.primaryUrl);
    _localController = TextEditingController(text: config.localUrl);
  }

  @override
  void dispose() {
    _primaryController.dispose();
    _localController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    try {
      final result =
          await ref.read(serverConfigProvider.notifier).testConnection(
                primaryUrl: _primaryController.text,
                localUrl: _localController.text,
              );
      if (mounted) {
        setState(() => _testResult = result);
      }
    } finally {
      if (mounted) setState(() => _isTesting = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      await ref.read(serverConfigProvider.notifier).saveAndApply(
            primaryUrl: _primaryController.text,
            localUrl: _localController.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppSnackBar.show(context, AppStrings.serverSaved, isSuccess: true);
    } catch (_) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryText = AppPalette.textSecondary(isDark);
    final mutedText = AppPalette.textMuted(isDark);
    final isBusy = _isTesting || _isSaving;

    return AppModalSheet(
      title: AppStrings.serverConfiguration,
      icon: Icons.dns_outlined,
      trailing: IconButton(
        icon: const Icon(Icons.close_rounded, size: AppDimensions.iconLarge),
        color: secondaryText,
        onPressed: isBusy ? null : () => Navigator.of(context).pop(false),
      ),
      bodyPadding: AppDimensions.sheetBodyPadding,
      footer: Row(
        children: [
          Expanded(
            child: AppButton.secondary(
              label: _isTesting
                  ? AppStrings.testingConnection
                  : AppStrings.testConnection,
              isLoading: _isTesting,
              expanded: true,
              onPressed: isBusy ? null : _testConnection,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AppButton.primary(
              label: AppStrings.save,
              isLoading: _isSaving,
              expanded: true,
              onPressed: isBusy ? null : _save,
            ),
          ),
        ],
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.notice != null && widget.notice!.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.raised(isDark),
                    borderRadius: AppDimensions.inputBorderRadius,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: AppDimensions.iconStandard,
                        color: secondaryText,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.notice!,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppPalette.textPrimary(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              Text(
                AppStrings.serverUrl,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: secondaryText,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _primaryController,
                enabled: !isBusy,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: AppStrings.serverUrlHint,
                  prefixIcon: const Icon(Icons.link_rounded, size: 18),
                ),
                validator: (value) {
                  final raw = value ?? '';
                  if (!ServerConfig.isValidUrl(raw)) {
                    return AppStrings.invalidServerUrl;
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              Text(
                AppStrings.localLanUrlOptional,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: secondaryText,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _localController,
                enabled: !isBusy,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  hintText: AppStrings.localLanUrlHint,
                  prefixIcon: const Icon(Icons.wifi_rounded, size: 18),
                ),
                validator: (value) {
                  final raw = (value ?? '').trim();
                  if (raw.isEmpty) return null;
                  if (!ServerConfig.isValidUrl(raw)) {
                    return AppStrings.invalidServerUrl;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                AppStrings.localLanUrlHelper,
                style: TextStyle(
                  fontSize: 12,
                  color: mutedText,
                  height: 1.35,
                ),
              ),

              if (_testResult != null) ...[
                const SizedBox(height: 16),
                _TestResultBanner(result: _testResult!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TestResultBanner extends StatelessWidget {
  final ServerCapabilities result;

  const _TestResultBanner({required this.result});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dotColor = result.isReachable
        ? AppPalette.positive(isDark)
        : AppPalette.negative(isDark);
    final statusLabel = result.isReachable
        ? AppStrings.connectedStatus
        : AppStrings.unreachableStatus;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: dotColor.withValues(alpha: 0.12),
        borderRadius: AppDimensions.inputBorderRadius,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              result.isReachable
                  ? '$statusLabel • ${result.backendProvider}'
                  : statusLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppPalette.textPrimary(isDark),
              ),
            ),
          ),
          if (result.latencyMs != null)
            Text(
              '${result.latencyMs} ms',
              style: TextStyle(
                fontSize: 12,
                color: AppPalette.textSecondary(isDark),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

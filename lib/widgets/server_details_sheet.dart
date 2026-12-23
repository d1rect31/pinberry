import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/image_memory_cache.dart';
import '../core/theme.dart';
import '../core/video_disk_cache.dart';
import '../providers/auth_provider.dart';
import '../providers/server_config_provider.dart';
import '../screens/login_screen.dart';
import 'app_confirm_dialog.dart';
import 'ui/app_button.dart';
import 'ui/app_controls.dart';
import 'ui/app_modal_sheet.dart';

/// Read-only diagnostics & capability panel under Profile -> Security -> Server details,
/// with a safe "Change server" action that signs out and clears local caches.
class ServerDetailsSheet extends ConsumerWidget {
  const ServerDetailsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppModalSheet.show<void>(
      context,
      builder: (_) => const ServerDetailsSheet(),
    );
  }

  Future<void> _handleChangeServer(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.changeServerConfirmTitle,
      message: AppStrings.changeServerConfirmMessage,
      confirmLabel: AppStrings.changeServer,
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(authProvider.notifier).logout();
    ImageMemoryCache.instance.clear();
    await VideoDiskCache.instance.clearCache();

    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(openAdvancedOnStart: true),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(serverConfigProvider);
    final caps = state.capabilities;
    final config = state.config;
    final secondaryText = AppPalette.textSecondary(isDark);
    final mutedText = AppPalette.textMuted(isDark);
    final positive = AppPalette.positive(isDark);
    final negative = AppPalette.negative(isDark);

    final statusColor = caps.isReachable ? positive : negative;
    final statusText = caps.isReachable
        ? (caps.latencyMs != null
            ? '${AppStrings.connectedStatus} • ${caps.latencyMs} ms'
            : AppStrings.connectedStatus)
        : AppStrings.unreachableStatus;

    final connectionLabel = caps.connectionType == 'Local LAN'
        ? AppStrings.directLan
        : (caps.connectionType == 'Remote HTTPS'
            ? AppStrings.remoteHttps
            : caps.connectionType);

    return AppModalSheet(
      title: AppStrings.serverDetails,
      icon: Icons.dns_outlined,
      trailing: state.isProbing
          ? const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : IconButton(
              icon: const Icon(Icons.refresh_rounded, size: AppDimensions.iconLarge),
              color: secondaryText,
              onPressed: () =>
                  ref.read(serverConfigProvider.notifier).refreshDetails(),
            ),
      bodyPadding: AppDimensions.sheetBodyPadding,
      footer: AppButton.destructive(
        label: AppStrings.changeServer,
        icon: Icons.swap_horiz_rounded,
        expanded: true,
        onPressed: () => _handleChangeServer(context, ref),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSectionCard(
              child: Column(
                children: [
                  _DetailRow(
                    label: AppStrings.status,
                    value: statusText,
                    dotColor: statusColor,
                    tabular: true,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.serviceProvider,
                    value: caps.backendProvider,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.webLink,
                    value: config.primaryUrl.isNotEmpty
                        ? config.primaryUrl
                        : AppStrings.notConfigured,
                    onTap: config.primaryUrl.isNotEmpty
                        ? () {
                            Clipboard.setData(
                              ClipboardData(text: config.primaryUrl),
                            );
                            AppSnackBar.show(
                              context,
                              AppStrings.copiedToClipboard,
                              isSuccess: true,
                            );
                          }
                        : null,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.activeConnection,
                    value: connectionLabel,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.ipAddress,
                    value: caps.resolvedIp ?? '—',
                    tabular: true,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.localLanUrlOptional,
                    value: config.hasLocalUrl
                        ? config.localUrl
                        : AppStrings.notConfigured,
                    mutedValue: !config.hasLocalUrl,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                AppStrings.capabilities,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: mutedText,
                ),
              ),
            ),

            AppSectionCard(
              child: Column(
                children: [
                  _DetailRow(
                    label: AppStrings.webSharePreviews,
                    value: caps.supportsShareLinks
                        ? AppStrings.available
                        : AppStrings.unavailable,
                    dotColor: caps.supportsShareLinks ? positive : mutedText,
                    mutedValue: !caps.supportsShareLinks,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.edgeVideoCache,
                    value: caps.supportsEdgeVideo
                        ? AppStrings.available
                        : AppStrings.unavailable,
                    dotColor: caps.supportsEdgeVideo ? positive : mutedText,
                    mutedValue: !caps.supportsEdgeVideo,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _DetailRow(
                    label: AppStrings.aiAutoTagging,
                    value: caps.supportsAiTagging
                        ? AppStrings.available
                        : AppStrings.unavailable,
                    dotColor: caps.supportsAiTagging ? positive : mutedText,
                    mutedValue: !caps.supportsAiTagging,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? dotColor;
  final bool tabular;
  final bool mutedValue;
  final VoidCallback? onTap;

  const _DetailRow({
    required this.label,
    required this.value,
    this.dotColor,
    this.tabular = false,
    this.mutedValue = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: AppPalette.textSecondary(isDark),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: mutedValue
                          ? AppPalette.textMuted(isDark)
                          : AppPalette.textPrimary(isDark),
                      fontFeatures: tabular
                          ? const [FontFeature.tabularFigures()]
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

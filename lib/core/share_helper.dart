import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/album_model.dart';
import '../models/pin_model.dart';
import '../widgets/ui/app_controls.dart';
import 'app_strings.dart';
import 'constants.dart';
import 'image_memory_cache.dart';
import 'video_disk_cache.dart';

class ShareHelper {
  ShareHelper._();

  static Future<void> sharePin({
    required BuildContext context,
    required PinModel pin,
  }) async {
    // With Cloudflare Worker gateway: share privacy-preserving edge preview link.
    if (AppConstants.capabilities.supportsShareLinks && pin.shareUrl.isNotEmpty) {
      final shareUrl = pin.shareUrl;
      await Clipboard.setData(ClipboardData(text: shareUrl));

      if (context.mounted) {
        AppSnackBar.show(context, AppStrings.shareLinkCopied, isSuccess: true);
      }

      try {
        await Share.share(
          shareUrl,
          subject: pin.title.isNotEmpty ? pin.title : AppStrings.appName,
        );
      } catch (_) {}
      return;
    }

    // Direct PocketBase fallback (no Worker): share the actual media file so we
    // never expose raw server API URLs or broken /p/ links.
    if (kIsWeb) {
      if (context.mounted) {
        AppSnackBar.show(context, AppStrings.failedToShareFile, isError: true);
      }
      return;
    }

    try {
      final subject = pin.title.isNotEmpty ? pin.title : AppStrings.appName;
      if (pin.isVideo) {
        var videoFile = await VideoDiskCache.instance.getCachedFile(
          pin.id,
          pin.video,
        );
        videoFile ??= await VideoDiskCache.instance.downloadAndCache(
          pinId: pin.id,
          filename: pin.video,
          url: pin.videoUrl,
          isForeground: true,
        );
        if (videoFile == null || !await videoFile.exists()) {
          if (context.mounted) {
            AppSnackBar.show(context, AppStrings.failedToShareFile, isError: true);
          }
          return;
        }
        await Share.shareXFiles([XFile(videoFile.path)], subject: subject);
        return;
      }

      final bytes = ImageMemoryCache.instance.get(pin.originalUrl) ??
          await ImageMemoryCache.instance.fetchAndCache(url: pin.originalUrl);
      if (bytes == null || bytes.isEmpty) {
        if (context.mounted) {
          AppSnackBar.show(context, AppStrings.failedToShareFile, isError: true);
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final safeName = pin.photo.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '');
      final fileName = safeName.isNotEmpty ? safeName : '${pin.id}.jpg';
      final tempFile = File('${tempDir.path}/$fileName');
      await tempFile.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([XFile(tempFile.path)], subject: subject);
    } catch (_) {
      if (context.mounted) {
        AppSnackBar.show(context, AppStrings.failedToShareFile, isError: true);
      }
    }
  }

  static Future<void> shareAlbum({
    required BuildContext context,
    required AlbumModel album,
  }) async {
    if (!AppConstants.capabilities.supportsShareLinks || album.shareUrl.isEmpty) {
      if (context.mounted) {
        AppSnackBar.show(context, AppStrings.albumShareRequiresWorker);
      }
      return;
    }

    final shareUrl = album.shareUrl;
    await Clipboard.setData(ClipboardData(text: shareUrl));

    if (context.mounted) {
      AppSnackBar.show(context, AppStrings.shareLinkCopied, isSuccess: true);
    }

    try {
      await Share.share(
        shareUrl,
        subject: album.title.isNotEmpty ? album.title : AppStrings.appName,
      );
    } catch (_) {}
  }
}

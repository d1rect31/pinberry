import 'dart:ui' as ui;

import 'package:croppy/croppy.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../core/theme.dart';

/// Output returned by [ImageCropService.cropImage] containing encoded bytes,
/// normalized filename, output dimensions, and non-destructive transform data.
class CroppedImageOutput {
  final Uint8List bytes;
  final String fileName;
  final CroppableImageData transformations;
  final int width;
  final int height;

  const CroppedImageOutput({
    required this.bytes,
    required this.fileName,
    required this.transformations,
    required this.width,
    required this.height,
  });
}

class _JpgEncodePayload {
  final Uint8List rgba;
  final int width;
  final int height;
  final int quality;

  const _JpgEncodePayload({
    required this.rgba,
    required this.width,
    required this.height,
    required this.quality,
  });
}

Uint8List _encodeJpgInIsolate(_JpgEncodePayload p) {
  final decoded = img.Image.fromBytes(
    width: p.width,
    height: p.height,
    bytes: p.rgba.buffer,
    bytesOffset: p.rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return Uint8List.fromList(img.encodeJpg(decoded, quality: p.quality));
}

/// Pure-Flutter wrapper around `croppy`'s Cupertino image cropper styled to
/// match Pinberry's font, typography, and Slate Glass dark theme.
class ImageCropService {
  ImageCropService._();

  static bool get isSupported => true;

  /// Builds a [CupertinoThemeData] for `croppy` that inherits the active
  /// Material font family and matches Pinberry's Slate Glass palette.
  static CupertinoThemeData buildCupertinoCropperTheme(
    BuildContext context, {
    required Color accentColor,
  }) {
    final baseText = Theme.of(context).textTheme.bodyMedium;
    final fontFamily = baseText?.fontFamily;
    final fontFamilyFallback = baseText?.fontFamilyFallback;

    TextStyle style({
      required double fontSize,
      required FontWeight fontWeight,
      required Color color,
    }) {
      return TextStyle(
        inherit: false,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: 0.0,
        decoration: TextDecoration.none,
      );
    }

    return CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: accentColor,
      scaffoldBackgroundColor: AppPalette.backgroundDark,
      barBackgroundColor: AppPalette.surfaceDark,
      textTheme: CupertinoTextThemeData(
        primaryColor: accentColor,
        textStyle: style(
          fontSize: 15.0,
          fontWeight: FontWeight.w500,
          color: AppPalette.textPrimaryDark,
        ),
        actionTextStyle: style(
          fontSize: 15.0,
          fontWeight: FontWeight.w600,
          color: accentColor,
        ),
        actionSmallTextStyle: style(
          fontSize: 14.0,
          fontWeight: FontWeight.w600,
          color: accentColor,
        ),
        navActionTextStyle: style(
          fontSize: 14.0,
          fontWeight: FontWeight.w600,
          color: accentColor,
        ),
        navTitleTextStyle: style(
          fontSize: 18.0,
          fontWeight: FontWeight.w600,
          color: AppPalette.textPrimaryDark,
        ),
      ),
    );
  }

  /// Replaces or appends the output image extension (`.png` or `.jpg`).
  static String normalizedCroppedFileName(
    String originalFileName, {
    required bool preservePng,
  }) {
    final ext = preservePng ? '.png' : '.jpg';
    final trimmed = originalFileName.trim();
    if (trimmed.isEmpty) return 'cropped$ext';
    final dot = trimmed.lastIndexOf('.');
    final base = dot > 0 ? trimmed.substring(0, dot) : trimmed;
    return '$base$ext';
  }

  static Future<CroppedImageOutput?> cropImage({
    required BuildContext context,
    required ImageProvider imageProvider,
    required String originalFileName,
    required Color accentColor,
    CroppableImageData? initialData,
    Locale? locale,
    int maxDimension = 2560,
  }) async {
    final result = await showCupertinoImageCropper(
      context,
      imageProvider: imageProvider,
      initialData: initialData,
      locale: locale,
      showLoadingIndicatorOnSubmit: true,
      themeData: buildCupertinoCropperTheme(context, accentColor: accentColor),
    );

    if (result == null) return null;

    ui.Image? resized;
    try {
      final source = result.uiImage;
      ui.Image target = source;

      final maxSide = source.width > source.height ? source.width : source.height;
      if (maxSide > maxDimension) {
        final scale = maxDimension / maxSide;
        final outW = (source.width * scale).round().clamp(1, maxDimension);
        final outH = (source.height * scale).round().clamp(1, maxDimension);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawImageRect(
          source,
          Rect.fromLTWH(
            0,
            0,
            source.width.toDouble(),
            source.height.toDouble(),
          ),
          Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
        final picture = recorder.endRecording();
        resized = await picture.toImage(outW, outH);
        picture.dispose();
        target = resized;
      }

      final outW = target.width;
      final outH = target.height;
      final lowerName = originalFileName.toLowerCase();
      final mayHaveAlpha =
          lowerName.endsWith('.png') || lowerName.endsWith('.webp');

      ByteData? rgbaData;
      bool preservePng = false;
      if (mayHaveAlpha) {
        rgbaData = await target.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (rgbaData != null) {
          final bytes = rgbaData.buffer.asUint8List(
            rgbaData.offsetInBytes,
            rgbaData.lengthInBytes,
          );
          for (var i = 3; i < bytes.length; i += 4) {
            if (bytes[i] < 255) {
              preservePng = true;
              break;
            }
          }
        }
      }

      final Uint8List outputBytes;
      if (preservePng) {
        final pngData = await target.toByteData(format: ui.ImageByteFormat.png);
        if (pngData == null) return null;
        outputBytes = pngData.buffer.asUint8List(
          pngData.offsetInBytes,
          pngData.lengthInBytes,
        );
      } else {
        rgbaData ??= await target.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (rgbaData == null) return null;
        final rgbaBytes = rgbaData.buffer.asUint8List(
          rgbaData.offsetInBytes,
          rgbaData.lengthInBytes,
        );
        outputBytes = await compute(
          _encodeJpgInIsolate,
          _JpgEncodePayload(
            rgba: rgbaBytes,
            width: outW,
            height: outH,
            quality: 92,
          ),
        );
      }

      return CroppedImageOutput(
        bytes: outputBytes,
        fileName: normalizedCroppedFileName(
          originalFileName,
          preservePng: preservePng,
        ),
        transformations: result.transformationsData,
        width: outW,
        height: outH,
      );
    } finally {
      resized?.dispose();
      result.uiImage.dispose();
    }
  }
}

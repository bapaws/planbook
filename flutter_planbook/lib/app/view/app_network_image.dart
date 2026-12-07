import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/core/model/app_image_provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_repository/assets/assets_repository.dart';
import 'package:planbook_repository/assets/supa_storage_image_provider.dart';

class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    this.url,
    this.width,
    this.height,
    this.bucket = ResBucket.noteImages,
    this.placeholderIcon,
    this.placeholderColor,
    this.fit = BoxFit.cover,
    this.thumbnail = false,
    super.key,
  });

  final String? url;
  final double? width;
  final double? height;
  final ResBucket bucket;
  final BoxFit fit;
  final bool thumbnail;

  final IconData? placeholderIcon;
  final Color? placeholderColor;

  @override
  Widget build(BuildContext context) {
    final iconSize = min(width ?? 22, height ?? 22) / 4;
    final errorWidget = ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: SizedBox(
        width: width ?? height ?? 56,
        height: height ?? width ?? 56,
        child: FaIcon(
          placeholderIcon != null
              ? FaIconData(placeholderIcon!)
              : FontAwesomeIcons.image,
          color:
              placeholderColor ??
              Theme.of(context).colorScheme.onSurfaceVariant,
          size: iconSize,
        ),
      ),
    );
    final path = url;
    if (path == null) {
      return errorWidget;
    }

    Widget image;
    if (thumbnail) {
      final provider = imageProviderForPath(
        path,
        assetsRepository: context.read<AssetsRepository?>(),
      );
      final logicalSize = max(
        width != null && width!.isFinite ? width! : 0.0,
        height != null && height!.isFinite ? height! : 0.0,
      );
      final pixels = logicalSize * MediaQuery.devicePixelRatioOf(context);
      // 按尺寸分档，避免窗口的小幅变化产生大量解码缓存。
      final decodeSize = ((pixels / 128).ceil() * 128).clamp(128, 1024);
      image = Image(
        image: ResizeImage(
          provider,
          width: decodeSize,
          height: decodeSize,
          policy: ResizeImagePolicy.fit,
        ),
        width: width,
        height: height,
        fit: fit,
        frameBuilder: (context, child, frame, synchronouslyLoaded) =>
            frame == null ? errorWidget : child,
        errorBuilder: (context, error, stackTrace) => errorWidget,
      );
    } else if (path.startsWith('assets/')) {
      image = Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => errorWidget,
      );
    } else {
      final repo = context.read<AssetsRepository>();

      // These URLs usually need authenticated access to Supabase storage.
      // Use SupaStorageImageProvider directly, instead of "network fetch
      // -> error -> downloadImage()" fallback.
      if (path.contains(AssetsRepository.host)) {
        image = Image(
          image: SupaStorageImageProvider(url: path, repository: repo),
          width: width,
          height: height,
          fit: fit,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : errorWidget,
          errorBuilder: (context, error, stackTrace) => errorWidget,
        );
      } else {
        image = CachedNetworkImage(
          imageUrl: path,
          width: width,
          height: height,
          fit: fit,
          placeholder: (context, url) => errorWidget,
          errorWidget: (context, url, error) => errorWidget,
        );
      }
    }

    return Hero(tag: path, child: image);
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';

/// R2's public development host rejects requests whose client signature looks
/// like a generic script. Keep this non-sensitive identifier consistent for
/// every artwork image request.
const artworkImageUserAgent = 'ArtTaste/1.0 (art discovery app)';
const artworkAicUserAgent = 'ArtTaste/1.0 (art discovery app)';
const artworkImageHeaders = <String, String>{
  'User-Agent': artworkImageUserAgent,
};

/// AIC's IIIF server requires both its namespaced identifier and a normal
/// client User-Agent. Keep the AIC-only header scoped to AIC image URLs so
/// unrelated image hosts receive exactly the existing request headers.
Map<String, String> artworkHeadersFor(String url) {
  final uri = Uri.tryParse(url);
  if (uri != null &&
      uri.host == 'www.artic.edu' &&
      uri.path.startsWith('/iiif/2/')) {
    return const {
      'User-Agent': artworkImageUserAgent,
      'AIC-User-Agent': artworkAicUserAgent,
    };
  }
  return artworkImageHeaders;
}

class ArtworkImage extends StatelessWidget {
  const ArtworkImage({
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.expand = true,
    this.memCacheWidth,
    super.key,
  });

  final String? imageUrl;
  final BoxFit fit;
  final bool expand;

  /// Optional decoded-memory width for bounded contexts such as thumbnails.
  ///
  /// The original image URL is still used, so network delivery and disk
  /// caching are unchanged. Only the in-memory decode size is reduced.
  final int? memCacheWidth;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.trim().isEmpty) {
      return const _ImageFallback();
    }

    return ColoredBox(
      color: ArtTasteColors.surface,
      child: CachedNetworkImage(
        imageUrl: url,
        httpHeaders: artworkHeadersFor(url),
        memCacheWidth: memCacheWidth,
        fit: fit,
        width: expand ? double.infinity : null,
        height: expand ? double.infinity : null,
        placeholder: (context, url) => const _ImagePlaceholder(),
        errorWidget: (context, url, error) => const _ImageFallback(),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: ArtTasteColors.line,
      child: Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: ArtTasteColors.line,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: ArtTasteColors.muted,
          size: 28,
        ),
      ),
    );
  }
}

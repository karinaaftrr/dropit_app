import 'package:flutter/material.dart';

import 'mola_image_platform_stub.dart'
    if (dart.library.js_interop) 'mola_image_platform_web.dart';

class MolaNetworkImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget fallback;

  const MolaNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.fallback = const Icon(Icons.image_not_supported),
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return fallback;

    return buildPlatformNetworkImage(
      url: trimmed,
      fit: fit,
      width: width,
      height: height,
      fallback: fallback,
    );
  }
}

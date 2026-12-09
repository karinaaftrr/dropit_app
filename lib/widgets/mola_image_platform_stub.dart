import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../main.dart';

Widget buildPlatformNetworkImage({
  required String url,
  required BoxFit fit,
  double? width,
  double? height,
  required Widget fallback,
}) {
  final lowerPath =
      (Uri.tryParse(url)?.path ?? url.split('?').first).toLowerCase();

  if (lowerPath.endsWith('.svg')) {
    return SvgPicture.network(
      url,
      fit: fit,
      width: width,
      height: height,
      placeholderBuilder: (_) => const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: kAccentColor,
          ),
        ),
      ),
      errorBuilder: (_, _, _) => fallback,
    );
  }

  return Image.network(
    url,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, _, _) => fallback,
  );
}

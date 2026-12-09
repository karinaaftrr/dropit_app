import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

extension type _JSImgStyle(JSObject _) implements JSObject {
  external set width(String value);
  external set height(String value);
  external set objectFit(String value);
  external set pointerEvents(String value);
  external set display(String value);
}

extension type _JSImgElement(JSObject _) implements JSObject {
  external set src(String value);
  external set alt(String value);
  external _JSImgStyle get style;
  external set onerror(JSFunction? handler);
}

Widget buildPlatformNetworkImage({
  required String url,
  required BoxFit fit,
  double? width,
  double? height,
  required Widget fallback,
}) {
  return _WebHtmlImage(
    url: url,
    fit: fit,
    width: width,
    height: height,
    fallback: fallback,
  );
}

class _WebHtmlImage extends StatefulWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget fallback;

  const _WebHtmlImage({
    required this.url,
    required this.fit,
    this.width,
    this.height,
    required this.fallback,
  });

  @override
  State<_WebHtmlImage> createState() => _WebHtmlImageState();
}

class _WebHtmlImageState extends State<_WebHtmlImage> {
  bool _hasError = false;

  @override
  void didUpdateWidget(covariant _WebHtmlImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _hasError = false;
    }
  }

  String _cssObjectFit(BoxFit fit) {
    switch (fit) {
      case BoxFit.cover:
        return 'cover';
      case BoxFit.fill:
        return 'fill';
      case BoxFit.fitWidth:
      case BoxFit.fitHeight:
      case BoxFit.contain:
        return 'contain';
      case BoxFit.scaleDown:
        return 'scale-down';
      case BoxFit.none:
        return 'none';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return widget.fallback;
    }

    return SizedBox(
      width: widget.width ?? double.infinity,
      height: widget.height ?? double.infinity,
      child: HtmlElementView.fromTagName(
        key: ValueKey('${widget.url}_${widget.fit.name}'),
        tagName: 'img',
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        onElementCreated: (Object element) {
          final img = element as _JSImgElement;
          img.src = widget.url;
          img.alt = '';
          img.style.width = '100%';
          img.style.height = '100%';
          img.style.objectFit = _cssObjectFit(widget.fit);
          img.style.pointerEvents = 'none';
          img.style.display = 'block';
          img.onerror = (() {
            if (mounted) {
              setState(() => _hasError = true);
            }
          }).toJS;
        },
      ),
    );
  }
}

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../main.dart';

class PhotoCropScreen extends StatefulWidget {
  final Uint8List imageBytes;

  const PhotoCropScreen({super.key, required this.imageBytes});

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformController =
      TransformationController();

  double _zoom = 1.0;
  int _quarterTurns = 0;
  bool _isCropping = false;

  static const double _minZoom = 1.0;
  static const double _maxZoom = 4.0;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _setZoom(double newScale, double cropSize) {
    final clamped = newScale.clamp(_minZoom, _maxZoom);
    final current = _transformController.value;
    final currentScale = current.getMaxScaleOnAxis();
    final safeCurrentScale = currentScale <= 0 ? 1.0 : currentScale;
    final ratio = clamped / safeCurrentScale;

    final tx = current.storage[12];
    final ty = current.storage[13];
    final center = cropSize / 2;
    final newTx = center - (center - tx) * ratio;
    final newTy = center - (center - ty) * ratio;

    final next = Matrix4.identity()
      ..setEntry(0, 0, clamped)
      ..setEntry(1, 1, clamped)
      ..setEntry(0, 3, newTx)
      ..setEntry(1, 3, newTy);

    setState(() {
      _zoom = clamped;
      _transformController.value = next;
    });
  }

  void _resetTransform() {
    setState(() {
      _zoom = 1.0;
      _quarterTurns = 0;
      _transformController.value = Matrix4.identity();
    });
  }

  void _rotateRight() {
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
    });
  }

  Future<void> _applyCrop() async {
    setState(() => _isCropping = true);

    try {
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Area crop belum siap');
      }

      Uint8List? pngBytes;
      for (final ratio in [2.0, 1.5, 1.0]) {
        final image = await boundary.toImage(pixelRatio: ratio);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (byteData == null) continue;
        final candidate = byteData.buffer.asUint8List();
        pngBytes = candidate;
        if (candidate.lengthInBytes <= 1800 * 1024) {
          break;
        }
      }

      if (pngBytes == null) {
        throw Exception('Gagal memproses hasil crop foto');
      }

      if (!mounted) return;
      Navigator.pop(context, pngBytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCropping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final cropSize = math.min(screenWidth - 48, 300.0).clamp(200.0, 300.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Atur & Crop Foto'),
        actions: [
          IconButton(
            tooltip: 'Putar 90Â°',
            onPressed: _isCropping ? null : _rotateRight,
            icon: const Icon(Icons.rotate_right),
          ),
          IconButton(
            tooltip: 'Reset',
            onPressed: _isCropping ? null : _resetTransform,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text(
                'Geser dan perbesar foto agar pas di dalam lingkaran',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const Spacer(),
              Center(
                child: Container(
                  width: cropSize,
                  height: cropSize,
                  decoration: BoxDecoration(
                    color: kCardColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      RepaintBoundary(
                        key: _cropKey,
                        child: Container(
                          width: cropSize,
                          height: cropSize,
                          color: kBgColor,
                          child: InteractiveViewer(
                            transformationController: _transformController,
                            minScale: _minZoom,
                            maxScale: _maxZoom,
                            boundaryMargin: EdgeInsets.all(cropSize * 0.4),
                            onInteractionUpdate: (_) {
                              final scale = _transformController.value
                                  .getMaxScaleOnAxis()
                                  .clamp(_minZoom, _maxZoom);
                              if ((scale - _zoom).abs() > 0.01) {
                                setState(() => _zoom = scale);
                              }
                            },
                            child: SizedBox(
                              width: cropSize,
                              height: cropSize,
                              child: RotatedBox(
                                quarterTurns: _quarterTurns,
                                child: Image.memory(
                                  widget.imageBytes,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          size: Size(cropSize, cropSize),
                          painter: _CircleCropOverlayPainter(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  const Icon(Icons.zoom_out, color: Colors.grey, size: 20),
                  Expanded(
                    child: Slider(
                      value: _zoom,
                      min: _minZoom,
                      max: _maxZoom,
                      activeColor: kAccentColor,
                      inactiveColor: kCardColor,
                      onChanged: _isCropping
                          ? null
                          : (val) => _setZoom(val, cropSize),
                    ),
                  ),
                  const Icon(Icons.zoom_in, color: kAccentColor, size: 20),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _isCropping ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        side: const BorderSide(color: Colors.grey),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isCropping ? null : _applyCrop,
                      child: _isCropping
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: kBgColor,
                              ),
                            )
                          : const Text(
                              'Gunakan Foto',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleCropOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    final scrimPath = Path()
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      scrimPath,
      Paint()..color = Colors.black.withValues(alpha: 0.6),
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = kAccentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'package:flutter/material.dart';

import '../main.dart';

class QrisBadge extends StatelessWidget {
  final bool compact;

  const QrisBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(compact ? 6 : 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.qr_code_2_rounded,
            size: compact ? 13 : 16,
            color: kBgColor,
          ),
          const SizedBox(width: 4),
          Text(
            'QRIS',
            style: TextStyle(
              color: kBgColor,
              fontSize: compact ? 10 : 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class QrisCodeMatrix extends StatelessWidget {
  final String payload;
  final double size;

  const QrisCodeMatrix({super.key, required this.payload, this.size = 180});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: CustomPaint(
        painter: _QrisMatrixPainter(payload: payload),
        size: Size.square(size - 20),
      ),
    );
  }
}

class _QrisMatrixPainter extends CustomPainter {
  final String payload;
  static const int _gridSize = 25;

  const _QrisMatrixPainter({required this.payload});

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _gridSize;
    final darkPaint = Paint()
      ..color = const Color(0xFF111318)
      ..style = PaintingStyle.fill;

    final matrix = _buildMatrix(payload);

    for (var row = 0; row < _gridSize; row++) {
      for (var col = 0; col < _gridSize; col++) {
        if (!matrix[row][col]) continue;
        canvas.drawRect(
          Rect.fromLTWH(col * cell, row * cell, cell + 0.35, cell + 0.35),
          darkPaint,
        );
      }
    }
  }

  List<List<bool>> _buildMatrix(String input) {
    final grid = List.generate(
      _gridSize,
      (_) => List<bool>.filled(_gridSize, false),
    );
    final reserved = List.generate(
      _gridSize,
      (_) => List<bool>.filled(_gridSize, false),
    );

    void drawFinder(int top, int left) {
      for (var r = -1; r <= 7; r++) {
        for (var c = -1; c <= 7; c++) {
          final rr = top + r;
          final cc = left + c;
          if (rr < 0 || rr >= _gridSize || cc < 0 || cc >= _gridSize) continue;
          reserved[rr][cc] = true;
          if (r == -1 || r == 7 || c == -1 || c == 7) {
            grid[rr][cc] = false;
          } else {
            final isBorder = r == 0 || r == 6 || c == 0 || c == 6;
            final isCenter = r >= 2 && r <= 4 && c >= 2 && c <= 4;
            grid[rr][cc] = isBorder || isCenter;
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, _gridSize - 7);
    drawFinder(_gridSize - 7, 0);

    // Alignment pattern (5x5) at (16, 16)
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        final rr = 16 + r;
        final cc = 16 + c;
        reserved[rr][cc] = true;
        final isBorder = r == 0 || r == 4 || c == 0 || c == 4;
        final isCenter = r == 2 && c == 2;
        grid[rr][cc] = isBorder || isCenter;
      }
    }

    // Timing patterns
    for (var i = 8; i < _gridSize - 8; i++) {
      reserved[6][i] = true;
      reserved[i][6] = true;
      grid[6][i] = i.isEven;
      grid[i][6] = i.isEven;
    }

    // Deterministic bit stream from FNV-1a hashes of payload
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    var state = hash ^ 0x9e3779b9;

    for (var row = 0; row < _gridSize; row++) {
      for (var col = 0; col < _gridSize; col++) {
        if (reserved[row][col]) continue;
        state = (state * 1664525 + 1013904223) & 0xffffffff;
        grid[row][col] = ((state >> 16) & 1) == 1;
      }
    }

    return grid;
  }

  @override
  bool shouldRepaint(covariant _QrisMatrixPainter oldDelegate) {
    return oldDelegate.payload != payload;
  }
}

class QrisPaymentCard extends StatelessWidget {
  final String merchantName;
  final String nmid;
  final String referenceCode;
  final String amountText;
  final String statusText;
  final bool isPaid;
  final double qrSize;

  const QrisPaymentCard({
    super.key,
    this.merchantName = 'DropIT Store',
    this.nmid = 'ID1026000012345',
    required this.referenceCode,
    required this.amountText,
    this.statusText = 'Menunggu Pembayaran',
    this.isPaid = false,
    this.qrSize = 180,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111318),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.qr_code_2_rounded,
                          size: 16,
                          color: kAccentColor,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'QRIS',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'SIMULASI',
                    style: TextStyle(
                      color: Color(0xFF4B5563),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isPaid
                          ? const Color(0xFF166534)
                          : const Color(0xFF92400E),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            merchantName.toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF111318),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'NMID: $nmid',
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'QR contoh - tidak dapat dibayar',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
          ),
          QrisCodeMatrix(
            payload: '$referenceCode|$nmid|$amountText',
            size: qrSize,
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Text(
                  'Nominal Pembayaran QRIS',
                  style: TextStyle(color: Color(0xFF6B7280), fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  amountText,
                  style: const TextStyle(
                    color: Color(0xFF111318),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ref: $referenceCode',
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Kode QR demonstrasi. Tidak memproses pembayaran uang sungguhan.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF6B7280), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

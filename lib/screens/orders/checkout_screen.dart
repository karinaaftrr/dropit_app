import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/product.dart';

class CheckoutScreen extends StatelessWidget {
  final Product? product;
  final int quantity;

  const CheckoutScreen({super.key, this.product, this.quantity = 1});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 56,
                color: kAccentColor,
              ),
              SizedBox(height: 14),
              Text(
                'Halaman Checkout',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 6),
              Text(
                'Halaman pembelian siap dikembangkan di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

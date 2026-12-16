import 'order.dart';
import 'product.dart';

class PurchaseItem {
  final int productId;
  final String productTitle;
  final String sku;
  final String category;
  final String thumbnail;
  final int unitPrice;
  final int quantity;

  const PurchaseItem({
    required this.productId,
    required this.productTitle,
    this.sku = '-',
    this.category = 'general',
    this.thumbnail = '',
    required this.unitPrice,
    required this.quantity,
  });

  int get subtotal => unitPrice * quantity;

  String get unitPriceText => Order.formatRupiah(unitPrice);

  String get subtotalText => Order.formatRupiah(subtotal);

  factory PurchaseItem.fromProduct(Product product, int quantity) {
    return PurchaseItem(
      productId: product.id,
      productTitle: product.title,
      sku: product.sku,
      category: product.category,
      thumbnail: product.thumbnail,
      unitPrice: product.hargaRupiah,
      quantity: quantity,
    );
  }

  factory PurchaseItem.fromOrder(Order order) {
    return PurchaseItem(
      productId: order.productId,
      productTitle: order.title,
      sku: '-',
      category: 'general',
      thumbnail: order.thumbnail,
      unitPrice: order.hargaSatuan,
      quantity: order.quantity,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse((value ?? '').toString()) ?? 0;
  }

  factory PurchaseItem.fromJson(Map<String, dynamic> json) {
    return PurchaseItem(
      productId: _parseInt(json['product_id']),
      productTitle: (json['product_title'] ?? '').toString(),
      sku: (json['sku'] ?? '-').toString(),
      category: (json['category'] ?? 'general').toString(),
      thumbnail: (json['thumbnail'] ?? '').toString(),
      unitPrice: _parseInt(json['unit_price']),
      quantity: _parseInt(json['quantity']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'product_id': productId,
      'product_title': productTitle,
      'sku': sku,
      'category': category,
      'thumbnail': thumbnail,
      'unit_price': unitPrice,
      'quantity': quantity,
    };
  }
}

class PurchaseTransaction {
  final String id;
  final int userId;
  final String username;
  final String userFullName;
  final String userEmail;
  final List<PurchaseItem> items;
  final int totalQuantity;
  final int totalAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String qrisReference;
  final String qrisMerchant;
  final String qrisNmid;
  final String note;
  final String createdAt;
  final Map<String, dynamic> refund;
  final String refundStatus;

  const PurchaseTransaction({
    required this.id,
    required this.userId,
    required this.username,
    required this.userFullName,
    required this.userEmail,
    required this.items,
    required this.totalQuantity,
    required this.totalAmount,
    this.paymentMethod = 'QRIS',
    this.paymentStatus = 'Lunas',
    required this.qrisReference,
    this.qrisMerchant = 'DropIT Store',
    this.qrisNmid = 'ID1026000012345',
    this.note = '',
    required this.createdAt,
    this.refund = const {},
    this.refundStatus = '',
  });

  String get totalAmountText => Order.formatRupiah(totalAmount);

  bool get isPaid => paymentStatus == 'Lunas';
  bool get canRequestRefund => isPaid && refundStatus.isEmpty;
  int get netRevenue => isPaid && refundStatus != 'Refund Selesai' ? totalAmount : 0;

  String get buyerDisplay {
    if (username.isNotEmpty) return '@$username';
    if (userFullName.isNotEmpty) return userFullName;
    return userEmail;
  }

  String get primaryProductSummary {
    if (items.isEmpty) return 'Produk';
    if (items.length == 1) return items.first.productTitle;
    return '${items.first.productTitle} (+${items.length - 1} produk lainnya)';
  }

  static int _parseInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse((value ?? '').toString()) ?? 0;
  }

  factory PurchaseTransaction.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] ?? []) as List;
    final parsedItems = rawItems
        .whereType<Map>()
        .map((e) => PurchaseItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final calculatedQty = parsedItems.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    final calculatedAmount = parsedItems.fold<int>(
      0,
      (sum, item) => sum + item.subtotal,
    );

    final totalQty = _parseInt(json['total_quantity']);
    final totalAmt = _parseInt(json['total_amount']);
    final storedStatus = (json['payment_status'] ?? 'Lunas').toString();
    final legacyRefund = storedStatus.startsWith('Refund ');

    return PurchaseTransaction(
      id: (json['id'] ?? '').toString(),
      userId: _parseInt(json['user_id']),
      username: (json['username'] ?? '').toString(),
      userFullName: (json['user_full_name'] ?? '').toString(),
      userEmail: (json['user_email'] ?? '').toString(),
      items: parsedItems,
      totalQuantity: totalQty > 0 ? totalQty : calculatedQty,
      totalAmount: totalAmt > 0 ? totalAmt : calculatedAmount,
      paymentMethod: (json['payment_method'] ?? 'QRIS').toString(),
      paymentStatus: legacyRefund ? 'Lunas' : storedStatus,
      refundStatus: (json['refund_status'] ?? (legacyRefund ? storedStatus : '')).toString(),
      qrisReference: (json['qris_reference'] ?? '').toString(),
      qrisMerchant: (json['qris_merchant'] ?? 'DropIT Store').toString(),
      qrisNmid: (json['qris_nmid'] ?? 'ID1026000012345').toString(),
      note: (json['note'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      refund: Map<String, dynamic>.from(json['refund'] as Map? ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'username': username,
      'user_full_name': userFullName,
      'user_email': userEmail,
      'items': items.map((item) => item.toJson()).toList(),
      'total_quantity': totalQuantity,
      'total_amount': totalAmount,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'qris_reference': qrisReference,
      'qris_merchant': qrisMerchant,
      'qris_nmid': qrisNmid,
      'note': note,
      'created_at': createdAt,
      'refund': refund,
      'refund_status': refundStatus,
    };
  }
}

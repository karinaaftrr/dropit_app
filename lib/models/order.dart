class Order {
  final int id;
  final int productId;
  final String title;
  final double price;
  final int quantity;
  final String thumbnail;

  Order({
    required this.id,
    required this.productId,
    required this.title,
    required this.price,
    required this.quantity,
    this.thumbnail = '',
  });

  int get hargaSatuan {
    if (price <= 0) return 0;
    if (price < 5000) return (price * 15000).round();
    return price.round();
  }

  int get totalHarga => hargaSatuan * quantity;

  String get hargaText => formatRupiah(hargaSatuan);

  String get totalText => formatRupiah(totalHarga);

  static String formatRupiah(int amount) {
    final angka = amount.toString();
    String hasil = '';
    for (int i = 0; i < angka.length; i++) {
      if (i > 0 && (angka.length - i) % 3 == 0) {
        hasil += '.';
      }
      hasil += angka[i];
    }
    return 'Rp$hasil';
  }
}

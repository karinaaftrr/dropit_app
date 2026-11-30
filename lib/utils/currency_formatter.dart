class CurrencyFormatter {
  /// Mengonversi nilai harga dari API DummyJSON (USD jika < 5000)
  /// atau nilai Rupiah langsung (>= 5000) menjadi nominal bulat Rupiah.
  static int toRupiahAmount(num price) {
    if (price <= 0) return 0;
    if (price < 5000) {
      return (price * 15000).round();
    }
    return price.round();
  }

  /// Memformat angka harga menjadi string Rupiah seperti Rp149.000 atau Rp45.000.000
  static String formatRupiah(num price) {
    final amount = toRupiahAmount(price);
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp$formatted';
  }

  /// Alias singkat untuk formatRupiah
  static String format(num price) => formatRupiah(price);
}

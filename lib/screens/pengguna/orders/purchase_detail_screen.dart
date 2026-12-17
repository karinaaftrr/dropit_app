import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../main.dart';
import '../../../widgets/payment_actions.dart';
import '../../../models/activity_history.dart';
import '../../../models/purchase_transaction.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../../../widgets/qris_payment_card.dart';

class PurchaseDetailScreen extends StatefulWidget {
  final PurchaseTransaction transaction;

  const PurchaseDetailScreen({super.key, required this.transaction});

  static Future<void> openFromActivity(
    BuildContext context,
    ActivityHistory activity,
  ) async {
    final txId = activity.transactionId;
    if (txId == null || txId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Detail pembelian tidak tersedia')),
      );
      return;
    }

    final tx = await ApiService.getPurchaseTransactionById(txId);
    if (!context.mounted) return;

    if (tx == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data detail transaksi tidak ditemukan'),
          backgroundColor: kDangerColor,
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PurchaseDetailScreen(transaction: tx)),
    );
  }

  @override
  State<PurchaseDetailScreen> createState() => _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends State<PurchaseDetailScreen> {
  late PurchaseTransaction transaction = widget.transaction;

  String _formatDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} â€¢ $hour:$minute';
  }

  void _copyText(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label disalin ke clipboard')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pembelian Produk')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAccentColor.withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: kAccentColor.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    transaction.isPaid
                        ? Icons.verified_rounded
                        : Icons.info_outline,
                    color: transaction.isPaid ? kAccentColor : Colors.amber,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Status Pembayaran (Simulasi)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                if (transaction.isPaid) ...[
                  const Text(
                    'Pembayaran QRIS Berhasil',
                    style: TextStyle(
                      color: kAccentColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: kAccentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        transaction.paymentStatus.toUpperCase(),
                        style: const TextStyle(
                          color: kAccentColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const QrisBadge(compact: true),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        transaction.id,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () =>
                          _copyText(context, transaction.id, 'ID Transaksi'),
                      child: const Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: kAccentColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDate(transaction.createdAt),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _sectionCard(
            title: 'Informasi Pembeli',
            icon: Icons.person_outline_rounded,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: kAccentColor.withValues(alpha: 0.18),
                    child: Text(
                      (transaction.username.isNotEmpty
                              ? transaction.username[0]
                              : 'U')
                          .toUpperCase(),
                      style: const TextStyle(
                        color: kAccentColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaction.buyerDisplay,
                          style: const TextStyle(
                            color: kAccentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        if (transaction.userFullName.isNotEmpty)
                          Text(
                            transaction.userFullName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        if (transaction.userEmail.isNotEmpty)
                          Text(
                            transaction.userEmail,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 22),
              _infoRow('Username Pembeli', transaction.buyerDisplay),
              if (transaction.userFullName.isNotEmpty) ...[
                const SizedBox(height: 8),
                _infoRow('Nama Pembeli', transaction.userFullName),
              ],
              if (transaction.userId > 0) ...[
                const SizedBox(height: 8),
                _infoRow('ID Pengguna', '#${transaction.userId}'),
              ],
            ],
          ),
          const SizedBox(height: 14),
          _sectionCard(
            title:
                'Detail Produk (${transaction.items.length} produk â€¢ ${transaction.totalQuantity} item)',
            icon: Icons.shopping_bag_outlined,
            children: [
              ...List.generate(transaction.items.length, (index) {
                final item = transaction.items[index];
                return Column(
                  children: [
                    if (index > 0) const Divider(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: kBgColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: item.thumbnail.isNotEmpty
                              ? MolaNetworkImage(
                                  url: item.thumbnail,
                                  fit: BoxFit.contain,
                                )
                              : const Icon(Icons.inventory_2_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.productTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.category.toUpperCase()} â€¢ SKU: ${item.sku}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${item.unitPriceText} Ã— ${item.quantity}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    item.subtotalText,
                                    style: const TextStyle(
                                      color: kAccentColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ],
          ),
          const SizedBox(height: 14),
          _sectionCard(
            title: 'Rincian Pembayaran QRIS',
            icon: Icons.receipt_long_outlined,
            children: [
              _infoRow(
                'Total Beli Produk',
                '${transaction.totalQuantity} produk',
              ),
              const SizedBox(height: 10),
              _infoRow('Metode Pembayaran', transaction.paymentMethod),
              const SizedBox(height: 10),
              _infoRow('Merchant', transaction.qrisMerchant),
              const SizedBox(height: 10),
              _infoRow('Referensi QRIS', transaction.qrisReference),
              const SizedBox(height: 10),
              _infoRow('Biaya Admin', 'Rp0'),
              if (transaction.note.isNotEmpty) ...[
                const SizedBox(height: 10),
                _infoRow('Catatan', transaction.note),
              ],
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Text(
                    transaction.totalAmountText,
                    style: const TextStyle(
                      color: kAccentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 19,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          PaymentActions(
            transaction: transaction,
            onChanged: (latest) => setState(() => transaction = latest),
          ),
          const SizedBox(height: 16),
          QrisPaymentCard(
            merchantName: transaction.qrisMerchant,
            nmid: transaction.qrisNmid,
            referenceCode: transaction.qrisReference,
            amountText: transaction.totalAmountText,
            statusText: transaction.paymentStatus,
            isPaid: transaction.isPaid,
            qrSize: 144,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Kembali',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: kAccentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: kAccentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value.isEmpty ? '-' : value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/purchase_transaction.dart';
import '../../../services/api_service.dart';
import 'purchase_detail_screen.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  late Future<List<PurchaseTransaction>> _rows;
  bool _refundOnly = false;
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    _rows = _load();
  }

  Future<List<PurchaseTransaction>> _load() async {
    if (!await ApiService.isLoggedIn()) throw Exception('Silakan login');
    final user = await ApiService.getCachedUser() ?? await ApiService.getProfile();
    _admin = user.isAdmin;
    return ApiService.getAllPurchaseTransactions(userId: user.isAdmin ? null : user.id);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _rows = _load());
    try { await _rows; } catch (_) {}
  }

  String _date(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return iso;
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Widget _status(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
    child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
  );

  Widget _card(PurchaseTransaction tx) => Material(
    color: kCardColor,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseDetailScreen(transaction: tx)));
        if (mounted) await _refresh();
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: kAccentColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.receipt_long_outlined, color: kAccentColor, size: 22)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tx.primaryProductSummary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 4),
              Text('${_date(tx.createdAt)} â€¢ QRIS${_admin ? ' â€¢ ${tx.buyerDisplay}' : ''}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ])),
            const Icon(Icons.chevron_right_rounded, color: Colors.white54),
          ]),
          const SizedBox(height: 12),
          Text(tx.qrisReference, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const Divider(height: 20, color: Colors.white12),
          Wrap(spacing: 7, runSpacing: 6, children: [
            _status(tx.paymentStatus, tx.isPaid ? kAccentColor : const Color(0xFFFBBF24)),
            if (tx.refundStatus.isNotEmpty) _status(tx.refundStatus, tx.refundStatus == 'Refund Ditolak' ? kDangerColor : const Color(0xFF38BDF8)),
          ]),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: Text(tx.totalAmountText, style: const TextStyle(color: kAccentColor, fontWeight: FontWeight.bold, fontSize: 16))),
        ]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Riwayat Pembayaran'), actions: [IconButton(tooltip: 'Muat ulang', onPressed: _refresh, icon: const Icon(Icons.refresh))]),
    body: FutureBuilder<List<PurchaseTransaction>>(
      future: _rows,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: kAccentColor));
        if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('${snapshot.error}', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _refresh, child: const Text('Coba lagi'))])));
        final all = snapshot.data ?? [];
        final refundCount = all.where((tx) => tx.refundStatus.isNotEmpty).length;
        final items = _refundOnly ? all.where((tx) => tx.refundStatus.isNotEmpty).toList() : all;
        return RefreshIndicator(
          color: kAccentColor,
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text(_admin ? 'Transaksi seluruh pengguna â€¢ Simulasi lokal' : 'Transaksi akun kamu â€¢ Simulasi lokal', style: const TextStyle(color: Colors.white60, fontSize: 12)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: Text('Semua (${all.length})'), selected: !_refundOnly, selectedColor: kAccentColor, checkmarkColor: kBgColor, labelStyle: TextStyle(color: !_refundOnly ? kBgColor : Colors.white70, fontSize: 12), onSelected: (_) => setState(() => _refundOnly = false)),
                ChoiceChip(label: Text('Refund ($refundCount)'), selected: _refundOnly, selectedColor: kAccentColor, checkmarkColor: kBgColor, labelStyle: TextStyle(color: _refundOnly ? kBgColor : Colors.white70, fontSize: 12), onSelected: (_) => setState(() => _refundOnly = true)),
              ]),
              const SizedBox(height: 10),
              if (items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: Text('Belum ada transaksi', style: TextStyle(color: Colors.white54)))),
              ...items.map((tx) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _card(tx))),
            ],
          ),
        );
      },
    ),
  );
}

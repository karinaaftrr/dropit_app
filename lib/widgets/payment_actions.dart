import 'package:flutter/material.dart';

import '../main.dart';
import '../models/purchase_transaction.dart';
import '../screens/pengguna/orders/refund_request_screen.dart';
import '../services/api_service.dart';

class PaymentActions extends StatefulWidget {
  final PurchaseTransaction transaction;
  final ValueChanged<PurchaseTransaction> onChanged;

  const PaymentActions({
    super.key,
    required this.transaction,
    required this.onChanged,
  });

  @override
  State<PaymentActions> createState() => _PaymentActionsState();
}

class _PaymentActionsState extends State<PaymentActions> {
  late PurchaseTransaction tx;
  bool _admin = false;
  bool _owner = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    tx = widget.transaction;
    _load();
  }

  Future<void> _load() async {
    try {
      if (!await ApiService.isLoggedIn()) throw Exception('Silakan login');
      final user =
          await ApiService.getCachedUser() ?? await ApiService.getProfile();
      if (!user.isAdmin && user.id != tx.userId) {
        throw Exception('Akses tidak diizinkan');
      }
      final latest = await ApiService.getPurchaseTransactionById(tx.id);
      if (!mounted) return;
      setState(() {
        _admin = user.isAdmin;
        _owner = user.id == tx.userId;
        tx = latest ?? tx;
        _loading = false;
        _error = null;
      });
      widget.onChanged(tx);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? kDangerColor : null,
      ),
    );
  }

  Future<void> _openRefund() async {
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => RefundRequestScreen(transaction: tx)),
    );
    if (submitted != true || !mounted) return;
    await _load();
    _notify('Pengajuan refund berhasil dikirim');
  }

  Future<void> _changeRefund(String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ApiService.updateLocalPayment(tx.id, status);
      await _load();
      _notify('Status refund diperbarui');
    } catch (e) {
      _notify(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _info(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Color get _refundColor {
    switch (tx.refundStatus) {
      case 'Refund Ditolak':
        return kDangerColor;
      case 'Refund Selesai':
        return kAccentColor;
      case 'Refund Disetujui':
        return const Color(0xFF38BDF8);
      default:
        return const Color(0xFFFBBF24);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: CircularProgressIndicator(color: kAccentColor),
        ),
      );
    }
    if (_error != null) {
      return Text(_error!, style: const TextStyle(color: Colors.white60));
    }
    if (!_admin && !_owner) {
      return const SizedBox.shrink();
    }
    final requested = tx.refundStatus.isNotEmpty;
    final color = _refundColor;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.assignment_return_outlined,
                color: kAccentColor,
                size: 19,
              ),
              SizedBox(width: 8),
              Text(
                'Pengembalian Dana',
                style: TextStyle(
                  color: kAccentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (requested) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                tx.refundStatus,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _info('Nominal pengembalian', tx.totalAmountText),
            _info('Alasan', tx.refund['reason']?.toString()),
            _info('Metode', tx.refund['method']?.toString()),
            _info('Bank', tx.refund['bank']?.toString()),
            _info('Nomor tujuan', tx.refund['number']?.toString()),
            _info('Penerima', tx.refund['name']?.toString()),
          ] else ...[
            Text(
              _admin
                  ? 'Belum ada pengajuan refund.'
                  : tx.isPaid
                  ? 'Ajukan pengembalian dana apabila terdapat kendala pada pesanan.'
                  : 'Refund hanya dapat diajukan untuk transaksi yang sudah lunas.',
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
          if (_owner && !_admin && tx.canRequestRefund) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _openRefund,
                icon: const Icon(Icons.assignment_return_outlined, size: 18),
                label: const Text('Ajukan Refund'),
              ),
            ),
          ],
          if (_admin && tx.refundStatus == 'Refund Diajukan') ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _changeRefund('Refund Disetujui'),
                  child: const Text('Setujui refund'),
                ),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _changeRefund('Refund Ditolak'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kDangerColor,
                  ),
                  child: const Text('Tolak refund'),
                ),
              ],
            ),
          ],
          if (_admin && tx.refundStatus == 'Refund Disetujui') ...[
            const SizedBox(height: 12),
            const Text(
              'Tidak ada transfer uang otomatis. Tandai selesai hanya untuk simulasi.',
              style: TextStyle(fontSize: 12, color: Colors.white60),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy ? null : () => _changeRefund('Refund Selesai'),
                child: const Text('Selesaikan Refund (Demo)'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

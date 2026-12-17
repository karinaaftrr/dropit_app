import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../main.dart';
import '../../../models/purchase_transaction.dart';
import '../../../services/api_service.dart';

class RefundRequestScreen extends StatefulWidget {
  final PurchaseTransaction transaction;

  const RefundRequestScreen({super.key, required this.transaction});

  @override
  State<RefundRequestScreen> createState() => _RefundRequestScreenState();
}

class _RefundRequestScreenState extends State<RefundRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _bank = TextEditingController();
  final _number = TextEditingController();
  final _name = TextEditingController();
  String _method = 'Rekening bank';
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    _bank.dispose();
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await ApiService.updateLocalPayment(
        widget.transaction.id,
        'refund',
        refund: {
          'reason': _reason.text.trim(),
          'method': _method,
          'number': _number.text.trim(),
          'name': _name.text.trim(),
          if (_method == 'Rekening bank') 'bank': _bank.text.trim(),
        },
      );
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceFirst('Exception: ', '')),
        backgroundColor: kDangerColor,
      ));
    }
  }

  Widget _section(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint, {String? label}) => InputDecoration(
    labelText: label,
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
    filled: true,
    fillColor: kBgColor,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  );

  Widget _methodOption(String label, IconData icon) {
    final active = _method == label;
    return ChoiceChip(
      avatar: Icon(icon, size: 17, color: active ? kBgColor : Colors.white70),
      label: Text(label),
      selected: active,
      showCheckmark: false,
      selectedColor: kAccentColor,
      backgroundColor: kBgColor,
      labelStyle: TextStyle(color: active ? kBgColor : Colors.white70, fontSize: 12),
      onSelected: _saving ? null : (_) {
        setState(() {
          _method = label;
          _number.clear();
          _bank.clear();
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.transaction;
    final bank = _method == 'Rekening bank';
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Ajukan Refund')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: kCardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kAccentColor.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Nominal pengembalian', style: TextStyle(color: Colors.white60, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(tx.totalAmountText, style: const TextStyle(color: kAccentColor, fontSize: 26, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(tx.primaryProductSummary, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(tx.id, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _section('Alasan pengembalian', [
                      TextFormField(
                        controller: _reason,
                        enabled: !_saving,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 500,
                        decoration: _decoration('Jelaskan alasan pengajuan refund...'),
                        validator: (v) => (v ?? '').trim().length < 10 ? 'Isi alasan minimal 10 karakter' : null,
                      ),
                    ]),
                    const SizedBox(height: 12),
                    _section('Tujuan pengembalian dana', [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _methodOption('Rekening bank', Icons.account_balance_outlined),
                          _methodOption('DANA', Icons.account_balance_wallet_outlined),
                          _methodOption('GoPay', Icons.account_balance_wallet_outlined),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (bank) ...[
                        TextFormField(
                          controller: _bank,
                          enabled: !_saving,
                          decoration: _decoration('Contoh: Bank ABC', label: 'Nama bank'),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Nama bank wajib diisi' : null,
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _number,
                        enabled: !_saving,
                        decoration: _decoration(bank ? 'Nomor rekening' : 'Nomor HP terdaftar', label: bank ? 'Nomor rekening' : 'Nomor $_method'),
                        keyboardType: TextInputType.phone,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(20)],
                        validator: (v) => RegExp(r'^\d{8,20}$').hasMatch((v ?? '').trim()) ? null : 'Masukkan 8â€“20 digit',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _name,
                        enabled: !_saving,
                        decoration: _decoration('Nama pemilik rekening / akun', label: 'Nama penerima'),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Nama penerima wajib diisi' : null,
                      ),
                    ]),
                    const SizedBox(height: 14),
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: kAccentColor, size: 18),
                        SizedBox(width: 8),
                        Expanded(child: Text('Admin akan meninjau pengajuan. Ini adalah simulasi lokal; gunakan data rekening atau e-wallet contoh.', style: TextStyle(fontSize: 12, color: Colors.white60, height: 1.5))),
                      ],
                    ),
                    const SizedBox(height: 22),
                    ElevatedButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kBgColor)) : const Icon(Icons.send_outlined, size: 18),
                      label: Text(_saving ? 'Mengirim...' : 'Ajukan Refund', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

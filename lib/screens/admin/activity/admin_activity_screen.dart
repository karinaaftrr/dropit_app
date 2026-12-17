import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/activity_history.dart';
import '../../../models/order.dart';
import '../../../models/purchase_transaction.dart';
import '../../../services/api_service.dart';
import '../../pengguna/orders/purchase_detail_screen.dart';

class AdminActivityScreen extends StatefulWidget {
  final bool embedded;
  final ValueListenable<int>? refreshTrigger;

  const AdminActivityScreen({
    super.key,
    this.embedded = false,
    this.refreshTrigger,
  });

  @override
  State<AdminActivityScreen> createState() => _AdminActivityScreenState();
}

class _AdminActivityScreenState extends State<AdminActivityScreen> {
  final searchController = TextEditingController();

  List<ActivityHistory> _activities = [];
  Map<String, PurchaseTransaction> _txById = {};
  String _filterType = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger?.addListener(_loadData);
    _loadData();
  }

  @override
  void didUpdateWidget(covariant AdminActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      oldWidget.refreshTrigger?.removeListener(_loadData);
      widget.refreshTrigger?.addListener(_loadData);
    }
  }

  @override
  void dispose() {
    widget.refreshTrigger?.removeListener(_loadData);
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      ApiService.getAdminActivityFeed(),
      ApiService.getAllPurchaseTransactions(),
    ]);
    if (!mounted) return;

    final feed = results[0] as List<ActivityHistory>;
    final txs = results[1] as List<PurchaseTransaction>;
    final txMap = <String, PurchaseTransaction>{
      for (final tx in txs) tx.id: tx,
    };

    setState(() {
      _activities = feed;
      _txById = txMap;
      _isLoading = false;
    });
  }

  List<ActivityHistory> get _filteredActivities {
    final query = searchController.text.trim().toLowerCase();
    return _activities.where((item) {
      if (_filterType == 'purchase' && !item.isPurchase) return false;
      if (_filterType == 'login' && !item.isLogin) return false;
      if (_filterType == 'refund') {
        final tx = item.transactionId != null
            ? _txById[item.transactionId!]
            : null;
        if (tx == null || tx.refundStatus.isEmpty) return false;
      }
      if (query.isEmpty) return true;

      final tx = item.transactionId != null
          ? _txById[item.transactionId!]
          : null;
      final haystack = [
        item.username,
        item.userFullName,
        item.description,
        item.activity,
        item.transactionId ?? '',
        if (tx != null) ...tx.items.map((e) => e.productTitle),
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  String _formatDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  void _showLoginDetailSheet(ActivityHistory item) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.login_rounded,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Aktivitas Login Pengguna',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          item.username.isNotEmpty
                              ? '@${item.username}'
                              : 'Pengguna #${item.userId ?? '-'}',
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              _sheetRow(
                'Username',
                item.username.isNotEmpty ? '@${item.username}' : '-',
              ),
              const SizedBox(height: 8),
              _sheetRow('Nama Lengkap', item.userFullName),
              const SizedBox(height: 8),
              _sheetRow(
                'Role',
                item.userRole.isNotEmpty ? item.userRole.toUpperCase() : '-',
              ),
              const SizedBox(height: 8),
              _sheetRow('Keterangan', item.description),
              const SizedBox(height: 8),
              _sheetRow('Waktu Login', _formatDate(item.createdAt)),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Tutup',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value.isEmpty ? '-' : value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = _buildContent();
    if (widget.embedded) return content;

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Pembelian & Aktivitas')),
      body: content,
    );
  }

  Widget _buildContent() {
    final purchaseCount = _activities.where((e) => e.isPurchase).length;
    final loginCount = _activities.where((e) => e.isLogin).length;
    final refundCount = _txById.values
        .where((tx) => tx.refundStatus.isNotEmpty)
        .length;
    final totalRevenue = _txById.values.fold<int>(
      0,
      (sum, tx) => sum + tx.netRevenue,
    );
    final filtered = _filteredActivities;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _statTile(
                  label: 'Pembelian QRIS',
                  value: '$purchaseCount',
                  subtitle: Order.formatRupiah(totalRevenue),
                  color: kAccentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statTile(
                  label: 'Aktivitas Login',
                  value: '$loginCount',
                  subtitle: 'Total: ${_activities.length} log',
                  color: const Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari username, produk, atau kode TRX...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _filterChip('Semua (${_activities.length})', 'all'),
              const SizedBox(width: 8),
              _filterChip('Pembelian QRIS ($purchaseCount)', 'purchase'),
              const SizedBox(width: 8),
              _filterChip('Login ($loginCount)', 'login'),
              const SizedBox(width: 8),
              _filterChip('Pengajuan Refund ($refundCount)', 'refund'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: kAccentColor),
                )
              : filtered.isEmpty
              ? RefreshIndicator(
                  color: kAccentColor,
                  onRefresh: _loadData,
                  child: ListView(
                    children: const [
                      SizedBox(height: 110),
                      Icon(
                        Icons.history_toggle_off,
                        size: 52,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Belum ada riwayat aktivitas pengguna',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      SizedBox(height: 6),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          'Aktivitas login dan pembelian QRIS pengguna akan muncul otomatis di sini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  color: kAccentColor,
                  onRefresh: _loadData,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _buildActivityCard(filtered[index]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _statTile({
    required String label,
    required String value,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _filterType == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: kAccentColor,
      labelStyle: TextStyle(
        color: active ? kBgColor : Colors.white70,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _filterType = value),
    );
  }

  Widget _buildActivityCard(ActivityHistory item) {
    final isPurchase = item.isPurchase;
    final tx = item.transactionId != null ? _txById[item.transactionId!] : null;
    final accent = isPurchase ? kAccentColor : const Color(0xFF38BDF8);
    final usernameText = item.username.isNotEmpty
        ? '@${item.username}'
        : (tx != null ? tx.buyerDisplay : 'Pengguna #${item.userId ?? '-'}');

    return Material(
      color: kCardColor,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isPurchase
            ? () async {
                await PurchaseDetailScreen.openFromActivity(context, item);
                if (mounted) await _loadData();
              }
            : () => _showLoginDetailSheet(item),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  isPurchase ? Icons.qr_code_2_rounded : Icons.login_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPurchase ? 'PEMBELIAN â€¢ QRIS' : 'LOGIN',
                            style: TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            usernameText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tx != null
                          ? '${tx.primaryProductSummary} (${tx.totalQuantity} produk) â€¢ ${tx.totalAmountText}'
                          : item.description,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                    if (!isPurchase && item.userFullName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${item.userFullName}${item.userRole.isNotEmpty ? ' â€¢ ${item.userRole.toUpperCase()}' : ''}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (isPurchase && tx != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${tx.id} â€¢ ${tx.paymentStatus} via QRIS${tx.refundStatus.isEmpty ? '' : ' â€¢ ${tx.refundStatus}'}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _formatDate(item.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isPurchase ? 'Detail Pembelian' : 'Detail Login',
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: accent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/activity_history.dart';
import '../../../models/order.dart';
import '../../../models/purchase_transaction.dart';
import '../../../models/tracked_user.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../../pengguna/orders/purchase_detail_screen.dart';

class AdminUsersScreen extends StatefulWidget {
  final bool embedded;
  final ValueListenable<int>? refreshTrigger;

  const AdminUsersScreen({
    super.key,
    this.embedded = false,
    this.refreshTrigger,
  });

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final searchController = TextEditingController();

  List<TrackedUser> _users = [];
  List<PurchaseTransaction> _transactions = [];
  List<ActivityHistory> _activities = [];
  String _roleFilter = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger?.addListener(_loadData);
    _loadData();
  }

  @override
  void didUpdateWidget(covariant AdminUsersScreen oldWidget) {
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
      ApiService.getTrackedUsers(),
      ApiService.getAllPurchaseTransactions(),
      ApiService.getAdminActivityFeed(),
    ]);
    if (!mounted) return;

    setState(() {
      _users = results[0] as List<TrackedUser>;
      _transactions = results[1] as List<PurchaseTransaction>;
      _activities = results[2] as List<ActivityHistory>;
      _isLoading = false;
    });
  }

  List<TrackedUser> get _filteredUsers {
    final query = searchController.text.trim().toLowerCase();
    return _users.where((user) {
      if (_roleFilter == 'admin' && !user.isAdmin) return false;
      if (_roleFilter == 'customer' && user.isAdmin) return false;
      if (query.isEmpty) return true;
      final haystack = [
        user.username,
        user.fullName,
        user.email,
        user.phone,
        user.role,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  List<PurchaseTransaction> _userTransactions(TrackedUser user) {
    return _transactions.where((tx) {
      if (user.id > 0 && tx.userId > 0) return tx.userId == user.id;
      return tx.username.toLowerCase() == user.username.toLowerCase();
    }).toList();
  }

  List<ActivityHistory> _userActivities(TrackedUser user) {
    return _activities.where((act) {
      if (user.id > 0 && act.userId != null) return act.userId == user.id;
      return act.username.toLowerCase() == user.username.toLowerCase();
    }).toList();
  }

  String _formatDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '-';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  void _openUserDetail(TrackedUser user) {
    final userTxs = _userTransactions(user);
    final userActs = _userActivities(user);
    final totalSpent = userTxs.fold<int>(0, (sum, tx) => sum + tx.totalAmount);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.45,
        maxChildSize: 0.9,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                _buildUserAvatar(user, radius: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${user.handle} â€¢ ${user.email}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kAccentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                _roleBadge(user.isAdmin),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _miniMetric('Login', '${user.loginCount}x'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniMetric('Pembelian', '${userTxs.length}x'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniMetric(
                    'Total Belanja',
                    Order.formatRupiah(totalSpent),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Text(
              'Riwayat Aktivitas ${user.handle} (${userActs.length})',
              style: const TextStyle(
                color: kAccentColor,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            if (userActs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Belum ada riwayat aktivitas untuk pengguna ini',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...userActs.map((act) {
                final isPurchase = act.isPurchase;
                final accent = isPurchase
                    ? kAccentColor
                    : const Color(0xFF38BDF8);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: kBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    dense: true,
                    onTap: isPurchase
                        ? () {
                            Navigator.pop(ctx);
                            PurchaseDetailScreen.openFromActivity(context, act);
                          }
                        : null,
                    leading: Icon(
                      isPurchase
                          ? Icons.qr_code_2_rounded
                          : Icons.login_rounded,
                      color: accent,
                    ),
                    title: Text(
                      act.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      _formatDate(act.createdAt),
                      style: const TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                    trailing: isPurchase
                        ? const Icon(
                            Icons.chevron_right_rounded,
                            color: kAccentColor,
                          )
                        : null,
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _miniMetric(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kBgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: kAccentColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = _buildContent();
    if (widget.embedded) return content;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengguna Saat Ini')),
      body: content,
    );
  }

  Widget _buildContent() {
    final adminCount = _users.where((u) => u.isAdmin).length;
    final customerCount = _users.length - adminCount;
    final activeCount = _users.where((u) => u.isActive).length;
    final filtered = _filteredUsers;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAccentColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: kAccentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.people_alt_rounded,
                    color: kAccentColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Banyak Pengguna Saat Ini',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_users.length} Pengguna',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: kAccentColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$customerCount Customer â€¢ $adminCount Admin â€¢ $activeCount Aktif',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari nama, @username, atau email...',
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
              _roleChip('Semua (${_users.length})', 'all'),
              const SizedBox(width: 8),
              _roleChip('Customer ($customerCount)', 'customer'),
              const SizedBox(width: 8),
              _roleChip('Admin ($adminCount)', 'admin'),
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
                      SizedBox(height: 100),
                      Icon(Icons.group_outlined, size: 52, color: Colors.grey),
                      SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Belum ada data pengguna yang tercatat',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      SizedBox(height: 6),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          'Pengguna yang mendaftar, login, atau melakukan pembelian QRIS akan tampil di sini.',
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
                        _buildUserCard(filtered[index]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _roleChip(String label, String value) {
    final active = _roleFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: kAccentColor,
      labelStyle: TextStyle(
        color: active ? kBgColor : Colors.white70,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _roleFilter = value),
    );
  }

  Widget _buildUserCard(TrackedUser user) {
    final txs = _userTransactions(user);
    final totalSpent = txs.fold<int>(0, (sum, tx) => sum + tx.totalAmount);

    return Material(
      color: kCardColor,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openUserDetail(user),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  _buildUserAvatar(user),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                user.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _roleBadge(user.isAdmin),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${user.handle} â€¢ ${user.email}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kAccentColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _badgeStat(Icons.login_rounded, '${user.loginCount}x login'),
                    _badgeStat(
                      Icons.shopping_bag_outlined,
                      '${txs.length} transaksi',
                    ),
                    Text(
                      Order.formatRupiah(totalSpent),
                      style: const TextStyle(
                        color: kAccentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (user.lastLoginAt.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Login terakhir: ${_formatDate(user.lastLoginAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Lihat Aktivitas â†’',
                      style: TextStyle(
                        color: kAccentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _badgeStat(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }

  Widget _roleBadge(bool isAdmin) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isAdmin
            ? kAccentColor.withValues(alpha: 0.18)
            : const Color(0xFF38BDF8).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isAdmin ? 'ADMIN' : 'CUSTOMER',
        style: TextStyle(
          color: isAdmin ? kAccentColor : const Color(0xFF38BDF8),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildUserAvatar(TrackedUser user, {double radius = 22}) {
    final initial = user.displayName.isNotEmpty
        ? user.displayName[0].toUpperCase()
        : 'U';
    if (user.image.isNotEmpty && !user.image.startsWith('data:image')) {
      return ClipOval(
        child: SizedBox(
          width: radius * 2,
          height: radius * 2,
          child: MolaNetworkImage(
            url: user.image,
            fit: BoxFit.cover,
            fallback: CircleAvatar(
              radius: radius,
              backgroundColor: kAccentColor.withValues(alpha: 0.16),
              child: Text(
                initial,
                style: const TextStyle(
                  color: kAccentColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: kAccentColor.withValues(alpha: 0.16),
      child: Text(
        initial,
        style: const TextStyle(
          color: kAccentColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

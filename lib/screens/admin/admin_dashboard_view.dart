import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/activity_history.dart';
import '../../models/category.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/purchase_transaction.dart';
import '../../models/tracked_user.dart';
import '../../models/user.dart';
import '../../services/api_service.dart';
import '../orders/purchase_detail_screen.dart';
import 'admin_activity_screen.dart';
import 'admin_categories_screen.dart';
import 'admin_products_screen.dart';
import 'admin_users_screen.dart';

class _AdminNavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _AdminNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

class AdminDashboardView extends StatefulWidget {
  final User user;
  final ValueNotifier<int> catalogRefreshTrigger;
  final VoidCallback onPreviewStorefront;
  final VoidCallback onOpenProfile;

  const AdminDashboardView({
    super.key,
    required this.user,
    required this.catalogRefreshTrigger,
    required this.onPreviewStorefront,
    required this.onOpenProfile,
  });

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> {
  static const double _wideBreakpoint = 680;
  static const List<_AdminNavItem> _navItems = [
    _AdminNavItem(
      label: 'Ringkasan',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    _AdminNavItem(
      label: 'Kelola Produk',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2_rounded,
    ),
    _AdminNavItem(
      label: 'Kelola Kategori',
      icon: Icons.category_outlined,
      selectedIcon: Icons.category_rounded,
    ),
    _AdminNavItem(
      label: 'Riwayat Aktivitas',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history_rounded,
    ),
    _AdminNavItem(
      label: 'Pengguna',
      icon: Icons.group_outlined,
      selectedIcon: Icons.group_rounded,
    ),
  ];

  final ValueNotifier<int> _catalogDataTrigger = ValueNotifier<int>(0);
  final ValueNotifier<int> _localDataTrigger = ValueNotifier<int>(0);

  int _selectedTab = 0;
  bool _isLoadingOverview = true;
  bool _catalogStatsLoaded = false;

  List<Product> _products = [];
  List<Category> _categories = [];
  List<TrackedUser> _users = [];
  List<PurchaseTransaction> _transactions = [];
  List<ActivityHistory> _activities = [];

  @override
  void initState() {
    super.initState();
    widget.catalogRefreshTrigger.addListener(_onExternalTrigger);
    _initializeAndLoad();
  }

  @override
  void didUpdateWidget(covariant AdminDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalogRefreshTrigger != widget.catalogRefreshTrigger) {
      oldWidget.catalogRefreshTrigger.removeListener(_onExternalTrigger);
      widget.catalogRefreshTrigger.addListener(_onExternalTrigger);
    }
  }

  @override
  void dispose() {
    widget.catalogRefreshTrigger.removeListener(_onExternalTrigger);
    _catalogDataTrigger.dispose();
    _localDataTrigger.dispose();
    super.dispose();
  }

  void _onExternalTrigger() {
    _loadOverviewData();
    _catalogDataTrigger.value++;
    _localDataTrigger.value++;
  }

  Future<void> _initializeAndLoad() async {
    await ApiService.upsertTrackedUser(widget.user, incrementLogin: false);
    if (!mounted) return;
    _localDataTrigger.value++;
    await _loadOverviewData();
  }

  Future<void> _loadOverviewData() async {
    setState(() => _isLoadingOverview = true);

    final localFuture = Future.wait([
      ApiService.getTrackedUsers(),
      ApiService.getAllPurchaseTransactions(),
      ApiService.getAdminActivityFeed(),
    ]);

    List<Product> fetchedProducts = _products;
    List<Category> fetchedCategories = _categories;
    bool loadedApi = _catalogStatsLoaded;

    try {
      final catalogResults = await Future.wait([
        ApiService.getProducts(),
        ApiService.getCategories(),
      ]);
      fetchedProducts = catalogResults[0] as List<Product>;
      fetchedCategories = catalogResults[1] as List<Category>;
      loadedApi = true;
    } catch (_) {
      // Statistik lokal tetap tampil meskipun API produk/kategori belum terjangkau.
    }

    final localResults = await localFuture;
    if (!mounted) return;

    setState(() {
      _products = fetchedProducts;
      _categories = fetchedCategories;
      _catalogStatsLoaded = loadedApi;
      _users = localResults[0] as List<TrackedUser>;
      _transactions = localResults[1] as List<PurchaseTransaction>;
      _activities = localResults[2] as List<ActivityHistory>;
      _isLoadingOverview = false;
    });
  }

  void _selectTab(int index, {bool closeDrawer = false}) {
    setState(() => _selectedTab = index);
    if (index == 0) {
      _loadOverviewData();
    } else if (index == 3 || index == 4) {
      _localDataTrigger.value++;
    }
    if (closeDrawer && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  void _notifyDataChanged() {
    _loadOverviewData();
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= _wideBreakpoint;

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !isWide,
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'DropIT',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    '.',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: kAccentColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: kAccentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: kAccentColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Text(
                      'ADMIN',
                      style: TextStyle(
                        color: kAccentColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.storefront_outlined),
                tooltip: 'Lihat Katalog Toko',
                onPressed: widget.onPreviewStorefront,
              ),
              IconButton(
                icon: const Icon(Icons.person_outline),
                tooltip: 'Profil',
                onPressed: widget.onOpenProfile,
              ),
            ],
          ),
          drawer: isWide
              ? null
              : Drawer(
                  width: 260,
                  backgroundColor: kCardColor,
                  child: SafeArea(
                    child: _buildSidebar(inDrawer: true),
                  ),
                ),
          body: Row(
            children: [
              if (isWide)
                Container(
                  width: 232,
                  decoration: const BoxDecoration(
                    color: kCardColor,
                    border: Border(
                      right: BorderSide(color: Color(0xFF232836)),
                    ),
                  ),
                  child: _buildSidebar(inDrawer: false),
                ),
              Expanded(
                child: IndexedStack(
                  index: _selectedTab,
                  children: [
                    _buildOverviewTab(),
                    AdminProductsScreen(
                      embedded: true,
                      refreshTrigger: _catalogDataTrigger,
                      onDataChanged: _notifyDataChanged,
                    ),
                    AdminCategoriesScreen(
                      embedded: true,
                      refreshTrigger: _catalogDataTrigger,
                      onDataChanged: _notifyDataChanged,
                    ),
                    AdminActivityScreen(
                      embedded: true,
                      refreshTrigger: _localDataTrigger,
                    ),
                    AdminUsersScreen(
                      embedded: true,
                      refreshTrigger: _localDataTrigger,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar({required bool inDrawer}) {
    final displayName = widget.user.fullName.isNotEmpty
        ? widget.user.fullName
        : widget.user.username;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kBgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAccentColor.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: kAccentColor.withValues(alpha: 0.16),
                  child: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: kAccentColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        widget.user.username.isNotEmpty
                            ? '@${widget.user.username}'
                            : widget.user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kAccentColor,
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
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 4, 16, 8),
          child: Text(
            'MENU ADMIN',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: List.generate(_navItems.length, (index) {
              final item = _navItems[index];
              final selected = _selectedTab == index;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: selected
                      ? kAccentColor.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _selectTab(index, closeDrawer: inDrawer),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: selected
                            ? Border.all(
                                color: kAccentColor.withValues(alpha: 0.45),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected ? item.selectedIcon : item.icon,
                            size: 20,
                            color: selected ? kAccentColor : Colors.grey,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected
                                    ? kAccentColor
                                    : Colors.white70,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const Divider(height: 1, color: Color(0xFF232836)),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              _sidebarActionTile(
                icon: Icons.storefront_outlined,
                label: 'Lihat Katalog Toko',
                onTap: () {
                  if (inDrawer && Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  widget.onPreviewStorefront();
                },
              ),
              const SizedBox(height: 4),
              _sidebarActionTile(
                icon: Icons.person_outline,
                label: 'Profil Saya',
                onTap: () {
                  if (inDrawer && Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  widget.onOpenProfile();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sidebarActionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 19, color: Colors.grey),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final greetingName = widget.user.firstName.isNotEmpty
        ? widget.user.firstName
        : (widget.user.username.isNotEmpty
              ? widget.user.username
              : widget.user.email);

    final adminCount = _users.where((u) => u.isAdmin).length;
    final customerCount = _users.length - adminCount;
    final lowStockCount = _products.where((p) => p.stock <= 5).length;
    final activeCategoryCount = _categories.where((c) => c.isActive).length;
    final totalRevenue = _transactions.fold<int>(
      0,
      (sum, tx) => sum + tx.totalAmount,
    );
    final recentActivities = _activities.take(6).toList();

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadOverviewData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kAccentColor.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: kAccentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_rounded,
                        color: kAccentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Halo, $greetingName!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (widget.user.username.isNotEmpty)
                            Text(
                              '@${widget.user.username} • Panel Administrator',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Muat Ulang Ringkasan',
                      onPressed: _isLoadingOverview ? null : _loadOverviewData,
                      icon: _isLoadingOverview
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: kAccentColor,
                              ),
                            )
                          : const Icon(
                              Icons.refresh_rounded,
                              color: kAccentColor,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Kelola produk, kategori, pantau jumlah pengguna saat ini, dan cek detail transaksi QRIS.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _kpiCard(
                  title: 'Pengguna Saat Ini',
                  value: '${_users.length}',
                  subtitle: '$customerCount Customer • $adminCount Admin',
                  icon: Icons.people_alt_rounded,
                  accent: kAccentColor,
                  onTap: () => _selectTab(4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _kpiCard(
                  title: 'Pembelian QRIS',
                  value: '${_transactions.length}',
                  subtitle: Order.formatRupiah(totalRevenue),
                  icon: Icons.qr_code_2_rounded,
                  accent: const Color(0xFF38BDF8),
                  onTap: () => _selectTab(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _kpiCard(
                  title: 'Total Produk',
                  value: _catalogStatsLoaded ? '${_products.length}' : '-',
                  subtitle: _catalogStatsLoaded
                      ? (lowStockCount > 0
                            ? '$lowStockCount stok menipis'
                            : 'Semua stok aman')
                      : 'Ketuk untuk kelola',
                  icon: Icons.inventory_2_rounded,
                  accent: const Color(0xFFA78BFA),
                  onTap: () => _selectTab(1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _kpiCard(
                  title: 'Total Kategori',
                  value: _catalogStatsLoaded ? '${_categories.length}' : '-',
                  subtitle: _catalogStatsLoaded
                      ? '$activeCategoryCount kategori aktif'
                      : 'Ketuk untuk kelola',
                  icon: Icons.category_rounded,
                  accent: const Color(0xFFF59E0B),
                  onTap: () => _selectTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Aktivitas Pengguna Terbaru',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                onPressed: () => _selectTab(3),
                child: const Text(
                  'Lihat Semua',
                  style: TextStyle(
                    color: kAccentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (recentActivities.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: kCardColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Column(
                children: [
                  Icon(Icons.history_toggle_off, color: Colors.grey, size: 36),
                  SizedBox(height: 8),
                  Text(
                    'Belum ada aktivitas pengguna terbaru',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          else
            ...recentActivities.map(_buildRecentActivityTile),
        ],
      ),
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Material(
      color: kCardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: Colors.grey.shade600,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: TextStyle(
                  color: accent,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentActivityTile(ActivityHistory item) {
    final isPurchase = item.isPurchase;
    final accent = isPurchase ? kAccentColor : const Color(0xFF38BDF8);
    final usernameText = item.username.isNotEmpty
        ? '@${item.username}'
        : 'Pengguna #${item.userId ?? '-'}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: isPurchase
              ? () => PurchaseDetailScreen.openFromActivity(context, item)
              : () => _selectTab(3),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isPurchase ? Icons.qr_code_2_rounded : Icons.login_rounded,
              color: accent,
              size: 20,
            ),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  usernameText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isPurchase ? '• Pembelian QRIS' : '• Login',
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                item.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                _formatDate(item.createdAt),
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ],
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: isPurchase ? kAccentColor : Colors.grey,
          ),
        ),
      ),
    );
  }
}

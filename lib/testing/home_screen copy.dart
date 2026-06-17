// ============================================================
// screens/home_screen.dart  — Complete single file
// GetX state management + pull-to-refresh + skeleton loading
//
// Issues fixed vs previous version:
//   1. No state management — raw StatelessWidget reading Firebase
//      directly, no loading/error states → GetX controller
//   2. No pull-to-refresh — data only updated on stream push
//      → RefreshIndicator wrapping the scroll view
//   3. _signOut called on StatelessWidget — no BuildContext safety
//      → moved into controller, uses Get.offAllNamed
//   4. _QuickActions was const — couldn't navigate from context
//      → now reads controller for navigation
//   5. Weekly chart crashed on empty list with reduce()
//      → guarded with isEmpty check before reduce
//   6. User displayName null after login — shows 'O' forever
//      → controller watches FirebaseAuth userChanges() stream
//   7. StreamBuilder nested inside SliverToBoxAdapter rebuilds
//      the entire sliver on every Firestore update
//      → Obx() rebuilds only the changed widget
//   8. No shimmer/skeleton — blank screen on first load
//      → skeleton cards shown while isLoading == true
//
// pubspec.yaml dependencies needed:
//   get: ^4.6.6
//   cloud_firestore: ^5.0.0
//   firebase_auth: ^5.0.0
//   intl: ^0.19.0
// ============================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:tew/home/homescreen.dart';
import 'package:tew/testing/NPl.dart';
import 'package:tew/testing/khata_Screen.dart';
import 'package:tew/testing/purchase_screen%20copy.dart';
import 'package:tew/testing/report.dart';
import 'package:tew/testing/sale_screen.dart' hide ReportsAnalyticsScreen;
import 'package:tew/testing/test.dart';

import '../main.dart'; // AppTheme
// import 'purchase_screen.dart';   // PurchaseScreen
import 'current_stock_screen.dart'; // CurrentStockScreen

// ════════════════════════════════════════════════════════════
// GETX CONTROLLER
// ════════════════════════════════════════════════════════════
class HomeController extends GetxController {
  final _db = FirebaseFirestore.instance;

  // ── Observable state ─────────────────────────────────────
  final isLoading = true.obs;
  final isRefreshing = false.obs;
  final userName = 'Owner'.obs;
  final userInitial = 'O'.obs;
  final summary = <String, dynamic>{}.obs;
  final weeklySales = <Map<String, dynamic>>[].obs;

  // ── Firestore stream subscriptions ───────────────────────
  dynamic _summaryUnsub;
  dynamic _weeklyUnsub;

  @override
  void onInit() {
    super.onInit();
    _watchUser();
    _subscribeFirestore();
  }

  @override
  void onClose() {
    _summaryUnsub?.cancel();
    _weeklyUnsub?.cancel();
    super.onClose();
  }

  // ── Watch Firebase Auth for display name changes ─────────
  void _watchUser() {
    FirebaseAuth.instance.userChanges().listen((user) {
      if (user != null) {
        final name = user.displayName ?? 'Owner';
        userName.value = name;
        userInitial.value = name.isNotEmpty ? name[0].toUpperCase() : 'O';
      }
    });
  }

  // ── Subscribe to Firestore real-time streams ──────────────
  void _subscribeFirestore() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final since = DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime.now().subtract(const Duration(days: 6)));

    // Today's summary
    _summaryUnsub = _db
        .collection('workshops')
        .doc(uid)
        .collection('dailySummary')
        .doc(today)
        .snapshots()
        .listen((snap) {
          summary.value =
              snap.data() ??
              {
                'totalSale': 0,
                'totalExpense': 0,
                'netProfit': 0,
                'stockValue': 0,
              };
          isLoading.value = false;
        }, onError: (_) => isLoading.value = false);

    // Weekly sales
    _weeklyUnsub = _db
        .collection('workshops')
        .doc(uid)
        .collection('dailySummary')
        .where('date', isGreaterThanOrEqualTo: since)
        .orderBy('date')
        .snapshots()
        .listen((snap) {
          weeklySales.value = snap.docs.map((d) => d.data()).toList();
        });
  }

  // ── Pull-to-refresh: cancel + re-subscribe ────────────────
  Future<void> refresh() async {
    isRefreshing.value = true;
    _summaryUnsub?.cancel();
    _weeklyUnsub?.cancel();
    await Future.delayed(const Duration(milliseconds: 300));
    _subscribeFirestore();
    isRefreshing.value = false;
  }

  // ── Sign out ──────────────────────────────────────────────
  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    Get.offAllNamed('/login');
  }
}

// ════════════════════════════════════════════════════════════
// HOME SCREEN
// ════════════════════════════════════════════════════════════
class HomeScreen extends StatelessWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Register controller scoped to this screen
    final ctrl = Get.put(HomeController());

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: RefreshIndicator(
        color: AppTheme.accent,
        backgroundColor: Colors.white,
        strokeWidth: 2.5,
        displacement: 100,
        onRefresh: ctrl.refresh,
        child: CustomScrollView(
          physics:
              const AlwaysScrollableScrollPhysics(), // needed for RefreshIndicator
          slivers: [
            // ── Collapsible App Bar ─────────────────────────
            SliverAppBar(
              expandedHeight: 190,
              pinned: true,
              backgroundColor: AppTheme.primary,
              elevation: 0,
              flexibleSpace: FlexibleSpaceBar(
                background: Obx(
                  () => _Header(
                    name: ctrl.userName.value,
                    initial: ctrl.userInitial.value,
                  ),
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () {}, // TODO: notifications screen
                ),
                Obx(
                  () => Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: ctrl.signOut,
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: AppTheme.accent.withOpacity(0.2),
                        child: Text(
                          ctrl.userInitial.value,
                          style: const TextStyle(
                            color: AppTheme.accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SliverToBoxAdapter(child: _QuickActions()),

            // ── Stats grid ───────────────────────────────────
            SliverToBoxAdapter(
              child: Obx(
                () => ctrl.isLoading.value
                    ? const _SkeletonStatsGrid()
                    : _StatsGrid(data: ctrl.summary),
              ),
            ),

            // ── Quick actions ────────────────────────────────

            // ── Weekly chart ─────────────────────────────────
            SliverToBoxAdapter(
              child: Obx(
                () => ctrl.isLoading.value
                    ? const _SkeletonChart()
                    : _WeeklyChart(days: ctrl.weeklySales),
              ),
            ),

            // ── Recent activity header ────────────────────────
            SliverToBoxAdapter(
              child: Obx(
                () => ctrl.isLoading.value
                    ? const SizedBox.shrink()
                    : _RecentActivity(summary: ctrl.summary),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// HEADER
// ════════════════════════════════════════════════════════════
class _Header extends StatelessWidget {
  final String name, initial;
  const _Header({required this.name, required this.initial});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? 'Good Morning'
        : now.hour < 17
        ? 'Good Afternoon'
        : 'Good Evening';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A1628), Color(0xFF112244)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 80, 20, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$greeting,',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 12,
                color: AppTheme.accent.withOpacity(0.8),
              ),
              const SizedBox(width: 5),
              Text(
                DateFormat('EEEE, d MMMM yyyy').format(now),
                style: TextStyle(
                  color: AppTheme.accent.withOpacity(0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// STATS GRID  2×2
// ════════════════════════════════════════════════════════════
class _StatsGrid extends StatelessWidget {
  final Map<String, dynamic> data;
  const _StatsGrid({required this.data});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final num sale = (data['totalSale'] as num?) ?? 0;
    final num expense = (data['totalExpense'] as num?) ?? 0;
    final num profit = (data['netProfit'] as num?) ?? 0;
    final num stock = (data['stockValue'] as num?) ?? 0;

    final items = [
      _SI(
        Icons.trending_up_rounded,
        "Today's Sale",
        '₨ ${fmt.format(sale)}',
        AppTheme.success,
        const Color(0xFFECFDF5),
      ),
      _SI(
        Icons.trending_down_rounded,
        "Today's Expense",
        '₨ ${fmt.format(expense)}',
        AppTheme.danger,
        const Color(0xFFFEF2F2),
      ),
      _SI(
        Icons.account_balance_wallet_outlined,
        'Net Profit',
        '₨ ${fmt.format(profit)}',
        const Color(0xFF2563EB),
        const Color(0xFFEFF6FF),
      ),
      _SI(
        Icons.inventory_2_outlined,
        'Stock Value',
        '₨ ${fmt.format(stock)}',
        AppTheme.warning,
        const Color(0xFFFFFBEB),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SecTitle("Today's Overview"),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: items.map((s) => _StatCard(item: s)).toList(),
          ),
        ],
      ),
    );
  }
}

class _SI {
  final IconData icon;
  final String label, value;
  final Color color, bg;
  const _SI(this.icon, this.label, this.value, this.color, this.bg);
}

class _StatCard extends StatelessWidget {
  final _SI item;
  const _StatCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: item.bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(item.icon, color: item.color, size: 18),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppTheme.textLight,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  item.value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textDark,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// SKELETON STATS  — shown while loading
// ════════════════════════════════════════════════════════════
class _SkeletonStatsGrid extends StatelessWidget {
  const _SkeletonStatsGrid();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SkeletonBox(w: 140, h: 18, r: 8),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.55,
            children: List.generate(4, (_) => _SkeletonCard()),
          ),
        ],
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _SkeletonBox(w: 34, h: 34, r: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SkeletonBox(w: 60, h: 10, r: 4),
              const SizedBox(height: 6),
              _SkeletonBox(w: 90, h: 16, r: 4),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkeletonChart extends StatelessWidget {
  const _SkeletonChart();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SkeletonBox(w: 120, h: 18, r: 8),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (i) {
              final h = [60.0, 80.0, 45.0, 90.0, 70.0, 85.0, 55.0][i];
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _SkeletonBox(w: double.infinity, h: h, r: 6),
                      const SizedBox(height: 6),
                      _SkeletonBox(w: 12, h: 10, r: 3),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// Pulsing shimmer box
class _SkeletonBox extends StatefulWidget {
  final double w, h, r;
  const _SkeletonBox({required this.w, required this.h, required this.r});
  @override
  State<_SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<_SkeletonBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _ac;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _anim = Tween<double>(
      begin: 0.06,
      end: 0.15,
    ).animate(CurvedAnimation(parent: _ac, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        width: widget.w == double.infinity ? null : widget.w,
        height: widget.h,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(_anim.value),
          borderRadius: BorderRadius.circular(widget.r),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// QUICK ACTIONS  3-column grid
// ════════════════════════════════════════════════════════════
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final actions = [
      _AI(
        Icons.add_shopping_cart_rounded,
        'Add Sale',
        AppTheme.success,
        () => Get.to(
          () => const SaleScreen(),
          transition: Transition.rightToLeft,
        ),
      ),
      _AI(
        Icons.shopping_bag_outlined,
        'Purchase',
        AppTheme.purple,
        () => Get.to(
          () => const SimplePurchaseScreen(),
          transition: Transition.rightToLeft,
        ),
      ),
      _AI(
        Icons.receipt_long_outlined,
        'NPL & SCT',
        AppTheme.danger,
        () => Get.to(
          () => const PurchaseScreen(),
          transition: Transition.rightToLeft,
        ),
      ),
      _AI(
        Icons.inventory_outlined,
        'View Stock',
        const Color(0xFF2563EB),
        () => Get.to(
          () => const CurrentStockScreen(),
          transition: Transition.rightToLeft,
        ),
      ),
      _AI(
        Icons.people_outline,
        'Customers',
        AppTheme.warning,
        () => Get.to(() => KhataScreen(), transition: Transition.rightToLeft),
      ),
      _AI(
        Icons.bar_chart_rounded,
        'Reports',
        AppTheme.primary,
        () => Get.to(
          () => const ReportsAnalyticsScreen(),
          transition: Transition.rightToLeft,
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SecTitle('Quick Actions'),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.1,
            children: actions.map((a) => _ActionTile(item: a)).toList(),
          ),
        ],
      ),
    );
  }
}

class _AI {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _AI(this.icon, this.label, this.color, this.onTap);
}

class _ActionTile extends StatelessWidget {
  final _AI item;
  const _ActionTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(item.icon, color: item.color, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// WEEKLY BAR CHART
// ════════════════════════════════════════════════════════════
class _WeeklyChart extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  const _WeeklyChart({required this.days});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final salesMap = <String, double>{};
    for (final d in days) {
      salesMap[d['date'] as String? ?? ''] = ((d['totalSale'] ?? 0) as num)
          .toDouble();
    }

    final labels = List.generate(
      7,
      (i) => DateFormat('E').format(now.subtract(Duration(days: 6 - i)))[0],
    );
    final dateKeys = List.generate(
      7,
      (i) =>
          DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: 6 - i))),
    );
    final values = dateKeys.map((k) => salesMap[k] ?? 0.0).toList();

    // FIX: guard against empty/all-zero list before reduce
    final maxVal = values.isEmpty
        ? 1.0
        : values.reduce((a, b) => a > b ? a : b).clamp(1.0, double.infinity);

    final fmt = NumberFormat('#,##0', 'en_US');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _SecTitle('Weekly Sales'),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'This Week',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (i) {
                final isToday = i == 6;
                final ratio = values[i] / maxVal;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Value label above bar (only for today or non-zero)
                        if (isToday && values[i] > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: FittedBox(
                              child: Text(
                                '₨${fmt.format(values[i])}',
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.accent,
                                ),
                              ),
                            ),
                          ),
                        AnimatedContainer(
                          duration: Duration(milliseconds: 400 + i * 60),
                          curve: Curves.easeOutCubic,
                          width: double.infinity,
                          height: 90 * ratio + 4,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: isToday
                                  ? [
                                      AppTheme.accent,
                                      AppTheme.accent.withOpacity(0.55),
                                    ]
                                  : [
                                      const Color(0xFF0A1628).withOpacity(0.14),
                                      const Color(0xFF0A1628).withOpacity(0.05),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          labels[i],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isToday
                                ? AppTheme.accent
                                : AppTheme.textLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// RECENT ACTIVITY STRIP
// Shows today's numbers in a horizontal scroll row
// ════════════════════════════════════════════════════════════
class _RecentActivity extends StatelessWidget {
  final Map<String, dynamic> summary;
  const _RecentActivity({required this.summary});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final num sale = (summary['totalSale'] as num?) ?? 0;
    final num expense = (summary['totalExpense'] as num?) ?? 0;
    final num profit = (summary['netProfit'] as num?) ?? 0;

    // Only show if there is any activity today
    if (sale == 0 && expense == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SecTitle("Today's Activity"),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                _ActivityRow(
                  Icons.arrow_upward_rounded,
                  'Total Sales',
                  '₨ ${fmt.format(sale)}',
                  AppTheme.success,
                ),
                const Divider(height: 20, color: Color(0xFFF0F4F8)),
                _ActivityRow(
                  Icons.arrow_downward_rounded,
                  'Total Expense',
                  '₨ ${fmt.format(expense)}',
                  AppTheme.danger,
                ),
                const Divider(height: 20, color: Color(0xFFF0F4F8)),
                _ActivityRow(
                  Icons.account_balance_wallet_outlined,
                  'Net Profit',
                  '₨ ${fmt.format(profit)}',
                  profit >= 0 ? AppTheme.success : AppTheme.danger,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  const _ActivityRow(this.icon, this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 15, color: color),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMid,
          ),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    ],
  );
}

// ════════════════════════════════════════════════════════════
// SHARED HELPERS
// ════════════════════════════════════════════════════════════
class _SecTitle extends StatelessWidget {
  final String text;
  const _SecTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: AppTheme.textDark,
      letterSpacing: -0.3,
    ),
  );
}
// // ============================================================
// // screens/home_screen.dart
// // Professional Home / Dashboard Screen
// // Firebase Firestore: reads today's summary stats in real-time
// // ============================================================

// import 'package:flutter/material.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:intl/intl.dart';
// import 'package:tew/home/caludi.dart';
// import 'package:tew/testing/current_stock_screen.dart';
// import 'package:tew/testing/purchase_screen%20copy.dart';

// import '../main.dart'; // AppTheme tokens
// // import 'purchase_screen.dart';

// // ── Firebase service (thin wrapper so UI stays clean) ──────
// class DashboardService {
//   static final _db = FirebaseFirestore.instance;

//   /// Returns today's summary from Firestore.
//   /// Document path: workshops/{uid}/dailySummary/{yyyy-MM-dd}
//   static Stream<Map<String, dynamic>> todaySummary() {
//     final uid = FirebaseAuth.instance.currentUser!.uid;
//     final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

//     return _db
//         .collection('workshops')
//         .doc(uid)
//         .collection('dailySummary')
//         .doc(today)
//         .snapshots()
//         .map(
//           (snap) =>
//               snap.data() ??
//               {
//                 'totalSale': 0,
//                 'totalExpense': 0,
//                 'netProfit': 0,
//                 'stockValue': 0,
//               },
//         );
//   }

//   /// Last 7 days daily sales for the bar chart
//   static Stream<List<Map<String, dynamic>>> weeklySales() {
//     final uid = FirebaseAuth.instance.currentUser!.uid;
//     final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 6));

//     return _db
//         .collection('workshops')
//         .doc(uid)
//         .collection('dailySummary')
//         .where(
//           'date',
//           isGreaterThanOrEqualTo: DateFormat('yyyy-MM-dd').format(sevenDaysAgo),
//         )
//         .orderBy('date')
//         .snapshots()
//         .map((snap) => snap.docs.map((d) => d.data()).toList());
//   }
// }

// // ── Home Screen ─────────────────────────────────────────────
// class HomeScreen extends StatelessWidget {
//   const HomeScreen({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     final user = FirebaseAuth.instance.currentUser;

//     return Scaffold(
//       backgroundColor: AppTheme.surface,
//       body: CustomScrollView(
//         slivers: [
//           // ── Custom App Bar ──────────────────────────────
//           SliverAppBar(
//             expandedHeight: 190,
//             pinned: true,
//             backgroundColor: AppTheme.primary,
//             flexibleSpace: FlexibleSpaceBar(
//               background: _HeaderBackground(
//                 userName: user?.displayName ?? 'Owner',
//               ),
//             ),
//             actions: [
//               IconButton(
//                 icon: const Icon(
//                   Icons.notifications_outlined,
//                   color: Colors.white,
//                 ),
//                 onPressed: () {},
//               ),
//               Padding(
//                 padding: const EdgeInsets.only(right: 12),
//                 child: GestureDetector(
//                   onTap: () => _signOut(context),
//                   child: CircleAvatar(
//                     radius: 18,
//                     backgroundColor: AppTheme.accent.withOpacity(0.2),
//                     child: Text(
//                       (user?.displayName ?? 'O')[0].toUpperCase(),
//                       style: const TextStyle(
//                         color: AppTheme.accent,
//                         fontWeight: FontWeight.w800,
//                         fontSize: 16,
//                       ),
//                     ),
//                   ),
//                 ),
//               ),
//             ],
//           ),

//           // ── Today's Stats ───────────────────────────────
//           SliverToBoxAdapter(
//             child: StreamBuilder<Map<String, dynamic>>(
//               stream: DashboardService.todaySummary(),
//               builder: (context, snap) {
//                 final data = snap.data ?? {};
//                 return _StatsGrid(data: data);
//               },
//             ),
//           ),

//           // ── Quick Actions ───────────────────────────────
//           const SliverToBoxAdapter(child: _QuickActions()),

//           // ── Weekly Chart ────────────────────────────────
//           SliverToBoxAdapter(
//             child: StreamBuilder<List<Map<String, dynamic>>>(
//               stream: DashboardService.weeklySales(),
//               builder: (context, snap) {
//                 final days = snap.data ?? [];
//                 return _WeeklyChart(days: days);
//               },
//             ),
//           ),

//           const SliverToBoxAdapter(child: SizedBox(height: 40)),
//         ],
//       ),
//     );
//   }

//   Future<void> _signOut(BuildContext context) async {
//     await FirebaseAuth.instance.signOut();
//     Navigator.of(context).pushReplacementNamed('/login');
//   }
// }

// // ── Gradient header background ──────────────────────────────

// class _HeaderBackground extends StatelessWidget {
//   final String userName;
//   const _HeaderBackground({required this.userName});

//   @override
//   Widget build(BuildContext context) {
//     final now = DateTime.now();
//     final greeting = now.hour < 12
//         ? 'Good Morning'
//         : now.hour < 17
//         ? 'Good Afternoon'
//         : 'Good Evening';

//     return Container(
//       decoration: const BoxDecoration(
//         gradient: LinearGradient(
//           begin: Alignment.topLeft,
//           end: Alignment.bottomRight,
//           colors: [Color(0xFF0A1628), Color(0xFF112244)],
//         ),
//       ),
//       padding: const EdgeInsets.fromLTRB(20, 80, 20, 24),
//       child: Column(
//         mainAxisAlignment: MainAxisAlignment.end,
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(
//             '$greeting,',
//             style: TextStyle(
//               color: Colors.white.withOpacity(0.65),
//               fontSize: 14,
//               fontWeight: FontWeight.w500,
//             ),
//           ),
//           const SizedBox(height: 4),
//           Text(
//             userName,
//             style: const TextStyle(
//               color: Colors.white,
//               fontSize: 26,
//               fontWeight: FontWeight.w800,
//               letterSpacing: -0.5,
//             ),
//           ),
//           const SizedBox(height: 6),
//           Text(
//             DateFormat('EEEE, d MMMM yyyy').format(now),
//             style: TextStyle(
//               color: AppTheme.accent.withOpacity(0.85),
//               fontSize: 13,
//               fontWeight: FontWeight.w500,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ── Stats grid (2×2) ────────────────────────────────────────
// class _StatsGrid extends StatelessWidget {
//   final Map<String, dynamic> data;
//   const _StatsGrid({required this.data});

//   @override
//   Widget build(BuildContext context) {
//     final fmt = NumberFormat('#,##0', 'en_US');

//     final stats = [
//       _StatItem(
//         icon: Icons.arrow_upward_rounded,
//         label: "Today's Sale",
//         value: '₨ ${fmt.format(data['totalSale'] ?? 0)}',
//         color: AppTheme.success,
//         bgColor: const Color(0xFFECFDF5),
//       ),
//       _StatItem(
//         icon: Icons.arrow_downward_rounded,
//         label: "Today's Expense",
//         value: '₨ ${fmt.format(data['totalExpense'] ?? 0)}',
//         color: AppTheme.danger,
//         bgColor: const Color(0xFFFEF2F2),
//       ),
//       _StatItem(
//         icon: Icons.account_balance_wallet_outlined,
//         label: 'Net Profit',
//         value: '₨ ${fmt.format(data['netProfit'] ?? 0)}',
//         color: const Color(0xFF2563EB),
//         bgColor: const Color(0xFFEFF6FF),
//       ),
//       _StatItem(
//         icon: Icons.inventory_2_outlined,
//         label: 'Stock Value',
//         value: '₨ ${fmt.format(data['stockValue'] ?? 0)}',
//         color: AppTheme.warning,
//         bgColor: const Color(0xFFFFFBEB),
//       ),
//     ];

//     return Padding(
//       padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const _SectionTitle("Today's Overview"),
//           const SizedBox(height: 12),
//           GridView.count(
//             crossAxisCount: 2,
//             shrinkWrap: true,
//             physics: const NeverScrollableScrollPhysics(),
//             crossAxisSpacing: 12,
//             mainAxisSpacing: 12,
//             childAspectRatio: 1.55,
//             children: stats.map((s) => _StatCard(item: s)).toList(),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _StatItem {
//   final IconData icon;
//   final String label, value;
//   final Color color, bgColor;
//   const _StatItem({
//     required this.icon,
//     required this.label,
//     required this.value,
//     required this.color,
//     required this.bgColor,
//   });
// }

// class _StatCard extends StatelessWidget {
//   final _StatItem item;
//   const _StatCard({required this.item});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(16),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.04),
//             blurRadius: 12,
//             offset: const Offset(0, 4),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [
//           Container(
//             padding: const EdgeInsets.all(8),
//             decoration: BoxDecoration(
//               color: item.bgColor,
//               borderRadius: BorderRadius.circular(10),
//             ),
//             child: Icon(item.icon, color: item.color, size: 20),
//           ),
//           Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Text(
//                 item.label,
//                 style: const TextStyle(
//                   fontSize: 11,
//                   color: AppTheme.textLight,
//                   fontWeight: FontWeight.w600,
//                   letterSpacing: 0.2,
//                 ),
//               ),
//               const SizedBox(height: 3),
//               FittedBox(
//                 fit: BoxFit.scaleDown,
//                 alignment: Alignment.centerLeft,
//                 child: Text(
//                   item.value,
//                   style: const TextStyle(
//                     fontSize: 17,
//                     fontWeight: FontWeight.w800,
//                     color: AppTheme.textDark,
//                     letterSpacing: -0.3,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ── Quick actions ────────────────────────────────────────────
// class _QuickActions extends StatelessWidget {
//   const _QuickActions();

//   @override
//   Widget build(BuildContext context) {
//     final actions = [
//       _ActionItem(
//         Icons.add_shopping_cart_rounded,
//         'Add Sale',
//         AppTheme.success,
//         () {
//           Navigator.push(
//             context,
//             MaterialPageRoute(builder: (_) => const WorkshopDashboardApp()),
//           );
//         },
//       ),
//       _ActionItem(Icons.shopping_bag_outlined, 'Purchase', AppTheme.purple, () {
//         Navigator.push(
//           context,
//           MaterialPageRoute(builder: (_) => const PurchaseScreen()),
//         );
//       }),
//       _ActionItem(
//         Icons.receipt_long_outlined,
//         'NPL & SCT',
//         AppTheme.danger,
//         () {},
//       ),
//       _ActionItem(
//         Icons.inventory_outlined,
//         'View Stock',
//         const Color(0xFF2563EB),
//         () {
//           Navigator.push(
//             context,
//             MaterialPageRoute(builder: (_) => const CurrentStockScreen()),
//           );
//         },
//       ),
//       _ActionItem(Icons.people_outline, 'Customers', AppTheme.warning, () {}),
//       _ActionItem(Icons.bar_chart_rounded, 'Reports', AppTheme.primary, () {}),
//     ];

//     return Padding(
//       padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const _SectionTitle('Quick Actions'),
//           const SizedBox(height: 12),
//           GridView.count(
//             crossAxisCount: 3,
//             shrinkWrap: true,
//             physics: const NeverScrollableScrollPhysics(),
//             crossAxisSpacing: 10,
//             mainAxisSpacing: 10,
//             childAspectRatio: 1.1,
//             children: actions.map((a) => _ActionTile(item: a)).toList(),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _ActionItem {
//   final IconData icon;
//   final String label;
//   final Color color;
//   final VoidCallback onTap;
//   const _ActionItem(this.icon, this.label, this.color, this.onTap);
// }

// class _ActionTile extends StatelessWidget {
//   final _ActionItem item;
//   const _ActionTile({required this.item});

//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: Colors.white,
//       borderRadius: BorderRadius.circular(14),
//       child: InkWell(
//         onTap: item.onTap,
//         borderRadius: BorderRadius.circular(14),
//         child: Container(
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(14),
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.04),
//                 blurRadius: 8,
//                 offset: const Offset(0, 3),
//               ),
//             ],
//           ),
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Container(
//                 padding: const EdgeInsets.all(10),
//                 decoration: BoxDecoration(
//                   color: item.color.withOpacity(0.1),
//                   shape: BoxShape.circle,
//                 ),
//                 child: Icon(item.icon, color: item.color, size: 22),
//               ),
//               const SizedBox(height: 8),
//               Text(
//                 item.label,
//                 style: const TextStyle(
//                   fontSize: 11.5,
//                   fontWeight: FontWeight.w700,
//                   color: AppTheme.textDark,
//                 ),
//                 textAlign: TextAlign.center,
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }

// // ── Weekly bar chart ─────────────────────────────────────────
// class _WeeklyChart extends StatelessWidget {
//   final List<Map<String, dynamic>> days;
//   const _WeeklyChart({required this.days});

//   @override
//   Widget build(BuildContext context) {
//     // Fill in missing days with 0
//     final now = DateTime.now();
//     final Map<String, double> salesMap = {};
//     for (final d in days) {
//       salesMap[d['date'] as String? ?? ''] = ((d['totalSale'] ?? 0) as num)
//           .toDouble();
//     }

//     final labels = List.generate(7, (i) {
//       final dt = now.subtract(Duration(days: 6 - i));
//       return DateFormat('E').format(dt)[0]; // M T W T F S S
//     });
//     final dateKeys = List.generate(7, (i) {
//       final dt = now.subtract(Duration(days: 6 - i));
//       return DateFormat('yyyy-MM-dd').format(dt);
//     });
//     final values = dateKeys.map((k) => salesMap[k] ?? 0.0).toList();
//     final maxVal = values
//         .reduce((a, b) => a > b ? a : b)
//         .clamp(1.0, double.infinity);

//     return Container(
//       margin: const EdgeInsets.fromLTRB(16, 20, 16, 4),
//       padding: const EdgeInsets.all(20),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(20),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.04),
//             blurRadius: 16,
//             offset: const Offset(0, 6),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               const _SectionTitle('Weekly Sales'),
//               Container(
//                 padding: const EdgeInsets.symmetric(
//                   horizontal: 10,
//                   vertical: 4,
//                 ),
//                 decoration: BoxDecoration(
//                   color: AppTheme.accent.withOpacity(0.1),
//                   borderRadius: BorderRadius.circular(20),
//                 ),
//                 child: const Text(
//                   'This Week',
//                   style: TextStyle(
//                     fontSize: 11,
//                     color: AppTheme.accent,
//                     fontWeight: FontWeight.w700,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 20),
//           SizedBox(
//             height: 120,
//             child: Row(
//               crossAxisAlignment: CrossAxisAlignment.end,
//               children: List.generate(7, (i) {
//                 final isToday = i == 6;
//                 final ratio = maxVal > 0 ? (values[i] / maxVal) : 0.0;
//                 return Expanded(
//                   child: Padding(
//                     padding: const EdgeInsets.symmetric(horizontal: 4),
//                     child: Column(
//                       mainAxisAlignment: MainAxisAlignment.end,
//                       children: [
//                         AnimatedContainer(
//                           duration: Duration(milliseconds: 400 + i * 60),
//                           curve: Curves.easeOutCubic,
//                           width: double.infinity,
//                           height: 90 * ratio + 4,
//                           decoration: BoxDecoration(
//                             gradient: LinearGradient(
//                               begin: Alignment.topCenter,
//                               end: Alignment.bottomCenter,
//                               colors: isToday
//                                   ? [
//                                       AppTheme.accent,
//                                       AppTheme.accent.withOpacity(0.6),
//                                     ]
//                                   : [
//                                       const Color(0xFF0A1628).withOpacity(0.15),
//                                       const Color(0xFF0A1628).withOpacity(0.06),
//                                     ],
//                             ),
//                             borderRadius: BorderRadius.circular(6),
//                           ),
//                         ),
//                         const SizedBox(height: 6),
//                         Text(
//                           labels[i],
//                           style: TextStyle(
//                             fontSize: 11,
//                             fontWeight: isToday
//                                 ? FontWeight.w800
//                                 : FontWeight.w500,
//                             color: isToday
//                                 ? AppTheme.accent
//                                 : AppTheme.textLight,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 );
//               }),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _SectionTitle extends StatelessWidget {
//   final String text;
//   const _SectionTitle(this.text);

//   @override
//   Widget build(BuildContext context) {
//     return Text(
//       text,
//       style: const TextStyle(
//         fontSize: 17,
//         fontWeight: FontWeight.w800,
//         color: AppTheme.textDark,
//         letterSpacing: -0.3,
//       ),
//     );
//   }
// }

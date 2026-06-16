// // ============================================================
// // screens/report_screen.dart  — Complete single file
// // GetX state management + Purchase & Sale Reports
// // FIX: replaced Obx(()=>Widget(ctrl:ctrl)) pattern with
// //      GetX<ReportController>(builder:(ctrl)=>...) so all
// //      observable reads happen inside the reactive builder.
// // ============================================================

// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:intl/intl.dart';

// import '../main.dart'; // AppTheme

// // ════════════════════════════════════════════════════════════
// // DATA MODELS
// // ════════════════════════════════════════════════════════════

// class SaleRecord {
//   final String id;
//   final String itemName;
//   final int quantity;
//   final double unitPrice;
//   final double total;
//   final DateTime date;
//   final String? customerName;

//   SaleRecord({
//     required this.id,
//     required this.itemName,
//     required this.quantity,
//     required this.unitPrice,
//     required this.total,
//     required this.date,
//     this.customerName,
//   });

//   factory SaleRecord.fromFirestore(Map<String, dynamic> d, String id) {
//     return SaleRecord(
//       id: id,

//       // Supports both old and new field names
//       itemName:
//           d['productName']?.toString() ??
//           d['itemName']?.toString() ??
//           'Unknown Item',

//       quantity: (d['quantity'] as num?)?.toInt() ?? 0,

//       unitPrice:
//           (d['salePrice'] as num?)?.toDouble() ??
//           (d['unitPrice'] as num?)?.toDouble() ??
//           0.0,

//       total:
//           (d['totalAmount'] as num?)?.toDouble() ??
//           (d['total'] as num?)?.toDouble() ??
//           0.0,

//       date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),

//       customerName: d['customerName']?.toString(),
//     );
//   }
// }

// class PurchaseRecord {
//   final String id;
//   final String itemName;
//   final int quantity;
//   final double unitCost;
//   final double total;
//   final DateTime date;
//   final String? supplierName;

//   PurchaseRecord({
//     required this.id,
//     required this.itemName,
//     required this.quantity,
//     required this.unitCost,
//     required this.total,
//     required this.date,
//     this.supplierName,
//   });

//   factory PurchaseRecord.fromFirestore(Map<String, dynamic> d, String id) {
//     return PurchaseRecord(
//       id: id,
//       itemName: d['productName'] as String? ?? 'Unknown Item',
//       quantity: ((d['quantity'] as num?)?.toDouble() ?? 0).toInt(),
//       unitCost: (d['pricePerUnit'] as num?)?.toDouble() ?? 0,
//       total: (d['totalAmount'] as num?)?.toDouble() ?? 0,
//       date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
//       supplierName: d['supplierName'] as String?,
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // FILTER ENUM
// // ════════════════════════════════════════════════════════════

// enum ReportFilter { today, week, month, custom }

// extension ReportFilterLabel on ReportFilter {
//   String get label {
//     switch (this) {
//       case ReportFilter.today:
//         return 'Today';
//       case ReportFilter.week:
//         return 'This Week';
//       case ReportFilter.month:
//         return 'This Month';
//       case ReportFilter.custom:
//         return 'Custom';
//     }
//   }
// }

// // ════════════════════════════════════════════════════════════
// // GETX CONTROLLER
// // ════════════════════════════════════════════════════════════

// class ReportController extends GetxController {
//   final _db = FirebaseFirestore.instance;
//   String get _uid => FirebaseAuth.instance.currentUser!.uid;

//   // ── Observable state ─────────────────────────────────────
//   final isLoadingSales = true.obs;
//   final isLoadingPurchases = true.obs;
//   final activeTab = 0.obs;
//   final activeFilter = ReportFilter.today.obs;
//   final customStart = Rxn<DateTime>();
//   final customEnd = Rxn<DateTime>();
//   final sales = <SaleRecord>[].obs;
//   final purchases = <PurchaseRecord>[].obs;

//   dynamic _salesUnsub;
//   dynamic _purchasesUnsub;

//   // ── Derived getters (non-observable, called inside builders) ─
//   double get totalSales => sales.fold(0, (s, r) => s + r.total);
//   double get totalPurchases => purchases.fold(0, (s, r) => s + r.total);
//   double get netProfit => totalSales - totalPurchases;

//   @override
//   void onInit() {
//     super.onInit();
//     _subscribe();
//     ever(activeFilter, (_) => _subscribe());
//   }

//   @override
//   void onClose() {
//     _salesUnsub?.cancel();
//     _purchasesUnsub?.cancel();
//     super.onClose();
//   }

//   (DateTime, DateTime) get _range {
//     final now = DateTime.now();
//     final dayStart = DateTime(now.year, now.month, now.day);
//     final dayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
//     switch (activeFilter.value) {
//       case ReportFilter.today:
//         return (dayStart, dayEnd);
//       case ReportFilter.week:
//         return (dayStart.subtract(const Duration(days: 6)), dayEnd);
//       case ReportFilter.month:
//         return (DateTime(now.year, now.month, 1), dayEnd);
//       case ReportFilter.custom:
//         return (customStart.value ?? dayStart, customEnd.value ?? dayEnd);
//     }
//   }

//   void _subscribe() {
//     _salesUnsub?.cancel();
//     _purchasesUnsub?.cancel();
//     isLoadingSales.value = true;
//     isLoadingPurchases.value = true;

//     final (start, end) = _range;

//     _salesUnsub = _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('sales')
//         .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
//         .where('date', isLessThanOrEqualTo: Timestamp.fromDate(end))
//         .orderBy('date', descending: true)
//         .snapshots()
//         .listen((snap) {
//           sales.value = snap.docs
//               .map((d) => SaleRecord.fromFirestore(d.data(), d.id))
//               .toList();
//           isLoadingSales.value = false;
//         }, onError: (_) => isLoadingSales.value = false);

//     _purchasesUnsub = _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('purchases')
//         .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
//         .where('date', isLessThanOrEqualTo: Timestamp.fromDate(end))
//         .orderBy('date', descending: true)
//         .snapshots()
//         .listen((snap) {
//           purchases.value = snap.docs
//               .map((d) => PurchaseRecord.fromFirestore(d.data(), d.id))
//               .toList();
//           isLoadingPurchases.value = false;
//         }, onError: (_) => isLoadingPurchases.value = false);
//   }

//   Future<void> pickCustomRange(BuildContext context) async {
//     final picked = await showDateRangePicker(
//       context: context,
//       firstDate: DateTime(2020),
//       lastDate: DateTime.now(),
//       initialDateRange: DateTimeRange(
//         start:
//             customStart.value ??
//             DateTime.now().subtract(const Duration(days: 7)),
//         end: customEnd.value ?? DateTime.now(),
//       ),
//       builder: (context, child) => Theme(
//         data: Theme.of(context).copyWith(
//           colorScheme: const ColorScheme.light(
//             primary: Color(0xFF0A1628),
//             onPrimary: Colors.white,
//             surface: Colors.white,
//           ),
//         ),
//         child: child!,
//       ),
//     );
//     if (picked != null) {
//       customStart.value = picked.start;
//       customEnd.value = picked.end;
//       activeFilter.value = ReportFilter.custom;
//     }
//   }

//   Future<void> refresh() async => _subscribe();
// }

// // ════════════════════════════════════════════════════════════
// // REPORT SCREEN
// // ════════════════════════════════════════════════════════════

// class ReportsAnalyticsScreen extends StatelessWidget {
//   const ReportsAnalyticsScreen({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     // Register controller
//     Get.put(ReportController());

//     return Scaffold(
//       backgroundColor: AppTheme.surface,
//       body: RefreshIndicator(
//         color: AppTheme.accent,
//         backgroundColor: Colors.white,
//         strokeWidth: 2.5,
//         displacement: 100,
//         onRefresh: () => Get.find<ReportController>().refresh(),
//         child: CustomScrollView(
//           physics: const AlwaysScrollableScrollPhysics(),
//           slivers: [
//             // ── App Bar ──────────────────────────────────────
//             SliverAppBar(
//               expandedHeight: 170,
//               pinned: true,
//               backgroundColor: const Color(0xFF0A1628),
//               elevation: 0,
//               leading: IconButton(
//                 icon: const Icon(
//                   Icons.arrow_back_ios_new_rounded,
//                   color: Colors.white,
//                   size: 18,
//                 ),
//                 onPressed: () => Get.back(),
//               ),
//               flexibleSpace: const FlexibleSpaceBar(
//                 background: _ReportHeader(),
//               ),
//               actions: [
//                 // Calendar icon — reactive to custom filter state
//                 GetX<ReportController>(
//                   builder: (ctrl) => IconButton(
//                     icon: Icon(
//                       Icons.calendar_month_outlined,
//                       color: ctrl.activeFilter.value == ReportFilter.custom
//                           ? AppTheme.accent
//                           : Colors.white70,
//                     ),
//                     onPressed: () => ctrl.pickCustomRange(context),
//                   ),
//                 ),
//                 const SizedBox(width: 4),
//               ],
//             ),

//             // ── Filter chips ─────────────────────────────────
//             SliverToBoxAdapter(
//               child: GetX<ReportController>(
//                 builder: (ctrl) => _buildFilterChips(context, ctrl),
//               ),
//             ),

//             // ── KPI banner ───────────────────────────────────
//             SliverToBoxAdapter(
//               child: GetX<ReportController>(
//                 builder: (ctrl) => _buildSummaryBanner(ctrl),
//               ),
//             ),

//             // ── Tab switcher ─────────────────────────────────
//             SliverToBoxAdapter(
//               child: GetX<ReportController>(
//                 builder: (ctrl) => _buildTabSwitcher(ctrl),
//               ),
//             ),

//             // ── Records list ─────────────────────────────────
//             SliverToBoxAdapter(
//               child: GetX<ReportController>(
//                 builder: (ctrl) {
//                   final isSales = ctrl.activeTab.value == 0;
//                   final isLoading = isSales
//                       ? ctrl.isLoadingSales.value
//                       : ctrl.isLoadingPurchases.value;

//                   if (isLoading) return const _SkeletonList();

//                   final isEmpty = isSales
//                       ? ctrl.sales.isEmpty
//                       : ctrl.purchases.isEmpty;

//                   if (isEmpty) {
//                     return _EmptyState(
//                       isSales: isSales,
//                       filter: ctrl.activeFilter.value.label,
//                     );
//                   }

//                   return isSales
//                       ? _SalesList(records: ctrl.sales.toList())
//                       : _PurchasesList(records: ctrl.purchases.toList());
//                 },
//               ),
//             ),

//             const SliverToBoxAdapter(child: SizedBox(height: 40)),
//           ],
//         ),
//       ),
//     );
//   }

//   // ── Filter chips builder ──────────────────────────────────
//   Widget _buildFilterChips(BuildContext context, ReportController ctrl) {
//     return Container(
//       color: const Color(0xFF0A1628),
//       child: Container(
//         decoration: const BoxDecoration(
//           color: Color(0xFFF0F4F8),
//           borderRadius: BorderRadius.only(
//             topLeft: Radius.circular(24),
//             topRight: Radius.circular(24),
//           ),
//         ),
//         padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
//         child: SingleChildScrollView(
//           scrollDirection: Axis.horizontal,
//           child: Row(
//             children: ReportFilter.values.map((f) {
//               final isActive = ctrl.activeFilter.value == f;
//               return Padding(
//                 padding: const EdgeInsets.only(right: 8),
//                 child: GestureDetector(
//                   onTap: () {
//                     if (f == ReportFilter.custom) {
//                       ctrl.pickCustomRange(context);
//                     } else {
//                       ctrl.activeFilter.value = f;
//                     }
//                   },
//                   child: AnimatedContainer(
//                     duration: const Duration(milliseconds: 200),
//                     padding: const EdgeInsets.symmetric(
//                       horizontal: 16,
//                       vertical: 9,
//                     ),
//                     decoration: BoxDecoration(
//                       color: isActive ? const Color(0xFF0A1628) : Colors.white,
//                       borderRadius: BorderRadius.circular(20),
//                       boxShadow: isActive
//                           ? [
//                               BoxShadow(
//                                 color: const Color(0xFF0A1628).withOpacity(0.3),
//                                 blurRadius: 8,
//                                 offset: const Offset(0, 3),
//                               ),
//                             ]
//                           : [],
//                     ),
//                     child: Text(
//                       f.label,
//                       style: TextStyle(
//                         fontSize: 12,
//                         fontWeight: FontWeight.w700,
//                         color: isActive ? Colors.white : AppTheme.textLight,
//                       ),
//                     ),
//                   ),
//                 ),
//               );
//             }).toList(),
//           ),
//         ),
//       ),
//     );
//   }

//   // ── KPI banner builder ────────────────────────────────────
//   Widget _buildSummaryBanner(ReportController ctrl) {
//     final fmt = NumberFormat('#,##0', 'en_US');
//     final isLoading =
//         ctrl.isLoadingSales.value || ctrl.isLoadingPurchases.value;

//     return Container(
//       color: const Color(0xFFF0F4F8),
//       padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
//       child: isLoading
//           ? const _SkeletonBanner()
//           : Row(
//               children: [
//                 _KpiTile(
//                   label: 'Total Sales',
//                   value: '₨ ${fmt.format(ctrl.totalSales)}',
//                   icon: Icons.trending_up_rounded,
//                   color: AppTheme.success,
//                   bg: const Color(0xFFECFDF5),
//                 ),
//                 const SizedBox(width: 10),
//                 _KpiTile(
//                   label: 'Purchases',
//                   value: '₨ ${fmt.format(ctrl.totalPurchases)}',
//                   icon: Icons.trending_down_rounded,
//                   color: AppTheme.danger,
//                   bg: const Color(0xFFFEF2F2),
//                 ),
//                 const SizedBox(width: 10),
//                 _KpiTile(
//                   label: 'Net Profit',
//                   value: '₨ ${fmt.format(ctrl.netProfit)}',
//                   icon: Icons.account_balance_wallet_outlined,
//                   color: ctrl.netProfit >= 0
//                       ? const Color(0xFF2563EB)
//                       : AppTheme.danger,
//                   bg: ctrl.netProfit >= 0
//                       ? const Color(0xFFEFF6FF)
//                       : const Color(0xFFFEF2F2),
//                 ),
//               ],
//             ),
//     );
//   }

//   // ── Tab switcher builder ──────────────────────────────────
//   Widget _buildTabSwitcher(ReportController ctrl) {
//     return Container(
//       color: const Color(0xFFF0F4F8),
//       padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
//       child: Container(
//         padding: const EdgeInsets.all(4),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(14),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.04),
//               blurRadius: 8,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: Row(
//           children: [
//             _TabBtn(
//               label: 'Sales',
//               icon: Icons.arrow_upward_rounded,
//               color: AppTheme.success,
//               isActive: ctrl.activeTab.value == 0,
//               count: ctrl.sales.length,
//               onTap: () => ctrl.activeTab.value = 0,
//             ),
//             _TabBtn(
//               label: 'Purchases',
//               icon: Icons.arrow_downward_rounded,
//               color: AppTheme.danger,
//               isActive: ctrl.activeTab.value == 1,
//               count: ctrl.purchases.length,
//               onTap: () => ctrl.activeTab.value = 1,
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // HEADER
// // ════════════════════════════════════════════════════════════

// class _ReportHeader extends StatelessWidget {
//   const _ReportHeader();

//   @override
//   Widget build(BuildContext context) {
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
//           Row(
//             children: [
//               Container(
//                 padding: const EdgeInsets.all(8),
//                 decoration: BoxDecoration(
//                   color: AppTheme.accent.withOpacity(0.15),
//                   borderRadius: BorderRadius.circular(10),
//                 ),
//                 child: const Icon(
//                   Icons.bar_chart_rounded,
//                   color: AppTheme.accent,
//                   size: 18,
//                 ),
//               ),
//               const SizedBox(width: 10),
//               const Text(
//                 'Reports',
//                 style: TextStyle(
//                   color: Colors.white,
//                   fontSize: 26,
//                   fontWeight: FontWeight.w800,
//                   letterSpacing: -0.5,
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 6),
//           Text(
//             'Sales & purchase overview',
//             style: TextStyle(
//               color: Colors.white.withOpacity(0.5),
//               fontSize: 13,
//               fontWeight: FontWeight.w500,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // KPI TILE
// // ════════════════════════════════════════════════════════════

// class _KpiTile extends StatelessWidget {
//   final String label, value;
//   final IconData icon;
//   final Color color, bg;

//   const _KpiTile({
//     required this.label,
//     required this.value,
//     required this.icon,
//     required this.color,
//     required this.bg,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Expanded(
//       child: Container(
//         padding: const EdgeInsets.all(12),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(14),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.04),
//               blurRadius: 10,
//               offset: const Offset(0, 3),
//             ),
//           ],
//         ),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Container(
//               padding: const EdgeInsets.all(7),
//               decoration: BoxDecoration(
//                 color: bg,
//                 borderRadius: BorderRadius.circular(8),
//               ),
//               child: Icon(icon, color: color, size: 15),
//             ),
//             const SizedBox(height: 8),
//             Text(
//               label,
//               style: const TextStyle(
//                 fontSize: 9,
//                 color: AppTheme.textLight,
//                 fontWeight: FontWeight.w600,
//                 letterSpacing: 0.2,
//               ),
//             ),
//             const SizedBox(height: 3),
//             FittedBox(
//               fit: BoxFit.scaleDown,
//               alignment: Alignment.centerLeft,
//               child: Text(
//                 value,
//                 style: TextStyle(
//                   fontSize: 13,
//                   fontWeight: FontWeight.w800,
//                   color: color,
//                   letterSpacing: -0.3,
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // TAB BUTTON
// // ════════════════════════════════════════════════════════════

// class _TabBtn extends StatelessWidget {
//   final String label;
//   final IconData icon;
//   final Color color;
//   final bool isActive;
//   final int count;
//   final VoidCallback onTap;

//   const _TabBtn({
//     required this.label,
//     required this.icon,
//     required this.color,
//     required this.isActive,
//     required this.count,
//     required this.onTap,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Expanded(
//       child: GestureDetector(
//         onTap: onTap,
//         child: AnimatedContainer(
//           duration: const Duration(milliseconds: 200),
//           padding: const EdgeInsets.symmetric(vertical: 11),
//           decoration: BoxDecoration(
//             color: isActive ? const Color(0xFF0A1628) : Colors.transparent,
//             borderRadius: BorderRadius.circular(10),
//           ),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Icon(
//                 icon,
//                 size: 14,
//                 color: isActive ? Colors.white : AppTheme.textLight,
//               ),
//               const SizedBox(width: 6),
//               Text(
//                 label,
//                 style: TextStyle(
//                   fontSize: 13,
//                   fontWeight: FontWeight.w700,
//                   color: isActive ? Colors.white : AppTheme.textLight,
//                 ),
//               ),
//               if (count > 0) ...[
//                 const SizedBox(width: 6),
//                 Container(
//                   padding: const EdgeInsets.symmetric(
//                     horizontal: 6,
//                     vertical: 2,
//                   ),
//                   decoration: BoxDecoration(
//                     color: color.withOpacity(0.18),
//                     borderRadius: BorderRadius.circular(10),
//                   ),
//                   child: Text(
//                     '$count',
//                     style: TextStyle(
//                       fontSize: 10,
//                       fontWeight: FontWeight.w800,
//                       color: color,
//                     ),
//                   ),
//                 ),
//               ],
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // SALES LIST
// // ════════════════════════════════════════════════════════════

// class _SalesList extends StatelessWidget {
//   final List<SaleRecord> records;
//   const _SalesList({required this.records});

//   @override
//   Widget build(BuildContext context) {
//     final fmt = NumberFormat('#,##0', 'en_US');
//     return Container(
//       color: const Color(0xFFF0F4F8),
//       padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               const _SecTitle('Sale Transactions'),
//               const Spacer(),
//               Text(
//                 '${records.length} record${records.length != 1 ? 's' : ''}',
//                 style: const TextStyle(
//                   fontSize: 12,
//                   color: AppTheme.textLight,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 12),
//           ...records.map((r) => _SaleCard(record: r, fmt: fmt)),
//         ],
//       ),
//     );
//   }
// }

// class _SaleCard extends StatelessWidget {
//   final SaleRecord record;
//   final NumberFormat fmt;
//   const _SaleCard({required this.record, required this.fmt});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 10),
//       padding: const EdgeInsets.all(14),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(14),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.04),
//             blurRadius: 10,
//             offset: const Offset(0, 3),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           Container(
//             padding: const EdgeInsets.all(10),
//             decoration: BoxDecoration(
//               color: const Color(0xFFECFDF5),
//               borderRadius: BorderRadius.circular(12),
//             ),
//             child: const Icon(
//               Icons.arrow_upward_rounded,
//               color: AppTheme.success,
//               size: 18,
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   record.itemName,
//                   style: const TextStyle(
//                     fontSize: 14,
//                     fontWeight: FontWeight.w700,
//                     color: AppTheme.textDark,
//                   ),
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                 ),
//                 const SizedBox(height: 3),
//                 Wrap(
//                   spacing: 8,
//                   children: [
//                     if (record.customerName != null)
//                       _MetaChip(Icons.person_outline, record.customerName!),
//                     _MetaChip(Icons.layers_outlined, 'Qty: ${record.quantity}'),
//                     _MetaChip(
//                       Icons.access_time_outlined,
//                       DateFormat('d MMM, h:mm a').format(record.date),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(width: 8),
//           Column(
//             crossAxisAlignment: CrossAxisAlignment.end,
//             children: [
//               Text(
//                 '₨ ${fmt.format(record.total)}',
//                 style: const TextStyle(
//                   fontSize: 15,
//                   fontWeight: FontWeight.w800,
//                   color: AppTheme.success,
//                 ),
//               ),
//               Text(
//                 '₨ ${fmt.format(record.unitPrice)}/unit',
//                 style: const TextStyle(
//                   fontSize: 10,
//                   color: AppTheme.textLight,
//                   fontWeight: FontWeight.w500,
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // PURCHASES LIST
// // ════════════════════════════════════════════════════════════

// class _PurchasesList extends StatelessWidget {
//   final List<PurchaseRecord> records;
//   const _PurchasesList({required this.records});

//   @override
//   Widget build(BuildContext context) {
//     final fmt = NumberFormat('#,##0', 'en_US');
//     return Container(
//       color: const Color(0xFFF0F4F8),
//       padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               const _SecTitle('Purchase Transactions'),
//               const Spacer(),
//               Text(
//                 '${records.length} record${records.length != 1 ? 's' : ''}',
//                 style: const TextStyle(
//                   fontSize: 12,
//                   color: AppTheme.textLight,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 12),
//           ...records.map((r) => _PurchaseCard(record: r, fmt: fmt)),
//         ],
//       ),
//     );
//   }
// }

// class _PurchaseCard extends StatelessWidget {
//   final PurchaseRecord record;
//   final NumberFormat fmt;
//   const _PurchaseCard({required this.record, required this.fmt});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 10),
//       padding: const EdgeInsets.all(14),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(14),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.04),
//             blurRadius: 10,
//             offset: const Offset(0, 3),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           Container(
//             padding: const EdgeInsets.all(10),
//             decoration: BoxDecoration(
//               color: const Color(0xFFFEF2F2),
//               borderRadius: BorderRadius.circular(12),
//             ),
//             child: const Icon(
//               Icons.arrow_downward_rounded,
//               color: AppTheme.danger,
//               size: 18,
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   record.itemName,
//                   style: const TextStyle(
//                     fontSize: 14,
//                     fontWeight: FontWeight.w700,
//                     color: AppTheme.textDark,
//                   ),
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                 ),
//                 const SizedBox(height: 3),
//                 Wrap(
//                   spacing: 8,
//                   children: [
//                     if (record.supplierName != null)
//                       _MetaChip(
//                         Icons.storefront_outlined,
//                         record.supplierName!,
//                       ),
//                     _MetaChip(Icons.layers_outlined, 'Qty: ${record.quantity}'),
//                     _MetaChip(
//                       Icons.access_time_outlined,
//                       DateFormat('d MMM, h:mm a').format(record.date),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(width: 8),
//           Column(
//             crossAxisAlignment: CrossAxisAlignment.end,
//             children: [
//               Text(
//                 '₨ ${fmt.format(record.total)}',
//                 style: const TextStyle(
//                   fontSize: 15,
//                   fontWeight: FontWeight.w800,
//                   color: AppTheme.danger,
//                 ),
//               ),
//               Text(
//                 '₨ ${fmt.format(record.unitCost)}/unit',
//                 style: const TextStyle(
//                   fontSize: 10,
//                   color: AppTheme.textLight,
//                   fontWeight: FontWeight.w500,
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // META CHIP  — small inline label with icon
// // ════════════════════════════════════════════════════════════

// class _MetaChip extends StatelessWidget {
//   final IconData icon;
//   final String text;
//   const _MetaChip(this.icon, this.text);

//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         Icon(icon, size: 11, color: AppTheme.textLight),
//         const SizedBox(width: 3),
//         Text(
//           text,
//           style: const TextStyle(
//             fontSize: 11,
//             color: AppTheme.textLight,
//             fontWeight: FontWeight.w500,
//           ),
//         ),
//       ],
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // EMPTY STATE
// // ════════════════════════════════════════════════════════════

// class _EmptyState extends StatelessWidget {
//   final bool isSales;
//   final String filter;
//   const _EmptyState({required this.isSales, required this.filter});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       color: const Color(0xFFF0F4F8),
//       padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 40),
//       child: Center(
//         child: Column(
//           children: [
//             Container(
//               padding: const EdgeInsets.all(20),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 shape: BoxShape.circle,
//                 boxShadow: [
//                   BoxShadow(
//                     color: Colors.black.withOpacity(0.05),
//                     blurRadius: 20,
//                     offset: const Offset(0, 8),
//                   ),
//                 ],
//               ),
//               child: Icon(
//                 isSales
//                     ? Icons.receipt_long_outlined
//                     : Icons.shopping_bag_outlined,
//                 size: 36,
//                 color: AppTheme.textLight,
//               ),
//             ),
//             const SizedBox(height: 16),
//             Text(
//               'No ${isSales ? 'Sales' : 'Purchases'}',
//               style: const TextStyle(
//                 fontSize: 17,
//                 fontWeight: FontWeight.w800,
//                 color: AppTheme.textDark,
//               ),
//             ),
//             const SizedBox(height: 6),
//             Text(
//               'No ${isSales ? 'sale' : 'purchase'} records\nfound for $filter',
//               style: const TextStyle(
//                 fontSize: 13,
//                 color: AppTheme.textLight,
//                 fontWeight: FontWeight.w500,
//               ),
//               textAlign: TextAlign.center,
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // SKELETON LOADERS
// // ════════════════════════════════════════════════════════════

// class _SkeletonBanner extends StatelessWidget {
//   const _SkeletonBanner();

//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: List.generate(
//         3,
//         (i) => Expanded(
//           child: Padding(
//             padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
//             child: Container(
//               padding: const EdgeInsets.all(12),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(14),
//               ),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   _SkeletonBox(w: 30, h: 30, r: 8),
//                   const SizedBox(height: 8),
//                   _SkeletonBox(w: 50, h: 9, r: 3),
//                   const SizedBox(height: 4),
//                   _SkeletonBox(w: 70, h: 13, r: 3),
//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _SkeletonList extends StatelessWidget {
//   const _SkeletonList();

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       color: const Color(0xFFF0F4F8),
//       padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           _SkeletonBox(w: 180, h: 18, r: 6),
//           const SizedBox(height: 12),
//           ...List.generate(
//             5,
//             (_) => Padding(
//               padding: const EdgeInsets.only(bottom: 10),
//               child: Container(
//                 padding: const EdgeInsets.all(14),
//                 decoration: BoxDecoration(
//                   color: Colors.white,
//                   borderRadius: BorderRadius.circular(14),
//                 ),
//                 child: Row(
//                   children: [
//                     _SkeletonBox(w: 40, h: 40, r: 12),
//                     const SizedBox(width: 12),
//                     Expanded(
//                       child: Column(
//                         crossAxisAlignment: CrossAxisAlignment.start,
//                         children: [
//                           _SkeletonBox(w: 130, h: 14, r: 4),
//                           const SizedBox(height: 6),
//                           _SkeletonBox(w: 90, h: 11, r: 4),
//                         ],
//                       ),
//                     ),
//                     Column(
//                       crossAxisAlignment: CrossAxisAlignment.end,
//                       children: [
//                         _SkeletonBox(w: 70, h: 15, r: 4),
//                         const SizedBox(height: 4),
//                         _SkeletonBox(w: 50, h: 10, r: 4),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ── Pulsing shimmer box ───────────────────────────────────────
// class _SkeletonBox extends StatefulWidget {
//   final double w, h, r;
//   const _SkeletonBox({required this.w, required this.h, required this.r});
//   @override
//   State<_SkeletonBox> createState() => _SkeletonBoxState();
// }

// class _SkeletonBoxState extends State<_SkeletonBox>
//     with SingleTickerProviderStateMixin {
//   late AnimationController _ac;
//   late Animation<double> _anim;

//   @override
//   void initState() {
//     super.initState();
//     _ac = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 900),
//     )..repeat(reverse: true);
//     _anim = Tween<double>(
//       begin: 0.06,
//       end: 0.15,
//     ).animate(CurvedAnimation(parent: _ac, curve: Curves.easeInOut));
//   }

//   @override
//   void dispose() {
//     _ac.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return AnimatedBuilder(
//       animation: _anim,
//       builder: (_, __) => Container(
//         width: widget.w == double.infinity ? null : widget.w,
//         height: widget.h,
//         decoration: BoxDecoration(
//           color: Colors.black.withOpacity(_anim.value),
//           borderRadius: BorderRadius.circular(widget.r),
//         ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // SHARED HELPERS
// // ════════════════════════════════════════════════════════════

// class _SecTitle extends StatelessWidget {
//   final String text;
//   const _SecTitle(this.text);
//   @override
//   Widget build(BuildContext context) => Text(
//     text,
//     style: const TextStyle(
//       fontSize: 17,
//       fontWeight: FontWeight.w800,
//       color: AppTheme.textDark,
//       letterSpacing: -0.3,
//     ),
//   );
// }

// ============================================================
// screens/report_screen.dart  — Complete single file
// GetX state management + Purchase & Sale Reports
// FIX: replaced Obx(()=>Widget(ctrl:ctrl)) pattern with
//      GetX<ReportController>(builder:(ctrl)=>...) so all
//      observable reads happen inside the reactive builder.
//
// UPDATE: Added toggle between Simple and Full reports
//         with separate data streams for each type
// ============================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../main.dart'; // AppTheme

// ════════════════════════════════════════════════════════════
// DATA MODELS
// ════════════════════════════════════════════════════════════

class SaleRecord {
  final String id;
  final String itemName;
  final double quantity;
  final double unitPrice;
  final double total;
  final DateTime date;
  final String? customerName;
  final bool isSimple;

  // Size fields for full sales
  final String? diameterUnit;
  final double? diameterValue;
  final String? thicknessUnit;
  final double? thicknessValue;
  final String? lengthUnit;
  final double? lengthValue;

  SaleRecord({
    required this.id,
    required this.itemName,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.date,
    this.customerName,
    this.isSimple = false,
    this.diameterUnit,
    this.diameterValue,
    this.thicknessUnit,
    this.thicknessValue,
    this.lengthUnit,
    this.lengthValue,
  });

  factory SaleRecord.fromFirestore(Map<String, dynamic> d, String id) {
    return SaleRecord(
      id: id,
      itemName:
          d['productName']?.toString() ??
          d['itemName']?.toString() ??
          'Unknown Item',
      quantity: (d['quantity'] as num?)?.toDouble() ?? 0,
      unitPrice:
          (d['salePrice'] as num?)?.toDouble() ??
          (d['unitPrice'] as num?)?.toDouble() ??
          0.0,
      total:
          (d['totalAmount'] as num?)?.toDouble() ??
          (d['total'] as num?)?.toDouble() ??
          0.0,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      customerName: d['customerName']?.toString(),
      isSimple: d['isSimple'] as bool? ?? false,
      diameterUnit: d['diameterUnit'] as String?,
      diameterValue: (d['diameterValue'] as num?)?.toDouble(),
      thicknessUnit: d['thicknessUnit'] as String?,
      thicknessValue: (d['thicknessValue'] as num?)?.toDouble(),
      lengthUnit: d['lengthUnit'] as String?,
      lengthValue: (d['lengthValue'] as num?)?.toDouble(),
    );
  }
}

class PurchaseRecord {
  final String id;
  final String itemName;
  final double quantity;
  final double unitCost;
  final double total;
  final DateTime date;
  final String? supplierName;
  final bool isSimple;

  // Size fields for full purchases
  final String? diameterUnit;
  final double? diameterValue;
  final String? thicknessUnit;
  final double? thicknessValue;
  final String? lengthUnit;
  final double? lengthValue;

  PurchaseRecord({
    required this.id,
    required this.itemName,
    required this.quantity,
    required this.unitCost,
    required this.total,
    required this.date,
    this.supplierName,
    this.isSimple = false,
    this.diameterUnit,
    this.diameterValue,
    this.thicknessUnit,
    this.thicknessValue,
    this.lengthUnit,
    this.lengthValue,
  });

  factory PurchaseRecord.fromFirestore(Map<String, dynamic> d, String id) {
    return PurchaseRecord(
      id: id,
      itemName: d['productName'] as String? ?? 'Unknown Item',
      quantity: (d['quantity'] as num?)?.toDouble() ?? 0,
      unitCost: (d['pricePerUnit'] as num?)?.toDouble() ?? 0,
      total: (d['totalAmount'] as num?)?.toDouble() ?? 0,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      supplierName: d['supplierName'] as String?,
      isSimple: d['isSimple'] as bool? ?? false,
      diameterUnit: d['diameterUnit'] as String?,
      diameterValue: (d['diameterValue'] as num?)?.toDouble(),
      thicknessUnit: d['thicknessUnit'] as String?,
      thicknessValue: (d['thicknessValue'] as num?)?.toDouble(),
      lengthUnit: d['lengthUnit'] as String?,
      lengthValue: (d['lengthValue'] as num?)?.toDouble(),
    );
  }
}

// ════════════════════════════════════════════════════════════
// FILTER ENUM
// ════════════════════════════════════════════════════════════

enum ReportFilter { today, week, month, custom }

enum ReportType { full, simple }

extension ReportFilterLabel on ReportFilter {
  String get label {
    switch (this) {
      case ReportFilter.today:
        return 'Today';
      case ReportFilter.week:
        return 'This Week';
      case ReportFilter.month:
        return 'This Month';
      case ReportFilter.custom:
        return 'Custom';
    }
  }
}

extension ReportTypeLabel on ReportType {
  String get label {
    switch (this) {
      case ReportType.full:
        return 'NPL Report';
      case ReportType.simple:
        return 'Simple Report';
    }
  }

  String get salesCollection {
    switch (this) {
      case ReportType.full:
        return 'sales';
      case ReportType.simple:
        return 'simpleSales';
    }
  }

  String get purchasesCollection {
    switch (this) {
      case ReportType.full:
        return 'purchases';
      case ReportType.simple:
        return 'simplePurchases';
    }
  }
}

// ════════════════════════════════════════════════════════════
// GETX CONTROLLER
// ════════════════════════════════════════════════════════════

class ReportController extends GetxController {
  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  // ── Observable state ─────────────────────────────────────
  final isLoadingSales = true.obs;
  final isLoadingPurchases = true.obs;
  final activeTab = 0.obs;
  final activeFilter = ReportFilter.today.obs;
  final activeReportType =
      ReportType.full.obs; // ← NEW: toggle between full/simple
  final customStart = Rxn<DateTime>();
  final customEnd = Rxn<DateTime>();
  final sales = <SaleRecord>[].obs;
  final purchases = <PurchaseRecord>[].obs;

  dynamic _salesUnsub;
  dynamic _purchasesUnsub;

  // ── Derived getters ──────────────────────────────────────
  double get totalSales => sales.fold(0, (s, r) => s + r.total);
  double get totalPurchases => purchases.fold(0, (s, r) => s + r.total);
  double get netProfit => totalSales - totalPurchases;

  int get totalSaleCount => sales.length;
  int get totalPurchaseCount => purchases.length;

  double get averageSaleValue =>
      totalSaleCount > 0 ? totalSales / totalSaleCount : 0;
  double get averagePurchaseValue =>
      totalPurchaseCount > 0 ? totalPurchases / totalPurchaseCount : 0;

  @override
  void onInit() {
    super.onInit();
    _subscribe();

    // Re-subscribe when filter or report type changes
    ever(activeFilter, (_) => _subscribe());
    ever(activeReportType, (_) => _subscribe());
  }

  @override
  void onClose() {
    _salesUnsub?.cancel();
    _purchasesUnsub?.cancel();
    super.onClose();
  }

  (DateTime, DateTime) get _range {
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    switch (activeFilter.value) {
      case ReportFilter.today:
        return (dayStart, dayEnd);
      case ReportFilter.week:
        return (dayStart.subtract(const Duration(days: 6)), dayEnd);
      case ReportFilter.month:
        return (DateTime(now.year, now.month, 1), dayEnd);
      case ReportFilter.custom:
        return (customStart.value ?? dayStart, customEnd.value ?? dayEnd);
    }
  }

  void _subscribe() {
    _salesUnsub?.cancel();
    _purchasesUnsub?.cancel();
    isLoadingSales.value = true;
    isLoadingPurchases.value = true;

    final (start, end) = _range;
    final reportType = activeReportType.value;

    // Get the appropriate collection names based on report type
    final salesCollection = reportType.salesCollection;
    final purchasesCollection = reportType.purchasesCollection;

    // ── Sales subscription ──────────────────────────────────
    _salesUnsub = _db
        .collection('workshops')
        .doc(_uid)
        .collection(salesCollection)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(end))
        .orderBy('date', descending: true)
        .snapshots()
        .listen((snap) {
          sales.value = snap.docs
              .map((d) => SaleRecord.fromFirestore(d.data(), d.id))
              .toList();
          isLoadingSales.value = false;
        }, onError: (_) => isLoadingSales.value = false);

    // ── Purchases subscription ──────────────────────────────
    _purchasesUnsub = _db
        .collection('workshops')
        .doc(_uid)
        .collection(purchasesCollection)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(end))
        .orderBy('date', descending: true)
        .snapshots()
        .listen((snap) {
          purchases.value = snap.docs
              .map((d) => PurchaseRecord.fromFirestore(d.data(), d.id))
              .toList();
          isLoadingPurchases.value = false;
        }, onError: (_) => isLoadingPurchases.value = false);
  }

  Future<void> pickCustomRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(
        start:
            customStart.value ??
            DateTime.now().subtract(const Duration(days: 7)),
        end: customEnd.value ?? DateTime.now(),
      ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF0A1628),
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      customStart.value = picked.start;
      customEnd.value = picked.end;
      activeFilter.value = ReportFilter.custom;
    }
  }

  Future<void> refresh() async => _subscribe();

  void toggleReportType() {
    activeReportType.value = activeReportType.value == ReportType.full
        ? ReportType.simple
        : ReportType.full;
  }
}

// ════════════════════════════════════════════════════════════
// REPORT SCREEN
// ════════════════════════════════════════════════════════════

class ReportsAnalyticsScreen extends StatelessWidget {
  const ReportsAnalyticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Register controller if not already registered
    if (!Get.isRegistered<ReportController>()) {
      Get.put(ReportController());
    }

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: RefreshIndicator(
        color: AppTheme.accent,
        backgroundColor: Colors.white,
        strokeWidth: 2.5,
        displacement: 100,
        onRefresh: () => Get.find<ReportController>().refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // ── App Bar ──────────────────────────────────────
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              backgroundColor: const Color(0xFF0A1628),
              elevation: 0,
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                onPressed: () => Get.back(),
              ),
              flexibleSpace: const FlexibleSpaceBar(
                background: _ReportHeader(),
              ),
              actions: [
                // Calendar icon — reactive to custom filter state
                GetX<ReportController>(
                  builder: (ctrl) => IconButton(
                    icon: Icon(
                      Icons.calendar_month_outlined,
                      color: ctrl.activeFilter.value == ReportFilter.custom
                          ? AppTheme.accent
                          : Colors.white70,
                    ),
                    onPressed: () => ctrl.pickCustomRange(context),
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
            // const SliverToBoxAdapter(child: SizedBox(height: 12)),
            // ── Report Type Toggle ──────────────────────────
            SliverToBoxAdapter(
              child: GetX<ReportController>(
                builder: (ctrl) => _buildReportTypeToggle(ctrl),
              ),
            ),

            // ── Filter chips ─────────────────────────────────
            SliverToBoxAdapter(
              child: GetX<ReportController>(
                builder: (ctrl) => _buildFilterChips(context, ctrl),
              ),
            ),

            // ── KPI banner ───────────────────────────────────
            SliverToBoxAdapter(
              child: GetX<ReportController>(
                builder: (ctrl) => _buildSummaryBanner(ctrl),
              ),
            ),

            // ── Additional Stats ─────────────────────────────
            SliverToBoxAdapter(
              child: GetX<ReportController>(
                builder: (ctrl) => _buildAdditionalStats(ctrl),
              ),
            ),

            // ── Tab switcher ─────────────────────────────────
            SliverToBoxAdapter(
              child: GetX<ReportController>(
                builder: (ctrl) => _buildTabSwitcher(ctrl),
              ),
            ),

            // ── Records list ─────────────────────────────────
            SliverToBoxAdapter(
              child: GetX<ReportController>(
                builder: (ctrl) {
                  final isSales = ctrl.activeTab.value == 0;
                  final isLoading = isSales
                      ? ctrl.isLoadingSales.value
                      : ctrl.isLoadingPurchases.value;

                  if (isLoading) return const _SkeletonList();

                  final isEmpty = isSales
                      ? ctrl.sales.isEmpty
                      : ctrl.purchases.isEmpty;

                  if (isEmpty) {
                    return _EmptyState(
                      isSales: isSales,
                      filter: ctrl.activeFilter.value.label,
                      reportType: ctrl.activeReportType.value.label,
                    );
                  }

                  return isSales
                      ? _SalesList(records: ctrl.sales.toList())
                      : _PurchasesList(records: ctrl.purchases.toList());
                },
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  // ── Report Type Toggle ─────────────────────────────────────

  Widget _buildReportTypeToggle(ReportController ctrl) {
    return Container(
      color: const Color(0xFF0A1628),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            _buildTypeOption(
              label: 'NPL Report',
              icon: Icons.assignment_outlined,
              isActive: ctrl.activeReportType.value == ReportType.full,
              onTap: () => ctrl.activeReportType.value = ReportType.full,
            ),
            _buildTypeOption(
              label: 'Simple Report',
              icon: Icons.receipt_outlined,
              isActive: ctrl.activeReportType.value == ReportType.simple,
              onTap: () => ctrl.activeReportType.value = ReportType.simple,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeOption({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? AppTheme.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isActive ? Colors.white : Colors.white54,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isActive ? Colors.white : Colors.white54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Filter chips builder ──────────────────────────────────
  Widget _buildFilterChips(BuildContext context, ReportController ctrl) {
    return Container(
      color: const Color(0xFF0A1628),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF0F4F8),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ReportFilter.values.map((f) {
              final isActive = ctrl.activeFilter.value == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    if (f == ReportFilter.custom) {
                      ctrl.pickCustomRange(context);
                    } else {
                      ctrl.activeFilter.value = f;
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: isActive ? const Color(0xFF0A1628) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0A1628).withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : [],
                    ),
                    child: Text(
                      f.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isActive ? Colors.white : AppTheme.textLight,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  // ── KPI banner builder ────────────────────────────────────
  Widget _buildSummaryBanner(ReportController ctrl) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final isLoading =
        ctrl.isLoadingSales.value || ctrl.isLoadingPurchases.value;

    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: isLoading
          ? const _SkeletonBanner()
          : Row(
              children: [
                _KpiTile(
                  label: 'Total Sales',
                  value: '₨ ${fmt.format(ctrl.totalSales)}',
                  icon: Icons.trending_up_rounded,
                  color: AppTheme.success,
                  bg: const Color(0xFFECFDF5),
                ),
                const SizedBox(width: 10),
                _KpiTile(
                  label: 'Purchases',
                  value: '₨ ${fmt.format(ctrl.totalPurchases)}',
                  icon: Icons.trending_down_rounded,
                  color: AppTheme.danger,
                  bg: const Color(0xFFFEF2F2),
                ),
                const SizedBox(width: 10),
                _KpiTile(
                  label: 'Net Profit',
                  value: '₨ ${fmt.format(ctrl.netProfit)}',
                  icon: Icons.account_balance_wallet_outlined,
                  color: ctrl.netProfit >= 0
                      ? const Color(0xFF2563EB)
                      : AppTheme.danger,
                  bg: ctrl.netProfit >= 0
                      ? const Color(0xFFEFF6FF)
                      : const Color(0xFFFEF2F2),
                ),
              ],
            ),
    );
  }

  // ── Additional Stats ──────────────────────────────────────
  Widget _buildAdditionalStats(ReportController ctrl) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final isLoading =
        ctrl.isLoadingSales.value || ctrl.isLoadingPurchases.value;

    if (isLoading) return const SizedBox.shrink();

    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          _MiniStat(
            label: 'Total Sales',
            value: '${ctrl.totalSaleCount}',
            icon: Icons.receipt_long_outlined,
            color: AppTheme.success,
          ),
          const SizedBox(width: 8),
          _MiniStat(
            label: 'Total Purchases',
            value: '${ctrl.totalPurchaseCount}',
            icon: Icons.shopping_bag_outlined,
            color: AppTheme.danger,
          ),
          const SizedBox(width: 8),
          _MiniStat(
            label: 'Avg Sale',
            value: '₨ ${fmt.format(ctrl.averageSaleValue)}',
            icon: Icons.trending_up_rounded,
            color: const Color(0xFF2563EB),
          ),
        ],
      ),
    );
  }

  // ── Tab switcher builder ──────────────────────────────────
  Widget _buildTabSwitcher(ReportController ctrl) {
    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            _TabBtn(
              label: 'Sales',
              icon: Icons.arrow_upward_rounded,
              color: AppTheme.success,
              isActive: ctrl.activeTab.value == 0,
              count: ctrl.sales.length,
              onTap: () => ctrl.activeTab.value = 0,
            ),
            _TabBtn(
              label: 'Purchases',
              icon: Icons.arrow_downward_rounded,
              color: AppTheme.danger,
              isActive: ctrl.activeTab.value == 1,
              count: ctrl.purchases.length,
              onTap: () => ctrl.activeTab.value = 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// HEADER
// ════════════════════════════════════════════════════════════

class _ReportHeader extends StatelessWidget {
  const _ReportHeader();

  @override
  Widget build(BuildContext context) {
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.accent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: AppTheme.accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              GetX<ReportController>(
                builder: (ctrl) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reports',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      ctrl.activeReportType.value.label,
                      style: TextStyle(
                        color: AppTheme.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Sales & purchase overview',
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// KPI TILE
// ════════════════════════════════════════════════════════════

class _KpiTile extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color, bg;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 15),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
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
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Mini Stat ──────────────────────────────────────────────────

class _MiniStat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, color: color, size: 14),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 8,
                      color: AppTheme.textLight,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// TAB BUTTON
// ════════════════════════════════════════════════════════════

class _TabBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isActive;
  final int count;
  final VoidCallback onTap;

  const _TabBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.isActive,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF0A1628) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isActive ? Colors.white : AppTheme.textLight,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isActive ? Colors.white : AppTheme.textLight,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// SALES LIST
// ════════════════════════════════════════════════════════════

class _SalesList extends StatelessWidget {
  final List<SaleRecord> records;
  const _SalesList({required this.records});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _SecTitle('Sale Transactions'),
              const Spacer(),
              Text(
                '${records.length} record${records.length != 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textLight,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...records.map((r) => _SaleCard(record: r, fmt: fmt)),
        ],
      ),
    );
  }
}

class _SaleCard extends StatelessWidget {
  final SaleRecord record;
  final NumberFormat fmt;
  const _SaleCard({required this.record, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final hasSize =
        record.diameterValue != null ||
        record.thicknessValue != null ||
        record.lengthValue != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: record.isSimple
                      ? const Color(0xFFF0F0FF)
                      : const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  record.isSimple
                      ? Icons.receipt_outlined
                      : Icons.arrow_upward_rounded,
                  color: record.isSimple ? AppTheme.purple : AppTheme.success,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.itemName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (record.isSimple)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.purple.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'Simple',
                              style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.purple,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (record.customerName != null)
                          _MetaChip(Icons.person_outline, record.customerName!),
                        _MetaChip(
                          Icons.layers_outlined,
                          'Qty: ${record.quantity.toStringAsFixed(2)}',
                        ),
                        _MetaChip(
                          Icons.access_time_outlined,
                          DateFormat('d MMM, h:mm a').format(record.date),
                        ),
                      ],
                    ),
                    // Show size details if available
                    if (!record.isSimple && hasSize) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (record.diameterValue != null)
                            _SizeChip(
                              label: 'Dia',
                              value: record.diameterValue!,
                              unit: record.diameterUnit ?? '',
                              color: const Color(0xFF8B5CF6),
                            ),
                          if (record.thicknessValue != null)
                            _SizeChip(
                              label: 'Thick',
                              value: record.thicknessValue!,
                              unit: record.thicknessUnit ?? '',
                              color: const Color(0xFF0EA5E9),
                            ),
                          if (record.lengthValue != null)
                            _SizeChip(
                              label: 'Len',
                              value: record.lengthValue!,
                              unit: record.lengthUnit ?? '',
                              color: const Color(0xFF10B981),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₨ ${fmt.format(record.total)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.success,
                    ),
                  ),
                  Text(
                    '₨ ${fmt.format(record.unitPrice)}/unit',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.textLight,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// PURCHASES LIST
// ════════════════════════════════════════════════════════════

class _PurchasesList extends StatelessWidget {
  final List<PurchaseRecord> records;
  const _PurchasesList({required this.records});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _SecTitle('Purchase Transactions'),
              const Spacer(),
              Text(
                '${records.length} record${records.length != 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textLight,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...records.map((r) => _PurchaseCard(record: r, fmt: fmt)),
        ],
      ),
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  final PurchaseRecord record;
  final NumberFormat fmt;
  const _PurchaseCard({required this.record, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final hasSize =
        record.diameterValue != null ||
        record.thicknessValue != null ||
        record.lengthValue != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: record.isSimple
                      ? const Color(0xFFF0F0FF)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  record.isSimple
                      ? Icons.receipt_long_outlined
                      : Icons.arrow_downward_rounded,
                  color: record.isSimple ? AppTheme.purple : AppTheme.danger,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.itemName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (record.isSimple)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.purple.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'Simple',
                              style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.purple,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (record.supplierName != null)
                          _MetaChip(
                            Icons.storefront_outlined,
                            record.supplierName!,
                          ),
                        _MetaChip(
                          Icons.layers_outlined,
                          'Qty: ${record.quantity.toStringAsFixed(2)}',
                        ),
                        _MetaChip(
                          Icons.access_time_outlined,
                          DateFormat('d MMM, h:mm a').format(record.date),
                        ),
                      ],
                    ),
                    // Show size details if available
                    if (!record.isSimple && hasSize) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (record.diameterValue != null)
                            _SizeChip(
                              label: 'Dia',
                              value: record.diameterValue!,
                              unit: record.diameterUnit ?? '',
                              color: const Color(0xFF8B5CF6),
                            ),
                          if (record.thicknessValue != null)
                            _SizeChip(
                              label: 'Thick',
                              value: record.thicknessValue!,
                              unit: record.thicknessUnit ?? '',
                              color: const Color(0xFF0EA5E9),
                            ),
                          if (record.lengthValue != null)
                            _SizeChip(
                              label: 'Len',
                              value: record.lengthValue!,
                              unit: record.lengthUnit ?? '',
                              color: const Color(0xFF10B981),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₨ ${fmt.format(record.total)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.danger,
                    ),
                  ),
                  Text(
                    '₨ ${fmt.format(record.unitCost)}/unit',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.textLight,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// META CHIP — small inline label with icon
// ════════════════════════════════════════════════════════════

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaChip(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: AppTheme.textLight),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.textLight,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ── Size Chip ──────────────────────────────────────────────────

class _SizeChip extends StatelessWidget {
  final String label;
  final double value;
  final String unit;
  final Color color;

  const _SizeChip({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        '$label: ${value.toStringAsFixed(2)}$unit',
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// EMPTY STATE
// ════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  final bool isSales;
  final String filter;
  final String reportType;

  const _EmptyState({
    required this.isSales,
    required this.filter,
    required this.reportType,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 40),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                isSales
                    ? Icons.receipt_long_outlined
                    : Icons.shopping_bag_outlined,
                size: 36,
                color: AppTheme.textLight,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No ${isSales ? 'Sales' : 'Purchases'}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'No ${isSales ? 'sale' : 'purchase'} records\nfound for $filter in $reportType',
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textLight,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// SKELETON LOADERS
// ════════════════════════════════════════════════════════════

class _SkeletonBanner extends StatelessWidget {
  const _SkeletonBanner();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(
        3,
        (i) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SkeletonBox(w: 30, h: 30, r: 8),
                  const SizedBox(height: 8),
                  _SkeletonBox(w: 50, h: 9, r: 3),
                  const SizedBox(height: 4),
                  _SkeletonBox(w: 70, h: 13, r: 3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SkeletonBox(w: 180, h: 18, r: 6),
          const SizedBox(height: 12),
          ...List.generate(
            5,
            (_) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _SkeletonBox(w: 40, h: 40, r: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SkeletonBox(w: 130, h: 14, r: 4),
                          const SizedBox(height: 6),
                          _SkeletonBox(w: 90, h: 11, r: 4),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _SkeletonBox(w: 70, h: 15, r: 4),
                        const SizedBox(height: 4),
                        _SkeletonBox(w: 50, h: 10, r: 4),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pulsing shimmer box ───────────────────────────────────────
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

// import 'dart:async';

// import 'package:flutter/material.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:get/get.dart';
// import 'package:intl/intl.dart';

// import '../main.dart'; // AppTheme

// // ════════════════════════════════════════════════════════════
// // STOCK TYPE ENUM
// // ════════════════════════════════════════════════════════════
// enum StockType { simple, detailed }

// // ════════════════════════════════════════════════════════════
// // MODEL
// // ════════════════════════════════════════════════════════════
// class StockItem {
//   final String docId, productName;
//   final int quantity;
//   final double purchasePrice, salePrice;
//   final double? diameterValue, thicknessValue, lengthValue;
//   final String? diameterUnit, thicknessUnit, lengthUnit;
//   final DateTime? updatedAt;
//   final StockType stockType;

//   const StockItem({
//     required this.docId,
//     required this.productName,
//     required this.quantity,
//     required this.purchasePrice,
//     required this.salePrice,
//     required this.stockType,
//     this.diameterValue,
//     this.diameterUnit,
//     this.thicknessValue,
//     this.thicknessUnit,
//     this.lengthValue,
//     this.lengthUnit,
//     this.updatedAt,
//   });

//   factory StockItem.fromDoc(DocumentSnapshot doc, StockType type) {
//     final d = doc.data()! as Map<String, dynamic>;
//     return StockItem(
//       docId: doc.id,
//       productName: d['productName'] as String? ?? '',
//       quantity: ((d['quantity'] as num?)?.toInt() ?? 0),
//       purchasePrice: ((d['lastPurchasePrice'] as num?)?.toDouble() ?? 0.0),
//       salePrice: ((d['salePrice'] as num?)?.toDouble() ?? 0.0),
//       stockType: type,
//       diameterValue: (d['diameterValue'] as num?)?.toDouble(),
//       diameterUnit: d['diameterUnit'] as String?,
//       thicknessValue: (d['thicknessValue'] as num?)?.toDouble(),
//       thicknessUnit: d['thicknessUnit'] as String?,
//       lengthValue: (d['lengthValue'] as num?)?.toDouble(),
//       lengthUnit: d['lengthUnit'] as String?,
//       updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
//     );
//   }

//   bool get isLowStock => quantity < 50;
//   double get stockValue => quantity * purchasePrice;
//   bool get hasSizes =>
//       (diameterValue != null && diameterValue! > 0) ||
//       (thicknessValue != null && thicknessValue! > 0) ||
//       (lengthValue != null && lengthValue! > 0);

//   static String fmtNum(double v) =>
//       v == v.truncateToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
// }

// // ════════════════════════════════════════════════════════════
// // GETX CONTROLLER
// // ════════════════════════════════════════════════════════════
// class StockController extends GetxController {
//   static StockController get to => Get.find();

//   final _db = FirebaseFirestore.instance;
//   String get _uid => FirebaseAuth.instance.currentUser!.uid;

//   // ── Observables ──────────────────────────────────────────
//   final simpleItems = <StockItem>[].obs;
//   final detailedItems = <StockItem>[].obs;
//   final activeType = StockType.simple.obs; // which tab is shown

//   final isLoadingSimple = true.obs;
//   final isLoadingDetailed = true.obs;
//   final hasError = false.obs;
//   final errorMsg = ''.obs;

//   final searchQuery = ''.obs;
//   final filterStatus = 'All'.obs;

//   // ── Computed ─────────────────────────────────────────────
//   List<StockItem> get activeItems =>
//       activeType.value == StockType.simple ? simpleItems : detailedItems;

//   bool get isLoading => activeType.value == StockType.simple
//       ? isLoadingSimple.value
//       : isLoadingDetailed.value;

//   List<StockItem> get filteredItems {
//     final q = searchQuery.value.toLowerCase();
//     final f = filterStatus.value;
//     return activeItems.where((i) {
//       final ms = q.isEmpty || i.productName.toLowerCase().contains(q);
//       final mf =
//           f == 'All' ||
//           (f == 'Low Stock' && i.isLowStock) ||
//           (f == 'In Stock' && !i.isLowStock);
//       return ms && mf;
//     }).toList();
//   }

//   double get totalValue => activeItems.fold(0, (s, i) => s + i.stockValue);
//   int get lowStockCount => activeItems.where((i) => i.isLowStock).length;

//   // ── Firestore subscriptions ───────────────────────────────
//   @override
//   void onInit() {
//     super.onInit();
//     _subscribeSimple();
//     _subscribeDetailed();
//   }

//   void _subscribeSimple() {
//     _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('simplePurchases')
//         .orderBy('productName')
//         .snapshots()
//         .map(
//           (s) => s.docs
//               .map((d) => StockItem.fromDoc(d, StockType.simple))
//               .toList(),
//         )
//         .listen(
//           (items) {
//             simpleItems.value = items;
//             isLoadingSimple.value = false;
//             hasError.value = false;
//           },
//           onError: (e) {
//             errorMsg.value = e.toString();
//             hasError.value = true;
//             isLoadingSimple.value = false;
//           },
//         );
//   }

//   void _subscribeDetailed() {
//     _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('stock')
//         .orderBy('productName')
//         .snapshots()
//         .map(
//           (s) => s.docs
//               .map((d) => StockItem.fromDoc(d, StockType.detailed))
//               .toList(),
//         )
//         .listen(
//           (items) {
//             detailedItems.value = items;
//             isLoadingDetailed.value = false;
//             hasError.value = false;
//           },
//           onError: (e) {
//             errorMsg.value = e.toString();
//             hasError.value = true;
//             isLoadingDetailed.value = false;
//           },
//         );
//   }

//   void switchType(StockType type) {
//     if (activeType.value == type) return;
//     searchQuery.value = '';
//     filterStatus.value = 'All';
//     activeType.value = type;
//   }

//   Future<void> refresh() async {
//     if (activeType.value == StockType.simple) {
//       isLoadingSimple.value = true;
//     } else {
//       isLoadingDetailed.value = true;
//     }
//     await Future.delayed(const Duration(milliseconds: 400));
//     if (activeType.value == StockType.simple) {
//       isLoadingSimple.value = false;
//     } else {
//       isLoadingDetailed.value = false;
//     }
//   }

//   // ── Update stock in Firestore ─────────────────────────────
//   Future<void> updateStock({
//     required String docId,
//     required StockType type,
//     required String updateType,
//     required int qty,
//     double? newSalePrice,
//     double? newPurchasePrice,
//     double? newDiameterValue,
//     String? newDiameterUnit,
//     double? newThicknessValue,
//     String? newThicknessUnit,
//     double? newLengthValue,
//     String? newLengthUnit,
//   }) async {
//     final collection = type == StockType.simple ? 'simplePurchases' : 'stock';
//     final ref = _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection(collection)
//         .doc(docId);
//     final now = Timestamp.now();

//     await _db.runTransaction((txn) async {
//       final snap = await txn.get(ref);
//       if (!snap.exists) return;

//       final cur = (snap.data()!['quantity'] as num?)?.toInt() ?? 0;
//       final nq = updateType == 'Increase'
//           ? cur + qty
//           : (cur - qty).clamp(0, 999999);

//       final u = <String, dynamic>{'quantity': nq, 'updatedAt': now};
//       if (newSalePrice != null && newSalePrice > 0)
//         u['salePrice'] = newSalePrice;
//       if (newPurchasePrice != null && newPurchasePrice > 0)
//         u['lastPurchasePrice'] = newPurchasePrice;
//       if (type == StockType.detailed) {
//         if (newDiameterValue != null) {
//           u['diameterValue'] = newDiameterValue;
//           u['diameterUnit'] = newDiameterUnit;
//         }
//         if (newThicknessValue != null) {
//           u['thicknessValue'] = newThicknessValue;
//           u['thicknessUnit'] = newThicknessUnit;
//         }
//         if (newLengthValue != null) {
//           u['lengthValue'] = newLengthValue;
//           u['lengthUnit'] = newLengthUnit;
//         }
//       }
//       txn.update(ref, u);
//     });
//   }
// }

// // ════════════════════════════════════════════════════════════
// // SCREEN
// // ════════════════════════════════════════════════════════════
// class CurrentStockScreen extends StatelessWidget {
//   const CurrentStockScreen({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     final c = Get.put(StockController());

//     return Scaffold(
//       backgroundColor: AppTheme.surface,
//       appBar: AppBar(
//         backgroundColor: AppTheme.primary,
//         elevation: 0,
//         title: const Text(
//           'Current Stock',
//           style: TextStyle(fontWeight: FontWeight.w800),
//         ),
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
//           onPressed: () => Get.back(),
//         ),
//         actions: [
//           Obx(
//             () => c.isLoading
//                 ? const Padding(
//                     padding: EdgeInsets.all(14),
//                     child: SizedBox(
//                       width: 20,
//                       height: 20,
//                       child: CircularProgressIndicator(
//                         color: Colors.white,
//                         strokeWidth: 2,
//                       ),
//                     ),
//                   )
//                 : IconButton(
//                     icon: const Icon(
//                       Icons.refresh_rounded,
//                       color: Colors.white,
//                     ),
//                     onPressed: c.refresh,
//                   ),
//           ),
//         ],
//       ),
//       // ── Top-level Obx: ONLY decides between error / skeleton / content.
//       // It deliberately does NOT read searchQuery / filterStatus /
//       // filteredItems, so typing in the search box or switching filters
//       // no longer rebuilds the AppBar, banner, or the animated toggle.
//       body: Obx(() {
//         if (c.hasError.value) {
//           return Center(
//             child: Padding(
//               padding: const EdgeInsets.all(24),
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   Icon(Icons.error_outline, size: 48, color: AppTheme.danger),
//                   const SizedBox(height: 12),
//                   Text(
//                     c.errorMsg.value,
//                     textAlign: TextAlign.center,
//                     style: const TextStyle(
//                       fontSize: 13,
//                       color: AppTheme.textLight,
//                     ),
//                   ),
//                   const SizedBox(height: 16),
//                   ElevatedButton.icon(
//                     onPressed: c.refresh,
//                     icon: const Icon(Icons.refresh_rounded, size: 18),
//                     label: const Text('Retry'),
//                   ),
//                 ],
//               ),
//             ),
//           );
//         }

//         if (c.isLoading) return const _LoadingSkeleton();

//         return RefreshIndicator(
//           color: AppTheme.accent,
//           onRefresh: c.refresh,
//           child: CustomScrollView(
//             physics: const AlwaysScrollableScrollPhysics(),
//             slivers: [
//               // ── Summary banner — own Obx so it only rebuilds when
//               // the active item list / type actually changes.
//               SliverToBoxAdapter(
//                 child: Obx(
//                   () => _Banner(
//                     total: c.activeItems.length,
//                     low: c.lowStockCount,
//                     value: c.totalValue,
//                   ),
//                 ),
//               ),
//               // const SliverToBoxAdapter(child: SizedBox(height: 16)),
//               // ── Stock type toggle (already self-contained with Obx)
//               SliverToBoxAdapter(child: _StockTypeToggle(controller: c)),

//               // ── Search + filter bar (fixed listener leak)
//               SliverToBoxAdapter(child: _SearchFilterBar(controller: c)),

//               // ── List / empty state — own Obx, scoped to search +
//               // filter + item changes only.
//               Obx(() {
//                 final items = c.filteredItems;
//                 if (items.isEmpty) {
//                   return SliverFillRemaining(
//                     child: _Empty(q: c.searchQuery.value),
//                   );
//                 }
//                 return SliverPadding(
//                   padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
//                   sliver: SliverList(
//                     delegate: SliverChildBuilderDelegate(
//                       (_, i) => _Card(
//                         item: items[i],
//                         onEdit: (item) => _showUpdateModal(context, item, c),
//                       ),
//                       childCount: items.length,
//                     ),
//                   ),
//                 );
//               }),
//             ],
//           ),
//         );
//       }),
//     );
//   }

//   // ── Update modal ──────────────────────────────────────────
//   void _showUpdateModal(
//     BuildContext context,
//     StockItem item,
//     StockController c,
//   ) {
//     final qC = TextEditingController();
//     final spC = TextEditingController(
//       text: item.salePrice > 0 ? item.salePrice.toStringAsFixed(0) : '',
//     );
//     final ppC = TextEditingController(
//       text: item.purchasePrice > 0 ? item.purchasePrice.toStringAsFixed(0) : '',
//     );

//     // Detailed-only fields
//     final dVC = TextEditingController(
//       text: item.diameterValue != null && item.diameterValue! > 0
//           ? StockItem.fmtNum(item.diameterValue!)
//           : '0',
//     );
//     final tVC = TextEditingController(
//       text: item.thicknessValue != null && item.thicknessValue! > 0
//           ? StockItem.fmtNum(item.thicknessValue!)
//           : '0',
//     );
//     final lVC = TextEditingController(
//       text: item.lengthValue != null && item.lengthValue! > 0
//           ? StockItem.fmtNum(item.lengthValue!)
//           : '0',
//     );

//     final type = 'Increase'.obs;
//     final dUnit = (item.diameterUnit ?? 'mm').obs;
//     final tUnit = (item.thicknessUnit ?? 'suter').obs;
//     final lUnit = (item.lengthUnit ?? 'inch').obs;
//     final saving = false.obs;

//     final isDetailed = item.stockType == StockType.detailed;

//     Get.bottomSheet(
//       isScrollControlled: true,
//       Padding(
//         padding: EdgeInsets.only(
//           bottom: MediaQuery.of(context).viewInsets.bottom,
//         ),
//         child: Container(
//           decoration: const BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
//           ),
//           child: SingleChildScrollView(
//             padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 // Drag handle
//                 Container(
//                   width: 40,
//                   height: 4,
//                   margin: const EdgeInsets.only(bottom: 20),
//                   decoration: BoxDecoration(
//                     color: Colors.grey.shade300,
//                     borderRadius: BorderRadius.circular(2),
//                   ),
//                 ),

//                 // Header row
//                 Row(
//                   children: [
//                     Container(
//                       padding: const EdgeInsets.all(10),
//                       decoration: BoxDecoration(
//                         color: AppTheme.accent.withOpacity(0.1),
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       child: const Icon(
//                         Icons.edit_outlined,
//                         color: AppTheme.accent,
//                         size: 20,
//                       ),
//                     ),
//                     const SizedBox(width: 12),
//                     Expanded(
//                       child: Column(
//                         crossAxisAlignment: CrossAxisAlignment.start,
//                         children: [
//                           const Text(
//                             'Update Stock',
//                             style: TextStyle(
//                               fontSize: 18,
//                               fontWeight: FontWeight.w800,
//                               color: AppTheme.textDark,
//                             ),
//                           ),
//                           Text(
//                             item.productName,
//                             overflow: TextOverflow.ellipsis,
//                             style: const TextStyle(
//                               fontSize: 13,
//                               color: AppTheme.textLight,
//                               fontWeight: FontWeight.w500,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                     _QtyBadge(qty: item.quantity, isLow: item.isLowStock),
//                   ],
//                 ),
//                 const SizedBox(height: 24),

//                 // Update type
//                 _ML('Update Type'),
//                 const SizedBox(height: 8),
//                 Obx(
//                   () => Row(
//                     children: [
//                       Expanded(
//                         child: _TC(
//                           label: '↑ Increase',
//                           active: type.value == 'Increase',
//                           ac: AppTheme.success,
//                           onTap: () => type.value = 'Increase',
//                         ),
//                       ),
//                       const SizedBox(width: 10),
//                       Expanded(
//                         child: _TC(
//                           label: '↓ Decrease',
//                           active: type.value == 'Decrease',
//                           ac: AppTheme.danger,
//                           onTap: () => type.value = 'Decrease',
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(height: 16),

//                 _ML('Quantity'),
//                 const SizedBox(height: 8),
//                 _MF(
//                   c: qC,
//                   hint: 'Enter quantity',
//                   icon: Icons.format_list_numbered,
//                   kb: TextInputType.number,
//                 ),
//                 const SizedBox(height: 16),

//                 _ML('Purchase Price ₨ (optional)'),
//                 const SizedBox(height: 8),
//                 _MF(
//                   c: ppC,
//                   hint: 'Current ₨${item.purchasePrice.toStringAsFixed(0)}',
//                   icon: Icons.shopping_bag_outlined,
//                   kb: const TextInputType.numberWithOptions(decimal: true),
//                 ),
//                 const SizedBox(height: 16),

//                 _ML('Sale Price ₨ (optional)'),
//                 const SizedBox(height: 8),
//                 _MF(
//                   c: spC,
//                   hint: 'Current ₨${item.salePrice.toStringAsFixed(0)}',
//                   icon: Icons.sell_outlined,
//                   kb: const TextInputType.numberWithOptions(decimal: true),
//                 ),
//                 const SizedBox(height: 20),

//                 // Specifications — only for detailed stock
//                 if (isDetailed) ...[
//                   Container(
//                     padding: const EdgeInsets.all(14),
//                     decoration: BoxDecoration(
//                       color: const Color(0xFFF8FAFC),
//                       borderRadius: BorderRadius.circular(14),
//                       border: Border.all(color: Colors.grey.shade200),
//                     ),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Row(
//                           children: [
//                             const Icon(
//                               Icons.straighten,
//                               size: 14,
//                               color: AppTheme.textLight,
//                             ),
//                             const SizedBox(width: 6),
//                             const Text(
//                               'Specifications',
//                               style: TextStyle(
//                                 fontSize: 12,
//                                 fontWeight: FontWeight.w700,
//                                 color: AppTheme.textMid,
//                               ),
//                             ),
//                             const SizedBox(width: 6),
//                             Container(
//                               padding: const EdgeInsets.symmetric(
//                                 horizontal: 7,
//                                 vertical: 2,
//                               ),
//                               decoration: BoxDecoration(
//                                 color: AppTheme.accent.withOpacity(0.1),
//                                 borderRadius: BorderRadius.circular(6),
//                               ),
//                               child: const Text(
//                                 'Optional',
//                                 style: TextStyle(
//                                   fontSize: 9,
//                                   fontWeight: FontWeight.w700,
//                                   color: AppTheme.accent,
//                                 ),
//                               ),
//                             ),
//                           ],
//                         ),
//                         const SizedBox(height: 12),
//                         Obx(
//                           () => _ModalSizeRow(
//                             icon: Icons.circle_outlined,
//                             label: 'Diameter',
//                             color: const Color(0xFF8B5CF6),
//                             units: const ['mm', 'inch'],
//                             selectedUnit: dUnit.value,
//                             valueCtrl: dVC,
//                             onUnitChanged: (v) => dUnit.value = v ?? 'mm',
//                           ),
//                         ),
//                         const SizedBox(height: 10),
//                         Obx(
//                           () => _ModalSizeRow(
//                             icon: Icons.layers_outlined,
//                             label: 'Thickness',
//                             color: const Color(0xFF0EA5E9),
//                             units: const ['suter', 'mm'],
//                             selectedUnit: tUnit.value,
//                             valueCtrl: tVC,
//                             onUnitChanged: (v) => tUnit.value = v ?? 'suter',
//                           ),
//                         ),
//                         const SizedBox(height: 10),
//                         Obx(
//                           () => _ModalSizeRow(
//                             icon: Icons.height_rounded,
//                             label: 'Length',
//                             color: const Color(0xFF10B981),
//                             units: const ['inch', 'foot'],
//                             selectedUnit: lUnit.value,
//                             valueCtrl: lVC,
//                             onUnitChanged: (v) => lUnit.value = v ?? 'inch',
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                   const SizedBox(height: 28),
//                 ] else
//                   const SizedBox(height: 8),

//                 // Save button
//                 Obx(
//                   () => SizedBox(
//                     width: double.infinity,
//                     height: 54,
//                     child: ElevatedButton(
//                       onPressed: saving.value
//                           ? null
//                           : () async {
//                               final qty = int.tryParse(qC.text.trim());
//                               if (qty == null || qty <= 0) {
//                                 _snack(
//                                   'Enter a valid quantity',
//                                   AppTheme.danger,
//                                 );
//                                 return;
//                               }
//                               saving.value = true;
//                               try {
//                                 await c.updateStock(
//                                   docId: item.docId,
//                                   type: item.stockType,
//                                   updateType: type.value,
//                                   qty: qty,
//                                   newSalePrice: double.tryParse(
//                                     spC.text.trim(),
//                                   ),
//                                   newPurchasePrice: double.tryParse(
//                                     ppC.text.trim(),
//                                   ),
//                                   newDiameterValue: isDetailed
//                                       ? (double.tryParse(dVC.text.trim()) ??
//                                             0.0)
//                                       : null,
//                                   newDiameterUnit: isDetailed
//                                       ? dUnit.value
//                                       : null,
//                                   newThicknessValue: isDetailed
//                                       ? (double.tryParse(tVC.text.trim()) ??
//                                             0.0)
//                                       : null,
//                                   newThicknessUnit: isDetailed
//                                       ? tUnit.value
//                                       : null,
//                                   newLengthValue: isDetailed
//                                       ? (double.tryParse(lVC.text.trim()) ??
//                                             0.0)
//                                       : null,
//                                   newLengthUnit: isDetailed
//                                       ? lUnit.value
//                                       : null,
//                                 );
//                                 Get.back();
//                                 _snack(
//                                   'Stock updated!',
//                                   AppTheme.success,
//                                   icon: Icons.check_circle_outline,
//                                 );
//                               } catch (e) {
//                                 saving.value = false;
//                                 _snack('Failed: $e', AppTheme.danger);
//                               }
//                             },
//                       style: ElevatedButton.styleFrom(
//                         backgroundColor: AppTheme.accent,
//                         disabledBackgroundColor: AppTheme.accent.withOpacity(
//                           0.4,
//                         ),
//                         shape: RoundedRectangleBorder(
//                           borderRadius: BorderRadius.circular(16),
//                         ),
//                       ),
//                       child: saving.value
//                           ? const SizedBox(
//                               width: 22,
//                               height: 22,
//                               child: CircularProgressIndicator(
//                                 color: Colors.white,
//                                 strokeWidth: 2.5,
//                               ),
//                             )
//                           : const Row(
//                               mainAxisAlignment: MainAxisAlignment.center,
//                               children: [
//                                 Icon(Icons.save_alt_rounded, size: 20),
//                                 SizedBox(width: 8),
//                                 Text(
//                                   'Update Stock',
//                                   style: TextStyle(
//                                     fontSize: 16,
//                                     fontWeight: FontWeight.w700,
//                                   ),
//                                 ),
//                               ],
//                             ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     ).whenComplete(() {
//       qC.dispose();
//       spC.dispose();
//       ppC.dispose();
//       dVC.dispose();
//       tVC.dispose();
//       lVC.dispose();
//     });
//   }

//   void _snack(String msg, Color bg, {IconData? icon}) {
//     Get.snackbar(
//       '',
//       msg,
//       titleText: const SizedBox.shrink(),
//       messageText: Row(
//         children: [
//           if (icon != null) ...[
//             Icon(icon, color: Colors.white, size: 18),
//             const SizedBox(width: 8),
//           ],
//           Expanded(
//             child: Text(
//               msg,
//               style: const TextStyle(
//                 color: Colors.white,
//                 fontWeight: FontWeight.w600,
//               ),
//             ),
//           ),
//         ],
//       ),
//       backgroundColor: bg,
//       snackPosition: SnackPosition.BOTTOM,
//       margin: const EdgeInsets.all(16),
//       borderRadius: 12,
//       duration: const Duration(seconds: 2),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // STOCK TYPE TOGGLE  — animated pill switcher
// // ════════════════════════════════════════════════════════════
// // class _StockTypeToggle extends StatelessWidget {
// //   final StockController controller;
// //   const _StockTypeToggle({required this.controller});

// //   @override
// //   Widget build(BuildContext context) {
// //     return Container(
// //       color: AppTheme.primary,
// //       padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
// //       child: Obx(() {
// //         final isSimple = controller.activeType.value == StockType.simple;
// //         return Container(
// //           height: 46,
// //           decoration: BoxDecoration(
// //             color: Colors.white.withOpacity(0.12),
// //             borderRadius: BorderRadius.circular(14),
// //           ),
// //           padding: const EdgeInsets.all(4),
// //           child: Stack(
// //             children: [
// //               // Animated sliding pill
// //               AnimatedAlign(
// //                 duration: const Duration(milliseconds: 220),
// //                 curve: Curves.easeInOut,
// //                 alignment: isSimple
// //                     ? Alignment.centerLeft
// //                     : Alignment.centerRight,
// //                 child: FractionallySizedBox(
// //                   widthFactor: 0.5,
// //                   child: Container(
// //                     decoration: BoxDecoration(
// //                       color: Colors.white,
// //                       borderRadius: BorderRadius.circular(11),
// //                       boxShadow: [
// //                         BoxShadow(
// //                           color: Colors.black.withOpacity(0.10),
// //                           blurRadius: 8,
// //                           offset: const Offset(0, 2),
// //                         ),
// //                       ],
// //                     ),
// //                   ),
// //                 ),
// //               ),
// //               // Labels
// //               SizedBox(height: 150),
// //               Row(
// //                 children: [
// //                   Expanded(
// //                     child: GestureDetector(
// //                       behavior: HitTestBehavior.opaque,
// //                       onTap: () => controller.switchType(StockType.simple),
// //                       child: Row(
// //                         mainAxisAlignment: MainAxisAlignment.center,
// //                         children: [
// //                           Icon(
// //                             Icons.receipt_long_outlined,
// //                             size: 15,
// //                             color: isSimple
// //                                 ? AppTheme.primary
// //                                 : Colors.white.withOpacity(0.75),
// //                           ),
// //                           const SizedBox(width: 6),
// //                           AnimatedDefaultTextStyle(
// //                             duration: const Duration(milliseconds: 180),
// //                             style: TextStyle(
// //                               fontSize: 13,
// //                               fontWeight: FontWeight.w800,
// //                               color: isSimple
// //                                   ? AppTheme.primary
// //                                   : Colors.white.withOpacity(0.75),
// //                             ),
// //                             child: const Text('Simple Stock'),
// //                           ),
// //                         ],
// //                       ),
// //                     ),
// //                   ),
// //                   Expanded(
// //                     child: GestureDetector(
// //                       behavior: HitTestBehavior.opaque,
// //                       onTap: () => controller.switchType(StockType.detailed),
// //                       child: Row(
// //                         mainAxisAlignment: MainAxisAlignment.center,
// //                         children: [
// //                           Icon(
// //                             Icons.inventory_2_outlined,
// //                             size: 15,
// //                             color: !isSimple
// //                                 ? AppTheme.primary
// //                                 : Colors.white.withOpacity(0.75),
// //                           ),
// //                           const SizedBox(width: 6),
// //                           AnimatedDefaultTextStyle(
// //                             duration: const Duration(milliseconds: 180),
// //                             style: TextStyle(
// //                               fontSize: 13,
// //                               fontWeight: FontWeight.w800,
// //                               color: !isSimple
// //                                   ? AppTheme.primary
// //                                   : Colors.white.withOpacity(0.75),
// //                             ),
// //                             child: const Text('NPL Stock'),
// //                           ),
// //                         ],
// //                       ),
// //                     ),
// //                   ),
// //                 ],
// //               ),
// //             ],
// //           ),
// //         );
// //       }),
// //     );
// //   }
// // }
// class _StockTypeToggle extends StatelessWidget {
//   final StockController controller;

//   const _StockTypeToggle({required this.controller});

//   @override
//   Widget build(BuildContext context) {
//     final width = MediaQuery.of(context).size.width;

//     return Container(
//       color: AppTheme.primary,
//       padding: EdgeInsets.fromLTRB(width * 0.04, 0, width * 0.04, 16),
//       child: Obx(() {
//         final isSimple = controller.activeType.value == StockType.simple;

//         return Container(
//           height: width < 360 ? 48 : 52,
//           decoration: BoxDecoration(
//             color: Colors.white.withOpacity(0.12),
//             borderRadius: BorderRadius.circular(16),
//           ),
//           padding: const EdgeInsets.all(4),
//           child: LayoutBuilder(
//             builder: (context, constraints) {
//               return Stack(
//                 children: [
//                   AnimatedPositioned(
//                     duration: const Duration(milliseconds: 250),
//                     curve: Curves.easeOutCubic,
//                     left: isSimple ? 0 : constraints.maxWidth / 2,
//                     top: 0,
//                     bottom: 0,
//                     width: constraints.maxWidth / 2,
//                     child: Container(
//                       margin: const EdgeInsets.all(1),
//                       decoration: BoxDecoration(
//                         color: Colors.white,
//                         borderRadius: BorderRadius.circular(13),
//                         boxShadow: [
//                           BoxShadow(
//                             color: Colors.black.withOpacity(0.08),
//                             blurRadius: 10,
//                             offset: const Offset(0, 3),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),

//                   Row(
//                     children: [
//                       Expanded(
//                         child: _ToggleItem(
//                           title: 'Simple Stock',
//                           icon: Icons.receipt_long_outlined,
//                           selected: isSimple,
//                           onTap: () => controller.switchType(StockType.simple),
//                         ),
//                       ),
//                       Expanded(
//                         child: _ToggleItem(
//                           title: 'NPL Stock',
//                           icon: Icons.inventory_2_outlined,
//                           selected: !isSimple,
//                           onTap: () =>
//                               controller.switchType(StockType.detailed),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ],
//               );
//             },
//           ),
//         );
//       }),
//     );
//   }
// }

// class _ToggleItem extends StatelessWidget {
//   final String title;
//   final IconData icon;
//   final bool selected;
//   final VoidCallback onTap;

//   const _ToggleItem({
//     required this.title,
//     required this.icon,
//     required this.selected,
//     required this.onTap,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: Colors.transparent,
//       child: InkWell(
//         borderRadius: BorderRadius.circular(14),
//         onTap: onTap,
//         child: Center(
//           child: AnimatedDefaultTextStyle(
//             duration: const Duration(milliseconds: 200),
//             style: TextStyle(
//               fontSize: 13,
//               fontWeight: FontWeight.w700,
//               color: selected
//                   ? AppTheme.primary
//                   : Colors.white.withOpacity(0.80),
//             ),
//             child: Row(
//               mainAxisAlignment: MainAxisAlignment.center,
//               children: [
//                 Icon(
//                   icon,
//                   size: 18,
//                   color: selected
//                       ? AppTheme.primary
//                       : Colors.white.withOpacity(0.80),
//                 ),
//                 const SizedBox(width: 8),
//                 Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // FILTER BAR
// // ════════════════════════════════════════════════════════════
// class _SearchFilterBar extends StatefulWidget {
//   final StockController controller;
//   const _SearchFilterBar({required this.controller});
//   @override
//   State<_SearchFilterBar> createState() => _SearchFilterBarState();
// }

// class _SearchFilterBarState extends State<_SearchFilterBar> {
//   final _searchCtrl = TextEditingController();
//   StreamSubscription<String>? _searchSub;

//   @override
//   void initState() {
//     super.initState();
//     // FIX: subscribe ONCE here (not inside build), and clear the text
//     // field whenever the controller's searchQuery is reset externally
//     // (e.g. when switching stock type via switchType()).
//     _searchSub = widget.controller.searchQuery.listen((v) {
//       if (v.isEmpty && _searchCtrl.text.isNotEmpty) {
//         _searchCtrl.clear();
//       }
//     });
//   }

//   @override
//   void dispose() {
//     _searchSub?.cancel();
//     _searchCtrl.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final c = widget.controller;

//     return Container(
//       color: Colors.white,
//       padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
//       child: Column(
//         children: [
//           TextField(
//             controller: _searchCtrl,
//             onChanged: (v) => c.searchQuery.value = v,
//             decoration: InputDecoration(
//               hintText: 'Search products...',
//               hintStyle: const TextStyle(
//                 fontSize: 14,
//                 color: AppTheme.textLight,
//               ),
//               prefixIcon: const Icon(
//                 Icons.search_rounded,
//                 color: AppTheme.textLight,
//                 size: 20,
//               ),
//               suffixIcon: Obx(
//                 () => c.searchQuery.value.isNotEmpty
//                     ? IconButton(
//                         icon: const Icon(
//                           Icons.close_rounded,
//                           size: 18,
//                           color: AppTheme.textLight,
//                         ),
//                         onPressed: () {
//                           _searchCtrl.clear();
//                           c.searchQuery.value = '';
//                         },
//                       )
//                     : const SizedBox.shrink(),
//               ),
//               filled: true,
//               fillColor: AppTheme.surface,
//               contentPadding: const EdgeInsets.symmetric(vertical: 12),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide.none,
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide.none,
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(
//                   color: AppTheme.accent,
//                   width: 1.5,
//                 ),
//               ),
//             ),
//           ),
//           const SizedBox(height: 10),
//           Obx(
//             () => Row(
//               children: ['All', 'In Stock', 'Low Stock']
//                   .map(
//                     (s) => Padding(
//                       padding: const EdgeInsets.only(right: 8),
//                       child: GestureDetector(
//                         onTap: () => c.filterStatus.value = s,
//                         child: AnimatedContainer(
//                           duration: const Duration(milliseconds: 180),
//                           padding: const EdgeInsets.symmetric(
//                             horizontal: 14,
//                             vertical: 6,
//                           ),
//                           decoration: BoxDecoration(
//                             color: c.filterStatus.value == s
//                                 ? AppTheme.primary
//                                 : AppTheme.surface,
//                             borderRadius: BorderRadius.circular(20),
//                             border: Border.all(
//                               color: c.filterStatus.value == s
//                                   ? AppTheme.primary
//                                   : Colors.grey.shade200,
//                             ),
//                           ),
//                           child: Text(
//                             s,
//                             style: TextStyle(
//                               fontSize: 12,
//                               fontWeight: FontWeight.w700,
//                               color: c.filterStatus.value == s
//                                   ? Colors.white
//                                   : AppTheme.textMid,
//                             ),
//                           ),
//                         ),
//                       ),
//                     ),
//                   )
//                   .toList(),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // LOADING SKELETON
// // ════════════════════════════════════════════════════════════
// class _LoadingSkeleton extends StatefulWidget {
//   const _LoadingSkeleton();
//   @override
//   State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
// }

// class _LoadingSkeletonState extends State<_LoadingSkeleton>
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
//     _anim = Tween(
//       begin: 0.3,
//       end: 0.7,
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
//       builder: (_, __) => ListView.builder(
//         padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
//         itemCount: 5,
//         itemBuilder: (_, __) => Container(
//           margin: const EdgeInsets.only(bottom: 12),
//           padding: const EdgeInsets.all(16),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(18),
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.04),
//                 blurRadius: 12,
//                 offset: const Offset(0, 4),
//               ),
//             ],
//           ),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Row(
//                 children: [
//                   _Sk(42, 42, circle: true, opacity: _anim.value),
//                   const SizedBox(width: 12),
//                   Expanded(
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         _Sk(double.infinity, 14, opacity: _anim.value),
//                         const SizedBox(height: 6),
//                         _Sk(80, 10, opacity: _anim.value),
//                       ],
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 14),
//               Row(
//                 children: [
//                   Expanded(
//                     child: _Sk(double.infinity, 32, opacity: _anim.value),
//                   ),
//                   const SizedBox(width: 8),
//                   Expanded(
//                     child: _Sk(double.infinity, 32, opacity: _anim.value),
//                   ),
//                   const SizedBox(width: 8),
//                   Expanded(
//                     child: _Sk(double.infinity, 32, opacity: _anim.value),
//                   ),
//                 ],
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _Sk(
//     double w,
//     double h, {
//     bool circle = false,
//     required double opacity,
//   }) => Opacity(
//     opacity: opacity,
//     child: Container(
//       width: w,
//       height: h,
//       decoration: BoxDecoration(
//         color: Colors.grey.shade200,
//         borderRadius: circle ? null : BorderRadius.circular(8),
//         shape: circle ? BoxShape.circle : BoxShape.rectangle,
//       ),
//     ),
//   );
// }

// // ════════════════════════════════════════════════════════════
// // STOCK CARD
// // ════════════════════════════════════════════════════════════
// class _Card extends StatelessWidget {
//   final StockItem item;
//   final void Function(StockItem) onEdit;
//   const _Card({required this.item, required this.onEdit});

//   @override
//   Widget build(BuildContext context) {
//     final fmt = NumberFormat('#,##0', 'en_US');
//     final isSimple = item.stockType == StockType.simple;

//     return Container(
//       margin: const EdgeInsets.only(bottom: 12),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(18),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.045),
//             blurRadius: 14,
//             offset: const Offset(0, 4),
//           ),
//         ],
//       ),
//       child: Column(
//         children: [
//           // Row 1: name + badge + type chip + edit
//           Padding(
//             padding: const EdgeInsets.fromLTRB(14, 14, 6, 12),
//             child: Row(
//               crossAxisAlignment: CrossAxisAlignment.center,
//               children: [
//                 Container(
//                   width: 42,
//                   height: 42,
//                   decoration: BoxDecoration(
//                     color: item.isLowStock
//                         ? AppTheme.danger.withOpacity(0.09)
//                         : AppTheme.accent.withOpacity(0.09),
//                     shape: BoxShape.circle,
//                   ),
//                   child: Icon(
//                     isSimple
//                         ? Icons.receipt_long_outlined
//                         : Icons.inventory_2_outlined,
//                     size: 20,
//                     color: item.isLowStock ? AppTheme.danger : AppTheme.accent,
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(
//                         item.productName,
//                         maxLines: 1,
//                         overflow: TextOverflow.ellipsis,
//                         style: const TextStyle(
//                           fontSize: 14,
//                           fontWeight: FontWeight.w800,
//                           color: AppTheme.textDark,
//                         ),
//                       ),
//                       const SizedBox(height: 4),
//                       Row(
//                         children: [
//                           _Badge(isLow: item.isLowStock),
//                           const SizedBox(width: 6),
//                           _TypeChip(isSimple: isSimple),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//                 IconButton(
//                   icon: const Icon(
//                     Icons.edit_outlined,
//                     size: 18,
//                     color: AppTheme.accent,
//                   ),
//                   onPressed: () => onEdit(item),
//                   padding: const EdgeInsets.all(8),
//                   constraints: const BoxConstraints(),
//                   splashRadius: 20,
//                   tooltip: 'Update Stock',
//                 ),
//               ],
//             ),
//           ),

//           const Divider(height: 1, color: Color(0xFFF0F4F8)),

//           // Row 2: Qty | Buy | Sell
//           Padding(
//             padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
//             child: Row(
//               children: [
//                 _Stat(
//                   icon: Icons.format_list_numbered,
//                   iconColor: item.isLowStock
//                       ? AppTheme.danger
//                       : AppTheme.accent,
//                   label: 'Quantity',
//                   value: '${item.quantity}',
//                   valueColor: item.isLowStock
//                       ? AppTheme.danger
//                       : AppTheme.textDark,
//                 ),
//                 _VDiv(),
//                 _Stat(
//                   icon: Icons.shopping_bag_outlined,
//                   iconColor: const Color(0xFF8B5CF6),
//                   label: 'Buy ₨',
//                   value: fmt.format(item.purchasePrice),
//                   valueColor: AppTheme.textMid,
//                 ),
//                 _VDiv(),
//                 _Stat(
//                   icon: Icons.sell_outlined,
//                   iconColor: AppTheme.success,
//                   label: 'Sell ₨',
//                   value: fmt.format(item.salePrice),
//                   valueColor: AppTheme.accent,
//                 ),
//               ],
//             ),
//           ),

//           // Row 3: specifications (detailed only)
//           if (!isSimple && item.hasSizes) ...[
//             const Divider(height: 1, color: Color(0xFFF0F4F8)),
//             Padding(
//               padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text(
//                     'SPECIFICATIONS',
//                     style: TextStyle(
//                       fontSize: 9,
//                       fontWeight: FontWeight.w800,
//                       color: AppTheme.textLight,
//                       letterSpacing: 1.1,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   Wrap(
//                     spacing: 8,
//                     runSpacing: 8,
//                     children: [
//                       if (item.diameterValue != null && item.diameterValue! > 0)
//                         _Chip(
//                           icon: Icons.circle_outlined,
//                           label: 'Diameter',
//                           value:
//                               '${StockItem.fmtNum(item.diameterValue!)} ${item.diameterUnit ?? ''}',
//                           color: const Color(0xFF8B5CF6),
//                         ),
//                       if (item.thicknessValue != null &&
//                           item.thicknessValue! > 0)
//                         _Chip(
//                           icon: Icons.layers_outlined,
//                           label: 'Thickness',
//                           value:
//                               '${StockItem.fmtNum(item.thicknessValue!)} ${item.thicknessUnit ?? ''}',
//                           color: const Color(0xFF0EA5E9),
//                         ),
//                       if (item.lengthValue != null && item.lengthValue! > 0)
//                         _Chip(
//                           icon: Icons.height_rounded,
//                           label: 'Length',
//                           value:
//                               '${StockItem.fmtNum(item.lengthValue!)} ${item.lengthUnit ?? ''}',
//                           color: const Color(0xFF10B981),
//                         ),
//                     ],
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ],
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // SMALL WIDGETS
// // ════════════════════════════════════════════════════════════
// class _TypeChip extends StatelessWidget {
//   final bool isSimple;
//   const _TypeChip({required this.isSimple});
//   @override
//   Widget build(BuildContext context) => Container(
//     padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
//     decoration: BoxDecoration(
//       color: isSimple
//           ? const Color(0xFFF0F4FF)
//           : AppTheme.accent.withOpacity(0.08),
//       borderRadius: BorderRadius.circular(5),
//     ),
//     child: Text(
//       isSimple ? 'Simple' : 'Detailed',
//       style: TextStyle(
//         fontSize: 8,
//         fontWeight: FontWeight.w800,
//         color: isSimple ? const Color(0xFF6366F1) : AppTheme.accent,
//         letterSpacing: 0.3,
//       ),
//     ),
//   );
// }

// class _Stat extends StatelessWidget {
//   final IconData icon;
//   final Color iconColor, valueColor;
//   final String label, value;
//   const _Stat({
//     required this.icon,
//     required this.iconColor,
//     required this.label,
//     required this.value,
//     required this.valueColor,
//   });
//   @override
//   Widget build(BuildContext context) => Expanded(
//     child: Column(
//       children: [
//         Icon(icon, size: 16, color: iconColor),
//         const SizedBox(height: 4),
//         FittedBox(
//           fit: BoxFit.scaleDown,
//           child: Text(
//             value,
//             style: TextStyle(
//               fontSize: 15,
//               fontWeight: FontWeight.w800,
//               color: valueColor,
//             ),
//           ),
//         ),
//         const SizedBox(height: 2),
//         Text(
//           label,
//           style: const TextStyle(
//             fontSize: 10,
//             color: AppTheme.textLight,
//             fontWeight: FontWeight.w600,
//           ),
//         ),
//       ],
//     ),
//   );
// }

// class _VDiv extends StatelessWidget {
//   @override
//   Widget build(BuildContext _) => Container(
//     width: 1,
//     height: 38,
//     margin: const EdgeInsets.symmetric(horizontal: 2),
//     color: const Color(0xFFF0F4F8),
//   );
// }

// class _Chip extends StatelessWidget {
//   final IconData icon;
//   final String label, value;
//   final Color color;
//   const _Chip({
//     required this.icon,
//     required this.label,
//     required this.value,
//     required this.color,
//   });
//   @override
//   Widget build(BuildContext context) => Container(
//     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
//     decoration: BoxDecoration(
//       color: color.withOpacity(0.07),
//       borderRadius: BorderRadius.circular(10),
//       border: Border.all(color: color.withOpacity(0.22)),
//     ),
//     child: Row(
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         Icon(icon, size: 13, color: color),
//         const SizedBox(width: 6),
//         Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Text(
//               label,
//               style: TextStyle(
//                 fontSize: 9,
//                 fontWeight: FontWeight.w700,
//                 color: color.withOpacity(0.75),
//                 letterSpacing: 0.3,
//               ),
//             ),
//             Text(
//               value,
//               style: TextStyle(
//                 fontSize: 12,
//                 fontWeight: FontWeight.w800,
//                 color: color,
//               ),
//             ),
//           ],
//         ),
//       ],
//     ),
//   );
// }

// class _Badge extends StatelessWidget {
//   final bool isLow;
//   const _Badge({required this.isLow});
//   @override
//   Widget build(BuildContext context) => Container(
//     padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
//     decoration: BoxDecoration(
//       color: isLow
//           ? AppTheme.danger.withOpacity(0.1)
//           : AppTheme.success.withOpacity(0.1),
//       borderRadius: BorderRadius.circular(6),
//     ),
//     child: Row(
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         Icon(
//           isLow ? Icons.warning_amber_rounded : Icons.check_circle_outline,
//           size: 10,
//           color: isLow ? AppTheme.danger : AppTheme.success,
//         ),
//         const SizedBox(width: 3),
//         Text(
//           isLow ? 'Low Stock' : 'In Stock',
//           style: TextStyle(
//             fontSize: 9,
//             fontWeight: FontWeight.w800,
//             color: isLow ? AppTheme.danger : AppTheme.success,
//           ),
//         ),
//       ],
//     ),
//   );
// }

// class _QtyBadge extends StatelessWidget {
//   final int qty;
//   final bool isLow;
//   const _QtyBadge({required this.qty, required this.isLow});
//   @override
//   Widget build(BuildContext context) => Container(
//     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//     decoration: BoxDecoration(
//       color: isLow
//           ? AppTheme.danger.withOpacity(0.1)
//           : AppTheme.success.withOpacity(0.1),
//       borderRadius: BorderRadius.circular(20),
//     ),
//     child: Text(
//       'Qty: $qty',
//       style: TextStyle(
//         fontSize: 13,
//         fontWeight: FontWeight.w800,
//         color: isLow ? AppTheme.danger : AppTheme.success,
//       ),
//     ),
//   );
// }

// class _Banner extends StatelessWidget {
//   final int total, low;
//   final double value;
//   const _Banner({required this.total, required this.low, required this.value});
//   @override
//   Widget build(BuildContext context) {
//     final fmt = NumberFormat('#,##0', 'en_US');
//     return Container(
//       color: AppTheme.primary,
//       padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
//       child: Row(
//         children: [
//           _BS(
//             label: 'Total Items',
//             value: '$total',
//             icon: Icons.inventory_2_outlined,
//             color: Colors.white,
//           ),
//           _BD(),
//           _BS(
//             label: 'Low Stock',
//             value: '$low',
//             icon: Icons.warning_amber_rounded,
//             color: AppTheme.warning,
//           ),
//           _BD(),
//           _BS(
//             label: 'Stock Value',
//             value: '₨${fmt.format(value)}',
//             icon: Icons.account_balance_wallet_outlined,
//             color: AppTheme.accent,
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _BS extends StatelessWidget {
//   final String label, value;
//   final IconData icon;
//   final Color color;
//   const _BS({
//     required this.label,
//     required this.value,
//     required this.icon,
//     required this.color,
//   });
//   @override
//   Widget build(BuildContext context) => Expanded(
//     child: Column(
//       children: [
//         Icon(icon, color: color, size: 20),
//         const SizedBox(height: 4),
//         FittedBox(
//           fit: BoxFit.scaleDown,
//           child: Text(
//             value,
//             style: TextStyle(
//               fontSize: 16,
//               fontWeight: FontWeight.w800,
//               color: color,
//             ),
//           ),
//         ),
//         Text(
//           label,
//           style: TextStyle(
//             fontSize: 10,
//             color: Colors.white.withOpacity(0.55),
//             fontWeight: FontWeight.w500,
//           ),
//         ),
//       ],
//     ),
//   );
// }

// class _BD extends StatelessWidget {
//   @override
//   Widget build(BuildContext _) =>
//       Container(width: 1, height: 36, color: Colors.white.withOpacity(0.15));
// }

// class _Empty extends StatelessWidget {
//   final String q;
//   const _Empty({required this.q});
//   @override
//   Widget build(BuildContext context) => Center(
//     child: Column(
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         Container(
//           padding: const EdgeInsets.all(20),
//           decoration: const BoxDecoration(
//             color: Color(0xFFF5F7FA),
//             shape: BoxShape.circle,
//           ),
//           child: Icon(
//             q.isNotEmpty
//                 ? Icons.search_off_rounded
//                 : Icons.inventory_2_outlined,
//             size: 48,
//             color: AppTheme.textLight,
//           ),
//         ),
//         const SizedBox(height: 16),
//         Text(
//           q.isNotEmpty ? 'No results for "$q"' : 'No stock items yet',
//           style: const TextStyle(
//             fontSize: 16,
//             fontWeight: FontWeight.w700,
//             color: AppTheme.textDark,
//           ),
//         ),
//         const SizedBox(height: 6),
//         Text(
//           q.isNotEmpty
//               ? 'Try a different search term'
//               : 'Add a purchase to see stock here',
//           style: const TextStyle(fontSize: 13, color: AppTheme.textLight),
//         ),
//       ],
//     ),
//   );
// }

// class _ModalSizeRow extends StatelessWidget {
//   final IconData icon;
//   final String label;
//   final Color color;
//   final List<String> units;
//   final String selectedUnit;
//   final TextEditingController valueCtrl;
//   final void Function(String?) onUnitChanged;
//   const _ModalSizeRow({
//     required this.icon,
//     required this.label,
//     required this.color,
//     required this.units,
//     required this.selectedUnit,
//     required this.valueCtrl,
//     required this.onUnitChanged,
//   });

//   @override
//   Widget build(BuildContext context) => Row(
//     children: [
//       SizedBox(
//         width: 95,
//         child: Row(
//           children: [
//             Container(
//               padding: const EdgeInsets.all(5),
//               decoration: BoxDecoration(
//                 color: color.withOpacity(0.1),
//                 borderRadius: BorderRadius.circular(7),
//               ),
//               child: Icon(icon, size: 13, color: color),
//             ),
//             const SizedBox(width: 6),
//             Text(
//               label,
//               style: TextStyle(
//                 fontSize: 11,
//                 fontWeight: FontWeight.w700,
//                 color: color,
//               ),
//             ),
//           ],
//         ),
//       ),
//       const SizedBox(width: 8),
//       Expanded(
//         flex: 2,
//         child: Container(
//           height: 40,
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(10),
//             border: Border.all(color: Colors.grey.shade200),
//           ),
//           padding: const EdgeInsets.symmetric(horizontal: 8),
//           child: DropdownButtonHideUnderline(
//             child: DropdownButton<String>(
//               value: selectedUnit,
//               isExpanded: true,
//               icon: Icon(Icons.keyboard_arrow_down, color: color, size: 16),
//               style: TextStyle(
//                 fontSize: 12,
//                 fontWeight: FontWeight.w700,
//                 color: color,
//               ),
//               items: units
//                   .map(
//                     (u) => DropdownMenuItem(
//                       value: u,
//                       child: Text(
//                         u,
//                         style: TextStyle(
//                           fontSize: 12,
//                           fontWeight: FontWeight.w700,
//                           color: color,
//                         ),
//                       ),
//                     ),
//                   )
//                   .toList(),
//               onChanged: onUnitChanged,
//             ),
//           ),
//         ),
//       ),
//       const SizedBox(width: 8),
//       Expanded(
//         flex: 3,
//         child: SizedBox(
//           height: 40,
//           child: TextField(
//             controller: valueCtrl,
//             keyboardType: const TextInputType.numberWithOptions(decimal: true),
//             style: const TextStyle(
//               fontSize: 13,
//               fontWeight: FontWeight.w600,
//               color: AppTheme.textDark,
//             ),
//             decoration: InputDecoration(
//               hintText: 'Enter value',
//               hintStyle: const TextStyle(
//                 fontSize: 12,
//                 color: AppTheme.textLight,
//               ),
//               contentPadding: const EdgeInsets.symmetric(
//                 horizontal: 10,
//                 vertical: 10,
//               ),
//               filled: true,
//               fillColor: Colors.white,
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(10),
//                 borderSide: BorderSide(color: Colors.grey.shade200),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(10),
//                 borderSide: BorderSide(color: Colors.grey.shade200),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(10),
//                 borderSide: BorderSide(color: color, width: 2),
//               ),
//             ),
//           ),
//         ),
//       ),
//     ],
//   );
// }

// class _ML extends StatelessWidget {
//   final String t;
//   const _ML(this.t);
//   @override
//   Widget build(BuildContext _) => Align(
//     alignment: Alignment.centerLeft,
//     child: Text(
//       t,
//       style: const TextStyle(
//         fontSize: 12,
//         fontWeight: FontWeight.w700,
//         color: AppTheme.textMid,
//         letterSpacing: 0.2,
//       ),
//     ),
//   );
// }

// class _MF extends StatelessWidget {
//   final TextEditingController c;
//   final String hint;
//   final IconData icon;
//   final TextInputType? kb;
//   const _MF({required this.c, required this.hint, required this.icon, this.kb});
//   @override
//   Widget build(BuildContext context) => TextField(
//     controller: c,
//     keyboardType: kb,
//     decoration: InputDecoration(
//       hintText: hint,
//       hintStyle: const TextStyle(color: AppTheme.textLight, fontSize: 14),
//       prefixIcon: Icon(icon, color: AppTheme.accent, size: 20),
//       filled: true,
//       fillColor: AppTheme.surface,
//       border: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(12),
//         borderSide: BorderSide(color: Colors.grey.shade200),
//       ),
//       enabledBorder: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(12),
//         borderSide: BorderSide(color: Colors.grey.shade200),
//       ),
//       focusedBorder: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(12),
//         borderSide: const BorderSide(color: AppTheme.accent, width: 2),
//       ),
//     ),
//   );
// }

// class _TC extends StatelessWidget {
//   final String label;
//   final bool active;
//   final Color ac;
//   final VoidCallback onTap;
//   const _TC({
//     required this.label,
//     required this.active,
//     required this.ac,
//     required this.onTap,
//   });
//   @override
//   Widget build(BuildContext context) => GestureDetector(
//     onTap: onTap,
//     child: AnimatedContainer(
//       duration: const Duration(milliseconds: 180),
//       padding: const EdgeInsets.symmetric(vertical: 12),
//       decoration: BoxDecoration(
//         color: active ? ac : AppTheme.surface,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: active ? ac : Colors.grey.shade200),
//       ),
//       child: Center(
//         child: Text(
//           label,
//           style: TextStyle(
//             fontSize: 13,
//             fontWeight: FontWeight.w700,
//             color: active ? Colors.white : AppTheme.textMid,
//           ),
//         ),
//       ),
//     ),
//   );
// }

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../main.dart'; // AppTheme

// ════════════════════════════════════════════════════════════
// STOCK TYPE ENUM
// ════════════════════════════════════════════════════════════
enum StockType { simple, detailed }

// ════════════════════════════════════════════════════════════
// MODEL
// ════════════════════════════════════════════════════════════
class StockItem {
  final String docId, productName;
  final int quantity;
  final double purchasePrice, salePrice;
  final double? diameterValue, thicknessValue, lengthValue;
  final String? diameterUnit, thicknessUnit, lengthUnit;
  final DateTime? updatedAt;
  final StockType stockType;

  const StockItem({
    required this.docId,
    required this.productName,
    required this.quantity,
    required this.purchasePrice,
    required this.salePrice,
    required this.stockType,
    this.diameterValue,
    this.diameterUnit,
    this.thicknessValue,
    this.thicknessUnit,
    this.lengthValue,
    this.lengthUnit,
    this.updatedAt,
  });

  factory StockItem.fromDoc(DocumentSnapshot doc, StockType type) {
    final d = doc.data()! as Map<String, dynamic>;
    return StockItem(
      docId: doc.id,
      productName: d['productName'] as String? ?? '',
      quantity: ((d['quantity'] as num?)?.toInt() ?? 0),
      purchasePrice: ((d['lastPurchasePrice'] as num?)?.toDouble() ?? 0.0),
      salePrice: ((d['salePrice'] as num?)?.toDouble() ?? 0.0),
      stockType: type,
      diameterValue: (d['diameterValue'] as num?)?.toDouble(),
      diameterUnit: d['diameterUnit'] as String?,
      thicknessValue: (d['thicknessValue'] as num?)?.toDouble(),
      thicknessUnit: d['thicknessUnit'] as String?,
      lengthValue: (d['lengthValue'] as num?)?.toDouble(),
      lengthUnit: d['lengthUnit'] as String?,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  bool get isLowStock => quantity < 50;
  double get stockValue => quantity * purchasePrice;
  bool get hasSizes =>
      (diameterValue != null && diameterValue! > 0) ||
      (thicknessValue != null && thicknessValue! > 0) ||
      (lengthValue != null && lengthValue! > 0);

  static String fmtNum(double v) =>
      v == v.truncateToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
}

// ════════════════════════════════════════════════════════════
// GETX CONTROLLER
// ════════════════════════════════════════════════════════════
class StockController extends GetxController {
  static StockController get to => Get.find();

  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  final simpleItems = <StockItem>[].obs;
  final detailedItems = <StockItem>[].obs;
  final activeType = StockType.simple.obs;

  final isLoadingSimple = true.obs;
  final isLoadingDetailed = true.obs;
  final hasError = false.obs;
  final errorMsg = ''.obs;

  final searchQuery = ''.obs;
  final filterStatus = 'All'.obs;

  List<StockItem> get activeItems =>
      activeType.value == StockType.simple ? simpleItems : detailedItems;

  bool get isLoading => activeType.value == StockType.simple
      ? isLoadingSimple.value
      : isLoadingDetailed.value;

  List<StockItem> get filteredItems {
    final q = searchQuery.value.toLowerCase();
    final f = filterStatus.value;
    return activeItems.where((i) {
      final ms = q.isEmpty || i.productName.toLowerCase().contains(q);
      final mf =
          f == 'All' ||
          (f == 'Low Stock' && i.isLowStock) ||
          (f == 'In Stock' && !i.isLowStock);
      return ms && mf;
    }).toList();
  }

  double get totalValue => activeItems.fold(0, (s, i) => s + i.stockValue);
  int get lowStockCount => activeItems.where((i) => i.isLowStock).length;

  @override
  void onInit() {
    super.onInit();
    _subscribeSimple();
    _subscribeDetailed();
  }

  void _subscribeSimple() {
    _db
        .collection('workshops')
        .doc(_uid)
        .collection('simplePurchases')
        .orderBy('productName')
        .snapshots()
        .map(
          (s) => s.docs
              .map((d) => StockItem.fromDoc(d, StockType.simple))
              .toList(),
        )
        .listen(
          (items) {
            simpleItems.value = items;
            isLoadingSimple.value = false;
            hasError.value = false;
          },
          onError: (e) {
            errorMsg.value = e.toString();
            hasError.value = true;
            isLoadingSimple.value = false;
          },
        );
  }

  void _subscribeDetailed() {
    _db
        .collection('workshops')
        .doc(_uid)
        .collection('stock')
        .orderBy('productName')
        .snapshots()
        .map(
          (s) => s.docs
              .map((d) => StockItem.fromDoc(d, StockType.detailed))
              .toList(),
        )
        .listen(
          (items) {
            detailedItems.value = items;
            isLoadingDetailed.value = false;
            hasError.value = false;
          },
          onError: (e) {
            errorMsg.value = e.toString();
            hasError.value = true;
            isLoadingDetailed.value = false;
          },
        );
  }

  void switchType(StockType type) {
    if (activeType.value == type) return;
    searchQuery.value = '';
    filterStatus.value = 'All';
    activeType.value = type;
  }

  Future<void> refresh() async {
    if (activeType.value == StockType.simple) {
      isLoadingSimple.value = true;
    } else {
      isLoadingDetailed.value = true;
    }
    await Future.delayed(const Duration(milliseconds: 400));
    if (activeType.value == StockType.simple) {
      isLoadingSimple.value = false;
    } else {
      isLoadingDetailed.value = false;
    }
  }

  Future<void> updateStock({
    required String docId,
    required StockType type,
    required String updateType,
    required int qty,
    double? newSalePrice,
    double? newPurchasePrice,
    double? newDiameterValue,
    String? newDiameterUnit,
    double? newThicknessValue,
    String? newThicknessUnit,
    double? newLengthValue,
    String? newLengthUnit,
  }) async {
    final collection = type == StockType.simple ? 'simplePurchases' : 'stock';
    final ref = _db
        .collection('workshops')
        .doc(_uid)
        .collection(collection)
        .doc(docId);
    final now = Timestamp.now();

    await _db.runTransaction((txn) async {
      final snap = await txn.get(ref);
      if (!snap.exists) return;

      final cur = (snap.data()!['quantity'] as num?)?.toInt() ?? 0;
      final nq = updateType == 'Increase'
          ? cur + qty
          : (cur - qty).clamp(0, 999999);

      final u = <String, dynamic>{'quantity': nq, 'updatedAt': now};
      if (newSalePrice != null && newSalePrice > 0)
        u['salePrice'] = newSalePrice;
      if (newPurchasePrice != null && newPurchasePrice > 0)
        u['lastPurchasePrice'] = newPurchasePrice;
      if (type == StockType.detailed) {
        if (newDiameterValue != null) {
          u['diameterValue'] = newDiameterValue;
          u['diameterUnit'] = newDiameterUnit;
        }
        if (newThicknessValue != null) {
          u['thicknessValue'] = newThicknessValue;
          u['thicknessUnit'] = newThicknessUnit;
        }
        if (newLengthValue != null) {
          u['lengthValue'] = newLengthValue;
          u['lengthUnit'] = newLengthUnit;
        }
      }
      txn.update(ref, u);
    });
  }
}

// ════════════════════════════════════════════════════════════
// SCREEN
// ════════════════════════════════════════════════════════════
class CurrentStockScreen extends StatelessWidget {
  const CurrentStockScreen({Key? key}) : super(key: key);

  static const _primary = Color(0xFF1A5F7A);

  @override
  Widget build(BuildContext context) {
    final c = Get.put(StockController());

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: _primary,
        elevation: 0,
        title: const Text(
          'Current Stock',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Get.back(),
        ),
        actions: [
          Obx(
            () => c.isLoading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  )
                : IconButton(
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                    ),
                    onPressed: c.refresh,
                  ),
          ),
        ],
      ),
      body: Obx(() {
        if (c.hasError.value) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 48,
                    color: Colors.red.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    c.errorMsg.value,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7A8FA6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: c.refresh,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(backgroundColor: _primary),
                  ),
                ],
              ),
            ),
          );
        }

        if (c.isLoading) return const _LoadingSkeleton();

        return RefreshIndicator(
          color: _primary,
          onRefresh: c.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Summary banner
              SliverToBoxAdapter(
                child: Obx(
                  () => _SummaryBanner(
                    total: c.activeItems.length,
                    low: c.lowStockCount,
                    value: c.totalValue,
                  ),
                ),
              ),

              // Stock type toggle
              SliverToBoxAdapter(child: _StockTypeToggle(controller: c)),

              // Search + filter
              SliverToBoxAdapter(child: _SearchFilterBar(controller: c)),

              // Table
              Obx(() {
                final items = c.filteredItems;
                if (items.isEmpty) {
                  return SliverFillRemaining(
                    child: _EmptyState(q: c.searchQuery.value),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverToBoxAdapter(
                    child: _StockTable(
                      items: items,
                      onEdit: (item) => _showUpdateModal(context, item, c),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      }),
    );
  }

  // ── Update modal (unchanged logic, refreshed visuals) ────
  void _showUpdateModal(
    BuildContext context,
    StockItem item,
    StockController c,
  ) {
    final qC = TextEditingController();
    final spC = TextEditingController(
      text: item.salePrice > 0 ? item.salePrice.toStringAsFixed(0) : '',
    );
    final ppC = TextEditingController(
      text: item.purchasePrice > 0 ? item.purchasePrice.toStringAsFixed(0) : '',
    );
    final dVC = TextEditingController(
      text: item.diameterValue != null && item.diameterValue! > 0
          ? StockItem.fmtNum(item.diameterValue!)
          : '0',
    );
    final tVC = TextEditingController(
      text: item.thicknessValue != null && item.thicknessValue! > 0
          ? StockItem.fmtNum(item.thicknessValue!)
          : '0',
    );
    final lVC = TextEditingController(
      text: item.lengthValue != null && item.lengthValue! > 0
          ? StockItem.fmtNum(item.lengthValue!)
          : '0',
    );

    final type = 'Increase'.obs;
    final dUnit = (item.diameterUnit ?? 'mm').obs;
    final tUnit = (item.thicknessUnit ?? 'suter').obs;
    final lUnit = (item.lengthUnit ?? 'inch').obs;
    final saving = false.obs;
    final isDetailed = item.stockType == StockType.detailed;

    Get.bottomSheet(
      isScrollControlled: true,
      Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag handle
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A5F7A).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        color: Color(0xFF1A5F7A),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Update Stock',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                          Text(
                            item.productName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF7A8FA6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _QtyBadge(qty: item.quantity, isLow: item.isLowStock),
                  ],
                ),
                const SizedBox(height: 24),

                // Update type
                _ML('Update Type'),
                const SizedBox(height: 8),
                Obx(
                  () => Row(
                    children: [
                      Expanded(
                        child: _TC(
                          label: '↑ Increase',
                          active: type.value == 'Increase',
                          ac: const Color(0xFF388E3C),
                          onTap: () => type.value = 'Increase',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TC(
                          label: '↓ Decrease',
                          active: type.value == 'Decrease',
                          ac: const Color(0xFFD32F2F),
                          onTap: () => type.value = 'Decrease',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _ML('Quantity'),
                const SizedBox(height: 8),
                _MF(
                  c: qC,
                  hint: 'Enter quantity',
                  icon: Icons.format_list_numbered,
                  kb: TextInputType.number,
                ),
                const SizedBox(height: 16),

                // _ML('Purchase Price ₨ (optional)'),
                // const SizedBox(height: 8),
                // _MF(
                //   c: ppC,
                //   hint: 'Current ₨${item.purchasePrice.toStringAsFixed(0)}',
                //   icon: Icons.shopping_bag_outlined,
                //   kb: const TextInputType.numberWithOptions(decimal: true),
                // ),
                // const SizedBox(height: 16),

                // _ML('Sale Price ₨ (optional)'),
                // const SizedBox(height: 8),
                // _MF(
                //   c: spC,
                //   hint: 'Current ₨${item.salePrice.toStringAsFixed(0)}',
                //   icon: Icons.sell_outlined,
                //   kb: const TextInputType.numberWithOptions(decimal: true),
                // ),
                const SizedBox(height: 20),

                // Specs — detailed only
                if (isDetailed) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.straighten,
                              size: 14,
                              color: Color(0xFF7A8FA6),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Specifications',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF4A6FA5),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A5F7A).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Optional',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1A5F7A),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Obx(
                          () => _ModalSizeRow(
                            icon: Icons.circle_outlined,
                            label: 'Diameter',
                            color: const Color(0xFF8B5CF6),
                            units: const ['mm', 'inch'],
                            selectedUnit: dUnit.value,
                            valueCtrl: dVC,
                            onUnitChanged: (v) => dUnit.value = v ?? 'mm',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Obx(
                          () => _ModalSizeRow(
                            icon: Icons.layers_outlined,
                            label: 'Thickness',
                            color: const Color(0xFF0EA5E9),
                            units: const ['suter', 'mm'],
                            selectedUnit: tUnit.value,
                            valueCtrl: tVC,
                            onUnitChanged: (v) => tUnit.value = v ?? 'suter',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Obx(
                          () => _ModalSizeRow(
                            icon: Icons.height_rounded,
                            label: 'Length',
                            color: const Color(0xFF10B981),
                            units: const ['inch', 'foot'],
                            selectedUnit: lUnit.value,
                            valueCtrl: lVC,
                            onUnitChanged: (v) => lUnit.value = v ?? 'inch',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ] else
                  const SizedBox(height: 8),

                // Save
                Obx(
                  () => SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      icon: saving.value
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Icon(Icons.save_alt_rounded, size: 20),
                      label: Text(
                        saving.value ? 'Saving…' : 'Update Stock',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: saving.value
                          ? null
                          : () async {
                              final qty = int.tryParse(qC.text.trim());
                              if (qty == null || qty <= 0) {
                                _snack(
                                  'Enter a valid quantity',
                                  const Color(0xFFD32F2F),
                                );
                                return;
                              }
                              saving.value = true;
                              try {
                                await c.updateStock(
                                  docId: item.docId,
                                  type: item.stockType,
                                  updateType: type.value,
                                  qty: qty,
                                  newSalePrice: double.tryParse(
                                    spC.text.trim(),
                                  ),
                                  newPurchasePrice: double.tryParse(
                                    ppC.text.trim(),
                                  ),
                                  newDiameterValue: isDetailed
                                      ? (double.tryParse(dVC.text.trim()) ??
                                            0.0)
                                      : null,
                                  newDiameterUnit: isDetailed
                                      ? dUnit.value
                                      : null,
                                  newThicknessValue: isDetailed
                                      ? (double.tryParse(tVC.text.trim()) ??
                                            0.0)
                                      : null,
                                  newThicknessUnit: isDetailed
                                      ? tUnit.value
                                      : null,
                                  newLengthValue: isDetailed
                                      ? (double.tryParse(lVC.text.trim()) ??
                                            0.0)
                                      : null,
                                  newLengthUnit: isDetailed
                                      ? lUnit.value
                                      : null,
                                );
                                Get.back();
                                _snack(
                                  'Stock updated!',
                                  const Color(0xFF388E3C),
                                  icon: Icons.check_circle_outline,
                                );
                              } catch (e) {
                                saving.value = false;
                                _snack('Failed: $e', const Color(0xFFD32F2F));
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1A5F7A),
                        disabledBackgroundColor: const Color(
                          0xFF1A5F7A,
                        ).withOpacity(0.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      qC.dispose();
      spC.dispose();
      ppC.dispose();
      dVC.dispose();
      tVC.dispose();
      lVC.dispose();
    });
  }

  void _snack(String msg, Color bg, {IconData? icon}) {
    Get.snackbar(
      '',
      msg,
      titleText: const SizedBox.shrink(),
      messageText: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: bg,
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
      duration: const Duration(seconds: 2),
    );
  }
}

// ════════════════════════════════════════════════════════════
// SUMMARY BANNER
// ════════════════════════════════════════════════════════════
class _SummaryBanner extends StatelessWidget {
  final int total, low;
  final double value;
  const _SummaryBanner({
    required this.total,
    required this.low,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    return Container(
      color: const Color(0xFF1A5F7A),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(
        children: [
          _BS(
            label: 'Total Items',
            value: '$total',
            icon: Icons.inventory_2_outlined,
            color: Colors.white,
          ),
          _BD(),
          _BS(
            label: 'Low Stock',
            value: '$low',
            icon: Icons.warning_amber_rounded,
            color: const Color(0xFFFFC107),
          ),
          _BD(),
          _BS(
            label: 'Stock Value',
            value: '₨${fmt.format(value)}',
            icon: Icons.account_balance_wallet_outlined,
            color: const Color(0xFF80CBC4),
          ),
        ],
      ),
    );
  }
}

class _BS extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _BS({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withOpacity(0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _BD extends StatelessWidget {
  @override
  Widget build(BuildContext _) =>
      Container(width: 1, height: 36, color: Colors.white.withOpacity(0.15));
}

// ════════════════════════════════════════════════════════════
// STOCK TYPE TOGGLE
// ════════════════════════════════════════════════════════════
class _StockTypeToggle extends StatelessWidget {
  final StockController controller;
  const _StockTypeToggle({required this.controller});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Container(
      color: const Color(0xFF1A5F7A),
      padding: EdgeInsets.fromLTRB(width * 0.04, 0, width * 0.04, 16),
      child: Obx(() {
        final isSimple = controller.activeType.value == StockType.simple;
        return Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    left: isSimple ? 0 : constraints.maxWidth / 2,
                    top: 0,
                    bottom: 0,
                    width: constraints.maxWidth / 2,
                    child: Container(
                      margin: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _ToggleItem(
                          title: 'Simple Stock',
                          icon: Icons.receipt_long_outlined,
                          selected: isSimple,
                          onTap: () => controller.switchType(StockType.simple),
                        ),
                      ),
                      Expanded(
                        child: _ToggleItem(
                          title: 'NPL Stock',
                          icon: Icons.inventory_2_outlined,
                          selected: !isSimple,
                          onTap: () =>
                              controller.switchType(StockType.detailed),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      }),
    );
  }
}

class _ToggleItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _ToggleItem({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? const Color(0xFF1A5F7A)
                  : Colors.white.withOpacity(0.80),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? const Color(0xFF1A5F7A)
                      : Colors.white.withOpacity(0.80),
                ),
                child: Text(title, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ════════════════════════════════════════════════════════════
// SEARCH + FILTER BAR
// ════════════════════════════════════════════════════════════
class _SearchFilterBar extends StatefulWidget {
  final StockController controller;
  const _SearchFilterBar({required this.controller});
  @override
  State<_SearchFilterBar> createState() => _SearchFilterBarState();
}

class _SearchFilterBarState extends State<_SearchFilterBar> {
  final _searchCtrl = TextEditingController();
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.controller.searchQuery.listen((v) {
      if (v.isEmpty && _searchCtrl.text.isNotEmpty) _searchCtrl.clear();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => c.searchQuery.value = v,
            decoration: InputDecoration(
              hintText: 'Search products...',
              hintStyle: const TextStyle(
                fontSize: 14,
                color: Color(0xFF7A8FA6),
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: Color(0xFF7A8FA6),
                size: 20,
              ),
              suffixIcon: Obx(
                () => c.searchQuery.value.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Color(0xFF7A8FA6),
                        ),
                        onPressed: () {
                          _searchCtrl.clear();
                          c.searchQuery.value = '';
                        },
                      )
                    : const SizedBox.shrink(),
              ),
              filled: true,
              fillColor: const Color(0xFFF5F7FA),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFF1A5F7A),
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Obx(
            () => Row(
              children: ['All', 'In Stock', 'Low Stock']
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => c.filterStatus.value = s,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.filterStatus.value == s
                                ? const Color(0xFF1A5F7A)
                                : const Color(0xFFF5F7FA),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: c.filterStatus.value == s
                                  ? const Color(0xFF1A5F7A)
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Text(
                            s,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.filterStatus.value == s
                                  ? Colors.white
                                  : const Color(0xFF4A6FA5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// STOCK TABLE
// ════════════════════════════════════════════════════════════
//
// Simple stock  → columns: Item Name | Qty | Purchase | Sale | Edit
// Detailed stock → columns: Item Name | Qty | Diameter | Thickness | Length | Edit
//
class _StockTable extends StatelessWidget {
  final List<StockItem> items;
  final void Function(StockItem) onEdit;
  const _StockTable({required this.items, required this.onEdit});

  static const _primary = Color(0xFF1A5F7A);
  static const _divider = Color(0xFFE0E7ED);

  @override
  Widget build(BuildContext context) {
    final isDetailed =
        items.isNotEmpty && items.first.stockType == StockType.detailed;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Header ────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            decoration: const BoxDecoration(
              color: Color(0xFFF0F7FA),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: isDetailed ? const _DetailedHeader() : const _SimpleHeader(),
          ),

          // ── Rows ──────────────────────────────────────────
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: _divider),
            itemBuilder: (_, i) => isDetailed
                ? _DetailedRow(item: items[i], onEdit: onEdit)
                : _SimpleRow(item: items[i], onEdit: onEdit),
          ),
        ],
      ),
    );
  }
}

// ── Shared header cell ────────────────────────────────────
class _TH extends StatelessWidget {
  final String text;
  final TextAlign align;
  const _TH(this.text, {this.align = TextAlign.left});

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: Color(0xFF1A5F7A),
      letterSpacing: 0.2,
    ),
  );
}

// ── SIMPLE header: Item Name | Qty | Purchase | Sale | Edit ─
class _SimpleHeader extends StatelessWidget {
  const _SimpleHeader();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(flex: 30, child: _TH('Item Name')),
      const Expanded(flex: 14, child: _TH('Qty', align: TextAlign.center)),
      const Expanded(flex: 18, child: _TH('Purchase', align: TextAlign.center)),
      const Expanded(flex: 18, child: _TH('Sale', align: TextAlign.center)),
      const SizedBox(width: 36),
    ],
  );
}

// ── DETAILED header: Item Name | Qty | Diameter | Thickness | Length | Edit
class _DetailedHeader extends StatelessWidget {
  const _DetailedHeader();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(flex: 26, child: _TH('Item Name')),
      const Expanded(flex: 12, child: _TH('Qty', align: TextAlign.center)),
      const Expanded(flex: 17, child: _TH('Diameter', align: TextAlign.center)),
      const Expanded(
        flex: 17,
        child: _TH('Thickness', align: TextAlign.center),
      ),
      const Expanded(flex: 17, child: _TH('Length', align: TextAlign.center)),
      const SizedBox(width: 36),
    ],
  );
}

// ── SIMPLE row ────────────────────────────────────────────
class _SimpleRow extends StatelessWidget {
  final StockItem item;
  final void Function(StockItem) onEdit;
  const _SimpleRow({required this.item, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    return InkWell(
      onTap: () => onEdit(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Item name + badge
            Expanded(
              flex: 30,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _StockBadge(isLow: item.isLowStock),
                ],
              ),
            ),

            // Qty
            Expanded(
              flex: 14,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${item.quantity}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: item.isLowStock
                        ? const Color(0xFFD32F2F)
                        : const Color(0xFF2C3E50),
                  ),
                ),
              ),
            ),

            // Purchase
            Expanded(
              flex: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '₨${fmt.format(item.purchasePrice)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF4A6FA5),
                  ),
                ),
              ),
            ),

            // Sale
            Expanded(
              flex: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '₨${fmt.format(item.salePrice)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A5F7A),
                  ),
                ),
              ),
            ),

            // Edit
            SizedBox(
              width: 36,
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(
                  Icons.edit_outlined,
                  color: Color(0xFF1A5F7A),
                  size: 18,
                ),
                onPressed: () => onEdit(item),
                tooltip: 'Update Stock',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── DETAILED row ──────────────────────────────────────────
class _DetailedRow extends StatelessWidget {
  final StockItem item;
  final void Function(StockItem) onEdit;
  const _DetailedRow({required this.item, required this.onEdit});

  /// Returns a formatted spec string or '—' if absent/zero.
  String _spec(double? val, String? unit) {
    if (val == null || val == 0) return '—';
    return '${StockItem.fmtNum(val)} ${unit ?? ''}'.trim();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onEdit(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Item name + badge
            Expanded(
              flex: 26,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _StockBadge(isLow: item.isLowStock),
                ],
              ),
            ),

            // Qty
            Expanded(
              flex: 12,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${item.quantity}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: item.isLowStock
                        ? const Color(0xFFD32F2F)
                        : const Color(0xFF2C3E50),
                  ),
                ),
              ),
            ),

            // Diameter
            Expanded(
              flex: 17,
              child: _SpecCell(
                value: _spec(item.diameterValue, item.diameterUnit),
                color: const Color(0xFF8B5CF6),
              ),
            ),

            // Thickness
            Expanded(
              flex: 17,
              child: _SpecCell(
                value: _spec(item.thicknessValue, item.thicknessUnit),
                color: const Color(0xFF0EA5E9),
              ),
            ),

            // Length
            Expanded(
              flex: 17,
              child: _SpecCell(
                value: _spec(item.lengthValue, item.lengthUnit),
                color: const Color(0xFF10B981),
              ),
            ),

            // Edit
            SizedBox(
              width: 36,
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(
                  Icons.edit_outlined,
                  color: Color(0xFF1A5F7A),
                  size: 18,
                ),
                onPressed: () => onEdit(item),
                tooltip: 'Update Stock',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A single spec value cell — coloured text, dashes when absent.
class _SpecCell extends StatelessWidget {
  final String value;
  final Color color;
  const _SpecCell({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final absent = value == '—';
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: absent ? FontWeight.w400 : FontWeight.w700,
          color: absent ? const Color(0xFFBBC8D4) : color,
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  final bool isLow;
  const _StockBadge({required this.isLow});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: isLow ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      isLow ? 'Low Stock' : 'In Stock',
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: isLow ? const Color(0xFFD32F2F) : const Color(0xFF388E3C),
      ),
    ),
  );
}

// ════════════════════════════════════════════════════════════
// LOADING SKELETON
// ════════════════════════════════════════════════════════════
class _LoadingSkeleton extends StatefulWidget {
  const _LoadingSkeleton();
  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<_LoadingSkeleton>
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
    _anim = Tween(
      begin: 0.3,
      end: 0.7,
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
      builder: (_, __) => Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              // Fake header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF0F7FA),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Expanded(flex: 26, child: _sk(70, 11, _anim.value)),
                    const SizedBox(width: 6),
                    Expanded(flex: 12, child: _sk(30, 11, _anim.value)),
                    const SizedBox(width: 6),
                    Expanded(flex: 17, child: _sk(48, 11, _anim.value)),
                    const SizedBox(width: 6),
                    Expanded(flex: 17, child: _sk(52, 11, _anim.value)),
                    const SizedBox(width: 6),
                    Expanded(flex: 17, child: _sk(42, 11, _anim.value)),
                    const SizedBox(width: 36),
                  ],
                ),
              ),
              ...List.generate(
                5,
                (i) => Column(
                  children: [
                    const Divider(height: 1, color: Color(0xFFE0E7ED)),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 26,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _sk(double.infinity, 13, _anim.value),
                                const SizedBox(height: 5),
                                _sk(55, 10, _anim.value),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(flex: 12, child: _sk(28, 13, _anim.value)),
                          const SizedBox(width: 6),
                          Expanded(flex: 17, child: _sk(44, 12, _anim.value)),
                          const SizedBox(width: 6),
                          Expanded(flex: 17, child: _sk(44, 12, _anim.value)),
                          const SizedBox(width: 6),
                          Expanded(flex: 17, child: _sk(44, 12, _anim.value)),
                          const SizedBox(width: 36),
                        ],
                      ),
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

  Widget _sk(double w, double h, double opacity) => Opacity(
    opacity: opacity,
    child: Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(6),
      ),
    ),
  );
}

// ════════════════════════════════════════════════════════════
// EMPTY STATE
// ════════════════════════════════════════════════════════════
class _EmptyState extends StatelessWidget {
  final String q;
  const _EmptyState({required this.q});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Color(0xFFF0F7FA),
            shape: BoxShape.circle,
          ),
          child: Icon(
            q.isNotEmpty
                ? Icons.search_off_rounded
                : Icons.inventory_2_outlined,
            size: 48,
            color: const Color(0xFF7A8FA6),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          q.isNotEmpty ? 'No results for "$q"' : 'No stock items yet',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF2C3E50),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          q.isNotEmpty
              ? 'Try a different search term'
              : 'Add a purchase to see stock here',
          style: const TextStyle(fontSize: 13, color: Color(0xFF7A8FA6)),
        ),
      ],
    ),
  );
}

// ════════════════════════════════════════════════════════════
// MODAL HELPERS
// ════════════════════════════════════════════════════════════
class _QtyBadge extends StatelessWidget {
  final int qty;
  final bool isLow;
  const _QtyBadge({required this.qty, required this.isLow});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: isLow ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      'Qty: $qty',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: isLow ? const Color(0xFFD32F2F) : const Color(0xFF388E3C),
      ),
    ),
  );
}

class _ML extends StatelessWidget {
  final String t;
  const _ML(this.t);
  @override
  Widget build(BuildContext _) => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Color(0xFF4A6FA5),
        letterSpacing: 0.2,
      ),
    ),
  );
}

class _MF extends StatelessWidget {
  final TextEditingController c;
  final String hint;
  final IconData icon;
  final TextInputType? kb;
  const _MF({required this.c, required this.hint, required this.icon, this.kb});

  @override
  Widget build(BuildContext context) => TextField(
    controller: c,
    keyboardType: kb,
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF7A8FA6), fontSize: 14),
      prefixIcon: Icon(icon, color: const Color(0xFF1A5F7A), size: 20),
      filled: true,
      fillColor: const Color(0xFFF5F7FA),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1A5F7A), width: 1.5),
      ),
    ),
  );
}

class _TC extends StatelessWidget {
  final String label;
  final bool active;
  final Color ac;
  final VoidCallback onTap;
  const _TC({
    required this.label,
    required this.active,
    required this.ac,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: active ? ac : const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? ac : Colors.grey.shade200),
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF4A6FA5),
          ),
        ),
      ),
    ),
  );
}

class _ModalSizeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final List<String> units;
  final String selectedUnit;
  final TextEditingController valueCtrl;
  final void Function(String?) onUnitChanged;
  const _ModalSizeRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.units,
    required this.selectedUnit,
    required this.valueCtrl,
    required this.onUnitChanged,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 95,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 13, color: color),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 2,
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedUnit,
              isExpanded: true,
              icon: Icon(Icons.keyboard_arrow_down, color: color, size: 16),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
              items: units
                  .map(
                    (u) => DropdownMenuItem(
                      value: u,
                      child: Text(
                        u,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onUnitChanged,
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 3,
        child: SizedBox(
          height: 40,
          child: TextField(
            controller: valueCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2C3E50),
            ),
            decoration: InputDecoration(
              hintText: 'Enter value',
              hintStyle: const TextStyle(
                fontSize: 12,
                color: Color(0xFF7A8FA6),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: color, width: 1.5),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

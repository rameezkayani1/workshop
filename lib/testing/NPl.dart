// // ============================================================
// // screens/simple_purchase_screen.dart
// // Simple Purchase Entry Screen (Type 2)
// //
// // Same data flow as PurchaseScreen, but:
// //   - NO size/specification section (Diameter/Thickness/Length removed)
// //   - All class names are distinct from purchase_screen.dart so both
// //     files can live in the same project without collisions
// //   - Responsive layout: single column on phones, two-column on
// //     tablets/desktops via LayoutBuilder
// // ============================================================

// import 'package:flutter/material.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:intl/intl.dart';

// import '../main.dart'; // AppTheme

// // ── Firebase service ─────────────────────────────────────────
// class SimplePurchaseService {
//   static final _db = FirebaseFirestore.instance;
//   static String get _uid => FirebaseAuth.instance.currentUser!.uid;

//   /// Fetch product list from Firestore (shared product catalog)
//   static Stream<List<String>> productsStream() {
//     return _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('products')
//         .orderBy('name')
//         .snapshots()
//         .map((s) => s.docs.map((d) => d['name'] as String).toList());
//   }

//   /// Get the last used product name from the most recent simple purchase
//   static Future<String?> getLastUsedProduct() async {
//     try {
//       final snap = await _db
//           .collection('workshops')
//           .doc(_uid)
//           .collection('simplePurchases')
//           .orderBy('createdAt', descending: true)
//           .limit(1)
//           .get();
//       if (snap.docs.isEmpty) return null;
//       return snap.docs.first['productName'] as String?;
//     } catch (_) {
//       return null;
//     }
//   }

//   /// Add a new custom product
//   static Future<void> addProduct(String name) async {
//     await _db.collection('workshops').doc(_uid).collection('products').add({
//       'name': name,
//       'createdAt': FieldValue.serverTimestamp(),
//     });
//   }

//   /// Save purchase + update stock + update daily summary (Firestore transaction)
//   /// No size fields — this is a "simple" purchase type.
//   static Future<void> savePurchase({
//     required String productName,
//     required String supplierName,
//     required double quantity,
//     required double pricePerUnit,
//     required String paymentMethod,
//     required String notes,
//     required DateTime date,
//   }) async {
//     final total = quantity * pricePerUnit;
//     final dateKey = DateFormat('yyyy-MM-dd').format(date);
//     final now = Timestamp.now();

//     final workshopRef = _db.collection('workshops').doc(_uid);
//     final purchaseRef = workshopRef.collection('simplePurchases').doc();
//     final summaryRef = workshopRef
//         .collection('simpleDailySummary')
//         .doc(dateKey);
//     final stockDocId = productName.toLowerCase().replaceAll(
//       RegExp(r'[^a-z0-9]'),
//       '_',
//     );
//     final stockRef = workshopRef.collection('simpleStock').doc(stockDocId);

//     await _db.runTransaction((txn) async {
//       // ── READ PHASE ────────────────────────────────────────
//       final stockSnap = await txn.get(stockRef);
//       final summarySnap = await txn.get(summaryRef);

//       final existingQty = stockSnap.exists
//           ? ((stockSnap.data()!['quantity'] as num?)?.toDouble() ?? 0.0)
//           : 0.0;
//       final existingExpense = summarySnap.exists
//           ? ((summarySnap.data()!['totalExpense'] as num?)?.toDouble() ?? 0.0)
//           : 0.0;
//       final existingProfit = summarySnap.exists
//           ? ((summarySnap.data()!['netProfit'] as num?)?.toDouble() ?? 0.0)
//           : 0.0;
//       final existingSale = summarySnap.exists
//           ? ((summarySnap.data()!['totalSale'] as num?)?.toDouble() ?? 0.0)
//           : 0.0;
//       final existingStock = summarySnap.exists
//           ? ((summarySnap.data()!['stockValue'] as num?)?.toDouble() ?? 0.0)
//           : 0.0;

//       // ── WRITE PHASE ───────────────────────────────────────

//       // 1. Purchase record (no size fields)
//       txn.set(purchaseRef, {
//         'productName': productName,
//         'supplierName': supplierName,
//         'quantity': quantity,
//         'pricePerUnit': pricePerUnit,
//         'totalAmount': total,
//         'paymentMethod': paymentMethod,
//         'notes': notes,
//         'date': Timestamp.fromDate(date),
//         'dateKey': dateKey,
//         'createdAt': now,
//       });

//       // 2. Stock
//       if (stockSnap.exists) {
//         txn.update(stockRef, {
//           'quantity': existingQty + quantity,
//           'lastPurchasePrice': pricePerUnit,
//           'updatedAt': now,
//         });
//       } else {
//         txn.set(stockRef, {
//           'productName': productName,
//           'quantity': quantity,
//           'lastPurchasePrice': pricePerUnit,
//           'salePrice': 0.0,
//           'createdAt': now,
//           'updatedAt': now,
//         });
//       }

//       // 3. Daily summary
//       txn.set(summaryRef, {
//         'date': dateKey,
//         'totalExpense': existingExpense + total,
//         'netProfit': existingProfit - total,
//         'totalSale': existingSale,
//         'stockValue': existingStock + total,
//       });
//     });
//   }
// }

// // ── Simple Purchase Screen ────────────────────────────────────
// class SimplePurchaseScreen extends StatefulWidget {
//   const SimplePurchaseScreen({Key? key}) : super(key: key);

//   @override
//   State<SimplePurchaseScreen> createState() => _SimplePurchaseScreenState();
// }

// class _SimplePurchaseScreenState extends State<SimplePurchaseScreen> {
//   final _formKey = GlobalKey<FormState>();
//   final _supplierCtrl = TextEditingController();
//   final _qtyCtrl = TextEditingController();
//   final _priceCtrl = TextEditingController();
//   final _notesCtrl = TextEditingController();
//   final _customProdCtrl = TextEditingController();

//   DateTime _date = DateTime.now();
//   String? _selectedProduct;
//   String _paymentMethod = 'Cash';
//   bool _showCustomField = false;
//   bool _saving = false;

//   // Local buffer: products added this session (avoids stream lag gap)
//   final List<String> _localProducts = [];

//   double get _total {
//     final q = double.tryParse(_qtyCtrl.text) ?? 0;
//     final p = double.tryParse(_priceCtrl.text) ?? 0;
//     return q * p;
//   }

//   @override
//   void initState() {
//     super.initState();
//     _prefillLastProduct();
//   }

//   Future<void> _prefillLastProduct() async {
//     final last = await SimplePurchaseService.getLastUsedProduct();
//     if (last != null && mounted) {
//       setState(() => _selectedProduct = last);
//     }
//   }

//   @override
//   void dispose() {
//     _supplierCtrl.dispose();
//     _qtyCtrl.dispose();
//     _priceCtrl.dispose();
//     _notesCtrl.dispose();
//     _customProdCtrl.dispose();
//     super.dispose();
//   }

//   Future<void> _pickDate() async {
//     final picked = await showDatePicker(
//       context: context,
//       initialDate: _date,
//       firstDate: DateTime(2020),
//       lastDate: DateTime(2030),
//       builder: (ctx, child) => Theme(
//         data: Theme.of(ctx).copyWith(
//           colorScheme: const ColorScheme.light(
//             primary: AppTheme.accent,
//             onPrimary: Colors.white,
//           ),
//         ),
//         child: child!,
//       ),
//     );
//     if (picked != null) setState(() => _date = picked);
//   }

//   Future<void> _save() async {
//     if (!_formKey.currentState!.validate()) return;
//     if (_selectedProduct == null) {
//       _showError('Please select a product.');
//       return;
//     }

//     setState(() => _saving = true);
//     try {
//       await SimplePurchaseService.savePurchase(
//         productName: _selectedProduct!,
//         supplierName: _supplierCtrl.text.trim(),
//         quantity: double.parse(_qtyCtrl.text.trim()),
//         pricePerUnit: double.parse(_priceCtrl.text.trim()),
//         paymentMethod: _paymentMethod,
//         notes: _notesCtrl.text.trim(),
//         date: _date,
//       );
//       if (!mounted) return;
//       _showSuccess();
//       Navigator.pop(context);
//     } catch (e) {
//       _showError('Failed to save: $e');
//     } finally {
//       if (mounted) setState(() => _saving = false);
//     }
//   }

//   void _showError(String msg) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(msg),
//         backgroundColor: AppTheme.danger,
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//     );
//   }

//   void _showSuccess() {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: const Row(
//           children: [
//             Icon(Icons.check_circle_outline, color: Colors.white),
//             SizedBox(width: 10),
//             Text('Purchase saved!'),
//           ],
//         ),
//         backgroundColor: AppTheme.success,
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: AppTheme.surface,
//       appBar: AppBar(
//         backgroundColor: AppTheme.primary,
//         title: const Text('Add Simple Purchase'),
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: SafeArea(
//         child: LayoutBuilder(
//           builder: (context, constraints) {
//             final isWide = constraints.maxWidth >= 720;
//             return Form(
//               key: _formKey,
//               child: ListView(
//                 padding: const EdgeInsets.all(16),
//                 children: [
//                   if (isWide) _buildWideLayout() else _buildCompactLayout(),
//                   const SizedBox(height: 24),
//                   _SimpleSaveButton(saving: _saving, onPressed: _save),
//                   const SizedBox(height: 20),
//                 ],
//               ),
//             );
//           },
//         ),
//       ),
//     );
//   }

//   // ── Compact (phone) layout: single column, stacked sections ──
//   Widget _buildCompactLayout() {
//     return Column(
//       children: [
//         _buildProductCard(),
//         const SizedBox(height: 16),
//         _buildPricingCard(),
//         const SizedBox(height: 16),
//         _buildPaymentCard(),
//       ],
//     );
//   }

//   // ── Wide (tablet/desktop) layout: two columns side by side ──
//   Widget _buildWideLayout() {
//     return Row(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Expanded(
//           flex: 5,
//           child: Column(
//             children: [
//               _buildProductCard(),
//               const SizedBox(height: 16),
//               _buildPricingCard(),
//             ],
//           ),
//         ),
//         const SizedBox(width: 16),
//         Expanded(flex: 4, child: _buildPaymentCard()),
//       ],
//     );
//   }

//   Widget _buildProductCard() {
//     return _SimpleSectionCard(
//       icon: Icons.inventory_2_outlined,
//       title: 'Product Details',
//       iconColor: AppTheme.purple,
//       child: Column(
//         children: [
//           _SimpleField(
//             label: 'Supplier Name',
//             controller: _supplierCtrl,
//             icon: Icons.business_outlined,
//             hint: 'e.g. Ahmed Steel Works',
//             validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
//           ),
//           const SizedBox(height: 16),
//           StreamBuilder<List<String>>(
//             stream: SimplePurchaseService.productsStream(),
//             builder: (ctx, snap) {
//               final streamProducts = snap.data ?? [];
//               final merged = [
//                 ...streamProducts,
//                 ..._localProducts.where((p) => !streamProducts.contains(p)),
//               ]..sort();

//               final safeSelected =
//                   (_selectedProduct != null &&
//                       merged.contains(_selectedProduct))
//                   ? _selectedProduct
//                   : null;

//               return _SimpleProductDropdown(
//                 products: merged,
//                 selected: safeSelected,
//                 showCustomField: _showCustomField,
//                 customCtrl: _customProdCtrl,
//                 onSelected: (v) {
//                   if (v == '__custom__') {
//                     setState(() {
//                       _showCustomField = true;
//                       _selectedProduct = null;
//                     });
//                   } else {
//                     setState(() {
//                       _showCustomField = false;
//                       _selectedProduct = v;
//                     });
//                   }
//                 },
//                 onAddCustom: () async {
//                   final name = _customProdCtrl.text.trim();
//                   if (name.isEmpty) return;
//                   setState(() {
//                     if (!_localProducts.contains(name)) {
//                       _localProducts.add(name);
//                     }
//                     _selectedProduct = name;
//                     _showCustomField = false;
//                     _customProdCtrl.clear();
//                   });
//                   await SimplePurchaseService.addProduct(name);
//                 },
//                 onCancelCustom: () => setState(() {
//                   _showCustomField = false;
//                   _customProdCtrl.clear();
//                 }),
//               );
//             },
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildPricingCard() {
//     return _SimpleSectionCard(
//       icon: Icons.attach_money_rounded,
//       title: 'Pricing & Quantity',
//       iconColor: AppTheme.success,
//       child: Column(
//         children: [
//           Row(
//             children: [
//               Expanded(
//                 child: _SimpleField(
//                   label: 'Quantity',
//                   controller: _qtyCtrl,
//                   icon: Icons.format_list_numbered,
//                   hint: '0',
//                   keyboard: const TextInputType.numberWithOptions(
//                     decimal: true,
//                   ),
//                   validator: (v) {
//                     if (v == null || v.isEmpty) return 'Required';
//                     if (double.tryParse(v) == null) return 'Invalid number';
//                     return null;
//                   },
//                   onChanged: (_) => setState(() {}),
//                 ),
//               ),
//               const SizedBox(width: 12),
//               Expanded(
//                 child: _SimpleField(
//                   label: 'Price per Unit (₨)',
//                   controller: _priceCtrl,
//                   icon: Icons.paid_outlined,
//                   hint: '0.00',
//                   keyboard: const TextInputType.numberWithOptions(
//                     decimal: true,
//                   ),
//                   validator: (v) {
//                     if (v == null || v.isEmpty) return 'Required';
//                     if (double.tryParse(v) == null) return 'Invalid number';
//                     return null;
//                   },
//                   onChanged: (_) => setState(() {}),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//           _SimpleTotalBox(total: _total),
//           const SizedBox(height: 16),
//           _SimpleDatePicker(date: _date, onTap: _pickDate),
//         ],
//       ),
//     );
//   }

//   Widget _buildPaymentCard() {
//     return _SimpleSectionCard(
//       icon: Icons.payment_outlined,
//       title: 'Payment & Notes',
//       iconColor: AppTheme.warning,
//       child: Column(
//         children: [
//           _SimplePaymentMethodSelector(
//             selected: _paymentMethod,
//             onChanged: (v) => setState(() => _paymentMethod = v),
//           ),
//           const SizedBox(height: 16),
//           _SimpleField(
//             label: 'Notes (Optional)',
//             controller: _notesCtrl,
//             icon: Icons.notes_outlined,
//             hint: 'Additional information...',
//             maxLines: 3,
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // REUSABLE SUB-WIDGETS (renamed to avoid collisions across files)
// // ════════════════════════════════════════════════════════════

// class _SimpleSectionCard extends StatelessWidget {
//   final IconData icon;
//   final String title;
//   final Color iconColor;
//   final Widget child;
//   const _SimpleSectionCard({
//     required this.icon,
//     required this.title,
//     required this.iconColor,
//     required this.child,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Container(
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
//           Padding(
//             padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
//             child: Row(
//               children: [
//                 Container(
//                   padding: const EdgeInsets.all(8),
//                   decoration: BoxDecoration(
//                     color: iconColor.withOpacity(0.1),
//                     borderRadius: BorderRadius.circular(10),
//                   ),
//                   child: Icon(icon, color: iconColor, size: 18),
//                 ),
//                 const SizedBox(width: 10),
//                 Text(
//                   title,
//                   style: const TextStyle(
//                     fontSize: 15,
//                     fontWeight: FontWeight.w800,
//                     color: AppTheme.textDark,
//                     letterSpacing: -0.2,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           const Divider(height: 1, color: Color(0xFFF0F2F5)),
//           Padding(padding: const EdgeInsets.all(20), child: child),
//         ],
//       ),
//     );
//   }
// }

// class _SimpleField extends StatelessWidget {
//   final String label, hint;
//   final TextEditingController controller;
//   final IconData icon;
//   final TextInputType? keyboard;
//   final String? Function(String?)? validator;
//   final void Function(String)? onChanged;
//   final int maxLines;

//   const _SimpleField({
//     required this.label,
//     required this.controller,
//     required this.icon,
//     required this.hint,
//     this.keyboard,
//     this.validator,
//     this.onChanged,
//     this.maxLines = 1,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           label,
//           style: const TextStyle(
//             fontSize: 12,
//             fontWeight: FontWeight.w700,
//             color: AppTheme.textMid,
//             letterSpacing: 0.2,
//           ),
//         ),
//         const SizedBox(height: 8),
//         TextFormField(
//           controller: controller,
//           keyboardType: keyboard,
//           maxLines: maxLines,
//           validator: validator,
//           onChanged: onChanged,
//           decoration: InputDecoration(
//             hintText: hint,
//             hintStyle: const TextStyle(color: AppTheme.textLight, fontSize: 14),
//             prefixIcon: Icon(icon, color: AppTheme.accent, size: 20),
//           ),
//         ),
//       ],
//     );
//   }
// }

// class _SimpleTotalBox extends StatelessWidget {
//   final double total;
//   const _SimpleTotalBox({required this.total});

//   @override
//   Widget build(BuildContext context) {
//     final fmt = NumberFormat('#,##0.00', 'en_US');
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         gradient: LinearGradient(
//           colors: [
//             AppTheme.accent.withOpacity(0.08),
//             AppTheme.accent.withOpacity(0.04),
//           ],
//         ),
//         borderRadius: BorderRadius.circular(14),
//         border: Border.all(color: AppTheme.accent.withOpacity(0.2)),
//       ),
//       child: Row(
//         children: [
//           Container(
//             padding: const EdgeInsets.all(10),
//             decoration: BoxDecoration(
//               color: AppTheme.accent.withOpacity(0.15),
//               shape: BoxShape.circle,
//             ),
//             child: const Icon(
//               Icons.calculate_outlined,
//               color: AppTheme.accent,
//               size: 20,
//             ),
//           ),
//           const SizedBox(width: 14),
//           Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               const Text(
//                 'TOTAL PURCHASE AMOUNT',
//                 style: TextStyle(
//                   fontSize: 10,
//                   fontWeight: FontWeight.w700,
//                   color: AppTheme.textLight,
//                   letterSpacing: 0.8,
//                 ),
//               ),
//               const SizedBox(height: 4),
//               Text(
//                 '₨ ${fmt.format(total)}',
//                 style: const TextStyle(
//                   fontSize: 22,
//                   fontWeight: FontWeight.w900,
//                   color: AppTheme.accent,
//                   letterSpacing: -0.5,
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _SimpleDatePicker extends StatelessWidget {
//   final DateTime date;
//   final VoidCallback onTap;
//   const _SimpleDatePicker({required this.date, required this.onTap});

//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         padding: const EdgeInsets.all(14),
//         decoration: BoxDecoration(
//           color: AppTheme.surface,
//           borderRadius: BorderRadius.circular(12),
//           border: Border.all(color: Colors.grey.shade200),
//         ),
//         child: Row(
//           children: [
//             const Icon(
//               Icons.calendar_today_outlined,
//               color: AppTheme.accent,
//               size: 20,
//             ),
//             const SizedBox(width: 12),
//             Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text(
//                   'Purchase Date',
//                   style: TextStyle(
//                     fontSize: 11,
//                     color: AppTheme.textLight,
//                     fontWeight: FontWeight.w600,
//                   ),
//                 ),
//                 const SizedBox(height: 2),
//                 Text(
//                   DateFormat('dd MMM yyyy').format(date),
//                   style: const TextStyle(
//                     fontSize: 15,
//                     fontWeight: FontWeight.w700,
//                     color: AppTheme.textDark,
//                   ),
//                 ),
//               ],
//             ),
//             const Spacer(),
//             const Icon(Icons.keyboard_arrow_down, color: AppTheme.textLight),
//           ],
//         ),
//       ),
//     );
//   }
// }

// class _SimplePaymentMethodSelector extends StatelessWidget {
//   final String selected;
//   final void Function(String) onChanged;
//   const _SimplePaymentMethodSelector({
//     required this.selected,
//     required this.onChanged,
//   });

//   static const methods = [
//     'Cash',
//     'Bank Transfer',
//     'Credit',
//     'Cheque',
//     'Online',
//   ];

//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         const Text(
//           'Payment Method',
//           style: TextStyle(
//             fontSize: 12,
//             fontWeight: FontWeight.w700,
//             color: AppTheme.textMid,
//           ),
//         ),
//         const SizedBox(height: 10),
//         Wrap(
//           spacing: 8,
//           runSpacing: 8,
//           children: methods.map((m) {
//             final active = m == selected;
//             return GestureDetector(
//               onTap: () => onChanged(m),
//               child: AnimatedContainer(
//                 duration: const Duration(milliseconds: 200),
//                 padding: const EdgeInsets.symmetric(
//                   horizontal: 14,
//                   vertical: 8,
//                 ),
//                 decoration: BoxDecoration(
//                   color: active ? AppTheme.accent : AppTheme.surface,
//                   borderRadius: BorderRadius.circular(20),
//                   border: Border.all(
//                     color: active ? AppTheme.accent : Colors.grey.shade200,
//                   ),
//                 ),
//                 child: Text(
//                   m,
//                   style: TextStyle(
//                     fontSize: 12,
//                     fontWeight: FontWeight.w700,
//                     color: active ? Colors.white : AppTheme.textMid,
//                   ),
//                 ),
//               ),
//             );
//           }).toList(),
//         ),
//       ],
//     );
//   }
// }

// class _SimpleProductDropdown extends StatelessWidget {
//   final List<String> products;
//   final String? selected;
//   final bool showCustomField;
//   final TextEditingController customCtrl;
//   final void Function(String?) onSelected;
//   final VoidCallback onAddCustom;
//   final VoidCallback onCancelCustom;

//   const _SimpleProductDropdown({
//     required this.products,
//     required this.selected,
//     required this.showCustomField,
//     required this.customCtrl,
//     required this.onSelected,
//     required this.onAddCustom,
//     required this.onCancelCustom,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         const Text(
//           'Product Name',
//           style: TextStyle(
//             fontSize: 12,
//             fontWeight: FontWeight.w700,
//             color: AppTheme.textMid,
//           ),
//         ),
//         const SizedBox(height: 8),
//         Container(
//           decoration: BoxDecoration(
//             color: AppTheme.surface,
//             borderRadius: BorderRadius.circular(12),
//             border: Border.all(color: Colors.grey.shade200),
//           ),
//           padding: const EdgeInsets.symmetric(horizontal: 12),
//           child: DropdownButtonHideUnderline(
//             child: DropdownButton<String>(
//               value: showCustomField
//                   ? null
//                   : (selected != null && products.contains(selected))
//                   ? selected
//                   : null,
//               isExpanded: true,
//               hint: const Text(
//                 'Select product',
//                 style: TextStyle(color: AppTheme.textLight, fontSize: 14),
//               ),
//               icon: const Icon(
//                 Icons.keyboard_arrow_down,
//                 color: AppTheme.accent,
//               ),
//               items: [
//                 ...products.map(
//                   (p) => DropdownMenuItem(
//                     value: p,
//                     child: Row(
//                       children: [
//                         const Icon(
//                           Icons.inventory_2_outlined,
//                           color: AppTheme.accent,
//                           size: 18,
//                         ),
//                         const SizedBox(width: 10),
//                         Flexible(
//                           child: Text(
//                             p,
//                             overflow: TextOverflow.ellipsis,
//                             style: const TextStyle(
//                               fontSize: 14,
//                               color: AppTheme.textDark,
//                               fontWeight: FontWeight.w500,
//                             ),
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//                 DropdownMenuItem(
//                   value: '__custom__',
//                   child: Row(
//                     children: [
//                       Container(
//                         padding: const EdgeInsets.all(4),
//                         decoration: BoxDecoration(
//                           color: AppTheme.accent.withOpacity(0.1),
//                           shape: BoxShape.circle,
//                         ),
//                         child: const Icon(
//                           Icons.add,
//                           color: AppTheme.accent,
//                           size: 14,
//                         ),
//                       ),
//                       const SizedBox(width: 10),
//                       const Text(
//                         'Add New Product',
//                         style: TextStyle(
//                           fontSize: 14,
//                           color: AppTheme.accent,
//                           fontWeight: FontWeight.w700,
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ],
//               onChanged: onSelected,
//             ),
//           ),
//         ),
//         if (showCustomField) ...[
//           const SizedBox(height: 12),
//           Container(
//             padding: const EdgeInsets.all(14),
//             decoration: BoxDecoration(
//               color: const Color(0xFFFFFBEB),
//               borderRadius: BorderRadius.circular(14),
//               border: Border.all(color: const Color(0xFFFFD54F)),
//             ),
//             child: Column(
//               children: [
//                 TextFormField(
//                   controller: customCtrl,
//                   autofocus: true,
//                   textCapitalization: TextCapitalization.words,
//                   decoration: const InputDecoration(
//                     hintText: 'e.g. Steel Rod 12mm',
//                     prefixIcon: Icon(
//                       Icons.add_box_outlined,
//                       color: AppTheme.accent,
//                       size: 20,
//                     ),
//                     labelText: 'New Product Name',
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: OutlinedButton(
//                         onPressed: onCancelCustom,
//                         style: OutlinedButton.styleFrom(
//                           foregroundColor: AppTheme.textMid,
//                           side: BorderSide(color: Colors.grey.shade300),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(10),
//                           ),
//                         ),
//                         child: const Text('Cancel'),
//                       ),
//                     ),
//                     const SizedBox(width: 10),
//                     Expanded(
//                       child: ElevatedButton(
//                         onPressed: onAddCustom,
//                         child: const Text('Add'),
//                       ),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ],
//     );
//   }
// }

// // ── Save button with built-in saving state ────────────────────
// class _SimpleSaveButton extends StatelessWidget {
//   final bool saving;
//   final VoidCallback onPressed;
//   const _SimpleSaveButton({required this.saving, required this.onPressed});

//   @override
//   Widget build(BuildContext context) {
//     return SizedBox(
//       width: double.infinity,
//       height: 56,
//       child: ElevatedButton(
//         onPressed: saving ? null : onPressed,
//         style: ElevatedButton.styleFrom(
//           backgroundColor: AppTheme.accent,
//           disabledBackgroundColor: AppTheme.accent.withOpacity(0.4),
//         ),
//         child: saving
//             ? const SizedBox(
//                 width: 22,
//                 height: 22,
//                 child: CircularProgressIndicator(
//                   color: Colors.white,
//                   strokeWidth: 2.5,
//                 ),
//               )
//             : const Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Icon(Icons.save_alt_rounded, size: 20),
//                   SizedBox(width: 8),
//                   Text('Save Purchase'),
//                 ],
//               ),
//       ),
//     );
//   }
// }
// ============================================================
// screens/simple_purchase_screen.dart
// Simple Purchase Entry Screen (Type 2)
//
// Same data flow as PurchaseScreen, but:
//   - NO size/specification section (Diameter/Thickness/Length removed)
//   - All class names are distinct from purchase_screen.dart so both
//     files can live in the same project without collisions
//   - Responsive layout: single column on phones, two-column on
//     tablets/desktops via LayoutBuilder
//   - SEPARATE product collection: simpleProducts (not shared with full purchase)
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../main.dart'; // AppTheme

// ── Firebase service ─────────────────────────────────────────
class SimplePurchaseService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Fetch product list from Firestore - SEPARATE collection for simple purchases
  static Stream<List<String>> productsStream() {
    return _db
        .collection('workshops')
        .doc(_uid)
        .collection('simpleProducts') // ← SEPARATE: uses simpleProducts
        .orderBy('name')
        .snapshots()
        .map((s) => s.docs.map((d) => d['name'] as String).toList());
  }

  /// Get the last used product name from the most recent simple purchase
  static Future<String?> getLastUsedProduct() async {
    try {
      final snap = await _db
          .collection('workshops')
          .doc(_uid)
          .collection('simplePurchases')
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return snap.docs.first['productName'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Add a new custom product - SEPARATE collection for simple purchases
  static Future<void> addProduct(String name) async {
    await _db
        .collection('workshops')
        .doc(_uid)
        .collection('simpleProducts') // ← SEPARATE: uses simpleProducts
        .add({'name': name, 'createdAt': FieldValue.serverTimestamp()});
  }

  /// Save purchase + update stock + update daily summary (Firestore transaction)
  /// No size fields — this is a "simple" purchase type.
  static Future<void> savePurchase({
    required String productName,
    required String supplierName,
    required double quantity,
    required double pricePerUnit,
    required String paymentMethod,
    required String notes,
    required DateTime date,
  }) async {
    final total = quantity * pricePerUnit;
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final now = Timestamp.now();

    final workshopRef = _db.collection('workshops').doc(_uid);
    final purchaseRef = workshopRef.collection('simplePurchases').doc();
    final summaryRef = workshopRef
        .collection('simpleDailySummary')
        .doc(dateKey);
    final stockDocId = productName.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '_',
    );
    final stockRef = workshopRef
        .collection('simpleStock')
        .doc(stockDocId); // ← SEPARATE: simpleStock

    await _db.runTransaction((txn) async {
      // ── READ PHASE ────────────────────────────────────────
      final stockSnap = await txn.get(stockRef);
      final summarySnap = await txn.get(summaryRef);

      final existingQty = stockSnap.exists
          ? ((stockSnap.data()!['quantity'] as num?)?.toDouble() ?? 0.0)
          : 0.0;
      final existingExpense = summarySnap.exists
          ? ((summarySnap.data()!['totalExpense'] as num?)?.toDouble() ?? 0.0)
          : 0.0;
      final existingProfit = summarySnap.exists
          ? ((summarySnap.data()!['netProfit'] as num?)?.toDouble() ?? 0.0)
          : 0.0;
      final existingSale = summarySnap.exists
          ? ((summarySnap.data()!['totalSale'] as num?)?.toDouble() ?? 0.0)
          : 0.0;
      final existingStock = summarySnap.exists
          ? ((summarySnap.data()!['stockValue'] as num?)?.toDouble() ?? 0.0)
          : 0.0;

      // ── WRITE PHASE ───────────────────────────────────────

      // 1. Purchase record (no size fields)
      txn.set(purchaseRef, {
        'productName': productName,
        'supplierName': supplierName,
        'quantity': quantity,
        'pricePerUnit': pricePerUnit,
        'totalAmount': total,
        'paymentMethod': paymentMethod,
        'notes': notes,
        'date': Timestamp.fromDate(date),
        'dateKey': dateKey,
        'createdAt': now,
      });

      // 2. Stock (simpleStock collection)
      if (stockSnap.exists) {
        txn.update(stockRef, {
          'quantity': existingQty + quantity,
          'lastPurchasePrice': pricePerUnit,
          'updatedAt': now,
        });
      } else {
        txn.set(stockRef, {
          'productName': productName,
          'quantity': quantity,
          'lastPurchasePrice': pricePerUnit,
          'salePrice': 0.0,
          'createdAt': now,
          'updatedAt': now,
        });
      }

      // 3. Daily summary (simpleDailySummary)
      txn.set(summaryRef, {
        'date': dateKey,
        'totalExpense': existingExpense + total,
        'netProfit': existingProfit - total,
        'totalSale': existingSale,
        'stockValue': existingStock + total,
      });
    });
  }
}

// ── Simple Purchase Screen ────────────────────────────────────
class SimplePurchaseScreen extends StatefulWidget {
  const SimplePurchaseScreen({Key? key}) : super(key: key);

  @override
  State<SimplePurchaseScreen> createState() => _SimplePurchaseScreenState();
}

class _SimplePurchaseScreenState extends State<SimplePurchaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _customProdCtrl = TextEditingController();

  DateTime _date = DateTime.now();
  String? _selectedProduct;
  String _paymentMethod = 'Cash';
  bool _showCustomField = false;
  bool _saving = false;

  // Local buffer: products added this session (avoids stream lag gap)
  final List<String> _localProducts = [];

  double get _total {
    final q = double.tryParse(_qtyCtrl.text) ?? 0;
    final p = double.tryParse(_priceCtrl.text) ?? 0;
    return q * p;
  }

  @override
  void initState() {
    super.initState();
    _prefillLastProduct();
  }

  Future<void> _prefillLastProduct() async {
    final last = await SimplePurchaseService.getLastUsedProduct();
    if (last != null && mounted) {
      setState(() => _selectedProduct = last);
    }
  }

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    _customProdCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppTheme.accent,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProduct == null) {
      _showError('Please select a product.');
      return;
    }

    setState(() => _saving = true);
    try {
      await SimplePurchaseService.savePurchase(
        productName: _selectedProduct!,
        supplierName: _supplierCtrl.text.trim(),
        quantity: double.parse(_qtyCtrl.text.trim()),
        pricePerUnit: double.parse(_priceCtrl.text.trim()),
        paymentMethod: _paymentMethod,
        notes: _notesCtrl.text.trim(),
        date: _date,
      );
      if (!mounted) return;
      _showSuccess();
      Navigator.pop(context);
    } catch (e) {
      _showError('Failed to save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showSuccess() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.white),
            SizedBox(width: 10),
            Text('Purchase saved!'),
          ],
        ),
        backgroundColor: AppTheme.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        title: const Text('Add Simple Purchase'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (isWide) _buildWideLayout() else _buildCompactLayout(),
                  const SizedBox(height: 24),
                  _SimpleSaveButton(saving: _saving, onPressed: _save),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Compact (phone) layout: single column, stacked sections ──
  Widget _buildCompactLayout() {
    return Column(
      children: [
        _buildProductCard(),
        const SizedBox(height: 16),
        _buildPricingCard(),
        const SizedBox(height: 16),
        _buildPaymentCard(),
      ],
    );
  }

  // ── Wide (tablet/desktop) layout: two columns side by side ──
  Widget _buildWideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _buildProductCard(),
              const SizedBox(height: 16),
              _buildPricingCard(),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(flex: 4, child: _buildPaymentCard()),
      ],
    );
  }

  Widget _buildProductCard() {
    return _SimpleSectionCard(
      icon: Icons.inventory_2_outlined,
      title: 'Product Details',
      iconColor: AppTheme.purple,
      child: Column(
        children: [
          _SimpleField(
            label: 'Supplier Name',
            controller: _supplierCtrl,
            icon: Icons.business_outlined,
            hint: 'e.g. Ahmed Steel Works',
            validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 16),
          StreamBuilder<List<String>>(
            stream: SimplePurchaseService.productsStream(),
            builder: (ctx, snap) {
              final streamProducts = snap.data ?? [];
              final merged = [
                ...streamProducts,
                ..._localProducts.where((p) => !streamProducts.contains(p)),
              ]..sort();

              final safeSelected =
                  (_selectedProduct != null &&
                      merged.contains(_selectedProduct))
                  ? _selectedProduct
                  : null;

              return _SimpleProductDropdown(
                products: merged,
                selected: safeSelected,
                showCustomField: _showCustomField,
                customCtrl: _customProdCtrl,
                onSelected: (v) {
                  if (v == '__custom__') {
                    setState(() {
                      _showCustomField = true;
                      _selectedProduct = null;
                    });
                  } else {
                    setState(() {
                      _showCustomField = false;
                      _selectedProduct = v;
                    });
                  }
                },
                onAddCustom: () async {
                  final name = _customProdCtrl.text.trim();
                  if (name.isEmpty) return;
                  setState(() {
                    if (!_localProducts.contains(name)) {
                      _localProducts.add(name);
                    }
                    _selectedProduct = name;
                    _showCustomField = false;
                    _customProdCtrl.clear();
                  });
                  await SimplePurchaseService.addProduct(name);
                },
                onCancelCustom: () => setState(() {
                  _showCustomField = false;
                  _customProdCtrl.clear();
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPricingCard() {
    return _SimpleSectionCard(
      icon: Icons.attach_money_rounded,
      title: 'Pricing & Quantity',
      iconColor: AppTheme.success,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SimpleField(
                  label: 'Quantity',
                  controller: _qtyCtrl,
                  icon: Icons.format_list_numbered,
                  hint: '0',
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (double.tryParse(v) == null) return 'Invalid number';
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SimpleField(
                  label: 'Price per Unit (₨)',
                  controller: _priceCtrl,
                  icon: Icons.paid_outlined,
                  hint: '0.00',
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (double.tryParse(v) == null) return 'Invalid number';
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SimpleTotalBox(total: _total),
          const SizedBox(height: 16),
          _SimpleDatePicker(date: _date, onTap: _pickDate),
        ],
      ),
    );
  }

  Widget _buildPaymentCard() {
    return _SimpleSectionCard(
      icon: Icons.payment_outlined,
      title: 'Payment & Notes',
      iconColor: AppTheme.warning,
      child: Column(
        children: [
          _SimplePaymentMethodSelector(
            selected: _paymentMethod,
            onChanged: (v) => setState(() => _paymentMethod = v),
          ),
          const SizedBox(height: 16),
          _SimpleField(
            label: 'Notes (Optional)',
            controller: _notesCtrl,
            icon: Icons.notes_outlined,
            hint: 'Additional information...',
            maxLines: 3,
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// REUSABLE SUB-WIDGETS (renamed to avoid collisions across files)
// ════════════════════════════════════════════════════════════

class _SimpleSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color iconColor;
  final Widget child;
  const _SimpleSectionCard({
    required this.icon,
    required this.title,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: iconColor, size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textDark,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF0F2F5)),
          Padding(padding: const EdgeInsets.all(20), child: child),
        ],
      ),
    );
  }
}

class _SimpleField extends StatelessWidget {
  final String label, hint;
  final TextEditingController controller;
  final IconData icon;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final int maxLines;

  const _SimpleField({
    required this.label,
    required this.controller,
    required this.icon,
    required this.hint,
    this.keyboard,
    this.validator,
    this.onChanged,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMid,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          validator: validator,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppTheme.textLight, fontSize: 14),
            prefixIcon: Icon(icon, color: AppTheme.accent, size: 20),
          ),
        ),
      ],
    );
  }
}

class _SimpleTotalBox extends StatelessWidget {
  final double total;
  const _SimpleTotalBox({required this.total});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_US');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.accent.withOpacity(0.08),
            AppTheme.accent.withOpacity(0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.accent.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.accent.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calculate_outlined,
              color: AppTheme.accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TOTAL PURCHASE AMOUNT',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textLight,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '₨ ${fmt.format(total)}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.accent,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimpleDatePicker extends StatelessWidget {
  final DateTime date;
  final VoidCallback onTap;
  const _SimpleDatePicker({required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              color: AppTheme.accent,
              size: 20,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Purchase Date',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textLight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat('dd MMM yyyy').format(date),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
              ],
            ),
            const Spacer(),
            const Icon(Icons.keyboard_arrow_down, color: AppTheme.textLight),
          ],
        ),
      ),
    );
  }
}

class _SimplePaymentMethodSelector extends StatelessWidget {
  final String selected;
  final void Function(String) onChanged;
  const _SimplePaymentMethodSelector({
    required this.selected,
    required this.onChanged,
  });

  static const methods = [
    'Cash',
    'Bank Transfer',
    'Credit',
    'Cheque',
    'Online',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Payment Method',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMid,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: methods.map((m) {
            final active = m == selected;
            return GestureDetector(
              onTap: () => onChanged(m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: active ? AppTheme.accent : AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active ? AppTheme.accent : Colors.grey.shade200,
                  ),
                ),
                child: Text(
                  m,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppTheme.textMid,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _SimpleProductDropdown extends StatelessWidget {
  final List<String> products;
  final String? selected;
  final bool showCustomField;
  final TextEditingController customCtrl;
  final void Function(String?) onSelected;
  final VoidCallback onAddCustom;
  final VoidCallback onCancelCustom;

  const _SimpleProductDropdown({
    required this.products,
    required this.selected,
    required this.showCustomField,
    required this.customCtrl,
    required this.onSelected,
    required this.onAddCustom,
    required this.onCancelCustom,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Product Name',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMid,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: showCustomField
                  ? null
                  : (selected != null && products.contains(selected))
                  ? selected
                  : null,
              isExpanded: true,
              hint: const Text(
                'Select product',
                style: TextStyle(color: AppTheme.textLight, fontSize: 14),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down,
                color: AppTheme.accent,
              ),
              items: [
                ...products.map(
                  (p) => DropdownMenuItem(
                    value: p,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          color: AppTheme.accent,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            p,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppTheme.textDark,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: '__custom__',
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppTheme.accent.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add,
                          color: AppTheme.accent,
                          size: 14,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Add New Product',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppTheme.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: onSelected,
            ),
          ),
        ),
        if (showCustomField) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFD54F)),
            ),
            child: Column(
              children: [
                TextFormField(
                  controller: customCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Steel Rod 12mm',
                    prefixIcon: Icon(
                      Icons.add_box_outlined,
                      color: AppTheme.accent,
                      size: 20,
                    ),
                    labelText: 'New Product Name',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onCancelCustom,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.textMid,
                          side: BorderSide(color: Colors.grey.shade300),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onAddCustom,
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ── Save button with built-in saving state ────────────────────
class _SimpleSaveButton extends StatelessWidget {
  final bool saving;
  final VoidCallback onPressed;
  const _SimpleSaveButton({required this.saving, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: saving ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.accent,
          disabledBackgroundColor: AppTheme.accent.withOpacity(0.4),
        ),
        child: saving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.save_alt_rounded, size: 20),
                  SizedBox(width: 8),
                  Text('Save Purchase'),
                ],
              ),
      ),
    );
  }
}

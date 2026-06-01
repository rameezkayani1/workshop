// // ============================================================
// // screens/purchase_screen.dart
// // Professional Purchase Entry Screen
// // Fixes:
// //   1. Product dropdown remembers last used product (pre-selected)
// //   2. Size section shows all 3 rows always (Diameter, Thickness, Length)
// // ============================================================

// import 'package:flutter/material.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:intl/intl.dart';

// import '../main.dart'; // AppTheme

// // ── Firebase service ─────────────────────────────────────────
// class PurchaseService {
//   static final _db = FirebaseFirestore.instance;
//   static String get _uid => FirebaseAuth.instance.currentUser!.uid;

//   /// Fetch product list from Firestore
//   static Stream<List<String>> productsStream() {
//     return _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('products')
//         .orderBy('name')
//         .snapshots()
//         .map((s) => s.docs.map((d) => d['name'] as String).toList());
//   }

//   /// Get the last used product name from the most recent purchase
//   static Future<String?> getLastUsedProduct() async {
//     try {
//       final snap = await _db
//           .collection('workshops')
//           .doc(_uid)
//           .collection('purchases')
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
//   static Future<void> savePurchase({
//     required String productName,
//     required String supplierName,
//     required int quantity,
//     required double pricePerUnit,
//     required String paymentMethod,
//     required String notes,
//     required DateTime date,
//     // All three size fields saved independently
//     String? diameterUnit,
//     double? diameterValue,
//     String? thicknessUnit,
//     double? thicknessValue,
//     String? lengthUnit,
//     double? lengthValue,
//   }) async {
//     final total = quantity * pricePerUnit;
//     final dateKey = DateFormat('yyyy-MM-dd').format(date);
//     final now = Timestamp.now();

//     final workshopRef = _db.collection('workshops').doc(_uid);
//     final purchaseRef = workshopRef.collection('purchases').doc();
//     final summaryRef = workshopRef.collection('dailySummary').doc(dateKey);
//     final stockDocId = productName.toLowerCase().replaceAll(
//       RegExp(r'[^a-z0-9]'),
//       '_',
//     );
//     final stockRef = workshopRef.collection('stock').doc(stockDocId);

//     await _db.runTransaction((txn) async {
//       // ── READ PHASE ────────────────────────────────────────
//       final stockSnap = await txn.get(stockRef);
//       final summarySnap = await txn.get(summaryRef);

//       final existingQty = stockSnap.exists
//           ? ((stockSnap.data()!['quantity'] as num?)?.toInt() ?? 0)
//           : 0;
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

//       // 1. Purchase record (all 3 size fields stored)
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
//         'diameterUnit': diameterUnit,
//         'diameterValue': diameterValue,
//         'thicknessUnit': thicknessUnit,
//         'thicknessValue': thicknessValue,
//         'lengthUnit': lengthUnit,
//         'lengthValue': lengthValue,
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

// // ── Purchase Screen ──────────────────────────────────────────
// class PurchaseScreen extends StatefulWidget {
//   const PurchaseScreen({Key? key}) : super(key: key);

//   @override
//   State<PurchaseScreen> createState() => _PurchaseScreenState();
// }

// class _PurchaseScreenState extends State<PurchaseScreen> {
//   final _formKey = GlobalKey<FormState>();
//   final _supplierCtrl = TextEditingController();
//   final _qtyCtrl = TextEditingController();
//   final _priceCtrl = TextEditingController();
//   final _notesCtrl = TextEditingController();
//   final _customProdCtrl = TextEditingController();

//   // ── Three independent size controllers ──
//   final _diamCtrl = TextEditingController(); // Diameter value
//   final _thickCtrl = TextEditingController(); // Thickness value
//   final _lenCtrl = TextEditingController(); // Length value

//   String? _diamUnit = 'mm'; // default unit
//   String? _thickUnit = 'suter'; // default unit
//   String? _lenUnit = 'inch'; // default unit

//   DateTime _date = DateTime.now();
//   String? _selectedProduct; // currently selected product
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

//   /// FIX 1: Pre-select the last used product so user doesn't start from blank
//   Future<void> _prefillLastProduct() async {
//     final last = await PurchaseService.getLastUsedProduct();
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
//     _diamCtrl.dispose();
//     _thickCtrl.dispose();
//     _lenCtrl.dispose();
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
//       await PurchaseService.savePurchase(
//         productName: _selectedProduct!,
//         supplierName: _supplierCtrl.text.trim(),
//         quantity: int.parse(_qtyCtrl.text.trim()),
//         pricePerUnit: double.parse(_priceCtrl.text.trim()),
//         paymentMethod: _paymentMethod,
//         notes: _notesCtrl.text.trim(),
//         date: _date,
//         diameterUnit: _diamUnit,
//         diameterValue: double.tryParse(_diamCtrl.text),
//         thicknessUnit: _thickUnit,
//         thicknessValue: double.tryParse(_thickCtrl.text),
//         lengthUnit: _lenUnit,
//         lengthValue: double.tryParse(_lenCtrl.text),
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
//         title: const Text('Add Purchase'),
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: SafeArea(
//         child: Column(
//           children: [
//             const _StepIndicator(
//               current: 1,
//               total: 3,
//               labels: ['Product', 'Pricing', 'Payment'],
//             ),
//             Expanded(
//               child: Form(
//                 key: _formKey,
//                 child: ListView(
//                   padding: const EdgeInsets.all(16),
//                   children: [
//                     // ── Section 1: Product Details ────────────────
//                     _SectionCard(
//                       icon: Icons.inventory_2_outlined,
//                       title: 'Product Details',
//                       iconColor: AppTheme.purple,
//                       child: Column(
//                         children: [
//                           // Supplier name
//                           _ProField(
//                             label: 'Supplier Name',
//                             controller: _supplierCtrl,
//                             icon: Icons.business_outlined,
//                             hint: 'e.g. Ahmed Steel Works',
//                             validator: (v) =>
//                                 (v == null || v.isEmpty) ? 'Required' : null,
//                           ),
//                           const SizedBox(height: 16),

//                           // Product dropdown — live from Firestore + local buffer
//                           StreamBuilder<List<String>>(
//                             stream: PurchaseService.productsStream(),
//                             builder: (ctx, snap) {
//                               final streamProducts = snap.data ?? [];
//                               // Merge stream + local buffer, deduplicated and sorted
//                               final merged = [
//                                 ...streamProducts,
//                                 ..._localProducts.where(
//                                   (p) => !streamProducts.contains(p),
//                                 ),
//                               ]..sort();

//                               // Safety guard — never pass a value not in items list
//                               final safeSelected =
//                                   (_selectedProduct != null &&
//                                       merged.contains(_selectedProduct))
//                                   ? _selectedProduct
//                                   : null;

//                               return _ProductDropdown(
//                                 products: merged,
//                                 selected: safeSelected,
//                                 showCustomField: _showCustomField,
//                                 customCtrl: _customProdCtrl,
//                                 onSelected: (v) {
//                                   if (v == '__custom__') {
//                                     setState(() {
//                                       _showCustomField = true;
//                                       _selectedProduct = null;
//                                     });
//                                   } else {
//                                     setState(() {
//                                       _showCustomField = false;
//                                       _selectedProduct = v;
//                                     });
//                                   }
//                                 },
//                                 onAddCustom: () async {
//                                   final name = _customProdCtrl.text.trim();
//                                   if (name.isEmpty) return;
//                                   setState(() {
//                                     if (!_localProducts.contains(name))
//                                       _localProducts.add(name);
//                                     _selectedProduct = name;
//                                     _showCustomField = false;
//                                     _customProdCtrl.clear();
//                                   });
//                                   await PurchaseService.addProduct(name);
//                                 },
//                                 onCancelCustom: () => setState(() {
//                                   _showCustomField = false;
//                                   _customProdCtrl.clear();
//                                 }),
//                               );
//                             },
//                           ),
//                           const SizedBox(height: 16),

//                           // FIX 2: All 3 size rows always visible
//                           _SizeSection(
//                             diamCtrl: _diamCtrl,
//                             thickCtrl: _thickCtrl,
//                             lenCtrl: _lenCtrl,
//                             diamUnit: _diamUnit,
//                             thickUnit: _thickUnit,
//                             lenUnit: _lenUnit,
//                             onDiamUnitChanged: (v) =>
//                                 setState(() => _diamUnit = v),
//                             onThickUnitChanged: (v) =>
//                                 setState(() => _thickUnit = v),
//                             onLenUnitChanged: (v) =>
//                                 setState(() => _lenUnit = v),
//                           ),
//                         ],
//                       ),
//                     ),
//                     const SizedBox(height: 16),

//                     // ── Section 2: Pricing & Quantity ─────────────
//                     _SectionCard(
//                       icon: Icons.attach_money_rounded,
//                       title: 'Pricing & Quantity',
//                       iconColor: AppTheme.success,
//                       child: Column(
//                         children: [
//                           Row(
//                             children: [
//                               Expanded(
//                                 child: _ProField(
//                                   label: 'Quantity',
//                                   controller: _qtyCtrl,
//                                   icon: Icons.format_list_numbered,
//                                   hint: '0',
//                                   keyboard: TextInputType.number,
//                                   validator: (v) {
//                                     if (v == null || v.isEmpty)
//                                       return 'Required';
//                                     if (int.tryParse(v) == null)
//                                       return 'Invalid number';
//                                     return null;
//                                   },
//                                   onChanged: (_) => setState(() {}),
//                                 ),
//                               ),
//                               const SizedBox(width: 12),
//                               Expanded(
//                                 child: _ProField(
//                                   label: 'Price per Unit (₨)',
//                                   controller: _priceCtrl,
//                                   icon: Icons.paid_outlined,
//                                   hint: '0.00',
//                                   keyboard:
//                                       const TextInputType.numberWithOptions(
//                                         decimal: true,
//                                       ),
//                                   validator: (v) {
//                                     if (v == null || v.isEmpty)
//                                       return 'Required';
//                                     if (double.tryParse(v) == null)
//                                       return 'Invalid number';
//                                     return null;
//                                   },
//                                   onChanged: (_) => setState(() {}),
//                                 ),
//                               ),
//                             ],
//                           ),
//                           const SizedBox(height: 16),
//                           _TotalBox(total: _total),
//                           const SizedBox(height: 16),
//                           _DatePicker(date: _date, onTap: _pickDate),
//                         ],
//                       ),
//                     ),
//                     const SizedBox(height: 16),

//                     // ── Section 3: Payment & Notes ────────────────
//                     _SectionCard(
//                       icon: Icons.payment_outlined,
//                       title: 'Payment & Notes',
//                       iconColor: AppTheme.warning,
//                       child: Column(
//                         children: [
//                           _PaymentMethodSelector(
//                             selected: _paymentMethod,
//                             onChanged: (v) =>
//                                 setState(() => _paymentMethod = v),
//                           ),
//                           const SizedBox(height: 16),
//                           _ProField(
//                             label: 'Notes (Optional)',
//                             controller: _notesCtrl,
//                             icon: Icons.notes_outlined,
//                             hint: 'Additional information...',
//                             maxLines: 3,
//                           ),
//                         ],
//                       ),
//                     ),
//                     const SizedBox(height: 24),

//                     // Save button
//                     SizedBox(
//                       width: double.infinity,
//                       height: 56,
//                       child: ElevatedButton(
//                         onPressed: _saving ? null : _save,
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: AppTheme.accent,
//                           disabledBackgroundColor: AppTheme.accent.withOpacity(
//                             0.4,
//                           ),
//                         ),
//                         child: _saving
//                             ? const SizedBox(
//                                 width: 22,
//                                 height: 22,
//                                 child: CircularProgressIndicator(
//                                   color: Colors.white,
//                                   strokeWidth: 2.5,
//                                 ),
//                               )
//                             : const Row(
//                                 mainAxisAlignment: MainAxisAlignment.center,
//                                 children: [
//                                   Icon(Icons.save_alt_rounded, size: 20),
//                                   SizedBox(width: 8),
//                                   Text('Save Purchase'),
//                                 ],
//                               ),
//                       ),
//                     ),
//                     const SizedBox(height: 20),
//                   ],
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
// // SIZE SECTION — FIX: all 3 rows always visible
// // Diameter / Thickness / Length each have their own
// // unit dropdown + value text field, independent of each other
// // ════════════════════════════════════════════════════════════
// class _SizeSection extends StatelessWidget {
//   final TextEditingController diamCtrl, thickCtrl, lenCtrl;
//   final String? diamUnit, thickUnit, lenUnit;
//   final void Function(String?) onDiamUnitChanged;
//   final void Function(String?) onThickUnitChanged;
//   final void Function(String?) onLenUnitChanged;

//   const _SizeSection({
//     required this.diamCtrl,
//     required this.thickCtrl,
//     required this.lenCtrl,
//     required this.diamUnit,
//     required this.thickUnit,
//     required this.lenUnit,
//     required this.onDiamUnitChanged,
//     required this.onThickUnitChanged,
//     required this.onLenUnitChanged,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: AppTheme.surface,
//         borderRadius: BorderRadius.circular(14),
//         border: Border.all(color: Colors.grey.shade200),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           // Header
//           Row(
//             children: [
//               const Icon(Icons.straighten, color: AppTheme.textLight, size: 16),
//               const SizedBox(width: 6),
//               const Text(
//                 'Size / Specification',
//                 style: TextStyle(
//                   fontSize: 13,
//                   fontWeight: FontWeight.w700,
//                   color: AppTheme.textMid,
//                 ),
//               ),
//               const SizedBox(width: 6),
//               Container(
//                 padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
//                 decoration: BoxDecoration(
//                   color: AppTheme.accent.withOpacity(0.1),
//                   borderRadius: BorderRadius.circular(6),
//                 ),
//                 child: const Text(
//                   'Optional',
//                   style: TextStyle(
//                     fontSize: 10,
//                     color: AppTheme.accent,
//                     fontWeight: FontWeight.w700,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 14),

//           // Row 1 — Diameter
//           _SizeRow(
//             icon: Icons.circle_outlined,
//             label: 'Diameter',
//             controller: diamCtrl,
//             selectedUnit: diamUnit,
//             units: const ['mm', 'inch'],
//             onUnitChanged: onDiamUnitChanged,
//             accentColor: const Color(0xFF8B5CF6), // purple
//           ),
//           const SizedBox(height: 12),

//           // Row 2 — Thickness
//           _SizeRow(
//             icon: Icons.layers_outlined,
//             label: 'Thickness',
//             controller: thickCtrl,
//             selectedUnit: thickUnit,
//             units: const ['suter', 'mm'],
//             onUnitChanged: onThickUnitChanged,
//             accentColor: const Color(0xFF0EA5E9), // blue
//           ),
//           const SizedBox(height: 12),

//           // Row 3 — Length
//           _SizeRow(
//             icon: Icons.height_rounded,
//             label: 'Length',
//             controller: lenCtrl,
//             selectedUnit: lenUnit,
//             units: const ['inch', 'foot'],
//             onUnitChanged: onLenUnitChanged,
//             accentColor: const Color(0xFF10B981), // green
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ── Single size row (label + unit dropdown + value field) ────
// class _SizeRow extends StatelessWidget {
//   final IconData icon;
//   final String label;
//   final TextEditingController controller;
//   final String? selectedUnit;
//   final List<String> units;
//   final void Function(String?) onUnitChanged;
//   final Color accentColor;

//   const _SizeRow({
//     required this.icon,
//     required this.label,
//     required this.controller,
//     required this.selectedUnit,
//     required this.units,
//     required this.onUnitChanged,
//     required this.accentColor,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         // Label with icon
//         SizedBox(
//           width: 100,
//           child: Row(
//             children: [
//               Container(
//                 padding: const EdgeInsets.all(6),
//                 decoration: BoxDecoration(
//                   color: accentColor.withOpacity(0.1),
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 child: Icon(icon, color: accentColor, size: 15),
//               ),
//               const SizedBox(width: 7),
//               Text(
//                 label,
//                 style: TextStyle(
//                   fontSize: 12,
//                   fontWeight: FontWeight.w700,
//                   color: accentColor,
//                 ),
//               ),
//             ],
//           ),
//         ),
//         const SizedBox(width: 8),

//         // Unit dropdown
//         Expanded(
//           flex: 2,
//           child: Container(
//             height: 44,
//             decoration: BoxDecoration(
//               color: Colors.white,
//               borderRadius: BorderRadius.circular(10),
//               border: Border.all(color: Colors.grey.shade200),
//             ),
//             padding: const EdgeInsets.symmetric(horizontal: 10),
//             child: DropdownButtonHideUnderline(
//               child: DropdownButton<String>(
//                 value: selectedUnit,
//                 isExpanded: true,
//                 icon: Icon(
//                   Icons.keyboard_arrow_down,
//                   color: accentColor,
//                   size: 18,
//                 ),
//                 style: TextStyle(
//                   fontSize: 12,
//                   fontWeight: FontWeight.w700,
//                   color: accentColor,
//                 ),
//                 items: units
//                     .map(
//                       (u) => DropdownMenuItem(
//                         value: u,
//                         child: Text(
//                           u,
//                           style: TextStyle(
//                             fontSize: 12,
//                             fontWeight: FontWeight.w700,
//                             color: accentColor,
//                           ),
//                         ),
//                       ),
//                     )
//                     .toList(),
//                 onChanged: onUnitChanged,
//               ),
//             ),
//           ),
//         ),
//         const SizedBox(width: 8),

//         // Value text field
//         Expanded(
//           flex: 3,
//           child: SizedBox(
//             height: 44,
//             child: TextFormField(
//               controller: controller,
//               keyboardType: const TextInputType.numberWithOptions(
//                 decimal: true,
//               ),
//               style: const TextStyle(
//                 fontSize: 13,
//                 fontWeight: FontWeight.w600,
//                 color: AppTheme.textDark,
//               ),
//               decoration: InputDecoration(
//                 hintText: 'Enter value',
//                 hintStyle: const TextStyle(
//                   fontSize: 12,
//                   color: AppTheme.textLight,
//                 ),
//                 contentPadding: const EdgeInsets.symmetric(
//                   horizontal: 12,
//                   vertical: 12,
//                 ),
//                 filled: true,
//                 fillColor: Colors.white,
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(10),
//                   borderSide: BorderSide(color: Colors.grey.shade200),
//                 ),
//                 enabledBorder: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(10),
//                   borderSide: BorderSide(color: Colors.grey.shade200),
//                 ),
//                 focusedBorder: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(10),
//                   borderSide: BorderSide(color: accentColor, width: 2),
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ],
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // REUSABLE SUB-WIDGETS
// // ════════════════════════════════════════════════════════════

// class _StepIndicator extends StatelessWidget {
//   final int current, total;
//   final List<String> labels;
//   const _StepIndicator({
//     required this.current,
//     required this.total,
//     required this.labels,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       color: AppTheme.primary,
//       padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
//       child: Row(
//         children: List.generate(total, (i) {
//           final active = i < current;
//           return Expanded(
//             child: Column(
//               children: [
//                 Row(
//                   children: [
//                     if (i > 0)
//                       Expanded(
//                         child: Container(
//                           height: 2,
//                           color: active
//                               ? AppTheme.accent
//                               : Colors.white.withOpacity(0.2),
//                         ),
//                       ),
//                     Container(
//                       width: 28,
//                       height: 28,
//                       decoration: BoxDecoration(
//                         shape: BoxShape.circle,
//                         color: active
//                             ? AppTheme.accent
//                             : Colors.white.withOpacity(0.15),
//                         border: i + 1 == current
//                             ? Border.all(color: AppTheme.accent, width: 2)
//                             : null,
//                       ),
//                       child: Center(
//                         child: active
//                             ? const Icon(
//                                 Icons.check,
//                                 size: 14,
//                                 color: Colors.white,
//                               )
//                             : Text(
//                                 '${i + 1}',
//                                 style: TextStyle(
//                                   fontSize: 12,
//                                   fontWeight: FontWeight.w700,
//                                   color: i + 1 == current
//                                       ? AppTheme.accent
//                                       : Colors.white.withOpacity(0.5),
//                                 ),
//                               ),
//                       ),
//                     ),
//                     if (i < total - 1)
//                       Expanded(
//                         child: Container(
//                           height: 2,
//                           color: Colors.white.withOpacity(0.2),
//                         ),
//                       ),
//                   ],
//                 ),
//                 const SizedBox(height: 4),
//                 Text(
//                   labels[i],
//                   style: TextStyle(
//                     fontSize: 9,
//                     fontWeight: FontWeight.w600,
//                     color: active
//                         ? AppTheme.accent
//                         : Colors.white.withOpacity(0.4),
//                   ),
//                 ),
//               ],
//             ),
//           );
//         }),
//       ),
//     );
//   }
// }

// class _SectionCard extends StatelessWidget {
//   final IconData icon;
//   final String title;
//   final Color iconColor;
//   final Widget child;
//   const _SectionCard({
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

// class _ProField extends StatelessWidget {
//   final String label, hint;
//   final TextEditingController controller;
//   final IconData icon;
//   final TextInputType? keyboard;
//   final String? Function(String?)? validator;
//   final void Function(String)? onChanged;
//   final int maxLines;

//   const _ProField({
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

// class _TotalBox extends StatelessWidget {
//   final double total;
//   const _TotalBox({required this.total});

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

// class _DatePicker extends StatelessWidget {
//   final DateTime date;
//   final VoidCallback onTap;
//   const _DatePicker({required this.date, required this.onTap});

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

// class _PaymentMethodSelector extends StatelessWidget {
//   final String selected;
//   final void Function(String) onChanged;
//   const _PaymentMethodSelector({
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

// class _ProductDropdown extends StatelessWidget {
//   final List<String> products;
//   final String? selected;
//   final bool showCustomField;
//   final TextEditingController customCtrl;
//   final void Function(String?) onSelected;
//   final VoidCallback onAddCustom;
//   final VoidCallback onCancelCustom;

//   const _ProductDropdown({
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
//               // Safety: value must exist in items list or be null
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
// ============================================================
// screens/purchase_screen.dart
// Professional Purchase Entry Screen
// Fixes:
//   1. Product dropdown remembers last used product (pre-selected)
//   2. Size section shows all 3 rows always (Diameter, Thickness, Length)
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../main.dart'; // AppTheme

// ── Firebase service ─────────────────────────────────────────
class PurchaseService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Fetch product list from Firestore
  static Stream<List<String>> productsStream() {
    return _db
        .collection('workshops')
        .doc(_uid)
        .collection('products')
        .orderBy('name')
        .snapshots()
        .map((s) => s.docs.map((d) => d['name'] as String).toList());
  }

  /// Get the last used product name from the most recent purchase
  static Future<String?> getLastUsedProduct() async {
    try {
      final snap = await _db
          .collection('workshops')
          .doc(_uid)
          .collection('purchases')
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return snap.docs.first['productName'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Add a new custom product
  static Future<void> addProduct(String name) async {
    await _db.collection('workshops').doc(_uid).collection('products').add({
      'name': name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Save purchase + update stock + update daily summary (Firestore transaction)
  static Future<void> savePurchase({
    required String productName,
    required String supplierName,
    required int quantity,
    required double pricePerUnit,
    required String paymentMethod,
    required String notes,
    required DateTime date,
    // All three size fields saved independently
    String? diameterUnit,
    double? diameterValue,
    String? thicknessUnit,
    double? thicknessValue,
    String? lengthUnit,
    double? lengthValue,
  }) async {
    final total = quantity * pricePerUnit;
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final now = Timestamp.now();

    final workshopRef = _db.collection('workshops').doc(_uid);
    final purchaseRef = workshopRef.collection('purchases').doc();
    final summaryRef = workshopRef.collection('dailySummary').doc(dateKey);
    final stockDocId = productName.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '_',
    );
    final stockRef = workshopRef.collection('stock').doc(stockDocId);

    await _db.runTransaction((txn) async {
      // ── READ PHASE ────────────────────────────────────────
      final stockSnap = await txn.get(stockRef);
      final summarySnap = await txn.get(summaryRef);

      final existingQty = stockSnap.exists
          ? ((stockSnap.data()!['quantity'] as num?)?.toInt() ?? 0)
          : 0;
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

      // 1. Purchase record (all 3 size fields stored)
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
        'diameterUnit': diameterUnit,
        'diameterValue': diameterValue,
        'thicknessUnit': thicknessUnit,
        'thicknessValue': thicknessValue,
        'lengthUnit': lengthUnit,
        'lengthValue': lengthValue,
        'createdAt': now,
      });

      // 2. Stock — always write latest size specs alongside qty/price
      if (stockSnap.exists) {
        txn.update(stockRef, {
          'quantity': existingQty + quantity,
          'lastPurchasePrice': pricePerUnit,
          'updatedAt': now,
          // Overwrite sizes with the latest purchase values
          'diameterValue': diameterValue,
          'diameterUnit': diameterUnit,
          'thicknessValue': thicknessValue,
          'thicknessUnit': thicknessUnit,
          'lengthValue': lengthValue,
          'lengthUnit': lengthUnit,
        });
      } else {
        txn.set(stockRef, {
          'productName': productName,
          'quantity': quantity,
          'lastPurchasePrice': pricePerUnit,
          'salePrice': 0.0,
          // Size specs
          'diameterValue': diameterValue,
          'diameterUnit': diameterUnit,
          'thicknessValue': thicknessValue,
          'thicknessUnit': thicknessUnit,
          'lengthValue': lengthValue,
          'lengthUnit': lengthUnit,
          'createdAt': now,
          'updatedAt': now,
        });
      }

      // 3. Daily summary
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

// ── Purchase Screen ──────────────────────────────────────────
class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({Key? key}) : super(key: key);

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _customProdCtrl = TextEditingController();

  // ── Three independent size controllers ──
  final _diamCtrl = TextEditingController(); // Diameter value
  final _thickCtrl = TextEditingController(); // Thickness value
  final _lenCtrl = TextEditingController(); // Length value

  String? _diamUnit = 'mm'; // default unit
  String? _thickUnit = 'suter'; // default unit
  String? _lenUnit = 'inch'; // default unit

  DateTime _date = DateTime.now();
  String? _selectedProduct; // currently selected product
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

  /// FIX 1: Pre-select the last used product so user doesn't start from blank
  Future<void> _prefillLastProduct() async {
    final last = await PurchaseService.getLastUsedProduct();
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
    _diamCtrl.dispose();
    _thickCtrl.dispose();
    _lenCtrl.dispose();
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
      await PurchaseService.savePurchase(
        productName: _selectedProduct!,
        supplierName: _supplierCtrl.text.trim(),
        quantity: int.parse(_qtyCtrl.text.trim()),
        pricePerUnit: double.parse(_priceCtrl.text.trim()),
        paymentMethod: _paymentMethod,
        notes: _notesCtrl.text.trim(),
        date: _date,
        diameterUnit: _diamUnit,
        diameterValue: double.tryParse(_diamCtrl.text),
        thicknessUnit: _thickUnit,
        thicknessValue: double.tryParse(_thickCtrl.text),
        lengthUnit: _lenUnit,
        lengthValue: double.tryParse(_lenCtrl.text),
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
        title: const Text('Add Purchase'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const _StepIndicator(
              current: 1,
              total: 3,
              labels: ['Product', 'Pricing', 'Payment'],
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // ── Section 1: Product Details ────────────────
                    _SectionCard(
                      icon: Icons.inventory_2_outlined,
                      title: 'Product Details',
                      iconColor: AppTheme.purple,
                      child: Column(
                        children: [
                          // Supplier name
                          _ProField(
                            label: 'Supplier Name',
                            controller: _supplierCtrl,
                            icon: Icons.business_outlined,
                            hint: 'e.g. Ahmed Steel Works',
                            validator: (v) =>
                                (v == null || v.isEmpty) ? 'Required' : null,
                          ),
                          const SizedBox(height: 16),

                          // Product dropdown — live from Firestore + local buffer
                          StreamBuilder<List<String>>(
                            stream: PurchaseService.productsStream(),
                            builder: (ctx, snap) {
                              final streamProducts = snap.data ?? [];
                              // Merge stream + local buffer, deduplicated and sorted
                              final merged = [
                                ...streamProducts,
                                ..._localProducts.where(
                                  (p) => !streamProducts.contains(p),
                                ),
                              ]..sort();

                              // Safety guard — never pass a value not in items list
                              final safeSelected =
                                  (_selectedProduct != null &&
                                      merged.contains(_selectedProduct))
                                  ? _selectedProduct
                                  : null;

                              return _ProductDropdown(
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
                                    if (!_localProducts.contains(name))
                                      _localProducts.add(name);
                                    _selectedProduct = name;
                                    _showCustomField = false;
                                    _customProdCtrl.clear();
                                  });
                                  await PurchaseService.addProduct(name);
                                },
                                onCancelCustom: () => setState(() {
                                  _showCustomField = false;
                                  _customProdCtrl.clear();
                                }),
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // FIX 2: All 3 size rows always visible
                          _SizeSection(
                            diamCtrl: _diamCtrl,
                            thickCtrl: _thickCtrl,
                            lenCtrl: _lenCtrl,
                            diamUnit: _diamUnit,
                            thickUnit: _thickUnit,
                            lenUnit: _lenUnit,
                            onDiamUnitChanged: (v) =>
                                setState(() => _diamUnit = v),
                            onThickUnitChanged: (v) =>
                                setState(() => _thickUnit = v),
                            onLenUnitChanged: (v) =>
                                setState(() => _lenUnit = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Section 2: Pricing & Quantity ─────────────
                    _SectionCard(
                      icon: Icons.attach_money_rounded,
                      title: 'Pricing & Quantity',
                      iconColor: AppTheme.success,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _ProField(
                                  label: 'Quantity',
                                  controller: _qtyCtrl,
                                  icon: Icons.format_list_numbered,
                                  hint: '0',
                                  keyboard: TextInputType.number,
                                  validator: (v) {
                                    if (v == null || v.isEmpty)
                                      return 'Required';
                                    if (int.tryParse(v) == null)
                                      return 'Invalid number';
                                    return null;
                                  },
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _ProField(
                                  label: 'Price per Unit (₨)',
                                  controller: _priceCtrl,
                                  icon: Icons.paid_outlined,
                                  hint: '0.00',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  validator: (v) {
                                    if (v == null || v.isEmpty)
                                      return 'Required';
                                    if (double.tryParse(v) == null)
                                      return 'Invalid number';
                                    return null;
                                  },
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _TotalBox(total: _total),
                          const SizedBox(height: 16),
                          _DatePicker(date: _date, onTap: _pickDate),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Section 3: Payment & Notes ────────────────
                    _SectionCard(
                      icon: Icons.payment_outlined,
                      title: 'Payment & Notes',
                      iconColor: AppTheme.warning,
                      child: Column(
                        children: [
                          _PaymentMethodSelector(
                            selected: _paymentMethod,
                            onChanged: (v) =>
                                setState(() => _paymentMethod = v),
                          ),
                          const SizedBox(height: 16),
                          _ProField(
                            label: 'Notes (Optional)',
                            controller: _notesCtrl,
                            icon: Icons.notes_outlined,
                            hint: 'Additional information...',
                            maxLines: 3,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Save button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accent,
                          disabledBackgroundColor: AppTheme.accent.withOpacity(
                            0.4,
                          ),
                        ),
                        child: _saving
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
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// SIZE SECTION — FIX: all 3 rows always visible
// Diameter / Thickness / Length each have their own
// unit dropdown + value text field, independent of each other
// ════════════════════════════════════════════════════════════
class _SizeSection extends StatelessWidget {
  final TextEditingController diamCtrl, thickCtrl, lenCtrl;
  final String? diamUnit, thickUnit, lenUnit;
  final void Function(String?) onDiamUnitChanged;
  final void Function(String?) onThickUnitChanged;
  final void Function(String?) onLenUnitChanged;

  const _SizeSection({
    required this.diamCtrl,
    required this.thickCtrl,
    required this.lenCtrl,
    required this.diamUnit,
    required this.thickUnit,
    required this.lenUnit,
    required this.onDiamUnitChanged,
    required this.onThickUnitChanged,
    required this.onLenUnitChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(Icons.straighten, color: AppTheme.textLight, size: 16),
              const SizedBox(width: 6),
              const Text(
                'Size / Specification',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMid,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Optional',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppTheme.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Row 1 — Diameter
          _SizeRow(
            icon: Icons.circle_outlined,
            label: 'Diameter',
            controller: diamCtrl,
            selectedUnit: diamUnit,
            units: const ['mm', 'inch'],
            onUnitChanged: onDiamUnitChanged,
            accentColor: const Color(0xFF8B5CF6), // purple
          ),
          const SizedBox(height: 12),

          // Row 2 — Thickness
          _SizeRow(
            icon: Icons.layers_outlined,
            label: 'Thickness',
            controller: thickCtrl,
            selectedUnit: thickUnit,
            units: const ['suter', 'mm'],
            onUnitChanged: onThickUnitChanged,
            accentColor: const Color(0xFF0EA5E9), // blue
          ),
          const SizedBox(height: 12),

          // Row 3 — Length
          _SizeRow(
            icon: Icons.height_rounded,
            label: 'Length',
            controller: lenCtrl,
            selectedUnit: lenUnit,
            units: const ['inch', 'foot'],
            onUnitChanged: onLenUnitChanged,
            accentColor: const Color(0xFF10B981), // green
          ),
        ],
      ),
    );
  }
}

// ── Single size row (label + unit dropdown + value field) ────
class _SizeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final TextEditingController controller;
  final String? selectedUnit;
  final List<String> units;
  final void Function(String?) onUnitChanged;
  final Color accentColor;

  const _SizeRow({
    required this.icon,
    required this.label,
    required this.controller,
    required this.selectedUnit,
    required this.units,
    required this.onUnitChanged,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Label with icon
        SizedBox(
          width: 100,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: accentColor, size: 15),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // Unit dropdown
        Expanded(
          flex: 2,
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedUnit,
                isExpanded: true,
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  color: accentColor,
                  size: 18,
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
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
                            color: accentColor,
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

        // Value text field
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 44,
            child: TextFormField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textDark,
              ),
              decoration: InputDecoration(
                hintText: 'Enter value',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textLight,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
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
                  borderSide: BorderSide(color: accentColor, width: 2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════
// REUSABLE SUB-WIDGETS
// ════════════════════════════════════════════════════════════

class _StepIndicator extends StatelessWidget {
  final int current, total;
  final List<String> labels;
  const _StepIndicator({
    required this.current,
    required this.total,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.primary,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Row(
        children: List.generate(total, (i) {
          final active = i < current;
          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    if (i > 0)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: active
                              ? AppTheme.accent
                              : Colors.white.withOpacity(0.2),
                        ),
                      ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active
                            ? AppTheme.accent
                            : Colors.white.withOpacity(0.15),
                        border: i + 1 == current
                            ? Border.all(color: AppTheme.accent, width: 2)
                            : null,
                      ),
                      child: Center(
                        child: active
                            ? const Icon(
                                Icons.check,
                                size: 14,
                                color: Colors.white,
                              )
                            : Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: i + 1 == current
                                      ? AppTheme.accent
                                      : Colors.white.withOpacity(0.5),
                                ),
                              ),
                      ),
                    ),
                    if (i < total - 1)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: Colors.white.withOpacity(0.2),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: active
                        ? AppTheme.accent
                        : Colors.white.withOpacity(0.4),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color iconColor;
  final Widget child;
  const _SectionCard({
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

class _ProField extends StatelessWidget {
  final String label, hint;
  final TextEditingController controller;
  final IconData icon;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final int maxLines;

  const _ProField({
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

class _TotalBox extends StatelessWidget {
  final double total;
  const _TotalBox({required this.total});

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

class _DatePicker extends StatelessWidget {
  final DateTime date;
  final VoidCallback onTap;
  const _DatePicker({required this.date, required this.onTap});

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

class _PaymentMethodSelector extends StatelessWidget {
  final String selected;
  final void Function(String) onChanged;
  const _PaymentMethodSelector({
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

class _ProductDropdown extends StatelessWidget {
  final List<String> products;
  final String? selected;
  final bool showCustomField;
  final TextEditingController customCtrl;
  final void Function(String?) onSelected;
  final VoidCallback onAddCustom;
  final VoidCallback onCancelCustom;

  const _ProductDropdown({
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
              // Safety: value must exist in items list or be null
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

// ============================================================
// screens/sale_screen.dart
// Professional Sale Entry Screen
//
// Features:
//   1. Toggle between Simple Sale and Full Sale modes
//   2. Auto-fetches product details from purchase data
//   3. Shows Diameter, Thickness, Length when in Full Sale mode
//   4. Fetches product details from database
//   5. Updates stock and daily summary
//   6. FIXED: Stock quantity check works for both Simple and Full modes
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../main.dart'; // AppTheme

// ════════════════════════════════════════════════════════════
// FIREBASE SERVICE - Sale
// ════════════════════════════════════════════════════════════

class SaleService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Get product details from stock (includes size specs for full products)
  static Future<Map<String, dynamic>?> getProductDetails(
    String productName, {
    bool isSimple = false,
  }) async {
    try {
      final stockDocId = productName.toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9]'),
        '_',
      );

      // Use the correct stock collection based on mode
      final collectionName = isSimple ? 'simpleStock' : 'stock';

      final stockDoc = await _db
          .collection('workshops')
          .doc(_uid)
          .collection(collectionName)
          .doc(stockDocId)
          .get();

      if (stockDoc.exists) {
        return stockDoc.data();
      }

      return null;
    } catch (e) {
      print('Error fetching product details: $e');
      return null;
    }
  }

  /// Save sale with transaction
  static Future<void> saveSale({
    required String productName,
    required String customerName,
    required double quantity,
    required double salePrice,
    required String paymentMethod,
    required String notes,
    required DateTime date,
    bool isSimple = false,
    String? diameterUnit,
    double? diameterValue,
    String? thicknessUnit,
    double? thicknessValue,
    String? lengthUnit,
    double? lengthValue,
  }) async {
    final total = quantity * salePrice;
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final now = Timestamp.now();

    final workshopRef = _db.collection('workshops').doc(_uid);
    final saleRef = workshopRef
        .collection(isSimple ? 'simpleSales' : 'sales')
        .doc();
    final summaryRef = workshopRef
        .collection(isSimple ? 'simpleDailySummary' : 'dailySummary')
        .doc(dateKey);

    final stockDocId = productName.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '_',
    );
    final stockRef = workshopRef
        .collection(isSimple ? 'simpleStock' : 'stock')
        .doc(stockDocId);

    await _db.runTransaction((txn) async {
      // ── READ PHASE ────────────────────────────────────────
      final stockSnap = await txn.get(stockRef);
      final summarySnap = await txn.get(summaryRef);

      final existingQty = stockSnap.exists
          ? ((stockSnap.data()!['quantity'] as num?)?.toDouble() ?? 0.0)
          : 0.0;

      // ✅ FIX: Better error message with available quantity
      if (existingQty < quantity) {
        throw Exception(
          'Insufficient stock.\nAvailable: $existingQty\nRequested: $quantity',
        );
      }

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

      // 1. Sale record
      final saleData = {
        'productName': productName,
        'customerName': customerName,
        'quantity': quantity,
        'salePrice': salePrice,
        'totalAmount': total,
        'paymentMethod': paymentMethod,
        'notes': notes,
        'date': Timestamp.fromDate(date),
        'dateKey': dateKey,
        'createdAt': now,
        'isSimple': isSimple,
      };

      // Add size fields for full sales
      if (!isSimple) {
        if (diameterUnit != null) saleData['diameterUnit'] = diameterUnit;
        if (diameterValue != null) saleData['diameterValue'] = diameterValue;
        if (thicknessUnit != null) saleData['thicknessUnit'] = thicknessUnit;
        if (thicknessValue != null) saleData['thicknessValue'] = thicknessValue;
        if (lengthUnit != null) saleData['lengthUnit'] = lengthUnit;
        if (lengthValue != null) saleData['lengthValue'] = lengthValue;
      }

      txn.set(saleRef, saleData);

      // 2. Stock - Reduce quantity
      if (stockSnap.exists) {
        txn.update(stockRef, {
          'quantity': existingQty - quantity,
          'updatedAt': now,
        });
      } else {
        throw Exception('Product not found in stock');
      }

      // 3. Daily summary
      txn.set(summaryRef, {
        'date': dateKey,
        'totalExpense': existingExpense,
        'netProfit': existingProfit + total,
        'totalSale': existingSale + total,
        'stockValue': existingStock - (quantity * salePrice),
      });
    });
  }
}

// ════════════════════════════════════════════════════════════
// MAIN SCREEN WIDGET
// ════════════════════════════════════════════════════════════

class SaleScreen extends StatefulWidget {
  const SaleScreen({Key? key}) : super(key: key);

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  // ── Controllers ──────────────────────────────────────────
  final _formKey = GlobalKey<FormState>();
  final _customerCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // ── State Variables ──────────────────────────────────────
  bool _isSimpleMode = false; // false = Full Sale, true = Simple Sale
  DateTime _date = DateTime.now();
  String? _selectedProduct;
  String _paymentMethod = 'Cash';
  bool _saving = false;

  // Product details fetched from database
  Map<String, dynamic>? _productDetails;
  bool _isLoadingDetails = false;

  // ── Computed Properties ──────────────────────────────────
  double get _total {
    final q = double.tryParse(_qtyCtrl.text) ?? 0;
    final p = double.tryParse(_priceCtrl.text) ?? 0;
    return q * p;
  }

  // ✅ FIX: Get stock quantity based on mode
  double get _currentStockQty {
    if (_productDetails != null) {
      return (_productDetails!['quantity'] as num?)?.toDouble() ?? 0;
    }
    return 0;
  }

  // ── Lifecycle ────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _prefillLastProduct();
  }

  @override
  void dispose() {
    _customerCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  // ── Helper Methods ──────────────────────────────────────

  /// ✅ FIX: Prefill last product based on mode
  Future<void> _prefillLastProduct() async {
    try {
      final collectionName = _isSimpleMode ? 'simpleSales' : 'sales';
      final snap = await FirebaseFirestore.instance
          .collection('workshops')
          .doc(FirebaseAuth.instance.currentUser!.uid)
          .collection(collectionName)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();

      if (snap.docs.isNotEmpty) {
        final product = snap.docs.first['productName'] as String?;
        if (product != null && mounted) {
          setState(() => _selectedProduct = product);
          await _fetchProductDetails(product);
        }
      }
    } catch (_) {}
  }

  /// ✅ FIX: Fetch product details with mode flag
  Future<void> _fetchProductDetails(String productName) async {
    if (productName.isEmpty) return;

    setState(() => _isLoadingDetails = true);
    try {
      final details = await SaleService.getProductDetails(
        productName,
        isSimple: _isSimpleMode,
      );
      setState(() {
        _productDetails = details;
        _isLoadingDetails = false;
      });
    } catch (e) {
      setState(() => _isLoadingDetails = false);
    }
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
    if (!_formKey.currentState!.validate()) {
      _showError('Please fix all validation errors.');
      return;
    }

    if (_selectedProduct == null) {
      _showError('Please select a product.');
      return;
    }

    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) {
      _showError('Quantity must be greater than 0.');
      return;
    }

    // ✅ FIX: Check stock availability using correct stock quantity
    final stockQty = _currentStockQty;
    if (qty > stockQty) {
      _showError('Insufficient stock.\nAvailable: $stockQty\nRequested: $qty');
      return;
    }

    setState(() => _saving = true);

    try {
      await SaleService.saveSale(
        productName: _selectedProduct!,
        customerName: _customerCtrl.text.trim(),
        quantity: qty,
        salePrice: double.parse(_priceCtrl.text.trim()),
        paymentMethod: _paymentMethod,
        notes: _notesCtrl.text.trim(),
        date: _date,
        isSimple: _isSimpleMode,
        // Size details for full sale
        diameterUnit: _productDetails?['diameterUnit'],
        diameterValue: _productDetails?['diameterValue'] as double?,
        thicknessUnit: _productDetails?['thicknessUnit'],
        thicknessValue: _productDetails?['thicknessValue'] as double?,
        lengthUnit: _productDetails?['lengthUnit'],
        lengthValue: _productDetails?['lengthValue'] as double?,
      );

      if (!mounted) return;
      _showSuccess();
      Navigator.pop(context);
    } catch (e) {
      _showError('Failed to save sale: $e');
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
            Text('Sale saved successfully!'),
          ],
        ),
        backgroundColor: AppTheme.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ── Build Methods ────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildModeToggle(),
              const SizedBox(height: 16),
              _buildProductSection(),
              const SizedBox(height: 16),
              _buildPricingSection(),
              const SizedBox(height: 16),
              _buildPaymentSection(),
              const SizedBox(height: 24),
              _buildSaveButton(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppTheme.primary,
      title: const Text('Add Sale'),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      elevation: 0,
    );
  }

  // ── Mode Toggle ────────────────────────────────────────────

  Widget _buildModeToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildToggleOption(
            label: 'NPL Sale',
            icon: Icons.inventory_2_outlined,
            isActive: !_isSimpleMode,
            onTap: () => setState(() {
              _isSimpleMode = false;
              _selectedProduct = null;
              _productDetails = null;
              _qtyCtrl.clear();
              _priceCtrl.clear();
              _prefillLastProduct();
            }),
          ),
          _buildToggleOption(
            label: 'Simple Sale',
            icon: Icons.shopping_cart_outlined,
            isActive: _isSimpleMode,
            onTap: () => setState(() {
              _isSimpleMode = true;
              _selectedProduct = null;
              _productDetails = null;
              _qtyCtrl.clear();
              _priceCtrl.clear();
              _prefillLastProduct();
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleOption({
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
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? AppTheme.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isActive ? Colors.white : AppTheme.textLight,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isActive ? Colors.white : AppTheme.textLight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Product Section ────────────────────────────────────────

  Widget _buildProductSection() {
    return _SectionCard(
      icon: Icons.inventory_2_outlined,
      title: _isSimpleMode ? 'Simple Product' : 'Product Details',
      iconColor: AppTheme.purple,
      child: Column(
        children: [
          _ProField(
            label: 'Customer Name',
            controller: _customerCtrl,
            icon: Icons.person_outlined,
            hint: 'e.g. John Doe',
            validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 16),
          _buildProductDropdown(),
          const SizedBox(height: 16),

          // ✅ FIX: Show stock info for both modes
          if (_selectedProduct != null && !_isLoadingDetails) _buildStockInfo(),

          // Show size details only in Full Sale mode
          if (!_isSimpleMode) ...[
            const SizedBox(height: 8),
            if (_isLoadingDetails)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_productDetails != null)
              _buildProductSizeDetails()
            else if (_selectedProduct != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.warning, size: 20),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'No size specifications found for this product.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ✅ NEW: Stock info widget
  Widget _buildStockInfo() {
    final stockQty = _currentStockQty;
    final color = stockQty > 10
        ? AppTheme.success
        : stockQty > 5
        ? AppTheme.warning
        : AppTheme.danger;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            stockQty > 10
                ? Icons.check_circle_outline
                : stockQty > 5
                ? Icons.warning_amber_outlined
                : Icons.error_outline,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            'Stock Available: ${stockQty.toStringAsFixed(2)} units',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductSizeDetails() {
    final details = _productDetails!;
    final hasSize =
        details['diameterValue'] != null ||
        details['thicknessValue'] != null ||
        details['lengthValue'] != null;

    if (!hasSize) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.warning.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, color: AppTheme.warning, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'This product has no size specifications.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }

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
          const Text(
            'Product Specifications',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMid,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildSizeChip(
                label: 'Diameter',
                value: details['diameterValue'],
                unit: details['diameterUnit'],
                icon: Icons.circle_outlined,
                color: const Color(0xFF8B5CF6),
              ),
              const SizedBox(width: 8),
              _buildSizeChip(
                label: 'Thickness',
                value: details['thicknessValue'],
                unit: details['thicknessUnit'],
                icon: Icons.layers_outlined,
                color: const Color(0xFF0EA5E9),
              ),
              const SizedBox(width: 8),
              _buildSizeChip(
                label: 'Length',
                value: details['lengthValue'],
                unit: details['lengthUnit'],
                icon: Icons.height_rounded,
                color: const Color(0xFF10B981),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSizeChip({
    required String label,
    required dynamic value,
    required String? unit,
    required IconData icon,
    required Color color,
  }) {
    if (value == null) return const SizedBox.shrink();

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 12),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${value.toStringAsFixed(2)} ${unit ?? ''}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Product',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMid,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot>(
          stream: _isSimpleMode
              ? FirebaseFirestore.instance
                    .collection('workshops')
                    .doc(FirebaseAuth.instance.currentUser!.uid)
                    .collection('simpleStock')
                    .orderBy('productName')
                    .snapshots()
              : FirebaseFirestore.instance
                    .collection('workshops')
                    .doc(FirebaseAuth.instance.currentUser!.uid)
                    .collection('stock')
                    .orderBy('productName')
                    .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Error loading products');
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 50,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final products = snapshot.data?.docs ?? [];

            // ✅ FIX: Store product details including quantity
            final productMap = <String, Map<String, dynamic>>{};
            for (var doc in products) {
              final data = doc.data() as Map<String, dynamic>;
              productMap[data['productName'] as String] = data;
            }

            final productNames = productMap.keys.toList();

            if (productNames.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
                ),
                child: const Center(
                  child: Text(
                    'No products available in stock',
                    style: TextStyle(color: AppTheme.textMid),
                  ),
                ),
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value:
                      _selectedProduct != null &&
                          productNames.contains(_selectedProduct)
                      ? _selectedProduct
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
                  items: productNames.map((p) {
                    final qty =
                        (productMap[p]?['quantity'] as num?)?.toDouble() ?? 0;
                    return DropdownMenuItem(
                      value: p,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            color: AppTheme.accent,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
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
                          // ✅ FIX: Show stock quantity in dropdown
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: qty > 10
                                  ? AppTheme.success.withOpacity(0.1)
                                  : qty > 5
                                  ? AppTheme.warning.withOpacity(0.1)
                                  : AppTheme.danger.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${qty.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: qty > 10
                                    ? AppTheme.success
                                    : qty > 5
                                    ? AppTheme.warning
                                    : AppTheme.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedProduct = value;
                      _qtyCtrl.clear();
                      _priceCtrl.clear();
                      if (value != null) {
                        _productDetails = productMap[value];
                      }
                    });
                    if (value != null && !_isSimpleMode) {
                      _fetchProductDetails(value);
                    } else if (value != null && _isSimpleMode) {
                      // ✅ FIX: For simple mode, fetch stock from simpleStock
                      setState(() {
                        _productDetails = productMap[value];
                      });
                    }
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // ── Pricing Section ─────────────────────────────────────────

  Widget _buildPricingSection() {
    return _SectionCard(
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
                  hint: '0.00',
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    final qty = double.tryParse(v);
                    if (qty == null) return 'Invalid number';
                    if (qty <= 0) return 'Must be > 0';

                    // ✅ FIX: Check stock using current stock quantity
                    final stockQty = _currentStockQty;
                    if (qty > stockQty) {
                      return 'Only $stockQty available';
                    }
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ProField(
                  label: 'Sale Price per Unit (₨)',
                  controller: _priceCtrl,
                  icon: Icons.paid_outlined,
                  hint: '0.00',
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (double.tryParse(v) == null) return 'Invalid number';
                    if (double.tryParse(v)! <= 0) return 'Must be > 0';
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
    );
  }

  // ── Payment Section ─────────────────────────────────────────

  Widget _buildPaymentSection() {
    return _SectionCard(
      icon: Icons.payment_outlined,
      title: 'Payment & Notes',
      iconColor: AppTheme.warning,
      child: Column(
        children: [
          _PaymentMethodSelector(
            selected: _paymentMethod,
            onChanged: (v) => setState(() => _paymentMethod = v),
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
    );
  }

  // ── Save Button ─────────────────────────────────────────────

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _saving ? null : _save,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.accent,
          disabledBackgroundColor: AppTheme.accent.withOpacity(0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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
                  Icon(Icons.shopping_cart_checkout, size: 20),
                  SizedBox(width: 8),
                  Text('Complete Sale', style: TextStyle(fontSize: 16)),
                ],
              ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// REUSABLE SUB-WIDGETS
// ════════════════════════════════════════════════════════════

// ── Section Card ─────────────────────────────────────────────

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

// ── Form Field ───────────────────────────────────────────────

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

// ── Total Box ────────────────────────────────────────────────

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
                'TOTAL SALE AMOUNT',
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

// ── Date Picker ──────────────────────────────────────────────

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
                  'Sale Date',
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

// ── Payment Method Selector ──────────────────────────────────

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
} // ============================================================

// import 'package:flutter/material.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:intl/intl.dart';

// import '../main.dart'; // AppTheme

// // ════════════════════════════════════════════════════════════
// // FIREBASE SERVICE - Sale
// // ════════════════════════════════════════════════════════════

// class SaleService {
//   static final _db = FirebaseFirestore.instance;
//   static String get _uid => FirebaseAuth.instance.currentUser!.uid;

//   /// Get product details from stock (includes size specs for full products)
//   static Future<Map<String, dynamic>?> getProductDetails(
//     String productName,
//   ) async {
//     try {
//       // First, try to get from full stock (has size specs)
//       final stockDocId = productName.toLowerCase().replaceAll(
//         RegExp(r'[^a-z0-9]'),
//         '_',
//       );

//       final stockDoc = await _db
//           .collection('workshops')
//           .doc(_uid)
//           .collection('stock')
//           .doc(stockDocId)
//           .get();

//       if (stockDoc.exists) {
//         return stockDoc.data();
//       }

//       // If not in full stock, try simple stock
//       final simpleStockDoc = await _db
//           .collection('workshops')
//           .doc(_uid)
//           .collection('simpleStock')
//           .doc(stockDocId)
//           .get();

//       if (simpleStockDoc.exists) {
//         return simpleStockDoc.data();
//       }

//       return null;
//     } catch (e) {
//       print('Error fetching product details: $e');
//       return null;
//     }
//   }

//   /// Get all products from both simple and full stock
//   static Stream<List<Map<String, dynamic>>> getAllProductsStream() {
//     return _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('stock')
//         .snapshots()
//         .map((snapshot) {
//           final products = <Map<String, dynamic>>[];
//           for (var doc in snapshot.docs) {
//             final data = doc.data();
//             products.add({
//               'name': data['productName'] ?? 'Unknown',
//               'quantity': (data['quantity'] as num?)?.toDouble() ?? 0.0,
//               'type': 'full',
//               'diameterValue': data['diameterValue'],
//               'diameterUnit': data['diameterUnit'],
//               'thicknessValue': data['thicknessValue'],
//               'thicknessUnit': data['thicknessUnit'],
//               'lengthValue': data['lengthValue'],
//               'lengthUnit': data['lengthUnit'],
//             });
//           }
//           return products;
//         });
//   }

//   /// Get simple products only
//   static Stream<List<Map<String, dynamic>>> getSimpleProductsStream() {
//     return _db
//         .collection('workshops')
//         .doc(_uid)
//         .collection('simpleStock')
//         .snapshots()
//         .map((snapshot) {
//           final products = <Map<String, dynamic>>[];
//           for (var doc in snapshot.docs) {
//             final data = doc.data();
//             products.add({
//               'name': data['productName'] ?? 'Unknown',
//               'quantity': (data['quantity'] as num?)?.toDouble() ?? 0.0,
//               'type': 'simple',
//             });
//           }
//           return products;
//         });
//   }

//   /// Save sale with transaction
//   static Future<void> saveSale({
//     required String productName,
//     required String customerName,
//     required double quantity,
//     required double salePrice,
//     required String paymentMethod,
//     required String notes,
//     required DateTime date,
//     bool isSimple = false,
//     String? diameterUnit,
//     double? diameterValue,
//     String? thicknessUnit,
//     double? thicknessValue,
//     String? lengthUnit,
//     double? lengthValue,
//   }) async {
//     final total = quantity * salePrice;
//     final dateKey = DateFormat('yyyy-MM-dd').format(date);
//     final now = Timestamp.now();

//     final workshopRef = _db.collection('workshops').doc(_uid);
//     final saleRef = workshopRef
//         .collection(isSimple ? 'simpleSales' : 'sales')
//         .doc();
//     final summaryRef = workshopRef
//         .collection(isSimple ? 'simpleDailySummary' : 'dailySummary')
//         .doc(dateKey);

//     final stockDocId = productName.toLowerCase().replaceAll(
//       RegExp(r'[^a-z0-9]'),
//       '_',
//     );
//     final stockRef = workshopRef
//         .collection(isSimple ? 'simpleStock' : 'stock')
//         .doc(stockDocId);

//     await _db.runTransaction((txn) async {
//       // ── READ PHASE ────────────────────────────────────────
//       final stockSnap = await txn.get(stockRef);
//       final summarySnap = await txn.get(summaryRef);

//       final existingQty = stockSnap.exists
//           ? ((stockSnap.data()!['quantity'] as num?)?.toDouble() ?? 0.0)
//           : 0.0;

//       if (existingQty < quantity) {
//         throw Exception(
//           'Insufficient stock. Available: $existingQty, Requested: $quantity',
//         );
//       }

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

//       // 1. Sale record
//       final saleData = {
//         'productName': productName,
//         'customerName': customerName,
//         'quantity': quantity,
//         'salePrice': salePrice,
//         'totalAmount': total,
//         'paymentMethod': paymentMethod,
//         'notes': notes,
//         'date': Timestamp.fromDate(date),
//         'dateKey': dateKey,
//         'createdAt': now,
//         'isSimple': isSimple,
//       };

//       // Add size fields for full sales
//       if (!isSimple) {
//         if (diameterUnit != null) saleData['diameterUnit'] = diameterUnit;
//         if (diameterValue != null) saleData['diameterValue'] = diameterValue;
//         if (thicknessUnit != null) saleData['thicknessUnit'] = thicknessUnit;
//         if (thicknessValue != null) saleData['thicknessValue'] = thicknessValue;
//         if (lengthUnit != null) saleData['lengthUnit'] = lengthUnit;
//         if (lengthValue != null) saleData['lengthValue'] = lengthValue;
//       }

//       txn.set(saleRef, saleData);

//       // 2. Stock - Reduce quantity
//       if (stockSnap.exists) {
//         txn.update(stockRef, {
//           'quantity': existingQty - quantity,
//           'updatedAt': now,
//         });
//       } else {
//         throw Exception('Product not found in stock');
//       }

//       // 3. Daily summary
//       txn.set(summaryRef, {
//         'date': dateKey,
//         'totalExpense': existingExpense,
//         'netProfit': existingProfit + total,
//         'totalSale': existingSale + total,
//         'stockValue': existingStock - (quantity * salePrice),
//       });
//     });
//   }
// }

// // ════════════════════════════════════════════════════════════
// // MAIN SCREEN WIDGET
// // ════════════════════════════════════════════════════════════

// class SaleScreen extends StatefulWidget {
//   const SaleScreen({Key? key}) : super(key: key);

//   @override
//   State<SaleScreen> createState() => _SaleScreenState();
// }

// class _SaleScreenState extends State<SaleScreen> {
//   // ── Controllers ──────────────────────────────────────────
//   final _formKey = GlobalKey<FormState>();
//   final _customerCtrl = TextEditingController();
//   final _qtyCtrl = TextEditingController();
//   final _priceCtrl = TextEditingController();
//   final _notesCtrl = TextEditingController();

//   // ── State Variables ──────────────────────────────────────
//   bool _isSimpleMode = false; // false = Full Sale, true = Simple Sale
//   DateTime _date = DateTime.now();
//   String? _selectedProduct;
//   String _paymentMethod = 'Cash';
//   bool _saving = false;

//   // Product details fetched from database
//   Map<String, dynamic>? _productDetails;
//   bool _isLoadingDetails = false;

//   // ── Computed Properties ──────────────────────────────────
//   double get _total {
//     final q = double.tryParse(_qtyCtrl.text) ?? 0;
//     final p = double.tryParse(_priceCtrl.text) ?? 0;
//     return q * p;
//   }

//   // ── Lifecycle ────────────────────────────────────────────
//   @override
//   void initState() {
//     super.initState();
//     _prefillLastProduct();
//   }

//   @override
//   void dispose() {
//     _customerCtrl.dispose();
//     _qtyCtrl.dispose();
//     _priceCtrl.dispose();
//     _notesCtrl.dispose();
//     super.dispose();
//   }

//   // ── Helper Methods ──────────────────────────────────────
//   Future<void> _prefillLastProduct() async {
//     // Get last used product from sales
//     try {
//       final snap = await FirebaseFirestore.instance
//           .collection('workshops')
//           .doc(FirebaseAuth.instance.currentUser!.uid)
//           .collection('sales')
//           .orderBy('createdAt', descending: true)
//           .limit(1)
//           .get();

//       if (snap.docs.isNotEmpty) {
//         final product = snap.docs.first['productName'] as String?;
//         if (product != null && mounted) {
//           setState(() => _selectedProduct = product);
//           await _fetchProductDetails(product);
//         }
//       }
//     } catch (_) {}
//   }

//   Future<void> _fetchProductDetails(String productName) async {
//     if (productName.isEmpty) return;

//     setState(() => _isLoadingDetails = true);
//     try {
//       final details = await SaleService.getProductDetails(productName);
//       setState(() {
//         _productDetails = details;
//         _isLoadingDetails = false;
//       });
//     } catch (e) {
//       setState(() => _isLoadingDetails = false);
//       // Silently fail - product may not have details
//     }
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
//     if (!_formKey.currentState!.validate()) {
//       _showError('Please fix all validation errors.');
//       return;
//     }

//     if (_selectedProduct == null) {
//       _showError('Please select a product.');
//       return;
//     }

//     final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
//     if (qty <= 0) {
//       _showError('Quantity must be greater than 0.');
//       return;
//     }

//     // Check stock availability
//     final stockQty = _productDetails?['quantity'] as double? ?? 0;
//     if (qty > stockQty) {
//       _showError('Insufficient stock. Available: $stockQty');
//       return;
//     }

//     setState(() => _saving = true);

//     try {
//       await SaleService.saveSale(
//         productName: _selectedProduct!,
//         customerName: _customerCtrl.text.trim(),
//         quantity: qty,
//         salePrice: double.parse(_priceCtrl.text.trim()),
//         paymentMethod: _paymentMethod,
//         notes: _notesCtrl.text.trim(),
//         date: _date,
//         isSimple: _isSimpleMode,
//         // Size details for full sale
//         diameterUnit: _productDetails?['diameterUnit'],
//         diameterValue: _productDetails?['diameterValue'] as double?,
//         thicknessUnit: _productDetails?['thicknessUnit'],
//         thicknessValue: _productDetails?['thicknessValue'] as double?,
//         lengthUnit: _productDetails?['lengthUnit'],
//         lengthValue: _productDetails?['lengthValue'] as double?,
//       );

//       if (!mounted) return;
//       _showSuccess();
//       Navigator.pop(context);
//     } catch (e) {
//       _showError('Failed to save sale: $e');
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
//             Text('Sale saved successfully!'),
//           ],
//         ),
//         backgroundColor: AppTheme.success,
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//     );
//   }

//   // ── Build Methods ────────────────────────────────────────
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: AppTheme.surface,
//       appBar: _buildAppBar(),
//       body: SafeArea(
//         child: Form(
//           key: _formKey,
//           child: ListView(
//             padding: const EdgeInsets.all(16),
//             children: [
//               _buildModeToggle(),
//               const SizedBox(height: 16),
//               _buildProductSection(),
//               const SizedBox(height: 16),
//               _buildPricingSection(),
//               const SizedBox(height: 16),
//               _buildPaymentSection(),
//               const SizedBox(height: 24),
//               _buildSaveButton(),
//               const SizedBox(height: 20),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   PreferredSizeWidget _buildAppBar() {
//     return AppBar(
//       backgroundColor: AppTheme.primary,
//       title: const Text('Add Sale'),
//       leading: IconButton(
//         icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
//         onPressed: () => Navigator.pop(context),
//       ),
//       elevation: 0,
//     );
//   }

//   // ── Mode Toggle ────────────────────────────────────────────

//   Widget _buildModeToggle() {
//     return Container(
//       padding: const EdgeInsets.all(4),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(16),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.04),
//             blurRadius: 8,
//             offset: const Offset(0, 4),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           _buildToggleOption(
//             label: 'NPL Sale',
//             icon: Icons.inventory_2_outlined,
//             isActive: !_isSimpleMode,
//             onTap: () => setState(() {
//               _isSimpleMode = false;
//               _selectedProduct = null;
//               _productDetails = null;
//               _qtyCtrl.clear();
//               _priceCtrl.clear();
//             }),
//           ),
//           _buildToggleOption(
//             label: 'Simple Sale',
//             icon: Icons.shopping_cart_outlined,
//             isActive: _isSimpleMode,
//             onTap: () => setState(() {
//               _isSimpleMode = true;
//               _selectedProduct = null;
//               _productDetails = null;
//               _qtyCtrl.clear();
//               _priceCtrl.clear();
//             }),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildToggleOption({
//     required String label,
//     required IconData icon,
//     required bool isActive,
//     required VoidCallback onTap,
//   }) {
//     return Expanded(
//       child: GestureDetector(
//         onTap: onTap,
//         child: AnimatedContainer(
//           duration: const Duration(milliseconds: 300),
//           padding: const EdgeInsets.symmetric(vertical: 12),
//           decoration: BoxDecoration(
//             color: isActive ? AppTheme.accent : Colors.transparent,
//             borderRadius: BorderRadius.circular(12),
//           ),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Icon(
//                 icon,
//                 color: isActive ? Colors.white : AppTheme.textLight,
//                 size: 20,
//               ),
//               const SizedBox(width: 8),
//               Text(
//                 label,
//                 style: TextStyle(
//                   fontSize: 14,
//                   fontWeight: FontWeight.w700,
//                   color: isActive ? Colors.white : AppTheme.textLight,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   // ── Product Section ────────────────────────────────────────

//   Widget _buildProductSection() {
//     return _SectionCard(
//       icon: Icons.inventory_2_outlined,
//       title: _isSimpleMode ? 'Simple Product' : 'Product Details',
//       iconColor: AppTheme.purple,
//       child: Column(
//         children: [
//           _ProField(
//             label: 'Customer Name',
//             controller: _customerCtrl,
//             icon: Icons.person_outlined,
//             hint: 'e.g. John Doe',
//             validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
//           ),
//           const SizedBox(height: 16),
//           _buildProductDropdown(),
//           const SizedBox(height: 16),

//           // Show size details only in Full Sale mode
//           if (!_isSimpleMode) ...[
//             if (_isLoadingDetails)
//               const Center(
//                 child: Padding(
//                   padding: EdgeInsets.all(16),
//                   child: CircularProgressIndicator(),
//                 ),
//               )
//             else if (_productDetails != null)
//               _buildProductSizeDetails()
//             else if (_selectedProduct != null)
//               Container(
//                 padding: const EdgeInsets.all(12),
//                 decoration: BoxDecoration(
//                   color: AppTheme.warning.withOpacity(0.1),
//                   borderRadius: BorderRadius.circular(10),
//                   border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
//                 ),
//                 child: Row(
//                   children: [
//                     Icon(Icons.info_outline, color: AppTheme.warning, size: 20),
//                     const SizedBox(width: 10),
//                     const Expanded(
//                       child: Text(
//                         'No size specifications found for this product.',
//                         style: TextStyle(fontSize: 13),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//           ],
//         ],
//       ),
//     );
//   }

//   Widget _buildProductSizeDetails() {
//     final details = _productDetails!;
//     final hasSize =
//         details['diameterValue'] != null ||
//         details['thicknessValue'] != null ||
//         details['lengthValue'] != null;

//     if (!hasSize) {
//       return Container(
//         padding: const EdgeInsets.all(12),
//         decoration: BoxDecoration(
//           color: AppTheme.warning.withOpacity(0.1),
//           borderRadius: BorderRadius.circular(10),
//           border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
//         ),
//         child: const Row(
//           children: [
//             Icon(Icons.info_outline, color: AppTheme.warning, size: 20),
//             SizedBox(width: 10),
//             Expanded(
//               child: Text(
//                 'This product has no size specifications.',
//                 style: TextStyle(fontSize: 13),
//               ),
//             ),
//           ],
//         ),
//       );
//     }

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
//           const Text(
//             'Product Specifications',
//             style: TextStyle(
//               fontSize: 13,
//               fontWeight: FontWeight.w700,
//               color: AppTheme.textMid,
//             ),
//           ),
//           const SizedBox(height: 12),
//           Row(
//             children: [
//               _buildSizeChip(
//                 label: 'Diameter',
//                 value: details['diameterValue'],
//                 unit: details['diameterUnit'],
//                 icon: Icons.circle_outlined,
//                 color: const Color(0xFF8B5CF6),
//               ),
//               const SizedBox(width: 8),
//               _buildSizeChip(
//                 label: 'Thickness',
//                 value: details['thicknessValue'],
//                 unit: details['thicknessUnit'],
//                 icon: Icons.layers_outlined,
//                 color: const Color(0xFF0EA5E9),
//               ),
//               const SizedBox(width: 8),
//               _buildSizeChip(
//                 label: 'Length',
//                 value: details['lengthValue'],
//                 unit: details['lengthUnit'],
//                 icon: Icons.height_rounded,
//                 color: const Color(0xFF10B981),
//               ),
//             ],
//           ),
//           const SizedBox(height: 8),
//           Container(
//             padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//             decoration: BoxDecoration(
//               color: AppTheme.success.withOpacity(0.1),
//               borderRadius: BorderRadius.circular(8),
//             ),
//             child: Row(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 Icon(Icons.check_circle, color: AppTheme.success, size: 14),
//                 const SizedBox(width: 6),
//                 Text(
//                   'Stock: ${details['quantity']?.toStringAsFixed(2) ?? '0'} units',
//                   style: const TextStyle(
//                     fontSize: 12,
//                     fontWeight: FontWeight.w600,
//                     color: AppTheme.success,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildSizeChip({
//     required String label,
//     required dynamic value,
//     required String? unit,
//     required IconData icon,
//     required Color color,
//   }) {
//     if (value == null) return const SizedBox.shrink();

//     return Expanded(
//       child: Container(
//         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
//         decoration: BoxDecoration(
//           color: color.withOpacity(0.1),
//           borderRadius: BorderRadius.circular(8),
//           border: Border.all(color: color.withOpacity(0.3)),
//         ),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               children: [
//                 Icon(icon, color: color, size: 12),
//                 const SizedBox(width: 4),
//                 Text(
//                   label,
//                   style: TextStyle(
//                     fontSize: 10,
//                     fontWeight: FontWeight.w600,
//                     color: color,
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 2),
//             Text(
//               '${value.toStringAsFixed(2)} ${unit ?? ''}',
//               style: const TextStyle(
//                 fontSize: 13,
//                 fontWeight: FontWeight.w700,
//                 color: AppTheme.textDark,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildProductDropdown() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         const Text(
//           'Select Product',
//           style: TextStyle(
//             fontSize: 12,
//             fontWeight: FontWeight.w700,
//             color: AppTheme.textMid,
//           ),
//         ),
//         const SizedBox(height: 8),
//         StreamBuilder<QuerySnapshot>(
//           stream: _isSimpleMode
//               ? FirebaseFirestore.instance
//                     .collection('workshops')
//                     .doc(FirebaseAuth.instance.currentUser!.uid)
//                     .collection('simpleStock')
//                     .orderBy('productName')
//                     .snapshots()
//               : FirebaseFirestore.instance
//                     .collection('workshops')
//                     .doc(FirebaseAuth.instance.currentUser!.uid)
//                     .collection('stock')
//                     .orderBy('productName')
//                     .snapshots(),
//           builder: (context, snapshot) {
//             if (snapshot.hasError) {
//               return const Text('Error loading products');
//             }

//             if (snapshot.connectionState == ConnectionState.waiting) {
//               return const SizedBox(
//                 height: 50,
//                 child: Center(child: CircularProgressIndicator()),
//               );
//             }

//             final products = snapshot.data?.docs ?? [];
//             final productNames = products
//                 .where(
//                   (doc) => ((doc['quantity'] as num?)?.toDouble() ?? 0) > 0,
//                 )
//                 .map((doc) => doc['productName'] as String)
//                 .toList();

//             if (productNames.isEmpty) {
//               return Container(
//                 padding: const EdgeInsets.all(16),
//                 decoration: BoxDecoration(
//                   color: AppTheme.warning.withOpacity(0.1),
//                   borderRadius: BorderRadius.circular(12),
//                   border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
//                 ),
//                 child: const Center(
//                   child: Text(
//                     'No products available in stock',
//                     style: TextStyle(color: AppTheme.textMid),
//                   ),
//                 ),
//               );
//             }

//             return Container(
//               decoration: BoxDecoration(
//                 color: AppTheme.surface,
//                 borderRadius: BorderRadius.circular(12),
//                 border: Border.all(color: Colors.grey.shade200),
//               ),
//               padding: const EdgeInsets.symmetric(horizontal: 12),
//               child: DropdownButtonHideUnderline(
//                 child: DropdownButton<String>(
//                   value:
//                       _selectedProduct != null &&
//                           productNames.contains(_selectedProduct)
//                       ? _selectedProduct
//                       : null,
//                   isExpanded: true,
//                   hint: const Text(
//                     'Select product',
//                     style: TextStyle(color: AppTheme.textLight, fontSize: 14),
//                   ),
//                   icon: const Icon(
//                     Icons.keyboard_arrow_down,
//                     color: AppTheme.accent,
//                   ),
//                   items: productNames.map((p) {
//                     return DropdownMenuItem(
//                       value: p,
//                       child: Row(
//                         children: [
//                           const Icon(
//                             Icons.inventory_2_outlined,
//                             color: AppTheme.accent,
//                             size: 18,
//                           ),
//                           const SizedBox(width: 10),
//                           Flexible(
//                             child: Text(
//                               p,
//                               overflow: TextOverflow.ellipsis,
//                               style: const TextStyle(
//                                 fontSize: 14,
//                                 color: AppTheme.textDark,
//                                 fontWeight: FontWeight.w500,
//                               ),
//                             ),
//                           ),
//                         ],
//                       ),
//                     );
//                   }).toList(),
//                   onChanged: (value) {
//                     setState(() {
//                       _selectedProduct = value;
//                       _qtyCtrl.clear();
//                       _priceCtrl.clear();
//                     });
//                     if (value != null && !_isSimpleMode) {
//                       _fetchProductDetails(value);
//                     } else {
//                       setState(() => _productDetails = null);
//                     }
//                   },
//                 ),
//               ),
//             );
//           },
//         ),
//       ],
//     );
//   }

//   // ── Pricing Section ─────────────────────────────────────────

//   Widget _buildPricingSection() {
//     return _SectionCard(
//       icon: Icons.attach_money_rounded,
//       title: 'Pricing & Quantity',
//       iconColor: AppTheme.success,
//       child: Column(
//         children: [
//           Row(
//             children: [
//               Expanded(
//                 child: _ProField(
//                   label: 'Quantity',
//                   controller: _qtyCtrl,
//                   icon: Icons.format_list_numbered,
//                   hint: '0.00',
//                   keyboard: const TextInputType.numberWithOptions(
//                     decimal: true,
//                   ),
//                   validator: (v) {
//                     if (v == null || v.isEmpty) return 'Required';
//                     if (double.tryParse(v) == null) return 'Invalid number';
//                     final qty = double.tryParse(v) ?? 0;
//                     if (qty <= 0) return 'Must be > 0';

//                     // Check stock
//                     final stockQty =
//                         _productDetails?['quantity'] as double? ?? 0;
//                     if (qty > stockQty && !_isSimpleMode) {
//                       return 'Only $stockQty available';
//                     }
//                     return null;
//                   },
//                   onChanged: (_) => setState(() {}),
//                 ),
//               ),
//               const SizedBox(width: 12),
//               Expanded(
//                 child: _ProField(
//                   label: 'Sale Price per Unit (₨)',
//                   controller: _priceCtrl,
//                   icon: Icons.paid_outlined,
//                   hint: '0.00',
//                   keyboard: const TextInputType.numberWithOptions(
//                     decimal: true,
//                   ),
//                   validator: (v) {
//                     if (v == null || v.isEmpty) return 'Required';
//                     if (double.tryParse(v) == null) return 'Invalid number';
//                     if (double.tryParse(v)! <= 0) return 'Must be > 0';
//                     return null;
//                   },
//                   onChanged: (_) => setState(() {}),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//           _TotalBox(total: _total),
//           const SizedBox(height: 16),
//           _DatePicker(date: _date, onTap: _pickDate),
//         ],
//       ),
//     );
//   }

//   // ── Payment Section ─────────────────────────────────────────

//   Widget _buildPaymentSection() {
//     return _SectionCard(
//       icon: Icons.payment_outlined,
//       title: 'Payment & Notes',
//       iconColor: AppTheme.warning,
//       child: Column(
//         children: [
//           _PaymentMethodSelector(
//             selected: _paymentMethod,
//             onChanged: (v) => setState(() => _paymentMethod = v),
//           ),
//           const SizedBox(height: 16),
//           _ProField(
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

//   // ── Save Button ─────────────────────────────────────────────

//   Widget _buildSaveButton() {
//     return SizedBox(
//       width: double.infinity,
//       height: 56,
//       child: ElevatedButton(
//         onPressed: _saving ? null : _save,
//         style: ElevatedButton.styleFrom(
//           backgroundColor: AppTheme.accent,
//           disabledBackgroundColor: AppTheme.accent.withOpacity(0.4),
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(12),
//           ),
//         ),
//         child: _saving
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
//                   Icon(Icons.shopping_cart_checkout, size: 20),
//                   SizedBox(width: 8),
//                   Text('Complete Sale', style: TextStyle(fontSize: 16)),
//                 ],
//               ),
//       ),
//     );
//   }
// }

// // ════════════════════════════════════════════════════════════
// // REUSABLE SUB-WIDGETS
// // ════════════════════════════════════════════════════════════

// // ── Section Card ─────────────────────────────────────────────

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

// // ── Form Field ───────────────────────────────────────────────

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

// // ── Total Box ────────────────────────────────────────────────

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
//                 'TOTAL SALE AMOUNT',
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

// // ── Date Picker ──────────────────────────────────────────────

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
//                   'Sale Date',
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

// // ── Payment Method Selector ──────────────────────────────────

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

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

// ─────────────────────────────────────────────
//  SHARED CONSTANTS
// ─────────────────────────────────────────────
const kPrimary = Color(0xFF1A5F7A);
const kDark = Color(0xFF2C3E50);
const kMid = Color(0xFF5A6C7D);
const kLight = Color(0xFF95A5B5);
const kBorder = Color(0xFFE0E7ED);
const kBg = Color(0xFFF5F7FA);
const kInputBg = Color(0xFFF8FAFB);
const kDisabledBg = Color(0xFFE8EEF2);

// ═══════════════════════════════════════════════════════════════
//  PURCHASE ENTRY PAGE
// ═══════════════════════════════════════════════════════════════
class PurchaseEntryPage extends StatefulWidget {
  const PurchaseEntryPage({Key? key}) : super(key: key);

  @override
  State<PurchaseEntryPage> createState() => _PurchaseEntryPageState();
}

class _PurchaseEntryPageState extends State<PurchaseEntryPage> {
  // Controllers
  final supplierController = TextEditingController();
  final purchaseQtyController = TextEditingController();
  final purchasePriceController = TextEditingController();
  final totalAmountController = TextEditingController();
  final customProductController = TextEditingController();
  final sizeValueController = TextEditingController();

  DateTime selectedDate = DateTime.now();
  String? selectedItem;
  String? selectedSizeType;
  String? selectedSizeUnit;
  bool showCustomProductField = false;

  // Items list
  List<String> items = [
    'Steel Rod 12mm',
    'Cement Bag 50kg',
    'Paint Bucket 20L',
    'Copper Wire 2.5mm',
    'LED Bulb 15W',
  ];

  // Size configuration
  final Map<String, List<String>> sizeUnits = {
    'Diameter': ['mm', 'inch'],
    'Thickness': ['suter', 'mm'],
    'Length': ['inch', 'foot'],
  };

  final Map<String, IconData> sizeTypeIcons = {
    'Diameter': Icons.circle_outlined,
    'Thickness': Icons.straighten,
    'Length': Icons.height,
  };

  @override
  void dispose() {
    supplierController.dispose();
    purchaseQtyController.dispose();
    purchasePriceController.dispose();
    totalAmountController.dispose();
    customProductController.dispose();
    sizeValueController.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────
  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: kPrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: kPrimary,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: kDark,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != selectedDate) {
      setState(() => selectedDate = picked);
    }
  }

  void _handleItemSelection(String? value) {
    if (value == '➕ Add Custom Item') {
      setState(() {
        showCustomProductField = true;
        selectedItem = null;
      });
    } else {
      setState(() {
        showCustomProductField = false;
        selectedItem = value;
      });
    }
  }

  void _addCustomProduct() {
    final name = customProductController.text.trim();
    if (name.isNotEmpty) {
      setState(() {
        if (!items.contains(name)) items.add(name);
        selectedItem = name;
        showCustomProductField = false;
        customProductController.clear();
      });
      _snack('Product "$name" added to list');
    }
  }

  // ── Build ──────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kPrimary,
        title: const Text(
          'Sale Entry',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.white),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('New sale Entry', Icons.add_shopping_cart),
            const SizedBox(height: 12),
            _buildPurchaseCard(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ── Section header ─────────────────────────
  Widget _sectionHeader(String title, IconData icon) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: kPrimary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: kPrimary, size: 22),
      ),
      const SizedBox(width: 12),
      Text(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: kDark,
          letterSpacing: -0.3,
        ),
      ),
    ],
  );

  // ── Purchase card ──────────────────────────
  Widget _buildPurchaseCard() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _textField(
          label: 'Supplier Name',
          controller: supplierController,
          prefixIcon: Icons.business_outlined,
        ),
        const SizedBox(height: 16),
        _itemDropdownWithCustom(),
        const SizedBox(height: 16),
        _productSizeSection(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _textField(
                label: 'Sale Quantity',
                controller: purchaseQtyController,
                keyboardType: TextInputType.number,
                prefixIcon: Icons.format_list_numbered,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _textField(
                label: 'Price per Unit',
                controller: purchasePriceController,
                keyboardType: TextInputType.number,
                prefixIcon: Icons.attach_money,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _textField(
          label: 'Total Sale Amount',
          controller: totalAmountController,
          enabled: false,
          prefixIcon: Icons.calculate_outlined,
          suffix: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: kPrimary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Auto',
              style: TextStyle(
                color: kPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _datePicker(),
        const SizedBox(height: 24),
        _submitButton(),
      ],
    ),
  );

  // ── Date picker tile ───────────────────────
  Widget _datePicker() => InkWell(
    onTap: _selectDate,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kInputBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_today_outlined, color: kPrimary, size: 20),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sale Date',
                style: TextStyle(
                  fontSize: 12,
                  color: kMid,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                intl.DateFormat('dd MMM yyyy').format(selectedDate),
                style: const TextStyle(
                  fontSize: 15,
                  color: kDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Spacer(),
          const Icon(Icons.keyboard_arrow_down, color: kPrimary),
        ],
      ),
    ),
  );

  // ── Item dropdown with custom add ──────────
  Widget _itemDropdownWithCustom() {
    final dropdownItems = [...items, '➕ Add Custom Item'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dropdown(
          label: 'Item Name',
          value: showCustomProductField ? null : selectedItem,
          items: dropdownItems,
          prefixIcon: Icons.category_outlined,
          onChanged: _handleItemSelection,
        ),
        if (showCustomProductField) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFFD54F)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Color(0xFFF57C00),
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Create New Product',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFF57C00),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: customProductController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'New Product Name',
                    hintText: 'e.g., Steel Pipe 3 inch',
                    prefixIcon: const Icon(
                      Icons.add_box_outlined,
                      color: kPrimary,
                      size: 20,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFFFD54F)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kPrimary, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    color: kDark,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() {
                          showCustomProductField = false;
                          customProductController.clear();
                        }),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kMid,
                          side: const BorderSide(color: kBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _addCustomProduct,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'Add Product',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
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

  // ── Product size section ───────────────────
  Widget _productSizeSection() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: kInputBg,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.straighten, color: kPrimary, size: 18),
            const SizedBox(width: 8),
            const Text(
              'Product Size / Specification',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: kDark,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: kPrimary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Optional',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: kPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _sizeTypeDropdown(),
        if (selectedSizeType != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(flex: 2, child: _sizeUnitDropdown()),
              const SizedBox(width: 12),
              Expanded(flex: 3, child: _sizeValueField()),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _sizeTypeDropdown() => _labeledWidget(
    'Size Type',
    Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedSizeType,
          isExpanded: true,
          hint: const Text(
            'Select size type',
            style: TextStyle(
              color: kLight,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          icon: const Icon(Icons.keyboard_arrow_down, color: kPrimary),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          borderRadius: BorderRadius.circular(10),
          items: sizeUnits.keys
              .map(
                (type) => DropdownMenuItem(
                  value: type,
                  child: Row(
                    children: [
                      Icon(sizeTypeIcons[type], color: kPrimary, size: 18),
                      const SizedBox(width: 10),
                      Text(
                        type,
                        style: const TextStyle(
                          fontSize: 14,
                          color: kDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() {
            selectedSizeType = v;
            selectedSizeUnit = null;
            sizeValueController.clear();
          }),
        ),
      ),
    ),
  );

  Widget _sizeUnitDropdown() {
    if (selectedSizeType == null) return const SizedBox.shrink();
    final units = sizeUnits[selectedSizeType]!;
    return _labeledWidget(
      'Unit',
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kBorder),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: selectedSizeUnit,
            isExpanded: true,
            hint: const Text(
              'Unit',
              style: TextStyle(
                color: kLight,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            icon: const Icon(Icons.keyboard_arrow_down, color: kPrimary),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            borderRadius: BorderRadius.circular(10),
            items: units
                .map(
                  (unit) => DropdownMenuItem(
                    value: unit,
                    child: Row(
                      children: [
                        const Icon(Icons.straighten, color: kPrimary, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          unit,
                          style: const TextStyle(
                            fontSize: 14,
                            color: kDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => selectedSizeUnit = v),
          ),
        ),
      ),
    );
  }

  Widget _sizeValueField() {
    if (selectedSizeType == null) return const SizedBox.shrink();
    return _labeledWidget(
      'Value',
      TextField(
        controller: sizeValueController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          hintText: 'Enter value',
          hintStyle: const TextStyle(color: kLight, fontSize: 14),
          prefixIcon: const Icon(Icons.dialpad, color: kPrimary, size: 18),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: kBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: kPrimary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
        ),
        style: const TextStyle(
          fontSize: 14,
          color: kDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ── Submit button ──────────────────────────
  Widget _submitButton() => Row(
    children: [
      Expanded(
        child: SizedBox(
          height: 56,
          child: ElevatedButton(
            onPressed: () {
              _snack('Sale Done (Cash Payment)');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.payments_outlined, size: 22),
                SizedBox(width: 8),
                Text(
                  'Cash',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),

      const SizedBox(width: 12),

      Expanded(
        child: SizedBox(
          height: 56,
          child: ElevatedButton(
            onPressed: () {
              // Navigator.push(
              //   context,
              //   MaterialPageRoute(
              //     builder: (_) => const KhatePage(),
              //   ),
              // );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.account_balance_wallet_outlined, size: 22),
                SizedBox(width: 8),
                Text(
                  'Khate',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  // ── Reusable form widgets ──────────────────
  Widget _card(Widget child) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: kPrimary.withOpacity(0.08),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );

  Widget _labeledWidget(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: kMid,
          letterSpacing: 0.2,
        ),
      ),
      const SizedBox(height: 8),
      child,
    ],
  );

  Widget _textField({
    required String label,
    required TextEditingController controller,
    bool enabled = true,
    TextInputType? keyboardType,
    IconData? prefixIcon,
    Widget? suffix,
  }) => _labeledWidget(
    label,
    TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: kPrimary, size: 20)
            : null,
        suffixIcon: suffix != null
            ? Padding(padding: const EdgeInsets.all(8), child: suffix)
            : null,
        filled: true,
        fillColor: enabled ? kInputBg : kDisabledBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kPrimary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      style: TextStyle(
        fontSize: 15,
        color: enabled ? kDark : kLight,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _dropdown({
    required String label,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
    IconData? prefixIcon,
  }) => _labeledWidget(
    label,
    Container(
      decoration: BoxDecoration(
        color: kInputBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: Text(
            'Select $label',
            style: const TextStyle(
              color: kLight,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          icon: const Icon(Icons.keyboard_arrow_down, color: kPrimary),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          borderRadius: BorderRadius.circular(12),
          items: items.map((item) {
            final isAdd = item == '➕ Add Custom Item';
            return DropdownMenuItem(
              value: item,
              child: Row(
                children: [
                  if (prefixIcon != null && !isAdd) ...[
                    Icon(prefixIcon, color: kPrimary, size: 20),
                    const SizedBox(width: 12),
                  ],
                  Text(
                    item,
                    style: TextStyle(
                      fontSize: 15,
                      color: isAdd ? kPrimary : kDark,
                      fontWeight: isAdd ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

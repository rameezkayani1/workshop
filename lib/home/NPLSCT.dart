import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

// ─────────────────────────────────────────────
//  SHARED CONSTANTS
// ─────────────────────────────────────────────
const kPrimary = Color(0xFF1A5F7A);
const kSecondary = Color(0xFF0E8A5F); // accent for SCT badge
const kDark = Color(0xFF2C3E50);
const kMid = Color(0xFF5A6C7D);
const kLight = Color(0xFF95A5B5);
const kBorder = Color(0xFFE0E7ED);
const kBg = Color(0xFFF5F7FA);
const kInputBg = Color(0xFFF8FAFB);
const kDisabledBg = Color(0xFFE8EEF2);

// ─────────────────────────────────────────────
//  PRODUCT TYPE ENUM
// ─────────────────────────────────────────────
enum ProductType { npl, sct }

extension ProductTypeExt on ProductType {
  String get label => this == ProductType.npl ? 'NPL' : 'SCT';
  String get fullName =>
      this == ProductType.npl ? 'NPL Product' : 'SCT Product';
  Color get color => this == ProductType.npl ? kPrimary : kSecondary;
  IconData get icon => this == ProductType.npl
      ? Icons.precision_manufacturing_outlined
      : Icons.construction_outlined;
}

// ═══════════════════════════════════════════════════════════════
//  PURCHASE ENTRY PAGE
// ═══════════════════════════════════════════════════════════════
class NplSctPurchasePage extends StatefulWidget {
  const NplSctPurchasePage({Key? key}) : super(key: key);

  @override
  State<NplSctPurchasePage> createState() => _NplSctPurchasePageState();
}

class _NplSctPurchasePageState extends State<NplSctPurchasePage>
    with SingleTickerProviderStateMixin {
  // ── Controllers ────────────────────────────
  final _supplierCtrl = TextEditingController();
  final _purchaseQtyCtrl = TextEditingController();
  final _purchasePriceCtrl = TextEditingController();
  final _totalAmountCtrl = TextEditingController();
  final _customProductCtrl = TextEditingController();
  final _sizeValueCtrl = TextEditingController();

  // ── State ──────────────────────────────────
  DateTime _selectedDate = DateTime.now();
  ProductType? _selectedProductType;
  String? _selectedItem;
  String? _selectedSizeType;
  String? _selectedSizeUnit;
  bool _showCustomProductField = false;
  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  // ── Item lists per product type ────────────
  final Map<ProductType, List<String>> _itemsByType = {
    ProductType.npl: [
      'NPL Steel Rod 12mm',
      'NPL Copper Wire 2.5mm',
      'NPL Aluminium Sheet',
      'NPL GI Pipe 1 inch',
    ],
    ProductType.sct: [
      'SCT Cement Bag 50kg',
      'SCT Paint Bucket 20L',
      'SCT LED Bulb 15W',
      'SCT PVC Conduit 25mm',
    ],
  };

  // ── Size configuration ─────────────────────
  // Four size types: OT Size, ST Size, L Size, G Size
  final Map<String, List<String>> _sizeUnits = {
    'OT Size': ['mm', 'inch', 'cm'],
    'ST Size': ['suter', 'mm', 'inch'],
    'L Size': ['foot', 'meter', 'inch'],
    'G Size': ['gauge', 'mm', 'swg'],
  };

  final Map<String, IconData> _sizeTypeIcons = {
    'OT Size': Icons.circle_outlined,
    'ST Size': Icons.straighten,
    'L Size': Icons.height,
    'G Size': Icons.tune,
  };

  final Map<String, String> _sizeTypeDescriptions = {
    'OT Size': 'Outer / Overall Thickness',
    'ST Size': 'Standard Thickness',
    'L Size': 'Length Specification',
    'G Size': 'Gauge / Wire Gauge',
  };

  // ── Lifecycle ──────────────────────────────
  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);

    _purchaseQtyCtrl.addListener(_calcTotal);
    _purchasePriceCtrl.addListener(_calcTotal);
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _supplierCtrl.dispose();
    _purchaseQtyCtrl.dispose();
    _purchasePriceCtrl.dispose();
    _totalAmountCtrl.dispose();
    _customProductCtrl.dispose();
    _sizeValueCtrl.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────
  void _calcTotal() {
    final qty = double.tryParse(_purchaseQtyCtrl.text) ?? 0;
    final price = double.tryParse(_purchasePriceCtrl.text) ?? 0;
    _totalAmountCtrl.text = (qty * price) > 0
        ? (qty * price).toStringAsFixed(2)
        : '';
  }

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
      initialDate: _selectedDate,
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
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  void _selectProductType(ProductType type) {
    setState(() {
      _selectedProductType = type;
      _selectedItem = null;
      _showCustomProductField = false;
      _customProductCtrl.clear();
    });
    _animCtrl.forward(from: 0);
  }

  void _handleItemSelection(String? value) {
    if (value == '➕ Add Custom Item') {
      setState(() {
        _showCustomProductField = true;
        _selectedItem = null;
      });
    } else {
      setState(() {
        _showCustomProductField = false;
        _selectedItem = value;
      });
    }
  }

  void _addCustomProduct() {
    final name = _customProductCtrl.text.trim();
    if (name.isEmpty) return;
    final type = _selectedProductType!;
    setState(() {
      if (!_itemsByType[type]!.contains(name)) _itemsByType[type]!.add(name);
      _selectedItem = name;
      _showCustomProductField = false;
      _customProductCtrl.clear();
    });
    _snack('Product "$name" added to ${type.label} list');
  }

  List<String> get _currentItems =>
      _selectedProductType == null ? [] : _itemsByType[_selectedProductType]!;

  // ═══════════════════════════════════════════
  //  BUILD
  // ═══════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'New Purchase Entry',
              Icons.add_shopping_cart_outlined,
            ),
            const SizedBox(height: 16),
            // ── Product type selector (always visible first) ──
            _buildProductTypeSelector(),
            const SizedBox(height: 16),
            // ── Rest of form (animated in after type selected) ──
            if (_selectedProductType != null)
              FadeTransition(opacity: _fadeAnim, child: _buildPurchaseCard()),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ── AppBar ─────────────────────────────────
  PreferredSizeWidget _buildAppBar() => AppBar(
    elevation: 0,
    backgroundColor: kPrimary,
    title: Row(
      children: [
        const Text(
          'NPL',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: 1.5,
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 1.5,
          height: 20,
          color: Colors.white38,
        ),
        const Text(
          'SCT',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Color(0xFF7ECFB3),
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'Purchase Entry',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Colors.white70,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ],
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
  );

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

  // ── Product type selector card ─────────────
  Widget _buildProductTypeSelector() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.widgets_outlined, color: kPrimary, size: 18),
            const SizedBox(width: 8),
            const Text(
              'Select Product Type',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: kDark,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Required',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: ProductType.values.map((type) {
            final selected = _selectedProductType == type;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: type == ProductType.npl ? 10 : 0,
                ),
                child: GestureDetector(
                  onTap: () => _selectProductType(type),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.symmetric(
                      vertical: 18,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? type.color : kInputBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? type.color : kBorder,
                        width: selected ? 2 : 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: type.color.withOpacity(0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [],
                    ),
                    child: Column(
                      children: [
                        Icon(
                          type.icon,
                          color: selected ? Colors.white : type.color,
                          size: 28,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          type.label,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: selected ? Colors.white : type.color,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          type.fullName,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: selected ? Colors.white70 : kLight,
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Selected ✓',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    ),
  );

  // ── Main purchase form card ────────────────
  Widget _buildPurchaseCard() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Type badge ──
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            color: _selectedProductType!.color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _selectedProductType!.color.withOpacity(0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _selectedProductType!.icon,
                color: _selectedProductType!.color,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                '${_selectedProductType!.label} Entry',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _selectedProductType!.color,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),

        _textField(
          label: 'Supplier Name',
          controller: _supplierCtrl,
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
                label: 'Purchase Quantity',
                controller: _purchaseQtyCtrl,
                keyboardType: TextInputType.number,
                prefixIcon: Icons.format_list_numbered,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _textField(
                label: 'Price per Unit',
                controller: _purchasePriceCtrl,
                keyboardType: TextInputType.number,
                prefixIcon: Icons.attach_money,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _textField(
          label: 'Total Purchase Amount',
          controller: _totalAmountCtrl,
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

  // ── Date picker ────────────────────────────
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
                'Purchase Date',
                style: TextStyle(
                  fontSize: 12,
                  color: kMid,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                intl.DateFormat('dd MMM yyyy').format(_selectedDate),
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
    final items = [..._currentItems, '➕ Add Custom Item'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dropdown(
          label: 'Item Name',
          value: _showCustomProductField ? null : _selectedItem,
          items: items,
          prefixIcon: Icons.category_outlined,
          onChanged: _handleItemSelection,
        ),
        if (_showCustomProductField) ...[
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
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Color(0xFFF57C00),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Add to ${_selectedProductType!.label} Products',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFF57C00),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _customProductCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'New Product Name',
                    hintText:
                        'e.g., ${_selectedProductType!.label} Steel Pipe 3 inch',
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
                          _showCustomProductField = false;
                          _customProductCtrl.clear();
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

  // ── Product size section (4 types) ─────────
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
        // Header row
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

        const SizedBox(height: 14),

        // ── 4-type chip selector ──
        _sizeTypeChips(),

        // ── Unit + Value row ──
        if (_selectedSizeType != null) ...[
          const SizedBox(height: 14),
          if (_selectedSizeType != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _sizeTypeDescriptions[_selectedSizeType!] ?? '',
                    style: const TextStyle(
                      fontSize: 11,
                      color: kMid,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(flex: 2, child: _sizeUnitDropdown()),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: _sizeValueField()),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ],
    ),
  );

  /// Chip-style selector for the 4 size types
  Widget _sizeTypeChips() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: _sizeUnits.keys.map((type) {
      final selected = _selectedSizeType == type;
      return GestureDetector(
        onTap: () => setState(() {
          if (_selectedSizeType == type) {
            _selectedSizeType = null;
            _selectedSizeUnit = null;
            _sizeValueCtrl.clear();
          } else {
            _selectedSizeType = type;
            _selectedSizeUnit = null;
            _sizeValueCtrl.clear();
          }
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? kPrimary : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? kPrimary : kBorder,
              width: selected ? 2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: kPrimary.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _sizeTypeIcons[type],
                color: selected ? Colors.white : kPrimary,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                type,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : kDark,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList(),
  );

  Widget _sizeUnitDropdown() {
    if (_selectedSizeType == null) return const SizedBox.shrink();
    final units = _sizeUnits[_selectedSizeType]!;
    return _labeledWidget(
      'Unit',
      Container(
        decoration: BoxDecoration(
          color: kInputBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kBorder),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _selectedSizeUnit,
            isExpanded: true,
            hint: const Text(
              'Unit',
              style: TextStyle(color: kLight, fontSize: 13),
            ),
            icon: const Icon(Icons.keyboard_arrow_down, color: kPrimary),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            borderRadius: BorderRadius.circular(10),
            items: units
                .map(
                  (unit) => DropdownMenuItem(
                    value: unit,
                    child: Text(
                      unit,
                      style: const TextStyle(
                        fontSize: 14,
                        color: kDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedSizeUnit = v),
          ),
        ),
      ),
    );
  }

  Widget _sizeValueField() {
    if (_selectedSizeType == null) return const SizedBox.shrink();
    return _labeledWidget(
      'Value',
      TextField(
        controller: _sizeValueCtrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          hintText: 'Enter value',
          hintStyle: const TextStyle(color: kLight, fontSize: 14),
          prefixIcon: const Icon(Icons.dialpad, color: kPrimary, size: 18),
          filled: true,
          fillColor: kInputBg,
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
  Widget _submitButton() {
    final type = _selectedProductType;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: () {
          if (type == null) {
            _snack('Please select a product type first');
            return;
          }
          _snack('${type.label} purchase entry saved (UI only)');
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: type?.color ?? kPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_circle_outline, size: 22),
            const SizedBox(width: 10),
            Text(
              'Add ${type?.label ?? ''} Purchase',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════
  //  REUSABLE WIDGETS
  // ═══════════════════════════════════════════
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
      const SizedBox(height: 6),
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
                  Expanded(
                    child: Text(
                      item,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        color: isAdd ? kPrimary : kDark,
                        fontWeight: isAdd ? FontWeight.w700 : FontWeight.w500,
                      ),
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

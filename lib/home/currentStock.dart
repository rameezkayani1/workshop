import 'package:flutter/material.dart';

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

// ─────────────────────────────────────────────
//  DATA MODEL
// ─────────────────────────────────────────────
class StockItem {
  String name;
  double diameter; // mm
  double thickness; // mm
  double length; // ft
  double purchasePrice;
  double salePrice;

  StockItem({
    required this.name,
    required this.diameter,
    required this.thickness,
    required this.length,
    required this.purchasePrice,
    required this.salePrice,
  });
}

// ─────────────────────────────────────────────
//  SAMPLE DATA
// ─────────────────────────────────────────────
final List<StockItem> stockList = [
  StockItem(
    name: 'Steel Rod 12mm',
    diameter: 12,
    thickness: 2.5,
    length: 20,
    purchasePrice: 450,
    salePrice: 550,
  ),
  StockItem(
    name: 'Cement Bag 50kg',
    diameter: 0,
    thickness: 5.0,
    length: 0,
    purchasePrice: 380,
    salePrice: 450,
  ),
  StockItem(
    name: 'Paint Bucket 20L',
    diameter: 28,
    thickness: 1.2,
    length: 0,
    purchasePrice: 1200,
    salePrice: 1500,
  ),
  StockItem(
    name: 'Copper Wire 2.5mm',
    diameter: 2.5,
    thickness: 0.3,
    length: 100,
    purchasePrice: 85,
    salePrice: 110,
  ),
  StockItem(
    name: 'LED Bulb 15W',
    diameter: 60,
    thickness: 0,
    length: 0,
    purchasePrice: 120,
    salePrice: 180,
  ),
];

// ═══════════════════════════════════════════════════════════════
//  CURRENT STOCK PAGE
// ═══════════════════════════════════════════════════════════════
class CurrentStockPage extends StatefulWidget {
  const CurrentStockPage({Key? key}) : super(key: key);

  @override
  State<CurrentStockPage> createState() => _CurrentStockPageState();
}

class _CurrentStockPageState extends State<CurrentStockPage> {
  String _searchQuery = '';
  final searchController = TextEditingController();

  List<StockItem> get filteredStock => stockList
      .where((s) => s.name.toLowerCase().contains(_searchQuery.toLowerCase()))
      .toList();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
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

  // ── Update Stock Bottom Sheet ──────────────
  void _showUpdateStockModal(StockItem item) {
    final diaCtrl = TextEditingController(
      text: item.diameter == 0 ? '' : item.diameter.toString(),
    );
    final thickCtrl = TextEditingController(
      text: item.thickness == 0 ? '' : item.thickness.toString(),
    );
    final lengthCtrl = TextEditingController(
      text: item.length == 0 ? '' : item.length.toString(),
    );
    final purchaseCtrl = TextEditingController(
      text: item.purchasePrice.toStringAsFixed(0),
    );
    final saleCtrl = TextEditingController(
      text: item.salePrice.toStringAsFixed(0),
    );
    String? updateType;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0E0E0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  const Text(
                    'Update Stock',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: kPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 14,
                      color: kMid,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Update type dropdown
                  _modalDropdown(
                    label: 'Update Type',
                    value: updateType,
                    items: const ['Increase', 'Decrease'],
                    prefixIcon: Icons.sync_alt,
                    onChanged: (v) => setModal(() => updateType = v),
                  ),
                  const SizedBox(height: 20),

                  // Dimensions
                  const Text(
                    'Dimensions',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: kMid,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _modalMiniField(
                          label: 'Dia (mm)',
                          controller: diaCtrl,
                          icon: Icons.circle_outlined,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _modalMiniField(
                          label: 'Thick (mm)',
                          controller: thickCtrl,
                          icon: Icons.straighten,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _modalMiniField(
                          label: 'Length (ft)',
                          controller: lengthCtrl,
                          icon: Icons.height,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Prices
                  Row(
                    children: [
                      Expanded(
                        child: _modalMiniField(
                          label: 'Purchase Price',
                          controller: purchaseCtrl,
                          icon: Icons.arrow_downward,
                          color: const Color(0xFF388E3C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Submit button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          item.diameter =
                              double.tryParse(diaCtrl.text) ?? item.diameter;
                          item.thickness =
                              double.tryParse(thickCtrl.text) ?? item.thickness;
                          item.length =
                              double.tryParse(lengthCtrl.text) ?? item.length;
                          item.purchasePrice =
                              double.tryParse(purchaseCtrl.text) ??
                              item.purchasePrice;
                          item.salePrice =
                              double.tryParse(saleCtrl.text) ?? item.salePrice;
                        });
                        Navigator.pop(ctx);
                        _snack('${item.name} updated successfully');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Update Stock',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
          'Current Stock Pipe',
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
      body: Column(
        children: [
          // ── Search bar (under AppBar, same teal bg)
          Container(
            color: kPrimary,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: TextField(
              controller: searchController,
              onChanged: (v) => setState(() => _searchQuery = v),
              style: const TextStyle(color: Colors.white, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Search items...',
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: () => setState(() {
                          _searchQuery = '';
                          searchController.clear();
                        }),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white.withOpacity(0.15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),

          // ── Summary chips
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                _summaryChip(
                  'Total Items',
                  '${stockList.length}',
                  Icons.inventory_2_outlined,
                  kPrimary,
                ),
                const SizedBox(width: 10),
                _summaryChip(
                  'Showing',
                  '${filteredStock.length}',
                  Icons.filter_list,
                  const Color(0xFF388E3C),
                ),
              ],
            ),
          ),

          // ── Table header
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: kPrimary.withOpacity(0.06),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
              border: Border.all(color: kBorder),
            ),
            child: const Row(
              children: [
                Expanded(flex: 3, child: _TableHeader('Item Name')),
                Expanded(
                  flex: 2,
                  child: _TableHeader('Dia (mm)', center: true),
                ),
                Expanded(
                  flex: 2,
                  child: _TableHeader('Thick (mm)', center: true),
                ),
                Expanded(
                  flex: 2,
                  child: _TableHeader('Length (ft)', center: true),
                ),
                Expanded(
                  flex: 2,
                  child: _TableHeader('Purchase', center: true),
                ),
                // Expanded(flex: 2, child: _TableHeader('Sale', center: true)),
                SizedBox(width: 36),
              ],
            ),
          ),

          // ── Stock rows
          Expanded(
            child: filteredStock.isEmpty
                ? _emptyState()
                : Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                      border: Border.all(color: kBorder),
                      boxShadow: [
                        BoxShadow(
                          color: kPrimary.withOpacity(0.07),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ListView.separated(
                      itemCount: filteredStock.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: kBorder),
                      itemBuilder: (_, i) => _stockRow(filteredStock[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ── Widgets ────────────────────────────────
  Widget _summaryChip(String label, String value, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 17,
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _stockRow(StockItem item) => InkWell(
    onTap: () => _showUpdateStockModal(item),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Item name + badge
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: kDark,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: item.diameter > 0
                        ? const Color(0xFFE3F2FD)
                        : const Color(0xFFF3E5F5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    item.diameter > 0 ? 'Has Dia' : 'No Dia',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: item.diameter > 0
                          ? const Color(0xFF1565C0)
                          : const Color(0xFF6A1B9A),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: _cell(
              item.diameter > 0 ? item.diameter.toString() : '—',
              center: true,
              bold: true,
            ),
          ),
          Expanded(
            flex: 2,
            child: _cell(
              item.thickness > 0 ? item.thickness.toString() : '—',
              center: true,
            ),
          ),
          Expanded(
            flex: 2,
            child: _cell(
              item.length > 0 ? item.length.toString() : '—',
              center: true,
            ),
          ),
          Expanded(
            flex: 2,
            child: _cell(
              '₹${item.purchasePrice.toStringAsFixed(0)}',
              center: true,
              color: const Color(0xFF388E3C),
            ),
          ),
          Expanded(
            flex: 2,
            child: _cell(
              '₹${item.salePrice.toStringAsFixed(0)}',
              center: true,
              color: kPrimary,
              bold: true,
            ),
          ),
          SizedBox(
            width: 36,
            child: IconButton(
              icon: const Icon(Icons.edit_outlined, color: kPrimary, size: 18),
              onPressed: () => _showUpdateStockModal(item),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _cell(
    String text, {
    bool center = false,
    bool bold = false,
    Color? color,
  }) => Text(
    text,
    textAlign: center ? TextAlign.center : TextAlign.left,
    style: TextStyle(
      fontSize: 12,
      fontWeight: bold ? FontWeight.bold : FontWeight.w500,
      color: color ?? kDark,
    ),
  );

  Widget _emptyState() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.search_off, size: 64, color: kLight.withOpacity(0.5)),
        const SizedBox(height: 12),
        const Text(
          'No items found',
          style: TextStyle(
            fontSize: 16,
            color: kLight,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  // ── Modal helpers ──────────────────────────
  Widget _modalMiniField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    Color? color,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: kMid,
          letterSpacing: 0.2,
        ),
      ),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: color ?? kPrimary, size: 16),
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
            horizontal: 10,
            vertical: 12,
          ),
        ),
        style: const TextStyle(
          fontSize: 13,
          color: kDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _modalDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
    IconData? prefixIcon,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: kMid,
          letterSpacing: 0.2,
        ),
      ),
      const SizedBox(height: 8),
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
            items: items
                .map(
                  (item) => DropdownMenuItem(
                    value: item,
                    child: Row(
                      children: [
                        if (prefixIcon != null) ...[
                          Icon(prefixIcon, color: kPrimary, size: 20),
                          const SizedBox(width: 12),
                        ],
                        Text(
                          item,
                          style: const TextStyle(
                            fontSize: 15,
                            color: kDark,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ),
      ),
    ],
  );
}

// ── Stateless table header ─────────────────
class _TableHeader extends StatelessWidget {
  final String text;
  final bool center;
  const _TableHeader(this.text, {this.center = false});

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : TextAlign.left,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.bold,
      color: kMid,
      letterSpacing: 0.4,
    ),
  );
}

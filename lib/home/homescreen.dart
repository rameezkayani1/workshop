import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

/// Professional Inventory Management Screen
/// Clean, minimal, business-focused UI with no backend logic
/// Enhanced with Product Size/Dimension System and Custom Product Creation
class InventoryManagementScreen extends StatefulWidget {
  const InventoryManagementScreen({Key? key}) : super(key: key);

  @override
  State<InventoryManagementScreen> createState() =>
      _InventoryManagementScreenState();
}

class _InventoryManagementScreenState extends State<InventoryManagementScreen> {
  // Form controllers (UI only - no logic)
  final TextEditingController supplierController = TextEditingController();
  final TextEditingController purchaseQtyController = TextEditingController();
  final TextEditingController purchasePriceController = TextEditingController();
  final TextEditingController totalAmountController = TextEditingController();
  final TextEditingController updateQtyController = TextEditingController();
  final TextEditingController updatedPriceController = TextEditingController();
  final TextEditingController customProductController = TextEditingController();
  final TextEditingController sizeValueController = TextEditingController();

  DateTime selectedDate = DateTime.now();
  String? selectedItem;
  String? selectedUpdateType;
  String? selectedStockItem;
  String? selectedSizeType;
  String? selectedSizeUnit;
  bool showCustomProductField = false;

  // Sample data for dropdowns and table
  List<String> items = [
    'Steel Rod 12mm',
    'Cement Bag 50kg',
    'Paint Bucket 20L',
    'Copper Wire 2.5mm',
    'LED Bulb 15W',
  ];

  final List<Map<String, dynamic>> stockData = [
    {
      'item': 'Steel Rod 12mm',
      'quantity': 150,
      'purchasePrice': 450.00,
      'salePrice': 550.00,
    },
    {
      'item': 'Cement Bag 50kg',
      'quantity': 85,
      'purchasePrice': 380.00,
      'salePrice': 450.00,
    },
    {
      'item': 'Paint Bucket 20L',
      'quantity': 42,
      'purchasePrice': 1200.00,
      'salePrice': 1500.00,
    },
    {
      'item': 'Copper Wire 2.5mm',
      'quantity': 320,
      'purchasePrice': 85.00,
      'salePrice': 110.00,
    },
    {
      'item': 'LED Bulb 15W',
      'quantity': 200,
      'purchasePrice': 120.00,
      'salePrice': 180.00,
    },
  ];

  // Size type configurations
  final Map<String, List<String>> sizeUnits = {
    'Diameter': ['mm', 'inch'],
    'Thickness': ['suter', 'mm'],
    'Length': ['inch', 'foot'],
  };

  // Size type icons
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
    updateQtyController.dispose();
    updatedPriceController.dispose();
    customProductController.dispose();
    sizeValueController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Color(0xFF1A5F7A),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF2C3E50),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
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
    if (customProductController.text.trim().isNotEmpty) {
      setState(() {
        String newProduct = customProductController.text.trim();
        if (!items.contains(newProduct)) {
          items.insert(items.length, newProduct);
        }
        selectedItem = newProduct;
        showCustomProductField = false;
        customProductController.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Product "$selectedItem" added to list'),
          backgroundColor: Color(0xFF1A5F7A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _showUpdateStockModal(String itemName) {
    setState(() {
      selectedStockItem = itemName;
      updateQtyController.clear();
      updatedPriceController.clear();
      selectedUpdateType = null;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Color(0xFFE0E0E0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Update Stock',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A5F7A),
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 24),
                _buildModalTextField(
                  label: 'Item Name',
                  controller: TextEditingController(text: selectedStockItem),
                  enabled: false,
                  prefixIcon: Icons.inventory_2_outlined,
                ),
                SizedBox(height: 16),
                _buildModalDropdown(
                  label: 'Update Type',
                  value: selectedUpdateType,
                  items: ['Increase', 'Decrease'],
                  prefixIcon: Icons.sync_alt,
                  onChanged: (value) {
                    setModalState(() {
                      selectedUpdateType = value;
                    });
                  },
                ),
                SizedBox(height: 16),
                _buildModalTextField(
                  label: 'Update Quantity',
                  controller: updateQtyController,
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.format_list_numbered,
                ),
                SizedBox(height: 16),
                _buildModalTextField(
                  label: 'Updated Purchase Price (Optional)',
                  controller: updatedPriceController,
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.attach_money,
                ),
                SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Stock update UI only - no backend'),
                          backgroundColor: Color(0xFF1A5F7A),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF1A5F7A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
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
    );
  }

  Widget _buildModalTextField({
    required String label,
    required TextEditingController controller,
    bool enabled = true,
    TextInputType? keyboardType,
    IconData? prefixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, color: Color(0xFF1A5F7A), size: 20)
                : null,
            filled: true,
            fillColor: enabled ? Color(0xFFF8FAFB) : Color(0xFFE8EEF2),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Color(0xFFE0E7ED), width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Color(0xFF1A5F7A), width: 2),
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
          style: TextStyle(
            fontSize: 15,
            color: enabled ? Color(0xFF2C3E50) : Color(0xFF95A5B5),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildModalDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
    IconData? prefixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Color(0xFFF8FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Color(0xFFE0E7ED), width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              hint: Text(
                'Select $label',
                style: TextStyle(
                  color: Color(0xFF95A5B5),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              icon: Icon(Icons.keyboard_arrow_down, color: Color(0xFF1A5F7A)),
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              borderRadius: BorderRadius.circular(12),
              items: items.map((String item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: Row(
                    children: [
                      if (prefixIcon != null) ...[
                        Icon(prefixIcon, color: Color(0xFF1A5F7A), size: 20),
                        SizedBox(width: 12),
                      ],
                      Text(
                        item,
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFF2C3E50),
                          fontWeight: FontWeight.w500,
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Color(0xFF1A5F7A),
        title: Text(
          'Inventory Management',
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
            icon: Icon(Icons.notifications_outlined, color: Colors.white),
            onPressed: () {},
          ),
          IconButton(
            icon: Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Section 1: Purchase Entry
              _buildSectionHeader('Purchase Entry', Icons.add_shopping_cart),
              SizedBox(height: 12),
              _buildPurchaseEntryCard(),
              SizedBox(height: 28),

              // Section 2: Current Stock
              _buildSectionHeader('Current Stock', Icons.inventory),
              SizedBox(height: 12),
              _buildCurrentStockCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Color(0xFF1A5F7A).withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Color(0xFF1A5F7A), size: 22),
        ),
        SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2C3E50),
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildPurchaseEntryCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF1A5F7A).withOpacity(0.08),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField(
              label: 'Supplier Name',
              controller: supplierController,
              prefixIcon: Icons.business_outlined,
            ),
            SizedBox(height: 16),
            _buildItemDropdownWithCustom(),
            SizedBox(height: 16),

            // Product Size / Specification Section
            _buildProductSizeSection(),
            SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    label: 'Purchase Quantity',
                    controller: purchaseQtyController,
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.format_list_numbered,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildTextField(
                    label: 'Price per Unit',
                    controller: purchasePriceController,
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.attach_money,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            _buildTextField(
              label: 'Total Purchase Amount',
              controller: totalAmountController,
              enabled: false,
              prefixIcon: Icons.calculate_outlined,
              suffix: Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Color(0xFF1A5F7A).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Auto',
                  style: TextStyle(
                    color: Color(0xFF1A5F7A),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            SizedBox(height: 16),
            InkWell(
              onTap: () => _selectDate(context),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Color(0xFFF8FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Color(0xFFE0E7ED), width: 1),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      color: Color(0xFF1A5F7A),
                      size: 20,
                    ),
                    SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Purchase Date',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF5A6C7D),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          intl.DateFormat('dd MMM yyyy').format(selectedDate),
                          style: TextStyle(
                            fontSize: 15,
                            color: Color(0xFF2C3E50),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Purchase entry UI only - no backend'),
                      backgroundColor: Color(0xFF1A5F7A),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF1A5F7A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_circle_outline, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Add Purchase',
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
          ],
        ),
      ),
    );
  }

  Widget _buildItemDropdownWithCustom() {
    List<String> dropdownItems = [...items, '➕ Add Custom Item'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDropdown(
          label: 'Item Name',
          value: showCustomProductField ? null : selectedItem,
          items: dropdownItems,
          prefixIcon: Icons.category_outlined,
          onChanged: _handleItemSelection,
        ),
        if (showCustomProductField) ...[
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Color(0xFFFFD54F), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                SizedBox(height: 12),
                TextField(
                  controller: customProductController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'New Product Name',
                    hintText: 'e.g., Steel Pipe 3 inch',
                    prefixIcon: Icon(
                      Icons.add_box_outlined,
                      color: Color(0xFF1A5F7A),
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
                      borderSide: BorderSide(
                        color: Color(0xFFFFD54F),
                        width: 1,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Color(0xFF1A5F7A),
                        width: 2,
                      ),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    color: Color(0xFF2C3E50),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            showCustomProductField = false;
                            customProductController.clear();
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Color(0xFF5A6C7D),
                          side: BorderSide(color: Color(0xFFE0E7ED)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _addCustomProduct,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Color(0xFF1A5F7A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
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

  Widget _buildProductSizeSection() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color(0xFFF8FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Color(0xFFE0E7ED), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.straighten, color: Color(0xFF1A5F7A), size: 18),
              SizedBox(width: 8),
              Text(
                'Product Size / Specification',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2C3E50),
                  letterSpacing: 0.2,
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Color(0xFF1A5F7A).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Optional',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A5F7A),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          _buildSizeTypeDropdown(),
          if (selectedSizeType != null) ...[
            SizedBox(height: 12),
            Row(
              children: [
                Expanded(flex: 2, child: _buildSizeUnitDropdown()),
                SizedBox(width: 12),
                Expanded(flex: 3, child: _buildSizeValueField()),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSizeTypeDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Size Type',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Color(0xFFE0E7ED), width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedSizeType,
              isExpanded: true,
              hint: Text(
                'Select size type',
                style: TextStyle(
                  color: Color(0xFF95A5B5),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              icon: Icon(Icons.keyboard_arrow_down, color: Color(0xFF1A5F7A)),
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              borderRadius: BorderRadius.circular(10),
              items: sizeUnits.keys.map((String type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Row(
                    children: [
                      Icon(
                        sizeTypeIcons[type],
                        color: Color(0xFF1A5F7A),
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        type,
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF2C3E50),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  selectedSizeType = value;
                  selectedSizeUnit = null; // Reset unit when type changes
                  sizeValueController.clear();
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSizeUnitDropdown() {
    if (selectedSizeType == null) return SizedBox.shrink();

    List<String> units = sizeUnits[selectedSizeType]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Unit',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Color(0xFFE0E7ED), width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedSizeUnit,
              isExpanded: true,
              hint: Text(
                'Unit',
                style: TextStyle(
                  color: Color(0xFF95A5B5),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              icon: Icon(Icons.keyboard_arrow_down, color: Color(0xFF1A5F7A)),
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              borderRadius: BorderRadius.circular(10),
              items: units.map((String unit) {
                return DropdownMenuItem<String>(
                  value: unit,
                  child: Row(
                    children: [
                      Icon(
                        Icons.straighten,
                        color: Color(0xFF1A5F7A),
                        size: 16,
                      ),
                      SizedBox(width: 8),
                      Text(
                        unit,
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF2C3E50),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  selectedSizeUnit = value;
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSizeValueField() {
    if (selectedSizeType == null) return SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Value',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: sizeValueController,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: 'Enter value',
            hintStyle: TextStyle(color: Color(0xFF95A5B5), fontSize: 14),
            prefixIcon: Icon(Icons.dialpad, color: Color(0xFF1A5F7A), size: 18),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Color(0xFFE0E7ED), width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Color(0xFF1A5F7A), width: 2),
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF2C3E50),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    bool enabled = true,
    TextInputType? keyboardType,
    IconData? prefixIcon,
    Widget? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, color: Color(0xFF1A5F7A), size: 20)
                : null,
            suffixIcon: suffix != null
                ? Padding(padding: EdgeInsets.all(8), child: suffix)
                : null,
            filled: true,
            fillColor: enabled ? Color(0xFFF8FAFB) : Color(0xFFE8EEF2),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Color(0xFFE0E7ED), width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Color(0xFF1A5F7A), width: 2),
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
          style: TextStyle(
            fontSize: 15,
            color: enabled ? Color(0xFF2C3E50) : Color(0xFF95A5B5),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
    IconData? prefixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A6C7D),
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Color(0xFFF8FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Color(0xFFE0E7ED), width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              hint: Text(
                'Select $label',
                style: TextStyle(
                  color: Color(0xFF95A5B5),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              icon: Icon(Icons.keyboard_arrow_down, color: Color(0xFF1A5F7A)),
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              borderRadius: BorderRadius.circular(12),
              items: items.map((String item) {
                // Special styling for "Add Custom Item" option
                bool isAddOption = item == '➕ Add Custom Item';
                return DropdownMenuItem<String>(
                  value: item,
                  child: Row(
                    children: [
                      if (prefixIcon != null && !isAddOption) ...[
                        Icon(prefixIcon, color: Color(0xFF1A5F7A), size: 20),
                        SizedBox(width: 12),
                      ],
                      Text(
                        item,
                        style: TextStyle(
                          fontSize: 15,
                          color: isAddOption
                              ? Color(0xFF1A5F7A)
                              : Color(0xFF2C3E50),
                          fontWeight: isAddOption
                              ? FontWeight.w700
                              : FontWeight.w500,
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
      ],
    );
  }

  Widget _buildCurrentStockCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF1A5F7A).withOpacity(0.08),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Color(0xFF1A5F7A).withOpacity(0.05),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Expanded(flex: 3, child: _buildTableHeader('Item Name')),
                Expanded(
                  flex: 2,
                  child: _buildTableHeader('Qty', centered: true),
                ),
                Expanded(
                  flex: 2,
                  child: _buildTableHeader('Purchase', centered: true),
                ),
                Expanded(
                  flex: 2,
                  child: _buildTableHeader('Sale', centered: true),
                ),
                SizedBox(width: 40),
              ],
            ),
          ),
          // Data rows
          ListView.separated(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            itemCount: stockData.length,
            separatorBuilder: (context, index) =>
                Divider(height: 1, color: Color(0xFFE0E7ED)),
            itemBuilder: (context, index) {
              final item = stockData[index];
              return InkWell(
                onTap: () => _showUpdateStockModal(item['item']),
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['item'],
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2C3E50),
                              ),
                            ),
                            SizedBox(height: 2),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: item['quantity'] < 50
                                    ? Color(0xFFFFEBEE)
                                    : Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item['quantity'] < 50
                                    ? 'Low Stock'
                                    : 'In Stock',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: item['quantity'] < 50
                                      ? Color(0xFFD32F2F)
                                      : Color(0xFF388E3C),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: _buildTableCell(
                          item['quantity'].toString(),
                          centered: true,
                          bold: true,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: _buildTableCell(
                          '₹${item['purchasePrice'].toStringAsFixed(0)}',
                          centered: true,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: _buildTableCell(
                          '₹${item['salePrice'].toStringAsFixed(0)}',
                          centered: true,
                          color: Color(0xFF1A5F7A),
                        ),
                      ),
                      Container(
                        width: 40,
                        child: IconButton(
                          icon: Icon(
                            Icons.edit_outlined,
                            color: Color(0xFF1A5F7A),
                            size: 20,
                          ),
                          onPressed: () => _showUpdateStockModal(item['item']),
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints(),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(String text, {bool centered = false}) {
    return Text(
      text,
      textAlign: centered ? TextAlign.center : TextAlign.left,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: Color(0xFF5A6C7D),
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildTableCell(
    String text, {
    bool centered = false,
    bool bold = false,
    Color? color,
  }) {
    return Text(
      text,
      textAlign: centered ? TextAlign.center : TextAlign.left,
      style: TextStyle(
        fontSize: 13,
        fontWeight: bold ? FontWeight.bold : FontWeight.w500,
        color: color ?? Color(0xFF2C3E50),
      ),
    );
  }
}

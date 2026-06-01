import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Product Movement',
      theme: ThemeData(primarySwatch: Colors.indigo, useMaterial3: false),
      home: const ProductMovementScreen(),
    );
  }
}

// ================== MAIN SCREEN ==================

class ProductMovementScreen extends StatefulWidget {
  const ProductMovementScreen({Key? key}) : super(key: key);

  @override
  State<ProductMovementScreen> createState() => _ProductMovementScreenState();
}

class _ProductMovementScreenState extends State<ProductMovementScreen> {
  MovementType _movementType = MovementType.stockIn;

  final List<Customer> _customers = [
    Customer(
      id: '1',
      name: 'Ahmed Khan',
      phone: '+92 300 1234567',
      customerType: CustomerType.buyer,
    ),
    Customer(
      id: '2',
      name: 'Hassan Traders',
      phone: '+92 301 9876543',
      customerType: CustomerType.seller,
    ),
    Customer(
      id: '3',
      name: 'Bilal Steel',
      phone: '+92 333 4567890',
      customerType: CustomerType.both,
    ),
  ];

  final List<Product> _availableProducts = [
    Product(id: '1', name: 'Steel Rods', unit: 'kg'),
    Product(id: '2', name: 'Iron Sheets', unit: 'pcs'),
    Product(id: '3', name: 'Cement Bags', unit: 'bags'),
    Product(id: '4', name: 'Angle Iron', unit: 'ft'),
    Product(id: '5', name: 'Pipes', unit: 'ft'),
  ];

  final List<MovementHistory> _movementHistory = [];
  final List<ProductRow> _productRows = [];
  final List<ExpenseRow> _expenseRows = [];

  Customer? _selectedCustomer;

  final _dateController = TextEditingController(
    text: DateFormat('dd/MM/yyyy').format(DateTime.now()),
  );
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();
  final _paidAmountController = TextEditingController(text: '0');

  PaymentMethod _paymentMethod = PaymentMethod.cash;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadSampleMovementHistory();
    _addProductRow();
  }

  void _loadSampleMovementHistory() {
    _movementHistory.addAll([
      MovementHistory(
        date: DateTime.now().subtract(const Duration(days: 5)),
        productName: 'Steel Rods',
        inQty: 500,
        outQty: 0,
        balanceAfter: 500,
        customerName: 'Hassan Traders',
        type: MovementType.stockIn,
      ),
      MovementHistory(
        date: DateTime.now().subtract(const Duration(days: 3)),
        productName: 'Steel Rods',
        inQty: 0,
        outQty: 200,
        balanceAfter: 300,
        customerName: 'Ahmed Khan',
        type: MovementType.stockOut,
      ),
    ]);
  }

  void _addProductRow() {
    setState(() => _productRows.add(ProductRow()));
  }

  void _removeProductRow(int index) {
    setState(() => _productRows.removeAt(index));
  }

  void _addExpenseRow() {
    setState(() => _expenseRows.add(ExpenseRow()));
  }

  void _removeExpenseRow(int index) {
    setState(() => _expenseRows.removeAt(index));
  }

  double _calculateProductTotal() {
    return _productRows.fold(0, (sum, row) {
      final q = double.tryParse(row.quantityController.text) ?? 0;
      final r = double.tryParse(row.rateController.text) ?? 0;
      return sum + (q * r);
    });
  }

  double _calculateExpenseTotal() {
    return _expenseRows.fold(
      0,
      (sum, row) => sum + (double.tryParse(row.amountController.text) ?? 0),
    );
  }

  double _calculateGrandTotal() =>
      _calculateProductTotal() + _calculateExpenseTotal();

  // ================== UI ==================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A237E),
        title: const Text(
          'Product Movement (IN / OUT)',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            onPressed: _showMovementHistory,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildMovementTypeSelector(),
            _buildCustomerSection(),
            _buildProductSection(),
            _buildExpenseSection(),
            _buildPaymentSection(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ================== SECTIONS ==================

  Widget _buildMovementTypeSelector() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _movementButton(
              'STOCK IN',
              Colors.green,
              MovementType.stockIn,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _movementButton(
              'STOCK OUT',
              Colors.red,
              MovementType.stockOut,
            ),
          ),
        ],
      ),
    );
  }

  Widget _movementButton(String title, Color color, MovementType type) {
    final selected = _movementType == type;
    return GestureDetector(
      onTap: () => setState(() => _movementType = type),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.15) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color),
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomerSection() {
    return _card(
      title: 'Customer / Party',
      icon: Icons.person,
      child: DropdownButtonFormField<Customer>(
        value: _selectedCustomer,
        items: _customers
            .map((c) => DropdownMenuItem(value: c, child: Text(c.name)))
            .toList(),
        onChanged: (v) => setState(() => _selectedCustomer = v),
        decoration: const InputDecoration(
          hintText: 'Select customer',
          filled: true,
        ),
      ),
    );
  }

  Widget _buildProductSection() {
    return _card(
      title: 'Products',
      icon: Icons.inventory,
      child: Column(
        children: [
          ..._productRows.asMap().entries.map((e) => _productRow(e.key)),
          TextButton.icon(
            onPressed: _addProductRow,
            icon: const Icon(Icons.add),
            label: const Text('Add Product'),
          ),
        ],
      ),
    );
  }

  Widget _productRow(int index) {
    final row = _productRows[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: row.quantityController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Qty'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: row.rateController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Rate',
                prefixIcon: Icon(Icons.attach_money),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.red),
            onPressed: () => _removeProductRow(index),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseSection() {
    return _card(
      title: 'Expenses',
      icon: Icons.money_off,
      child: Column(
        children: [
          ..._expenseRows.asMap().entries.map((e) => _expenseRow(e.key)),
          TextButton.icon(
            onPressed: _addExpenseRow,
            icon: const Icon(Icons.add),
            label: const Text('Add Expense'),
          ),
        ],
      ),
    );
  }

  Widget _expenseRow(int index) {
    final row = _expenseRows[index];
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: row.amountController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount',
              prefixIcon: Icon(Icons.attach_money),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, color: Colors.red),
          onPressed: () => _removeExpenseRow(index),
        ),
      ],
    );
  }

  Widget _buildPaymentSection() {
    return _card(
      title: 'Payment Summary',
      icon: Icons.payment,
      child: Text(
        'Total: Rs ${_calculateGrandTotal().toStringAsFixed(0)}',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF1A237E)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  void _showMovementHistory() {
    showModalBottomSheet(
      context: context,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(16),
        children: _movementHistory
            .map(
              (m) => ListTile(
                title: Text(m.productName),
                subtitle: Text(m.customerName),
              ),
            )
            .toList(),
      ),
    );
  }
}

// ================== MODELS ==================

enum MovementType { stockIn, stockOut }

enum CustomerType { buyer, seller, both }

enum PaymentMethod { cash, bank, online, credit }

class Customer {
  final String id;
  final String name;
  final String phone;
  final CustomerType customerType;

  Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.customerType,
  });
}

class Product {
  final String id;
  final String name;
  final String unit;

  Product({required this.id, required this.name, required this.unit});
}

class ProductRow {
  final quantityController = TextEditingController();
  final rateController = TextEditingController();
}

class ExpenseRow {
  final amountController = TextEditingController();
}

class MovementHistory {
  final DateTime date;
  final String productName;
  final double inQty;
  final double outQty;
  final double balanceAfter;
  final String customerName;
  final MovementType type;

  MovementHistory({
    required this.date,
    required this.productName,
    required this.inQty,
    required this.outQty,
    required this.balanceAfter,
    required this.customerName,
    required this.type,
  });
}

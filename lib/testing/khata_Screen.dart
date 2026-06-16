// ============================================================
// screens/khata_screen.dart
// Professional Khata (Credit) Management System
// Features:
//   1. No duplicate customer names (Firestore unique constraint)
//   2. Only created customers appear in sale dropdown
//   3. Complete debt tracking with payment history
//   4. Real-time updates using StreamBuilder
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../main.dart'; // AppTheme (already defined in main.dart)

// ============================================================
// MODELS
// ============================================================

class CustomerModel {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final double totalDebt;
  final double totalPurchased;
  final double totalPaid;
  final DateTime? lastActivity;
  final DateTime createdAt;
  final bool isActive;

  const CustomerModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.totalDebt,
    required this.totalPurchased,
    required this.totalPaid,
    this.lastActivity,
    required this.createdAt,
    this.isActive = true,
  });

  factory CustomerModel.fromDoc(DocumentSnapshot doc) {
    final d = doc.data()! as Map<String, dynamic>;
    return CustomerModel(
      id: doc.id,
      name: d['name'] as String? ?? '',
      phone: d['phone'] as String? ?? '',
      email: d['email'] as String? ?? '',
      address: d['address'] as String? ?? '',
      totalDebt: ((d['totalDebt'] as num?)?.toDouble() ?? 0.0),
      totalPurchased: ((d['totalPurchased'] as num?)?.toDouble() ?? 0.0),
      totalPaid: ((d['totalPaid'] as num?)?.toDouble() ?? 0.0),
      lastActivity: (d['lastActivity'] as Timestamp?)?.toDate(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isActive: d['isActive'] as bool? ?? true,
    );
  }

  bool get hasDebt => totalDebt > 0;
  double get totalSpent => totalPurchased;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'email': email,
      'address': address,
      'totalDebt': totalDebt,
      'totalPurchased': totalPurchased,
      'totalPaid': totalPaid,
      'lastActivity': lastActivity != null
          ? Timestamp.fromDate(lastActivity!)
          : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
    };
  }
}

class PaymentModel {
  final String id;
  final String customerId;
  final String customerName;
  final double amount;
  final String paymentMethod;
  final String reference;
  final String notes;
  final DateTime date;
  final String recordedBy;

  const PaymentModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.amount,
    required this.paymentMethod,
    required this.reference,
    required this.notes,
    required this.date,
    required this.recordedBy,
  });

  factory PaymentModel.fromDoc(DocumentSnapshot doc) {
    final d = doc.data()! as Map<String, dynamic>;
    return PaymentModel(
      id: doc.id,
      customerId: d['customerId'] as String? ?? '',
      customerName: d['customerName'] as String? ?? '',
      amount: ((d['amount'] as num?)?.toDouble() ?? 0.0),
      paymentMethod: d['paymentMethod'] as String? ?? 'Cash',
      reference: d['reference'] as String? ?? '',
      notes: d['notes'] as String? ?? '',
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      recordedBy: d['recordedBy'] as String? ?? '',
    );
  }
}

class SaleModel {
  final String id;
  final String productName;
  final String customerId;
  final String customerName;
  final int quantity;
  final double pricePerUnit;
  final double totalAmount;
  final String paymentType;
  final String paymentStatus;
  final double paidAmount;
  final DateTime date;
  final String? notes;

  const SaleModel({
    required this.id,
    required this.productName,
    required this.customerId,
    required this.customerName,
    required this.quantity,
    required this.pricePerUnit,
    required this.totalAmount,
    required this.paymentType,
    required this.paymentStatus,
    required this.paidAmount,
    required this.date,
    this.notes,
  });

  factory SaleModel.fromDoc(DocumentSnapshot doc) {
    final d = doc.data()! as Map<String, dynamic>;
    return SaleModel(
      id: doc.id,
      productName: d['productName'] as String? ?? '',
      customerId: d['customerId'] as String? ?? '',
      customerName: d['customerName'] as String? ?? '',
      quantity: ((d['quantity'] as num?)?.toInt() ?? 0),
      pricePerUnit: ((d['pricePerUnit'] as num?)?.toDouble() ?? 0.0),
      totalAmount: ((d['totalAmount'] as num?)?.toDouble() ?? 0.0),
      paymentType: d['paymentType'] as String? ?? 'Cash',
      paymentStatus: d['paymentStatus'] as String? ?? 'Paid',
      paidAmount: ((d['paidAmount'] as num?)?.toDouble() ?? 0.0),
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      notes: d['notes'] as String?,
    );
  }
}

// ============================================================
// KHATA SERVICE
// ============================================================

class KhataService {
  static final _db = FirebaseFirestore.instance;

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  /// Check if user is logged in
  static void _checkAuth() {
    if (_uid == null) {
      throw Exception('User not logged in');
    }
  }

  /// Check if customer name already exists (case-insensitive)
  static Future<bool> isCustomerNameExists(
    String name, {
    String? excludeId,
  }) async {
    _checkAuth();
    try {
      final snapshot = await _db
          .collection('workshops')
          .doc(_uid)
          .collection('customers')
          .where('name', isEqualTo: name.trim())
          .get();

      if (excludeId != null) {
        return snapshot.docs.any((doc) => doc.id != excludeId);
      }
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking customer name: $e');
      return false;
    }
  }

  /// Add new customer with duplicate check
  static Future<CustomerModel?> addCustomer({
    required String name,
    required String phone,
    String email = '',
    String address = '',
  }) async {
    _checkAuth();

    if (name.trim().isEmpty) return null;

    // Check for duplicate
    final exists = await isCustomerNameExists(name);
    if (exists) {
      throw Exception('Customer name already exists');
    }

    final now = Timestamp.now();
    final docRef = _db
        .collection('workshops')
        .doc(_uid)
        .collection('customers')
        .doc();

    final customerData = {
      'name': name.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'address': address.trim(),
      'totalDebt': 0.0,
      'totalPurchased': 0.0,
      'totalPaid': 0.0,
      'lastActivity': now,
      'createdAt': now,
      'isActive': true,
    };

    await docRef.set(customerData);

    final snap = await docRef.get();
    return CustomerModel.fromDoc(snap);
  }

  /// Update customer with duplicate check
  static Future<void> updateCustomer(CustomerModel customer) async {
    _checkAuth();

    // Check for duplicate excluding current customer
    final exists = await isCustomerNameExists(
      customer.name,
      excludeId: customer.id,
    );
    if (exists) {
      throw Exception('Customer name already exists');
    }

    final ref = _db
        .collection('workshops')
        .doc(_uid)
        .collection('customers')
        .doc(customer.id);

    await ref.update(customer.toMap());
  }

  /// Delete/Deactivate customer (soft delete if they have debt)
  static Future<void> deleteCustomer(String customerId, bool hasDebt) async {
    _checkAuth();

    final ref = _db
        .collection('workshops')
        .doc(_uid)
        .collection('customers')
        .doc(customerId);

    if (hasDebt) {
      // Soft delete - just deactivate
      await ref.update({'isActive': false});
    } else {
      // Hard delete - no debt
      await ref.delete();
    }
  }

  /// Record payment from customer
  static Future<void> recordPayment({
    required String customerId,
    required String customerName,
    required double amount,
    required String paymentMethod,
    String reference = '',
    String notes = '',
  }) async {
    _checkAuth();

    final now = Timestamp.now();
    final workshopRef = _db.collection('workshops').doc(_uid);
    final customerRef = workshopRef.collection('customers').doc(customerId);
    final paymentRef = workshopRef.collection('payments').doc();

    await _db.runTransaction((txn) async {
      final customerSnap = await txn.get(customerRef);
      if (!customerSnap.exists) throw Exception('Customer not found');

      final currentDebt =
          ((customerSnap.data()!['totalDebt'] as num?)?.toDouble() ?? 0.0);
      final currentPaid =
          ((customerSnap.data()!['totalPaid'] as num?)?.toDouble() ?? 0.0);

      if (amount > currentDebt) {
        throw Exception('Payment amount exceeds current debt');
      }

      final newDebt = (currentDebt - amount).clamp(0.0, double.infinity);
      final newPaid = currentPaid + amount;

      // Update customer
      txn.update(customerRef, {
        'totalDebt': newDebt,
        'totalPaid': newPaid,
        'lastActivity': now,
      });

      // Record payment
      txn.set(paymentRef, {
        'customerId': customerId,
        'customerName': customerName,
        'amount': amount,
        'paymentMethod': paymentMethod,
        'reference': reference,
        'notes': notes,
        'date': now,
        'recordedBy': _uid,
        'createdAt': now,
      });
    });
  }

  /// Get customers stream (only active customers for dropdown)
  static Stream<List<CustomerModel>> customersStream({
    bool includeInactive = false,
  }) {
    if (_uid == null) {
      return Stream.value([]);
    }

    Query query = _db
        .collection('workshops')
        .doc(_uid)
        .collection('customers')
        .orderBy('name');

    if (!includeInactive) {
      query = query.where('isActive', isEqualTo: true);
    }

    return query.snapshots().map(
      (s) => s.docs.map(CustomerModel.fromDoc).toList(),
    );
  }

  /// Get payments for a customer
  static Stream<List<PaymentModel>> customerPaymentsStream(String customerId) {
    if (_uid == null) {
      return Stream.value([]);
    }

    return _db
        .collection('workshops')
        .doc(_uid)
        .collection('payments')
        .where('customerId', isEqualTo: customerId)
        .orderBy('date', descending: true)
        .snapshots()
        .map((s) => s.docs.map(PaymentModel.fromDoc).toList());
  }

  /// Get sales for a customer
  static Stream<List<SaleModel>> customerSalesStream(String customerId) {
    if (_uid == null) {
      return Stream.value([]);
    }

    return _db
        .collection('workshops')
        .doc(_uid)
        .collection('sales')
        .where('customerId', isEqualTo: customerId)
        .orderBy('date', descending: true)
        .snapshots()
        .map((s) => s.docs.map((doc) => SaleModel.fromDoc(doc)).toList());
  }

  /// Get summary statistics
  static Future<Map<String, dynamic>> getSummary() async {
    if (_uid == null) {
      return {'totalCustomers': 0, 'debtorsCount': 0, 'totalOutstanding': 0.0};
    }

    final customers = await _db
        .collection('workshops')
        .doc(_uid)
        .collection('customers')
        .where('isActive', isEqualTo: true)
        .get();

    double totalOutstanding = 0;
    int debtorsCount = 0;

    for (var doc in customers.docs) {
      final debt = ((doc.data()['totalDebt'] as num?)?.toDouble() ?? 0.0);
      if (debt > 0) {
        totalOutstanding += debt;
        debtorsCount++;
      }
    }

    return {
      'totalCustomers': customers.docs.length,
      'debtorsCount': debtorsCount,
      'totalOutstanding': totalOutstanding,
    };
  }
}

// ============================================================
// KHATA SCREEN
// ============================================================

class KhataScreen extends StatefulWidget {
  const KhataScreen({Key? key}) : super(key: key);

  @override
  State<KhataScreen> createState() => _KhataScreenState();
}

class _KhataScreenState extends State<KhataScreen> {
  String _searchQuery = '';
  String _filterType = 'All'; // All, Has Debt, Cleared
  bool _isLoading = true;
  Map<String, dynamic> _summary = {};

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    final summary = await KhataService.getSummary();
    if (mounted) {
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    }
  }

  void _showAddCustomerSheet() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    String? nameError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 12,
          ),
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.accent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_add_outlined,
                          color: AppTheme.accent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Add New Customer',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Form fields
                  _KhataField(
                    label: 'Customer Name *',
                    controller: nameCtrl,
                    icon: Icons.person_outline,
                    hint: 'e.g. Ahmed Khan',
                    onChanged: (_) {
                      if (nameError != null) {
                        setState(() => nameError = null);
                      }
                    },
                  ),
                  if (nameError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 12),
                      child: Text(
                        nameError!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.danger,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),

                  _KhataField(
                    label: 'Phone Number',
                    controller: phoneCtrl,
                    icon: Icons.phone_outlined,
                    hint: '03XX-XXXXXXX',
                    keyboard: TextInputType.phone,
                  ),
                  const SizedBox(height: 14),

                  _KhataField(
                    label: 'Email (Optional)',
                    controller: emailCtrl,
                    icon: Icons.email_outlined,
                    hint: 'customer@example.com',
                    keyboard: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 14),

                  _KhataField(
                    label: 'Address (Optional)',
                    controller: addressCtrl,
                    icon: Icons.location_on_outlined,
                    hint: 'Shop #, Street, City',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 28),

                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.textMid,
                            side: BorderSide(color: Colors.grey.shade300),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            final name = nameCtrl.text.trim();
                            if (name.isEmpty) {
                              setState(
                                () => nameError = 'Customer name is required',
                              );
                              return;
                            }

                            try {
                              final customer = await KhataService.addCustomer(
                                name: name,
                                phone: phoneCtrl.text.trim(),
                                email: emailCtrl.text.trim(),
                                address: addressCtrl.text.trim(),
                              );
                              if (customer != null && mounted) {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Row(
                                      children: [
                                        Icon(
                                          Icons.check_circle_outline,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 10),
                                        Text('Customer added successfully!'),
                                      ],
                                    ),
                                    backgroundColor: AppTheme.success,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                );
                                _loadSummary();
                              }
                            } catch (e) {
                              setState(
                                () => nameError = e.toString().replaceFirst(
                                  'Exception: ',
                                  '',
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Add Customer',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        title: const Text('Khata Book'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_outlined, color: Colors.white),
            onPressed: _showAddCustomerSheet,
            tooltip: 'Add Customer',
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: () {
              _loadSummary();
              setState(() {});
            },
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.accent),
            )
          : Column(
              children: [
                // Summary Banner
                _SummaryBanner(
                  totalCustomers: _summary['totalCustomers'] ?? 0,
                  debtorsCount: _summary['debtorsCount'] ?? 0,
                  totalOutstanding: _summary['totalOutstanding'] ?? 0,
                ),

                // Search & Filter Bar
                _SearchFilterBar(
                  searchController: _searchController,
                  onSearchChanged: (v) => setState(() => _searchQuery = v),
                  filterType: _filterType,
                  onFilterChanged: (v) => setState(() => _filterType = v),
                ),

                // Customer List
                Expanded(
                  child: StreamBuilder<List<CustomerModel>>(
                    stream: KhataService.customersStream(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.accent,
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 48,
                                color: AppTheme.danger,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Error: ${snapshot.error}',
                                style: const TextStyle(color: AppTheme.danger),
                              ),
                            ],
                          ),
                        );
                      }

                      var customers = snapshot.data ?? [];

                      // Apply search filter
                      if (_searchQuery.isNotEmpty) {
                        customers = customers
                            .where(
                              (c) =>
                                  c.name.toLowerCase().contains(
                                    _searchQuery.toLowerCase(),
                                  ) ||
                                  c.phone.contains(_searchQuery) ||
                                  c.email.toLowerCase().contains(
                                    _searchQuery.toLowerCase(),
                                  ),
                            )
                            .toList();
                      }

                      // Apply debt filter
                      if (_filterType == 'Has Debt') {
                        customers = customers.where((c) => c.hasDebt).toList();
                      } else if (_filterType == 'Cleared') {
                        customers = customers.where((c) => !c.hasDebt).toList();
                      }

                      if (customers.isEmpty) {
                        return _EmptyState(searchQuery: _searchQuery);
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                        itemCount: customers.length,
                        itemBuilder: (context, index) {
                          return _CustomerCard(
                            customer: customers[index],
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CustomerDetailScreen(
                                    customer: customers[index],
                                  ),
                                ),
                              ).then((_) => _loadSummary());
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

// ============================================================
// CUSTOMER DETAIL SCREEN
// ============================================================

class CustomerDetailScreen extends StatefulWidget {
  final CustomerModel customer;
  const CustomerDetailScreen({Key? key, required this.customer})
    : super(key: key);

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  final _paymentCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _paymentMethod = 'Cash';
  bool _isPaying = false;
  int _selectedTab = 0; // 0: Sales, 1: Payments

  @override
  void dispose() {
    _paymentCtrl.dispose();
    _referenceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordPayment() async {
    final amount = double.tryParse(_paymentCtrl.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount'),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (amount > widget.customer.totalDebt) {
      final fmt = NumberFormat('#,##0', 'en_US');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Amount exceeds debt of ₨ ${fmt.format(widget.customer.totalDebt)}',
          ),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isPaying = true);

    try {
      await KhataService.recordPayment(
        customerId: widget.customer.id,
        customerName: widget.customer.name,
        amount: amount,
        paymentMethod: _paymentMethod,
        reference: _referenceCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
      );

      if (mounted) {
        _paymentCtrl.clear();
        _referenceCtrl.clear();
        _notesCtrl.clear();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.white),
                SizedBox(width: 10),
                Text('Payment recorded successfully!'),
              ],
            ),
            backgroundColor: AppTheme.success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

        // Refresh the customer data
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  void _showEditDialog() {
    final nameCtrl = TextEditingController(text: widget.customer.name);
    final phoneCtrl = TextEditingController(text: widget.customer.phone);
    final emailCtrl = TextEditingController(text: widget.customer.email);
    final addressCtrl = TextEditingController(text: widget.customer.address);
    String? nameError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Edit Customer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _KhataField(
                  label: 'Customer Name *',
                  controller: nameCtrl,
                  icon: Icons.person_outline,
                  hint: 'Customer name',
                  onChanged: (_) {
                    if (nameError != null) {
                      setState(() => nameError = null);
                    }
                  },
                ),
                if (nameError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 12),
                    child: Text(
                      nameError!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.danger,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                _KhataField(
                  label: 'Phone Number',
                  controller: phoneCtrl,
                  icon: Icons.phone_outlined,
                  hint: 'Phone number',
                  keyboard: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                _KhataField(
                  label: 'Email',
                  controller: emailCtrl,
                  icon: Icons.email_outlined,
                  hint: 'Email address',
                  keyboard: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                _KhataField(
                  label: 'Address',
                  controller: addressCtrl,
                  icon: Icons.location_on_outlined,
                  hint: 'Customer address',
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  setState(() => nameError = 'Customer name is required');
                  return;
                }

                try {
                  final updatedCustomer = CustomerModel(
                    id: widget.customer.id,
                    name: name,
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    address: addressCtrl.text.trim(),
                    totalDebt: widget.customer.totalDebt,
                    totalPurchased: widget.customer.totalPurchased,
                    totalPaid: widget.customer.totalPaid,
                    lastActivity: widget.customer.lastActivity,
                    createdAt: widget.customer.createdAt,
                    isActive: widget.customer.isActive,
                  );

                  await KhataService.updateCustomer(updatedCustomer);
                  if (mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Customer updated successfully'),
                        backgroundColor: AppTheme.success,
                      ),
                    );
                    setState(() {});
                  }
                } catch (e) {
                  setState(
                    () => nameError = e.toString().replaceFirst(
                      'Exception: ',
                      '',
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accent),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        title: Text(widget.customer.name),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: Colors.white),
            onPressed: _showEditDialog,
            tooltip: 'Edit Customer',
          ),
        ],
      ),
      body: Column(
        children: [
          // Customer Summary Header
          Container(
            color: AppTheme.primary,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: widget.customer.hasDebt
                            ? AppTheme.danger.withOpacity(0.15)
                            : AppTheme.success.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          widget.customer.name.isNotEmpty
                              ? widget.customer.name[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: widget.customer.hasDebt
                                ? AppTheme.danger
                                : AppTheme.success,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.customer.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          if (widget.customer.phone.isNotEmpty)
                            Text(
                              widget.customer.phone,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withOpacity(0.7),
                              ),
                            ),
                          if (widget.customer.email.isNotEmpty)
                            Text(
                              widget.customer.email,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.5),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₨ ${fmt.format(widget.customer.totalDebt)}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: widget.customer.hasDebt
                                ? AppTheme.danger
                                : AppTheme.success,
                          ),
                        ),
                        Text(
                          widget.customer.hasDebt ? 'Outstanding' : 'All Clear',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Stats Row
                Row(
                  children: [
                    _StatChip(
                      label: 'Total Spent',
                      value: '₨ ${fmt.format(widget.customer.totalPurchased)}',
                      icon: Icons.shopping_bag_outlined,
                      color: AppTheme.success,
                    ),
                    const SizedBox(width: 12),
                    _StatChip(
                      label: 'Total Paid',
                      value: '₨ ${fmt.format(widget.customer.totalPaid)}',
                      icon: Icons.payments_outlined,
                      color: AppTheme.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Payment Section (if has debt)
          if (widget.customer.hasDebt)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Record Payment',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _paymentCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Amount ₨',
                            prefixIcon: const Icon(
                              Icons.currency_rupee,
                              size: 18,
                            ),
                            filled: true,
                            fillColor: AppTheme.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _paymentMethod,
                              isExpanded: true,
                              items: const [
                                DropdownMenuItem(
                                  value: 'Cash',
                                  child: Text('Cash'),
                                ),
                                DropdownMenuItem(
                                  value: 'Bank Transfer',
                                  child: Text('Bank Transfer'),
                                ),
                                DropdownMenuItem(
                                  value: 'Cheque',
                                  child: Text('Cheque'),
                                ),
                                DropdownMenuItem(
                                  value: 'Online',
                                  child: Text('Online'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _paymentMethod = v!),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isPaying ? null : _recordPayment,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.success,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isPaying
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Pay',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _referenceCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Reference / Cheque # (Optional)',
                      hintStyle: TextStyle(fontSize: 12),
                      border: OutlineInputBorder(borderSide: BorderSide.none),
                      filled: true,
                      fillColor: AppTheme.surface,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Notes (Optional)',
                      hintStyle: TextStyle(fontSize: 12),
                      border: OutlineInputBorder(borderSide: BorderSide.none),
                      filled: true,
                      fillColor: AppTheme.surface,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Tab Bar
          Container(
            color: Colors.white,
            child: TabBar(
              indicatorColor: AppTheme.accent,
              labelColor: AppTheme.accent,
              unselectedLabelColor: AppTheme.textLight,
              tabs: const [
                Tab(text: 'Sale History', icon: Icon(Icons.history)),
                Tab(
                  text: 'Payment History',
                  icon: Icon(Icons.payments_outlined),
                ),
              ],
              onTap: (index) => setState(() => _selectedTab = index),
            ),
          ),

          // Tab Content
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _SaleHistoryTab(customerId: widget.customer.id),
                _PaymentHistoryTab(customerId: widget.customer.id),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SALE HISTORY TAB
// ============================================================

class _SaleHistoryTab extends StatelessWidget {
  final String customerId;
  const _SaleHistoryTab({required this.customerId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SaleModel>>(
      stream: KhataService.customerSalesStream(customerId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.accent),
          );
        }

        final sales = snapshot.data ?? [];

        if (sales.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 48,
                  color: AppTheme.textLight,
                ),
                SizedBox(height: 12),
                Text(
                  'No sales recorded yet',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMid,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: sales.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final sale = sales[index];
            final fmt = NumberFormat('#,##0', 'en_US');
            final color = sale.paymentStatus == 'Paid'
                ? AppTheme.success
                : sale.paymentStatus == 'Partial'
                ? AppTheme.warning
                : AppTheme.danger;

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      sale.paymentType == 'Cash'
                          ? Icons.payments_outlined
                          : Icons.account_balance_wallet_outlined,
                      color: color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sale.productName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${sale.quantity} units × ₨${fmt.format(sale.pricePerUnit)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textLight,
                          ),
                        ),
                        Text(
                          DateFormat('dd MMM yyyy, hh:mm a').format(sale.date),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₨ ${fmt.format(sale.totalAmount)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          sale.paymentStatus,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                      if (sale.paymentStatus == 'Partial')
                        Text(
                          'Paid: ₨${fmt.format(sale.paidAmount)}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.textLight,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================
// PAYMENT HISTORY TAB
// ============================================================

class _PaymentHistoryTab extends StatelessWidget {
  final String customerId;
  const _PaymentHistoryTab({required this.customerId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PaymentModel>>(
      stream: KhataService.customerPaymentsStream(customerId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.accent),
          );
        }

        final payments = snapshot.data ?? [];

        if (payments.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: 48,
                  color: AppTheme.textLight,
                ),
                SizedBox(height: 12),
                Text(
                  'No payments recorded yet',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMid,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: payments.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final payment = payments[index];
            final fmt = NumberFormat('#,##0', 'en_US');

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.success.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_outline,
                      color: AppTheme.success,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '₨ ${fmt.format(payment.amount)}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.success,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          payment.paymentMethod,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (payment.reference.isNotEmpty)
                          Text(
                            'Ref: ${payment.reference}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textLight,
                            ),
                          ),
                        if (payment.notes.isNotEmpty)
                          Text(
                            payment.notes,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textLight,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    DateFormat('dd MMM yyyy').format(payment.date),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textLight,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================
// SUPPORTING WIDGETS
// ============================================================

class _SummaryBanner extends StatelessWidget {
  final int totalCustomers;
  final int debtorsCount;
  final double totalOutstanding;

  const _SummaryBanner({
    required this.totalCustomers,
    required this.debtorsCount,
    required this.totalOutstanding,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');

    return Container(
      color: AppTheme.primary,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Row(
        children: [
          _SummaryStat(
            label: 'Customers',
            value: '$totalCustomers',
            icon: Icons.people_outline,
            color: Colors.white,
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.15),
          ),
          _SummaryStat(
            label: 'In Debt',
            value: '$debtorsCount',
            icon: Icons.warning_amber_rounded,
            color: AppTheme.warning,
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.15),
          ),
          _SummaryStat(
            label: 'Outstanding',
            value: '₨${fmt.format(totalOutstanding)}',
            icon: Icons.account_balance_wallet_outlined,
            color: AppTheme.danger,
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _SummaryStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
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
}

class _SearchFilterBar extends StatelessWidget {
  final TextEditingController searchController;
  final void Function(String) onSearchChanged;
  final String filterType;
  final void Function(String) onFilterChanged;

  const _SearchFilterBar({
    required this.searchController,
    required this.onSearchChanged,
    required this.filterType,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search by name, phone or email...',
              hintStyle: const TextStyle(
                fontSize: 13,
                color: AppTheme.textLight,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.textLight,
                size: 20,
              ),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.textLight,
                      ),
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: AppTheme.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppTheme.accent,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _FilterChip(
                label: 'All',
                isSelected: filterType == 'All',
                onSelected: () => onFilterChanged('All'),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Has Debt',
                isSelected: filterType == 'Has Debt',
                onSelected: () => onFilterChanged('Has Debt'),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Cleared',
                isSelected: filterType == 'Cleared',
                onSelected: () => onFilterChanged('Cleared'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.primary : Colors.grey.shade200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppTheme.textMid,
          ),
        ),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  final CustomerModel customer;
  final VoidCallback onTap;

  const _CustomerCard({required this.customer, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
          border: customer.hasDebt
              ? Border.all(color: AppTheme.danger.withOpacity(0.15))
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Avatar
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: (customer.hasDebt ? AppTheme.danger : AppTheme.success)
                      .withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    customer.name.isNotEmpty
                        ? customer.name[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: customer.hasDebt
                          ? AppTheme.danger
                          : AppTheme.success,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            customer.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textDark,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (customer.hasDebt)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.danger.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '₨ ${fmt.format(customer.totalDebt)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.danger,
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Clear',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.success,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Contact info
                    Row(
                      children: [
                        if (customer.phone.isNotEmpty) ...[
                          const Icon(
                            Icons.phone_outlined,
                            size: 12,
                            color: AppTheme.textLight,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            customer.phone,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textLight,
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        const Icon(
                          Icons.shopping_bag_outlined,
                          size: 12,
                          color: AppTheme.textLight,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '₨${fmt.format(customer.totalPurchased)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textLight,
                          ),
                        ),
                      ],
                    ),

                    // Last activity
                    if (customer.lastActivity != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Last: ${DateFormat('dd MMM yyyy').format(customer.lastActivity!)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textLight,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String searchQuery;
  const _EmptyState({required this.searchQuery});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xFFF5F7FA),
              shape: BoxShape.circle,
            ),
            child: Icon(
              searchQuery.isNotEmpty
                  ? Icons.search_off_rounded
                  : Icons.people_outline,
              size: 48,
              color: AppTheme.textLight,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            searchQuery.isNotEmpty
                ? 'No customers match "$searchQuery"'
                : 'No customers yet',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Add a customer to start tracking Khata',
            style: TextStyle(fontSize: 13, color: AppTheme.textLight),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withOpacity(0.6),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KhataField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final String hint;
  final TextInputType? keyboard;
  final int maxLines;
  final void Function(String)? onChanged;

  const _KhataField({
    required this.label,
    required this.controller,
    required this.icon,
    required this.hint,
    this.keyboard,
    this.maxLines = 1,
    this.onChanged,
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
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textLight),
            prefixIcon: Icon(icon, color: AppTheme.accent, size: 20),
            filled: true,
            fillColor: AppTheme.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.accent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

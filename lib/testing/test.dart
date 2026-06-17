import 'package:flutter/material.dart';

class StockItem {
  final String itemName;
  final int quantity;
  final double purchasePrice;
  final double salePrice;

  StockItem({
    required this.itemName,
    required this.quantity,
    required this.purchasePrice,
    required this.salePrice,
  });
}

class ViewStockScreen extends StatelessWidget {
  ViewStockScreen({super.key});

  final List<StockItem> stockData = [
    StockItem(
      itemName: "Steel Pipe",
      quantity: 120,
      purchasePrice: 500,
      salePrice: 650,
    ),
    StockItem(
      itemName: "Iron Sheet",
      quantity: 35,
      purchasePrice: 300,
      salePrice: 420,
    ),
    StockItem(
      itemName: "Aluminum Rod",
      quantity: 80,
      purchasePrice: 450,
      salePrice: 600,
    ),
    StockItem(
      itemName: "Copper Wire",
      quantity: 20,
      purchasePrice: 700,
      salePrice: 900,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text("Current Stock"),
        backgroundColor: const Color(0xFF1A5F7A),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _buildCurrentStockCard(),
      ),
    );
  }

  Widget _buildCurrentStockCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A5F7A).withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A5F7A).withOpacity(0.05),
              borderRadius: const BorderRadius.only(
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
                const SizedBox(width: 40),
              ],
            ),
          ),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: stockData.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: Color(0xFFE0E7ED)),
            itemBuilder: (context, index) {
              final item = stockData[index];

              return Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.itemName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: item.quantity < 50
                                  ? const Color(0xFFFFEBEE)
                                  : const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.quantity < 50 ? "Low Stock" : "In Stock",
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: item.quantity < 50
                                    ? const Color(0xFFD32F2F)
                                    : const Color(0xFF388E3C),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: _buildTableCell(
                        item.quantity.toString(),
                        centered: true,
                        bold: true,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: _buildTableCell(
                        "₹${item.purchasePrice.toStringAsFixed(0)}",
                        centered: true,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: _buildTableCell(
                        "₹${item.salePrice.toStringAsFixed(0)}",
                        centered: true,
                        color: const Color(0xFF1A5F7A),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: IconButton(
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Color(0xFF1A5F7A),
                          size: 20,
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("Edit ${item.itemName} clicked"),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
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
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: Color(0xFF1A5F7A),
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
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontSize: 13,
        fontWeight: bold ? FontWeight.bold : FontWeight.w500,
        color: color ?? const Color(0xFF2C3E50),
      ),
    );
  }
}

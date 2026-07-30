enum PaymentMethod { cash, card, upi, other, upiCash, due }

extension PaymentMethodJson on PaymentMethod {
  String toJsonValue() {
    switch (this) {
      case PaymentMethod.cash:
        return 'CASH';
      case PaymentMethod.card:
        return 'CARD';
      case PaymentMethod.upi:
        return 'UPI';
      case PaymentMethod.other:
        return 'OTHER';
      case PaymentMethod.upiCash:
        return 'UPI_CASH';
      case PaymentMethod.due:
        return 'DUE';
    }
  }

  static PaymentMethod fromJson(String value) {
    switch (value) {
      case 'CASH':
        return PaymentMethod.cash;
      case 'CARD':
        return PaymentMethod.card;
      case 'UPI':
        return PaymentMethod.upi;
      case 'OTHER':
        return PaymentMethod.other;
      case 'UPI_CASH':
        return PaymentMethod.upiCash;
      case 'DUE':
        return PaymentMethod.due;
      default:
        return PaymentMethod.cash;
    }
  }
}

class SaleItem {
  const SaleItem({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
  });

  final String productId;
  final String productName;
  final String unit;
  final int quantity;
  final double unitPrice;
  final double subtotal;

  factory SaleItem.fromJson(Map<String, dynamic> json) {
    return SaleItem(
      productId: json['productId'] as String,
      productName: (json['product'] as Map<String, dynamic>)['name'] as String,
      unit: (json['product'] as Map<String, dynamic>)['unit'] as String,
      quantity: (json['quantity'] as num).toInt(),
      unitPrice: double.parse(json['unitPrice'].toString()),
      subtotal: double.parse(json['subtotal'].toString()),
    );
  }
}

class Sale {
  const Sale({
    required this.id,
    required this.invoiceNo,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.totalAmount,
    required this.paymentMethod,
    required this.amountPaid,
    required this.createdAt,
    required this.items,
    this.customerId,
    this.customerName,
    required this.salespersonName,
    this.bakeryName,
    this.isPending = false,
    this.isFailed = false,
    this.syncError,
  });

  final String id;
  final String invoiceNo;
  final double subtotal;
  final double discount;
  final double tax;
  final double totalAmount;
  final PaymentMethod paymentMethod;
  final double amountPaid;
  final DateTime createdAt;
  final List<SaleItem> items;
  final String? customerId;
  final String? customerName;
  final String salespersonName;
  final String? bakeryName;

  /// Offline-sync bookkeeping — true only for locally-queued sales not yet confirmed by the server.
  final bool isPending;
  final bool isFailed;
  final String? syncError;

  factory Sale.fromJson(Map<String, dynamic> json) {
    return Sale(
      id: json['id'] as String,
      invoiceNo: json['invoiceNo'] as String,
      subtotal: double.parse(json['subtotal'].toString()),
      discount: double.parse(json['discount'].toString()),
      tax: double.parse(json['tax'].toString()),
      totalAmount: double.parse(json['totalAmount'].toString()),
      paymentMethod: PaymentMethodJson.fromJson(json['paymentMethod'] as String),
      amountPaid: double.parse(json['amountPaid'].toString()),
      createdAt: DateTime.parse(json['createdAt'] as String),
      items: (json['items'] as List).map((e) => SaleItem.fromJson(e as Map<String, dynamic>)).toList(),
      customerId: (json['customer'] as Map<String, dynamic>?)?['id'] as String?,
      customerName: (json['customer'] as Map<String, dynamic>?)?['name'] as String?,
      salespersonName: (json['salesperson'] as Map<String, dynamic>)['name'] as String,
      bakeryName: (json['bakery'] as Map<String, dynamic>?)?['name'] as String?,
    );
  }
}

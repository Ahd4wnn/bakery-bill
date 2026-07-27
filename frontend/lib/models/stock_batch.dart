class StockBatch {
  const StockBatch({
    required this.id,
    required this.productId,
    required this.batchNo,
    required this.mfgDate,
    required this.expDate,
    required this.quantity,
    required this.remainingQty,
  });

  final String id;
  final String productId;
  final String batchNo;
  final DateTime mfgDate;
  final DateTime expDate;
  final int quantity;
  final int remainingQty;

  factory StockBatch.fromJson(Map<String, dynamic> json) {
    return StockBatch(
      id: json['id'] as String,
      productId: json['productId'] as String,
      batchNo: json['batchNo'] as String,
      mfgDate: DateTime.parse(json['mfgDate'] as String),
      expDate: DateTime.parse(json['expDate'] as String),
      quantity: (json['quantity'] as num).toInt(),
      remainingQty: (json['remainingQty'] as num).toInt(),
    );
  }
}

class Expense {
  const Expense({
    required this.id,
    required this.category,
    required this.amount,
    this.description,
    required this.addedByName,
    required this.date,
  });

  final String id;
  final String category;
  final double amount;
  final String? description;
  final String addedByName;
  final DateTime date;

  factory Expense.fromJson(Map<String, dynamic> json) {
    return Expense(
      id: json['id'] as String,
      category: json['category'] as String,
      amount: double.parse(json['amount'].toString()),
      description: json['description'] as String?,
      addedByName: (json['addedBy'] as Map<String, dynamic>)['name'] as String,
      date: DateTime.parse(json['date'] as String),
    );
  }
}

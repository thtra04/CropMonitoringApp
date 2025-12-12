class CropExpense {
  final String id;
  final DateTime date;
  final String description;
  final double amount;
  final String type; // 'Seed', 'Fertilizer', 'Pesticide', 'Labor', 'Other'
  final double quantity; // Amount in kg/liters etc.

  CropExpense({
    required this.id,
    required this.date,
    required this.description,
    required this.amount,
    required this.type,
    this.quantity = 0.0,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'description': description,
      'amount': amount,
      'type': type,
      'quantity': quantity,
    };
  }

  factory CropExpense.fromJson(Map<String, dynamic> json) {
    return CropExpense(
      id: json['id'],
      date: DateTime.parse(json['date']),
      description: json['description'],
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      type: json['type'],
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

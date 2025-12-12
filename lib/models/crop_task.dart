class CropTask {
  final String id;
  final DateTime date;
  final String title;
  bool isCompleted;
  final String type; // 'Sowing', 'Fertilizing', 'Spraying', 'Harvesting', 'Other'
  final double cost;

  CropTask({
    required this.id,
    required this.date,
    required this.title,
    this.isCompleted = false,
    required this.type,
    this.cost = 0.0,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'title': title,
      'isCompleted': isCompleted,
      'type': type,
      'cost': cost,
    };
  }

  factory CropTask.fromJson(Map<String, dynamic> json) {
    return CropTask(
      id: json['id'],
      date: DateTime.parse(json['date']),
      title: json['title'],
      isCompleted: json['isCompleted'] ?? false,
      type: json['type'],
      cost: (json['cost'] ?? 0.0).toDouble(),
    );
  }
}

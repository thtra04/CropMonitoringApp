class ActivityLog {
  final String id;
  final String cropId;
  final DateTime date;
  final String activityType; // "Fertilizer", "Watering", "PestControl", "Harvest"
  final String description;
  final double cost;

  ActivityLog({
    required this.id,
    required this.cropId,
    required this.date,
    required this.activityType,
    required this.description,
    required this.cost,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cropId': cropId,
      'date': date.toIso8601String(),
      'activityType': activityType,
      'description': description,
      'cost': cost,
    };
  }

  factory ActivityLog.fromJson(Map<String, dynamic> json) {
    return ActivityLog(
      id: json['id'] ?? '',
      cropId: json['cropId'] ?? '',
      date: DateTime.parse(json['date']),
      activityType: json['activityType'] ?? '',
      description: json['description'] ?? '',
      cost: (json['cost'] as num).toDouble(),
    );
  }
}

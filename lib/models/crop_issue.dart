class CropIssue {
  final String id;
  final DateTime date;
  final String type; // "Sâu bệnh", "Bệnh hại", "Thiên tai", "Khác"
  final String name; // e.g., "Rầy nâu", "Bão số 3"
  final String description;
  final String severity; // "Nhẹ", "Trung bình", "Nặng", "Mất trắng"
  final String? imagePath;
  final String solution; // User's applied solution
  bool isResolved;

  CropIssue({
    required this.id,
    required this.date,
    required this.type,
    this.name = '',
    required this.description,
    required this.severity,
    this.imagePath,
    this.solution = '',
    this.isResolved = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'type': type,
      'name': name,
      'description': description,
      'severity': severity,
      'imagePath': imagePath,
      'solution': solution,
      'isResolved': isResolved,
    };
  }

  factory CropIssue.fromJson(Map<String, dynamic> json) {
    return CropIssue(
      id: json['id'],
      date: DateTime.parse(json['date']),
      type: json['type'],
      name: json['name'] ?? '',
      description: json['description'],
      severity: json['severity'],
      imagePath: json['imagePath'],
      solution: json['solution'] ?? '',
      isResolved: json['isResolved'] ?? false,
    );
  }
}

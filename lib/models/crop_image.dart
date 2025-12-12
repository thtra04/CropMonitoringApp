class CropImage {
  final String id;
  final String imagePath;
  final DateTime date;
  final String? note;

  CropImage({
    required this.id,
    required this.imagePath,
    required this.date,
    this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'imagePath': imagePath,
      'date': date.toIso8601String(),
      'note': note,
    };
  }

  factory CropImage.fromJson(Map<String, dynamic> json) {
    return CropImage(
      id: json['id'],
      imagePath: json['imagePath'],
      date: DateTime.parse(json['date']),
      note: json['note'],
    );
  }
}

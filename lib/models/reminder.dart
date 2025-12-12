import 'package:mongo_dart/mongo_dart.dart';

class Reminder {
  final String? id;
  final String userId;
  final String title;
  final String body;
  final DateTime scheduledTime;
  final String type; // 'task', 'fertilizer', 'custom', 'issue'
  final String? cropId;
  final String? cropName;
  final String? taskId; // Link to CropTask.id
  final bool isCompleted;
  final bool isNotified;
  final DateTime createdAt;

  Reminder({
    this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.scheduledTime,
    this.type = 'custom',
    this.cropId,
    this.cropName,
    this.taskId,
    this.isCompleted = false,
    this.isNotified = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  // Notification ID for local notifications (based on scheduledTime hash)
  int get notificationId => scheduledTime.millisecondsSinceEpoch % 2147483647;

  Map<String, dynamic> toJson() => {
    if (id != null) '_id': ObjectId.fromHexString(id!),
    'userId': userId,
    'title': title,
    'body': body,
    'scheduledTime': scheduledTime.toIso8601String(),
    'type': type,
    'cropId': cropId,
    'cropName': cropName,
    'taskId': taskId,
    'isCompleted': isCompleted,
    'isNotified': isNotified,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
    id: (json['_id'] as ObjectId).oid,
    userId: json['userId'],
    title: json['title'],
    body: json['body'],
    scheduledTime: DateTime.parse(json['scheduledTime']),
    type: json['type'] ?? 'custom',
    cropId: json['cropId'],
    cropName: json['cropName'],
    taskId: json['taskId'],
    isCompleted: json['isCompleted'] ?? false,
    isNotified: json['isNotified'] ?? false,
    createdAt: DateTime.parse(json['createdAt']),
  );

  Reminder copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    DateTime? scheduledTime,
    String? type,
    String? cropId,
    String? cropName,
    String? taskId,
    bool? isCompleted,
    bool? isNotified,
    DateTime? createdAt,
  }) {
    return Reminder(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      type: type ?? this.type,
      cropId: cropId ?? this.cropId,
      cropName: cropName ?? this.cropName,
      taskId: taskId ?? this.taskId,
      isCompleted: isCompleted ?? this.isCompleted,
      isNotified: isNotified ?? this.isNotified,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

import 'package:mongo_dart/mongo_dart.dart';
import 'package:flutter/foundation.dart';
import '../services/mongodb_service.dart';
import '../models/reminder.dart';

class ReminderRepository {
  final MongoDBService _mongoService;
  
  ReminderRepository(this._mongoService);
  
  DbCollection get _collection => 
    _mongoService.collection(MongoDBService.reminderCollection);
  
  // Tạo reminder mới
  Future<String> createReminder(Reminder reminder) async {
    final doc = reminder.toJson();
    final result = await _collection.insertOne(doc);
    return result.id.toHexString();
  }
  
  // Lấy tất cả reminders của user
  Future<List<Reminder>> getRemindersByUserId(String userId) async {
    final docs = await _collection
      .find(where.eq('userId', userId))
      .toList();
    return docs.map((doc) => Reminder.fromJson(doc)).toList();
  }
  
  // Lấy reminders chưa hoàn thành
  Future<List<Reminder>> getPendingReminders(String userId) async {
    final docs = await _collection
      .find(where.eq('userId', userId).eq('isCompleted', false))
      .toList();
    return docs.map((doc) => Reminder.fromJson(doc)).toList();
  }
  
  // Lấy reminders theo crop
  Future<List<Reminder>> getRemindersByCropId(String userId, String cropId) async {
    final docs = await _collection
      .find(where.eq('userId', userId).eq('cropId', cropId))
      .toList();
    return docs.map((doc) => Reminder.fromJson(doc)).toList();
  }
  
  // Lấy reminders trong khoảng thời gian
  Future<List<Reminder>> getRemindersInRange(
    String userId, 
    DateTime start, 
    DateTime end
  ) async {
    final docs = await _collection
      .find(where
        .eq('userId', userId)
        .gte('scheduledTime', start.toIso8601String())
        .lte('scheduledTime', end.toIso8601String())
      )
      .toList();
    return docs.map((doc) => Reminder.fromJson(doc)).toList();
  }
  
  // Cập nhật reminder
  Future<bool> updateReminder(String id, Map<String, dynamic> updates) async {
    debugPrint('🔧 updateReminder called: id=$id, updates=$updates');
    
    final modifier = modify.set('updatedAt', DateTime.now().toIso8601String());
    
    // Apply all updates from map
    updates.forEach((key, value) {
      debugPrint('   Setting $key = $value');
      modifier.set(key, value);
    });
    
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(id)),
      modifier,
    );
    
    debugPrint('   Update result: success=${result.isSuccess}, modified=${result.nModified}');
    
    // Verify update
    final doc = await _collection.findOne(where.id(ObjectId.fromHexString(id)));
    if (doc != null) {
      debugPrint('   Verified in DB: isCompleted=${doc['isCompleted']}');
    }
    
    return result.isSuccess;
  }
  
  // Đánh dấu hoàn thành
  Future<bool> markAsCompleted(String id) async {
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(id)),
      modify.set('isCompleted', true),
    );
    return result.isSuccess;
  }
  
  // Đánh dấu đã thông báo
  Future<bool> markAsNotified(String id) async {
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(id)),
      modify.set('isNotified', true),
    );
    return result.isSuccess;
  }
  
  // Xóa reminder
  Future<bool> deleteReminder(String id) async {
    final result = await _collection.deleteOne(
      where.id(ObjectId.fromHexString(id))
    );
    return result.isSuccess;
  }
  
  // Xóa tất cả reminders của một crop
  Future<bool> deleteRemindersByCropId(String cropId) async {
    final result = await _collection.deleteMany(
      where.eq('cropId', cropId)
    );
    return result.isSuccess;
  }
}

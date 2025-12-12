import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mongo_dart/mongo_dart.dart' as mongo;
import '../models/crop.dart';
import '../models/activity_log.dart';
import '../repositories/crop_repository.dart';
import '../services/mongodb_service.dart';

import '../models/crop_expense.dart';
import '../models/crop_task.dart';
import '../models/crop_image.dart';
import '../models/crop_issue.dart';

class CropService with ChangeNotifier {
  List<Crop> _crops = [];
  final List<ActivityLog> _logs = [];
  String? _primaryCropType;
  String _userId = 'default_user'; // Device-based user ID
  
  CropRepository? _cropRepository;
  bool _isMongoDBEnabled = false;

  List<Crop> get crops => _crops;
  String? get primaryCropType => _primaryCropType;
  bool get isMongoDBEnabled => _isMongoDBEnabled;
  String get userId => _userId;

  CropService() {
    _initializeUserId();
    _loadCrops();
  }
  
  Future<void> _initializeUserId() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedUserId = prefs.getString('user_id');
    
    if (savedUserId == null) {
      // Tạo user ID dựa trên timestamp
      savedUserId = 'user_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('user_id', savedUserId);
    }
    
    _userId = savedUserId;
  }
  
  Future<void> enableMongoDB() async {
    try {
      final mongoService = await MongoDBService.getInstance().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException('MongoDB timeout'),
      );
      _cropRepository = CropRepository(mongoService);
      _isMongoDBEnabled = true;
      
      // Migration: Chuyển dữ liệu từ SharedPreferences sang MongoDB
      await _migrateToMongoDB();
      
      notifyListeners();
    } catch (e) {
      // print('Failed to enable MongoDB: $e');
      _isMongoDBEnabled = false;
    }
  }
  
  Future<void> _migrateToMongoDB() async {
    if (!_isMongoDBEnabled || _cropRepository == null) return;
    
    try {
      // Lấy dữ liệu hiện có từ MongoDB
      final existingCrops = await _cropRepository!.getCropsByUserId(_userId);
      
      if (existingCrops.isEmpty && _crops.isNotEmpty) {
        // Chuyển dữ liệu từ local sang MongoDB
        // print('📤 Migrating ${_crops.length} crops to MongoDB...');
        
        for (var crop in _crops) {
          // Chuyển đổi sang format MongoDB
          final mongoCrop = _convertToMongoCrop(crop);
          await _cropRepository!.createCrop(mongoCrop);
        }
        
        // print('✅ Migration completed!');
      }
      
      // Load lại từ MongoDB
      await _loadFromMongoDB();
    } catch (e) {
      // print('Migration error: $e');
    }
  }
  
  Map<String, dynamic> _convertToMongoCrop(Crop crop) {
    return {
      'userId': _userId,
      'name': crop.name,
      'type': crop.type,
      'variety': crop.variety,
      'plantingDate': crop.plantingDate.toIso8601String(),
      'area': crop.area,
      'status': crop.status,
      'durationDays': crop.durationDays,
      'fieldId': crop.fieldId,
      'expenses': crop.expenses.map((e) => e.toJson()).toList(),
      'tasks': crop.tasks.map((t) => t.toJson()).toList(),
      'images': crop.images.map((i) => i.toJson()).toList(),
      'issues': crop.issues.map((i) => i.toJson()).toList(),
      'isHarvested': crop.isHarvested,
      'isFailed': crop.isFailed,
      'actualYield': crop.actualYield,
      'sellingPrice': crop.sellingPrice,
      'harvestDate': crop.harvestDate?.toIso8601String(),
      'harvestStartDate': crop.harvestStartDate?.toIso8601String(),
      'createdAt': DateTime.now().toIso8601String(),
    };
  }
  
  Future<void> _loadFromMongoDB() async {
    if (!_isMongoDBEnabled || _cropRepository == null) return;
    
    try {
      final mongoDbCrops = await _cropRepository!.getCropsByUserId(_userId);
      _crops = mongoDbCrops.map((dbCrop) => _convertFromMongoCrop(dbCrop)).toList();
      
      // Load logs
      await _loadLogsFromMongoDB();
      
      notifyListeners();
    } catch (e) {
      // print('Error loading from MongoDB: $e');
    }
  }
  
  Future<void> _loadLogsFromMongoDB() async {
    try {
      final mongoService = await MongoDBService.getInstance().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException('MongoDB timeout'),
      );
      final collection = mongoService.collection(MongoDBService.activityLogCollection);
      
      // Find logs for all current crops
      final cropIds = _crops.map((c) => c.id).toList();
      if (cropIds.isEmpty) return;
      
      final logsData = await collection.find(
        mongo.where.oneFrom('cropId', cropIds).sortBy('date', descending: true)
      ).toList();
      
      _logs.clear();
      _logs.addAll(logsData.map((log) => ActivityLog.fromJson(log)).toList());
      // print('✅ Loaded ${_logs.length} activity logs from MongoDB');
    } catch (e) {
      // print('Error loading logs from MongoDB: $e');
    }
  }
  
  Crop _convertFromMongoCrop(Map<String, dynamic> dbCrop) {
    return Crop(
      id: (dbCrop['_id'] as mongo.ObjectId).oid,
      name: dbCrop['name'],
      type: dbCrop['type'],
      variety: dbCrop['variety'],
      plantingDate: DateTime.parse(dbCrop['plantingDate']),
      area: (dbCrop['area'] as num).toDouble(),
      status: dbCrop['status'] ?? 'Đang phát triển',
      durationDays: dbCrop['durationDays'] ?? 90,
      fieldId: dbCrop['fieldId'],
      expenses: (dbCrop['expenses'] as List?)?.map((e) => CropExpense.fromJson(e)).toList(),
      tasks: (dbCrop['tasks'] as List?)?.map((t) => CropTask.fromJson(t)).toList(),
      images: (dbCrop['images'] as List?)?.map((i) => CropImage.fromJson(i)).toList(),
      issues: (dbCrop['issues'] as List?)?.map((i) => CropIssue.fromJson(i)).toList(),
      isHarvested: dbCrop['isHarvested'] ?? false,
      isFailed: dbCrop['isFailed'] ?? false,
      actualYield: (dbCrop['actualYield'] as num?)?.toDouble() ?? 0.0,
      sellingPrice: (dbCrop['sellingPrice'] as num?)?.toDouble() ?? 0.0,
      harvestDate: dbCrop['harvestDate'] != null ? DateTime.parse(dbCrop['harvestDate']) : null,
      harvestStartDate: dbCrop['harvestStartDate'] != null ? DateTime.parse(dbCrop['harvestStartDate']) : null,
    );
  }

  Future<void> _loadCrops() async {
    await _initializeUserId();
    
    // Thử kết nối MongoDB trước
    try {
      await enableMongoDB();
      if (_isMongoDBEnabled) {
        await _loadFromMongoDB();
        return;
      }
    } catch (e) {
      // print('MongoDB not available, falling back to local storage: $e');
    }
    
    // Fallback: Load từ SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    _primaryCropType = prefs.getString('primary_crop_type');
    final String? cropsJson = prefs.getString('crops_list');
    if (cropsJson != null) {
      final List<dynamic> decoded = json.decode(cropsJson);
      _crops = decoded.map((item) => Crop.fromJson(item)).toList();
    } else {
      // Default data for first run
      _crops = [];
      // _saveCrops(); // Không lưu danh sách rỗng đè lên cache cũ nếu không cần thiết
    }
    notifyListeners();
  }

  Future<void> _saveCrops() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = json.encode(_crops.map((c) => c.toJson()).toList());
    await prefs.setString('crops_list', encoded);
    if (_primaryCropType != null) {
      await prefs.setString('primary_crop_type', _primaryCropType!);
    }
  }

  void setPrimaryCropType(String type) {
    _primaryCropType = type;
    _saveCrops();
    notifyListeners();
  }

  void addCrop(Crop crop) async {
    _crops.add(crop);
    
    if (_isMongoDBEnabled && _cropRepository != null) {
      try {
        final mongoCrop = _convertToMongoCrop(crop);
        await _cropRepository!.createCrop(mongoCrop);
        // print('✅ Crop saved to MongoDB with ID: $id');
      } catch (e) {
        // print('Error saving to MongoDB: $e');
      }
    }
    
    _saveCrops();
    notifyListeners();
  }

  void removeCrop(String id) async {
    _crops.removeWhere((c) => c.id == id);
    
    if (_isMongoDBEnabled && _cropRepository != null) {
      try {
        await _cropRepository!.deleteCrop(id);
        // print('✅ Crop deleted from MongoDB');
      } catch (e) {
        // print('Error deleting from MongoDB: $e');
      }
    }
    
    _saveCrops();
    notifyListeners();
  }

  void addExpense(String cropId, CropExpense expense) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].expenses.add(expense);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void deleteExpense(String cropId, String expenseId) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].expenses.removeWhere((e) => e.id == expenseId);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void updateExpense(String cropId, CropExpense expense) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      final expenseIndex = _crops[index].expenses.indexWhere((e) => e.id == expense.id);
      if (expenseIndex != -1) {
        _crops[index].expenses[expenseIndex] = expense;
        _saveCrops();
        _syncCropToMongoDB(_crops[index]);
        notifyListeners();
      }
    }
  }

  void addTask(String cropId, CropTask task) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].tasks.add(task);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void toggleTaskCompletion(String cropId, String taskId) {
    final cropIndex = _crops.indexWhere((c) => c.id == cropId);
    if (cropIndex != -1) {
      final taskIndex = _crops[cropIndex].tasks.indexWhere((t) => t.id == taskId);
      if (taskIndex != -1) {
        _crops[cropIndex].tasks[taskIndex].isCompleted = !_crops[cropIndex].tasks[taskIndex].isCompleted;
        _saveCrops();
        _syncCropToMongoDB(_crops[cropIndex]);
        notifyListeners();
      }
    }
  }

  void updateTask(String cropId, CropTask task) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      final taskIndex = _crops[index].tasks.indexWhere((t) => t.id == task.id);
      if (taskIndex != -1) {
        _crops[index].tasks[taskIndex] = task;
        _saveCrops();
        _syncCropToMongoDB(_crops[index]);
        notifyListeners();
      }
    }
  }

  void deleteTask(String cropId, String taskId) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].tasks.removeWhere((t) => t.id == taskId);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void addCropImage(String cropId, CropImage image) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].images.add(image);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void updateCropIssue(String cropId, CropIssue issue) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      final issueIndex = _crops[index].issues.indexWhere((i) => i.id == issue.id);
      if (issueIndex != -1) {
        _crops[index].issues[issueIndex] = issue;
        _saveCrops();
        _syncCropToMongoDB(_crops[index]);
        notifyListeners();
      }
    }
  }

  void deleteCropIssue(String cropId, String issueId) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].issues.removeWhere((i) => i.id == issueId);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void toggleIssueResolution(String cropId, String issueId, bool isResolved) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      final issueIndex = _crops[index].issues.indexWhere((i) => i.id == issueId);
      if (issueIndex != -1) {
        final oldIssue = _crops[index].issues[issueIndex];
        _crops[index].issues[issueIndex] = CropIssue(
          id: oldIssue.id,
          date: oldIssue.date,
          type: oldIssue.type,
          name: oldIssue.name,
          description: oldIssue.description,
          severity: oldIssue.severity,
          imagePath: oldIssue.imagePath,
          solution: oldIssue.solution,
          isResolved: isResolved,
        );
        _saveCrops();
        _syncCropToMongoDB(_crops[index]);
        notifyListeners();
      }
    }
  }

  void deleteCropImage(String cropId, String imageId) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].images.removeWhere((i) => i.id == imageId);
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void updateCropImage(String cropId, String imageId, String newImagePath) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      final imageIndex = _crops[index].images.indexWhere((i) => i.id == imageId);
      if (imageIndex != -1) {
        final oldImage = _crops[index].images[imageIndex];
        _crops[index].images[imageIndex] = CropImage(
          id: oldImage.id,
          imagePath: newImagePath,
          date: oldImage.date,
          note: oldImage.note,
        );
        _saveCrops();
        _syncCropToMongoDB(_crops[index]);
        notifyListeners();
      }
    }
  }

  void addCropIssue(String cropId, CropIssue issue) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      _crops[index].issues.add(issue);
      // If severity is high or total loss, update status
      if (issue.severity == 'Mất trắng') {
        reportCropFailure(cropId, issue.date);
      } else {
        _saveCrops();
        _syncCropToMongoDB(_crops[index]);
        notifyListeners();
      }
    }
  }

  void reportCropFailure(String cropId, DateTime failureDate) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      final oldCrop = _crops[index];
      _crops[index] = Crop(
        id: oldCrop.id,
        name: oldCrop.name,
        type: oldCrop.type,
        variety: oldCrop.variety,
        plantingDate: oldCrop.plantingDate,
        area: oldCrop.area,
        status: 'Thất thu',
        durationDays: oldCrop.durationDays,
        expenses: oldCrop.expenses,
        tasks: oldCrop.tasks,
        images: oldCrop.images,
        issues: oldCrop.issues,
        isHarvested: true,
        isFailed: true,
        actualYield: 0,
        sellingPrice: 0,
        harvestStartDate: failureDate,
        harvestDate: failureDate,
      );
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  List<ActivityLog> getLogsForCrop(String cropId) {
    return _logs.where((log) => log.cropId == cropId).toList();
  }

  void addLog(ActivityLog log) async {
    _logs.add(log);
    
    if (_isMongoDBEnabled) {
      try {
        final mongoService = await MongoDBService.getInstance().timeout(
          const Duration(seconds: 5),
          onTimeout: () => throw TimeoutException('MongoDB timeout'),
        );
        final collection = mongoService.collection(MongoDBService.activityLogCollection);
        await collection.insertOne(log.toJson());
        // print('✅ Activity log saved to MongoDB');
      } catch (e) {
        // print('Error saving log to MongoDB: $e');
      }
    }
    
    notifyListeners();
  }

  void harvestCrop(String cropId, double yield, double price, DateTime startDate, DateTime endDate, {DateTime? plantingDate}) {
    final index = _crops.indexWhere((c) => c.id == cropId);
    if (index != -1) {
      // Create a new crop instance with updated values
      final oldCrop = _crops[index];
      _crops[index] = Crop(
        id: oldCrop.id,
        name: oldCrop.name,
        type: oldCrop.type,
        variety: oldCrop.variety,
        plantingDate: plantingDate ?? oldCrop.plantingDate, // Update planting date if provided
        area: oldCrop.area,
        status: oldCrop.status,
        durationDays: oldCrop.durationDays,
        expenses: oldCrop.expenses,
        tasks: oldCrop.tasks,
        images: oldCrop.images,
        issues: oldCrop.issues,
        isHarvested: true,
        actualYield: yield,
        sellingPrice: price,
        harvestStartDate: startDate,
        harvestDate: endDate,
      );
      _saveCrops();
      _syncCropToMongoDB(_crops[index]);
      notifyListeners();
    }
  }

  void updateCrop(Crop updatedCrop) async {
    final index = _crops.indexWhere((c) => c.id == updatedCrop.id);
    if (index != -1) {
      _crops[index] = updatedCrop;
      
      if (_isMongoDBEnabled && _cropRepository != null) {
        try {
          final updates = _convertToMongoCrop(updatedCrop);
          await _cropRepository!.updateCrop(updatedCrop.id, updates);
          // print('✅ Crop updated in MongoDB');
        } catch (e) {
          // print('Error updating MongoDB: $e');
        }
      }
      
      _saveCrops();
      notifyListeners();
    }
  }

  Future<void> _syncCropToMongoDB(Crop crop) async {
    if (_isMongoDBEnabled && _cropRepository != null) {
      try {
        final updates = _convertToMongoCrop(crop);
        await _cropRepository!.updateCrop(crop.id, updates);
        // print('✅ Synced crop ${crop.id} to MongoDB');
      } catch (e) {
        // print('Error syncing to MongoDB: $e');
      }
    }
  }
}

import 'package:mongo_dart/mongo_dart.dart';
import '../services/mongodb_service.dart';
import '../models/crop.dart';

class CropRepository {
  final MongoDBService _mongoService;
  
  CropRepository(this._mongoService);
  
  DbCollection get _collection => 
    _mongoService.collection(MongoDBService.cropCollection);
  
  // Tạo vụ mùa mới từ Map
  Future<String> createCrop(Map<String, dynamic> cropData) async {
    final result = await _collection.insertOne(cropData);
    return result.id.toHexString();
  }
  
  // Tạo vụ mùa mới từ Crop object
  Future<String> createCropFromObject(Crop crop) async {
    final doc = crop.toJson();
    final result = await _collection.insertOne(doc);
    return result.id.toHexString();
  }
  
  // Lấy tất cả vụ mùa của user (trả về Map)
  Future<List<Map<String, dynamic>>> getCropsByUserId(String userId) async {
    final docs = await _collection.find(where.eq('userId', userId)).toList();
    return docs;
  }
  
  // Lấy vụ mùa đang hoạt động (trả về Map)
  Future<List<Map<String, dynamic>>> getActiveCrops(String userId) async {
    final docs = await _collection.find(
      where.eq('userId', userId).ne('status', 'Thất thu').ne('isHarvested', true)
    ).toList();
    return docs;
  }
  
  // Lấy chi tiết 1 vụ mùa (trả về Map)
  Future<Map<String, dynamic>?> getCropById(String id) async {
    final doc = await _collection.findOne(
      where.id(ObjectId.fromHexString(id))
    );
    return doc;
  }
  
  // Cập nhật vụ mùa
  Future<bool> updateCrop(String id, Map<String, dynamic> updates) async {
    var modifier = modify.set('updatedAt', DateTime.now().toIso8601String());
    
    updates.forEach((key, value) {
      if (key != '_id' && key != 'createdAt' && key != 'userId') {
        modifier = modifier.set(key, value);
      }
    });

    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(id)),
      modifier,
    );
    return result.isSuccess;
  }
  
  // Thêm chi phí
  Future<bool> addExpense(String cropId, Map<String, dynamic> expense) async {
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(cropId)),
      modify.push('expenses', expense),
    );
    return result.isSuccess;
  }
  
  // Thêm công việc
  Future<bool> addTask(String cropId, Map<String, dynamic> task) async {
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(cropId)),
      modify.push('tasks', task),
    );
    return result.isSuccess;
  }
  
  // Đánh dấu thu hoạch
  Future<bool> markAsHarvested(String cropId, DateTime harvestDate) async {
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(cropId)),
      modify
        .set('status', 'harvested')
        .set('actualHarvestDate', harvestDate.toIso8601String())
        .set('updatedAt', DateTime.now().toIso8601String()),
    );
    return result.isSuccess;
  }
  
  // Xóa vụ mùa
  Future<bool> deleteCrop(String id) async {
    final result = await _collection.deleteOne(
      where.id(ObjectId.fromHexString(id))
    );
    return result.isSuccess;
  }
  
  // Thống kê vụ mùa
  Future<Map<String, dynamic>> getCropStatistics(String userId) async {
    final crops = await getCropsByUserId(userId);
    
    return {
      'total': crops.length,
      'active': crops.where((c) => c['status'] != 'Thất thu' && c['isHarvested'] != true).length,
      'harvested': crops.where((c) => c['isHarvested'] == true && c['isFailed'] != true).length,
      'totalArea': crops.fold<double>(0, (sum, c) => sum + ((c['area'] as num?)?.toDouble() ?? 0)),
    };
  }
}

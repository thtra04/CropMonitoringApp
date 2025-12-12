import 'package:mongo_dart/mongo_dart.dart';
import '../services/mongodb_service.dart';
import '../models/field_polygon.dart';

class FieldRepository {
  final MongoDBService _mongoService;
  
  FieldRepository(this._mongoService);
  
  DbCollection get _collection => 
    _mongoService.collection(MongoDBService.fieldCollection);
  
  // Tạo ruộng mới
  Future<String> createField(FieldPolygon field) async {
    final doc = field.toJson();
    final result = await _collection.insertOne(doc);
    return result.id.toHexString();
  }
  
  // Lấy tất cả ruộng của user
  Future<List<FieldPolygon>> getFieldsByUserId(String userId) async {
    final docs = await _collection.find(where.eq('userId', userId)).toList();
    return docs.map((doc) => FieldPolygon.fromJson(doc)).toList();
  }
  
  // Lấy chi tiết 1 ruộng
  Future<FieldPolygon?> getFieldById(String id) async {
    final doc = await _collection.findOne(
      where.id(ObjectId.fromHexString(id))
    );
    return doc != null ? FieldPolygon.fromJson(doc) : null;
  }
  
  // Cập nhật thông tin ruộng
  Future<bool> updateField(String id, Map<String, dynamic> updates) async {
    final result = await _collection.updateOne(
      where.id(ObjectId.fromHexString(id)),
      modify.set('updatedAt', DateTime.now().toIso8601String())
        ..set('updates', updates),
    );
    return result.isSuccess;
  }
  
  // Xóa ruộng
  Future<bool> deleteField(String id) async {
    final result = await _collection.deleteOne(
      where.id(ObjectId.fromHexString(id))
    );
    return result.isSuccess;
  }
  
  // Tìm ruộng theo tên
  Future<List<FieldPolygon>> searchFieldsByName(String userId, String query) async {
    final docs = await _collection.find(
      where.eq('userId', userId).match('name', query, caseInsensitive: true)
    ).toList();
    return docs.map((doc) => FieldPolygon.fromJson(doc)).toList();
  }
  
  // Thống kê tổng diện tích
  Future<double> getTotalAreaByUserId(String userId) async {
    final fields = await getFieldsByUserId(userId);
    return fields.fold<double>(0, (sum, field) => sum + field.area);
  }
}

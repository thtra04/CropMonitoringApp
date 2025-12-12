import 'package:mongo_dart/mongo_dart.dart';
import '../services/mongodb_service.dart';
import '../models/ndvi_data.dart';

class NDVIRepository {
  final MongoDBService _mongoService;
  
  NDVIRepository(this._mongoService);
  
  DbCollection get _collection => 
    _mongoService.collection(MongoDBService.ndviCollection);
  
  // Lưu dữ liệu NDVI
  Future<String> saveNDVIData(NDVIData data) async {
    final doc = data.toJson();
    final result = await _collection.insertOne(doc);
    return result.id.toHexString();
  }
  
  // Lưu nhiều dữ liệu NDVI cùng lúc
  Future<void> saveNDVIDataBatch(List<NDVIData> dataList) async {
    final docs = dataList.map((data) => data.toJson()).toList();
    await _collection.insertMany(docs);
  }
  
  // Lấy dữ liệu NDVI của 1 ruộng
  Future<List<NDVIData>> getNDVIByFieldId(String fieldId) async {
    final docs = await _collection
      .find(where.eq('fieldId', fieldId).sortBy('date', descending: true))
      .toList();
    return docs.map((doc) => NDVIData.fromJson(doc)).toList();
  }
  
  // Lấy dữ liệu NDVI trong khoảng thời gian
  Future<List<NDVIData>> getNDVIByDateRange(
    String fieldId, 
    DateTime startDate, 
    DateTime endDate
  ) async {
    final docs = await _collection.find(
      where.eq('fieldId', fieldId)
        .gte('date', startDate.toIso8601String())
        .lte('date', endDate.toIso8601String())
        .sortBy('date', descending: true)
    ).toList();
    return docs.map((doc) => NDVIData.fromJson(doc)).toList();
  }
  
  // Lấy dữ liệu NDVI mới nhất
  Future<NDVIData?> getLatestNDVI(String fieldId) async {
    final doc = await _collection.findOne(
      where.eq('fieldId', fieldId).sortBy('date', descending: true)
    );
    return doc != null ? NDVIData.fromJson(doc) : null;
  }
  
  // Tính giá trị NDVI trung bình theo ngày
  Future<List<Map<String, dynamic>>> getNDVITimeSeries(
    String fieldId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    // Simplified version - just get raw data and process in Dart
    final data = await getNDVIByDateRange(fieldId, startDate, endDate);
    
    // Group by date in Dart instead of using MongoDB aggregation
    final Map<String, List<double>> groupedByDate = {};
    for (var ndvi in data) {
      final dateKey = ndvi.date.toString().substring(0, 10);
      groupedByDate.putIfAbsent(dateKey, () => []);
      groupedByDate[dateKey]!.add(ndvi.ndviValue);
    }
    
    // Calculate statistics for each date
    final result = groupedByDate.entries.map((entry) {
      final values = entry.value;
      values.sort();
      return {
        '_id': entry.key,
        'avgNDVI': values.reduce((a, b) => a + b) / values.length,
        'minNDVI': values.first,
        'maxNDVI': values.last,
        'count': values.length,
      };
    }).toList();
    
    result.sort((a, b) => (a['_id'] as String).compareTo(b['_id'] as String));
    return result;
  }
  
  // Thống kê NDVI
  Future<Map<String, dynamic>?> getNDVIStatistics(String fieldId) async {
    final data = await getNDVIByFieldId(fieldId);
    
    if (data.isEmpty) return null;
    
    final values = data.map((d) => d.ndviValue).toList();
    values.sort();
    
    return {
      'count': values.length,
      'min': values.first,
      'max': values.last,
      'average': values.reduce((a, b) => a + b) / values.length,
      'median': values[values.length ~/ 2],
      'latestValue': data.first.ndviValue,
      'latestDate': data.first.date.toIso8601String(),
    };
  }
  
  // Xóa dữ liệu NDVI cũ (data retention)
  Future<int> cleanOldData(int daysToKeep) async {
    final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));
    final result = await _collection.deleteMany(
      where.lt('date', cutoffDate.toIso8601String())
    );
    return result.nRemoved;
  }
}

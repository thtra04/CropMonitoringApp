import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:mongo_dart/mongo_dart.dart' as mongo;
import '../providers/database_provider.dart';
import '../models/field_polygon.dart';

class MongoDBTestScreen extends StatefulWidget {
  const MongoDBTestScreen({super.key});

  @override
  State<MongoDBTestScreen> createState() => _MongoDBTestScreenState();
}

class _MongoDBTestScreenState extends State<MongoDBTestScreen> {
  String _status = 'Chưa kết nối';
  final List<String> _logs = [];
  bool _isLoading = false;
  
  @override
  void initState() {
    super.initState();
    _checkConnection();
  }
  
  void _addLog(String message) {
    setState(() {
      _logs.insert(0, '${DateTime.now().toString().substring(11, 19)} - $message');
    });
  }
  
  Future<void> _checkConnection() async {
    setState(() {
      _isLoading = true;
      _status = 'Đang kiểm tra kết nối...';
    });
    
    final dbProvider = Provider.of<DatabaseProvider>(context, listen: false);
    await dbProvider.initialize();
    
    setState(() {
      _isLoading = false;
      if (dbProvider.isConnected) {
        _status = '✅ Đã kết nối MongoDB';
        _addLog('Kết nối thành công!');
      } else {
        _status = '❌ Lỗi: ${dbProvider.errorMessage}';
        _addLog('Lỗi kết nối: ${dbProvider.errorMessage}');
      }
    });
  }
  
  Future<void> _testCreateCrop() async {
    final dbProvider = Provider.of<DatabaseProvider>(context, listen: false);
    
    if (!await dbProvider.ensureConnected()) {
      _addLog('❌ Chưa kết nối database');
      return;
    }
    
    try {
      final cropData = {
        'userId': 'test_user_001',
        'name': 'Lúa Xuân ${DateTime.now().millisecondsSinceEpoch}',
        'type': 'Lúa',
        'variety': 'IR50404',
        'area': 2.5,
        'plantingDate': DateTime.now().toIso8601String(),
        'durationDays': 120,
        'status': 'Đang phát triển',
        'isHarvested': false,
        'isFailed': false,
        'actualYield': 0.0,
        'sellingPrice': 0.0,
        'expenses': [],
        'tasks': [],
        'images': [],
        'issues': [],
        'createdAt': DateTime.now().toIso8601String(),
      };
      
      final id = await dbProvider.cropRepository!.createCrop(cropData);
      _addLog('✅ Tạo vụ mùa thành công! ID: $id');
    } catch (e) {
      _addLog('❌ Lỗi tạo vụ mùa: $e');
    }
  }
  
  Future<void> _testCreateField() async {
    final dbProvider = Provider.of<DatabaseProvider>(context, listen: false);
    
    if (!await dbProvider.ensureConnected()) {
      _addLog('❌ Chưa kết nối database');
      return;
    }
    
    try {
      final field = FieldPolygon(
        userId: 'test_user_001',
        name: 'Ruộng thử nghiệm ${DateTime.now().millisecondsSinceEpoch}',
        coordinates: [
          const LatLng(10.8231, 106.6297), // TP.HCM
          const LatLng(10.8241, 106.6297),
          const LatLng(10.8241, 106.6307),
          const LatLng(10.8231, 106.6307),
        ],
        area: 1.5,
        cropType: 'Lúa',
      );
      
      final id = await dbProvider.fieldRepository!.createField(field);
      _addLog('✅ Tạo ruộng thành công! ID: $id');
    } catch (e) {
      _addLog('❌ Lỗi tạo ruộng: $e');
    }
  }
  
  Future<void> _testReadCrops() async {
    final dbProvider = Provider.of<DatabaseProvider>(context, listen: false);
    
    if (!await dbProvider.ensureConnected()) {
      _addLog('❌ Chưa kết nối database');
      return;
    }
    
    try {
      final crops = await dbProvider.cropRepository!.getCropsByUserId('test_user_001');
      _addLog('✅ Tìm thấy ${crops.length} vụ mùa');
      
      for (var crop in crops.take(3)) {
        _addLog('  - ${crop['name']} (${crop['type']})');
      }
    } catch (e) {
      _addLog('❌ Lỗi đọc dữ liệu: $e');
    }
  }
  
  Future<void> _testReadFields() async {
    final dbProvider = Provider.of<DatabaseProvider>(context, listen: false);
    
    if (!await dbProvider.ensureConnected()) {
      _addLog('❌ Chưa kết nối database');
      return;
    }
    
    try {
      final fields = await dbProvider.fieldRepository!.getFieldsByUserId('test_user_001');
      _addLog('✅ Tìm thấy ${fields.length} ruộng');
      
      final totalArea = await dbProvider.fieldRepository!.getTotalAreaByUserId('test_user_001');
      _addLog('  Tổng diện tích: ${totalArea.toStringAsFixed(2)} ha');
    } catch (e) {
      _addLog('❌ Lỗi đọc ruộng: $e');
    }
  }
  
  Future<void> _testDeleteAllTestData() async {
    final dbProvider = Provider.of<DatabaseProvider>(context, listen: false);
    
    if (!await dbProvider.ensureConnected()) {
      _addLog('❌ Chưa kết nối database');
      return;
    }

    if (!mounted) return;
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Xóa tất cả dữ liệu test?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    try {
      // Xóa crops
      final crops = await dbProvider.cropRepository!.getCropsByUserId('test_user_001');
      for (var crop in crops) {
        final id = (crop['_id'] as mongo.ObjectId).oid;
        await dbProvider.cropRepository!.deleteCrop(id);
      }
      
      // Xóa fields
      final fields = await dbProvider.fieldRepository!.getFieldsByUserId('test_user_001');
      for (var field in fields) {
        if (field.id != null) {
          await dbProvider.fieldRepository!.deleteField(field.id!);
        }
      }
      
      _addLog('✅ Đã xóa toàn bộ dữ liệu test');
    } catch (e) {
      _addLog('❌ Lỗi xóa dữ liệu: $e');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kiểm tra MongoDB'),
        backgroundColor: Colors.teal,
      ),
      body: Column(
        children: [
          // Status Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.teal.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _isLoading 
                        ? Icons.sync 
                        : (_status.contains('✅') ? Icons.check_circle : Icons.error),
                      color: _status.contains('✅') ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _status,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '📌 Hướng dẫn:\n'
                  '1. Mở MongoDB Compass\n'
                  '2. Kết nối đến: mongodb://localhost:27017\n'
                  '3. Kiểm tra database "crop_monitoring"',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          
          // Test Buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _checkConnection,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Kiểm tra kết nối'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _testCreateCrop,
                  icon: const Icon(Icons.add),
                  label: const Text('Tạo vụ mùa'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _testCreateField,
                  icon: const Icon(Icons.add_location),
                  label: const Text('Tạo ruộng'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _testReadCrops,
                  icon: const Icon(Icons.list),
                  label: const Text('Xem vụ mùa'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _testReadFields,
                  icon: const Icon(Icons.map),
                  label: const Text('Xem ruộng'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _testDeleteAllTestData,
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Xóa test'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade100,
                    foregroundColor: Colors.red,
                  ),
                ),
              ],
            ),
          ),
          
          const Padding(
            padding: EdgeInsets.all(16),
            child: Divider(),
          ),
          
          // Logs
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Nhật ký hoạt động:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: _logs.isEmpty
                ? const Center(child: Text('Chưa có hoạt động'))
                : ListView.builder(
                    itemCount: _logs.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          _logs[index],
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: _logs[index].contains('❌') 
                              ? Colors.red 
                              : (_logs[index].contains('✅') ? Colors.green : Colors.black),
                          ),
                        ),
                      );
                    },
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

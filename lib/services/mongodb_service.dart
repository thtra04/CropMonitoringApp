import 'package:mongo_dart/mongo_dart.dart';

class MongoDBService {
  static MongoDBService? _instance;
  static Db? _db;
  
  // Connection string cho MongoDB
  // BẠN HÃY BỎ COMMENT VÀ SỬ DỤNG 1 TRONG CÁC LỰA CHỌN DƯỚI ĐÂY:

  // LỰA CHỌN 1: MongoDB Atlas (Cloud - Khuyên dùng)
  // Thay <username>, <password>, <cluster-url> bằng thông tin của bạn
  // static const String _connectionString = 'mongodb+srv://admin:password@cluster.mongodb.net/crop_monitoring?retryWrites=true&w=majority';

  // LỰA CHỌN 2: MongoDB Local (Chạy trên máy tính)
  // - Nếu chạy trên Android Emulator: Dùng 10.0.2.2
  // static const String _connectionString = 'mongodb://10.0.2.2:27017/crop_monitoring';
  
  // - Nếu chạy trên ĐIỆN THOẠI THẬT (chung Wifi): Dùng IP máy tính của bạn
  // IP máy tính của bạn hiện tại là: 192.168.2.203
  static const String _connectionString = 'mongodb://192.168.2.203:27017/crop_monitoring';

  // - Nếu chạy trên Windows App hoặc Web: Dùng localhost
  // static const String _connectionString = 'mongodb://localhost:27017/crop_monitoring';
  
  // Database name
  // static const String _databaseName = 'crop_monitoring';
  
  // Collection names
  static const String cropCollection = 'crops';
  static const String fieldCollection = 'fields';
  static const String ndviCollection = 'ndvi_data';
  static const String userCollection = 'users';
  static const String weatherCollection = 'weather_history';
  static const String activityLogCollection = 'activity_logs';
  static const String reminderCollection = 'reminders';
  static const String chatCollection = 'chat_history';
  static const String yieldPredictionCollection = 'yield_predictions';
  
  MongoDBService._();
  
  static Future<MongoDBService> getInstance() async {
    if (_instance == null) {
      _instance = MongoDBService._();
      try {
        await _instance!._connect();
      } catch (e) {
        _instance = null; // Reset instance on failure
        rethrow;
      }
    } else if (_db == null || !_db!.isConnected) {
      // Reconnect if disconnected
      try {
        await _instance!._connect();
      } catch (e) {
        rethrow;
      }
    }
    return _instance!;
  }
  
  Future<void> _connect() async {
    try {
      if (_db != null && _db!.isConnected) {
        // print('MongoDB already connected');
        return;
      }
      
      _db = await Db.create(_connectionString);
      await _db!.open();
      
      // print('✅ Connected to MongoDB successfully!');
      // print('Database: $_databaseName');
      
      // Tạo indexes để tăng tốc độ truy vấn
      await _createIndexes();
      
    } catch (e) {
      // print('❌ MongoDB connection error: $e');
      // print('📌 Đảm bảo MongoDB đang chạy trên máy của bạn!');
      // print('📌 Chạy lệnh: mongod --dbpath C:\\data\\db');
      rethrow;
    }
  }
  
  Future<void> _createIndexes() async {
    try {
      // Index cho crops
      await _db!.collection(cropCollection).createIndex(
        keys: {'userId': 1, 'createdAt': -1}
      );
      
      // Index cho fields
      await _db!.collection(fieldCollection).createIndex(
        keys: {'userId': 1}
      );
      
      // Index cho NDVI data
      await _db!.collection(ndviCollection).createIndex(
        keys: {'fieldId': 1, 'date': -1}
      );

      // Index cho Yield Predictions
      await _db!.collection(yieldPredictionCollection).createIndex(
        keys: {'cropId': 1, 'predictionDate': -1}
      );
      
      // print('✅ Database indexes created');
    } catch (e) {
      // print('⚠️ Index creation warning: $e');
    }
  }
  
  Db? get database => _db;
  
  DbCollection collection(String name) {
    if (_db == null || !_db!.isConnected) {
      throw Exception('Database not connected. Call getInstance() first.');
    }
    return _db!.collection(name);
  }
  
  Future<void> close() async {
    if (_db != null && _db!.isConnected) {
      await _db!.close();
      // debugPrint('MongoDB connection closed');
    }
  }
  
  Future<bool> ping() async {
    try {
      if (_db == null || !_db!.isConnected) return false;
      await _db!.collection('system.indexes').findOne();
      return true;
    } catch (e) {
      return false;
    }
  }
}

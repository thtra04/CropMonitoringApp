import 'dart:async';
import 'package:flutter/material.dart';
import '../services/mongodb_service.dart';
import '../repositories/crop_repository.dart';
import '../repositories/field_repository.dart';
import '../repositories/ndvi_repository.dart';

class DatabaseProvider extends ChangeNotifier {
  MongoDBService? _mongoService;
  bool _isConnected = false;
  String? _errorMessage;
  
  CropRepository? _cropRepository;
  FieldRepository? _fieldRepository;
  NDVIRepository? _ndviRepository;
  
  bool get isConnected => _isConnected;
  String? get errorMessage => _errorMessage;
  
  CropRepository? get cropRepository => _cropRepository;
  FieldRepository? get fieldRepository => _fieldRepository;
  NDVIRepository? get ndviRepository => _ndviRepository;
  
  // Constructor - tự động initialize khi tạo instance (KHÔNG CHỜ - chạy background)
  DatabaseProvider() {
    // Chạy initialize trong background, không block UI
    initialize().catchError((e) {
      print('Database initialization error: $e');
    });
  }
  
  Future<void> initialize() async {
    try {
      _mongoService = await MongoDBService.getInstance().timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          print('MongoDB connection timeout - will retry later');
          return null;
        },
      );
      
      if (_mongoService == null) {
        _isConnected = false;
        _errorMessage = 'MongoDB connection timeout';
        notifyListeners();
        return;
      }
      
      _isConnected = await _mongoService!.ping().timeout(
        const Duration(seconds: 2),
        onTimeout: () => false,
      );
      
      if (_isConnected) {
        _cropRepository = CropRepository(_mongoService!);
        _fieldRepository = FieldRepository(_mongoService!);
        _ndviRepository = NDVIRepository(_mongoService!);
        _errorMessage = null;
      } else {
        _errorMessage = 'Không thể kết nối đến MongoDB';
      }
    } catch (e) {
      _isConnected = false;
      _errorMessage = e.toString();
      print('MongoDB error: $e');
    }
    
    notifyListeners();
  }
  
  Future<void> reconnect() async {
    await initialize();
  }
  
  Future<void> disconnect() async {
    if (_mongoService != null) {
      await _mongoService!.close();
      _isConnected = false;
      _cropRepository = null;
      _fieldRepository = null;
      _ndviRepository = null;
      notifyListeners();
    }
  }
  
  Future<bool> ensureConnected() async {
    if (!_isConnected) {
      await initialize();
    }
    return _isConnected;
  }
}

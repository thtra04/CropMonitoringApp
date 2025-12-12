import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';
import '../models/yield_prediction.dart';

/// VietnamYieldService - DỰ ĐOÁN NĂNG SUẤT CÂY TRỒNG CHO VIỆT NAM
/// 
/// 🇻🇳 CHUYÊN BIỆT CHO DỮ LIỆU VIỆT NAM
/// - Model: BaggingRegressor (99.86% accuracy) với 50 mẫu dữ liệu VN (2000-2013)
/// - Hỗ trợ 7 loại cây: Lúa, Ngô, Sắn, Khoai tây, Khoai lang, Đậu tương, Lúa mì
/// - Tối ưu cho khí hậu nhiệt đới gió mùa Việt Nam
/// - Độ chính xác dự đoán VN: 99.77%
class VietnamYieldService {
  // Model metadata
  Map<String, dynamic>? _metadata;
  List<String>? _areaClasses;
  List<String>? _itemClasses;
  
  // ONNX Runtime
  OrtSession? _session;
  bool _isInitialized = false;

  /// Khởi tạo model Vietnam
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      debugPrint('🇻🇳 Initializing Vietnam Crop Yield Model...');
      
      // 1. Load metadata
      final jsonString = await rootBundle.loadString('assets/ml_model/model_metadata_vietnam.json');
      _metadata = jsonDecode(jsonString);
      
      _areaClasses = List<String>.from(_metadata!['area_classes']);
      _itemClasses = List<String>.from(_metadata!['item_classes']);
      
      debugPrint('📊 Model: ${_metadata!['model_type']} v${_metadata!['model_version']}');
      debugPrint('🎯 Accuracy: ${(_metadata!['accuracy'] * 100).toStringAsFixed(2)}%');
      debugPrint('🇻🇳 Vietnam Accuracy: ${(_metadata!['test_accuracy'] * 100).toStringAsFixed(2)}%');
      debugPrint('🌾 Supported crops: ${_metadata!['item_classes'].length}');
      
      // 2. Load ONNX model
      OrtEnv.instance.init();
      final modelBytes = await rootBundle.load('assets/ml_model/crop_yield_model_vietnam.onnx');
      final sessionOptions = OrtSessionOptions();
      _session = OrtSession.fromBuffer(modelBytes.buffer.asUint8List(), sessionOptions);
      
      debugPrint('✅ Vietnam Model loaded successfully!');
      debugPrint('📁 Model size: ${(modelBytes.lengthInBytes / 1024 / 1024).toStringAsFixed(2)} MB');
      
      _isInitialized = true;
    } catch (e) {
      debugPrint('❌ Failed to initialize Vietnam model: $e');
      rethrow;
    }
  }

  /// DỰ ĐOÁN NĂNG SUẤT CHO CÂY TRỒNG VIỆT NAM
  /// 
  /// Đầu vào:
  /// - cropType: Loại cây (Lúa, Ngô, Sắn, Khoai tây, Khoai lang, Đậu tương, Lúa mì)
  /// - year: Năm trồng
  /// - rainfall: Lượng mưa (mm/năm)
  /// - pesticides: Thuốc BVTV (tấn)
  /// - temperature: Nhiệt độ trung bình (°C)
  /// - area: Diện tích (ha)
  /// 
  /// Đầu ra:
  /// - YieldPrediction với năng suất dự đoán (tấn)
  Future<YieldPrediction> predictYield({
    required String cropType,
    int? year,
    double? rainfall,
    double? pesticides,
    double? temperature,
    required double area,
  }) async {
    await initialize();
    
    if (_session == null) {
      throw Exception('Model not initialized');
    }
    
    try {
      // BƯỚC 1: Map loại cây Việt Nam sang dataset
      String itemName = _mapVietnameseCropToDataset(cropType);
      debugPrint('\n🌾 ===== DỰ ĐOÁN NĂNG SUẤT =====');
      debugPrint('📍 Quốc gia: Việt Nam');
      debugPrint('🌱 Cây trồng: $cropType → $itemName');
      
      // BƯỚC 2: Chuẩn bị dữ liệu đầu vào
      int currentYear = year ?? DateTime.now().year;
      double avgRainfall = rainfall ?? _getDefaultRainfall();
      double avgTemp = temperature ?? _getDefaultTemperature();
      double pesticideAmount = pesticides ?? _estimatePesticides(itemName);
      
      debugPrint('📅 Năm: $currentYear');
      debugPrint('🌧️ Lượng mưa: ${avgRainfall.toStringAsFixed(0)} mm/năm');
      debugPrint('🌡️ Nhiệt độ: ${avgTemp.toStringAsFixed(1)}°C');
      debugPrint('💊 Thuốc BVTV: ${pesticideAmount.toStringAsFixed(0)} tấn');
      debugPrint('📐 Diện tích: ${area.toStringAsFixed(2)} ha');
      
      // BƯỚC 3: Encode categorical features
      int areaEncoded = _encodeCountry('Vietnam');
      int itemEncoded = _encodeCrop(itemName);
      
      debugPrint('🔢 Area encoded: $areaEncoded');
      debugPrint('🔢 Item encoded: $itemEncoded');
      
      // BƯỚC 4: Tạo input tensor
      // Features: [Area, Item, Year, average_rain_fall_mm_per_year, pesticides_tonnes, avg_temp]
      final inputData = Float32List.fromList([
        areaEncoded.toDouble(),
        itemEncoded.toDouble(),
        currentYear.toDouble(),
        avgRainfall,
        pesticideAmount,
        avgTemp,
      ]);
      
      // BƯỚC 5: Chạy ONNX inference
      final inputOrt = OrtValueTensor.createTensorWithDataList(
        [inputData],
        [1, 6], // shape: [batch_size=1, features=6]
      );
      
      final outputs = _session!.run(
        OrtRunOptions(),
        {'float_input': inputOrt},
      );
      
      inputOrt.release();
      
      // BƯỚC 6: Lấy kết quả
      final output = outputs[0];
      if (output == null) {
        throw Exception('No output from model');
      }
      
      final outputData = output.value as List<List<double>>;
      double predictedYieldHgHa = outputData[0][0];
      
      // Release output value
      output.release();
      
      debugPrint('🤖 Model output: ${predictedYieldHgHa.toStringAsFixed(2)} hg/ha');
      
      // BƯỚC 7: Chuyển đổi sang tấn
      // 1 hg/ha = 0.0001 tấn/ha
      // Total yield = (hg/ha * 0.0001) * area
      double yieldPerHa = predictedYieldHgHa / 10000; // hg/ha → tấn/ha
      double totalYield = yieldPerHa * area; // tổng năng suất
      
      debugPrint('📊 Năng suất/ha: ${yieldPerHa.toStringAsFixed(3)} tấn/ha');
      debugPrint('📦 Tổng năng suất: ${totalYield.toStringAsFixed(2)} tấn');
      
      // BƯỚC 8: Tính min/max (±15%)
      double minYield = totalYield * 0.85;
      double maxYield = totalYield * 1.15;
      
      // BƯỚC 9: Tạo yếu tố ảnh hưởng
      List<String> factors = _generateFactors(
        itemName: itemName,
        rainfall: avgRainfall,
        temperature: avgTemp,
        pesticides: pesticideAmount,
      );
      
      // BƯỚC 10: Tạo khuyến nghị
      String advice = _generateAdvice(
        cropType: cropType,
        predictedYield: totalYield,
        yieldPerHa: yieldPerHa,
        rainfall: avgRainfall,
        temperature: avgTemp,
      );
      
      debugPrint('✅ ===== KẾT QUẢ DỰ ĐOÁN =====\n');
      
      return YieldPrediction(
        predictedYield: totalYield,
        minYield: minYield,
        maxYield: maxYield,
        unit: 'tấn',
        confidence: 0.98, // 98% (model accuracy 99.77% cho VN)
        factors: factors,
        advice: advice,
      );
    } catch (e) {
      debugPrint('❌ Lỗi dự đoán: $e');
      rethrow;
    }
  }

  /// Map tên cây Việt Nam sang tên trong dataset
  String _mapVietnameseCropToDataset(String vietnameseCrop) {
    final mapping = {
      // Lúa
      'Lúa': 'Rice, paddy',
      'Lúa nước': 'Rice, paddy',
      'Rice': 'Rice, paddy',
      
      // Ngô
      'Ngô': 'Maize',
      'Bắp': 'Maize',
      'Maize': 'Maize',
      
      // Sắn
      'Sắn': 'Cassava',
      'Khoai mì': 'Cassava',
      'Cassava': 'Cassava',
      
      // Khoai tây
      'Khoai tây': 'Potatoes',
      'Potatoes': 'Potatoes',
      
      // Khoai lang
      'Khoai lang': 'Sweet potatoes',
      'Sweet potatoes': 'Sweet potatoes',
      
      // Đậu tương
      'Đậu tương': 'Soybeans',
      'Đậu nành': 'Soybeans',
      'Soybeans': 'Soybeans',
      
      // Lúa mì
      'Lúa mì': 'Wheat',
      'Wheat': 'Wheat',
    };
    
    return mapping[vietnameseCrop] ?? 'Rice, paddy'; // Default: lúa
  }

  /// Encode quốc gia (Vietnam)
  int _encodeCountry(String country) {
    int index = _areaClasses!.indexOf(country);
    if (index == -1) {
      debugPrint('⚠️ Country "$country" not found, using index 0');
      return 0;
    }
    return index;
  }

  /// Encode loại cây
  int _encodeCrop(String crop) {
    int index = _itemClasses!.indexOf(crop);
    if (index == -1) {
      debugPrint('⚠️ Crop "$crop" not found, using index 0');
      return 0;
    }
    return index;
  }

  /// Lượng mưa mặc định cho VN (mm/năm)
  double _getDefaultRainfall() {
    return 1900.0; // Trung bình VN
  }

  /// Nhiệt độ mặc định cho VN (°C)
  double _getDefaultTemperature() {
    return 26.5; // Trung bình VN
  }

  /// Ước tính thuốc BVTV theo loại cây
  double _estimatePesticides(String crop) {
    final estimates = {
      'Rice, paddy': 30000.0,  // Lúa dùng nhiều thuốc
      'Maize': 9000.0,
      'Cassava': 5000.0,
      'Potatoes': 6000.0,
      'Sweet potatoes': 3000.0,
      'Soybeans': 2000.0,
      'Wheat': 1000.0,
    };
    return estimates[crop] ?? 5000.0;
  }

  /// Tạo danh sách yếu tố ảnh hưởng
  List<String> _generateFactors({
    required String itemName,
    required double rainfall,
    required double temperature,
    required double pesticides,
  }) {
    List<String> factors = [
      '🤖 Model AI Vietnam (99.77% độ chính xác cho VN)',
    ];

    // Lượng mưa
    if (rainfall < 1500) {
      factors.add('🌧️ Lượng mưa thấp (${rainfall.toInt()}mm) - cần tưới tiêu');
    } else if (rainfall > 2500) {
      factors.add('🌧️ Lượng mưa cao (${rainfall.toInt()}mm) - cần thoát nước');
    } else {
      factors.add('🌧️ Lượng mưa phù hợp (${rainfall.toInt()}mm)');
    }

    // Nhiệt độ
    if (temperature < 20) {
      factors.add('🌡️ Nhiệt độ thấp (${temperature.toStringAsFixed(1)}°C)');
    } else if (temperature > 30) {
      factors.add('🌡️ Nhiệt độ cao (${temperature.toStringAsFixed(1)}°C)');
    } else {
      factors.add('🌡️ Nhiệt độ lý tưởng (${temperature.toStringAsFixed(1)}°C)');
    }

    // Thuốc BVTV
    if (pesticides > 25000) {
      factors.add('💊 Sử dụng thuốc BVTV cao - cân nhắc giảm để bảo vệ môi trường');
    } else if (pesticides < 5000) {
      factors.add('💊 Sử dụng thuốc BVTV thấp - canh tác thân thiện môi trường');
    }

    return factors;
  }

  /// Tạo khuyến nghị kỹ thuật
  String _generateAdvice({
    required String cropType,
    required double predictedYield,
    required double yieldPerHa,
    required double rainfall,
    required double temperature,
  }) {
    StringBuffer advice = StringBuffer();
    
    advice.writeln('📋 KHUYẾN NGHỊ KỸ THUẬT:');
    advice.writeln('');
    
    // Đánh giá năng suất
    advice.writeln('🎯 Năng suất dự kiến:');
    advice.writeln('   • ${yieldPerHa.toStringAsFixed(2)} tấn/ha');
    advice.writeln('   • Tổng: ${predictedYield.toStringAsFixed(2)} tấn');
    advice.writeln('');
    
    // Khuyến nghị theo cây trồng
    switch (cropType) {
      case 'Lúa':
      case 'Lúa nước':
        advice.writeln('🌾 KHUYẾN NGHỊ CHO LÚA:');
        if (yieldPerHa >= 6.0) {
          advice.writeln('   ✅ Năng suất rất tốt!');
          advice.writeln('   • Duy trì quy trình canh tác hiện tại');
        } else if (yieldPerHa >= 5.0) {
          advice.writeln('   ✅ Năng suất tốt');
          advice.writeln('   • Có thể cải thiện bằng phân bón hợp lý');
        } else {
          advice.writeln('   ⚠️ Năng suất chưa cao');
          advice.writeln('   • Kiểm tra giống lúa');
          advice.writeln('   • Cải thiện kỹ thuật canh tác');
        }
        advice.writeln('   • Thời điểm bón phân: 10, 30, 60 ngày sau gieo');
        advice.writeln('   • Tưới nước: Giữ mực nước 5-7cm');
        break;
        
      case 'Sắn':
      case 'Khoai mì':
        advice.writeln('🌿 KHUYẾN NGHỊ CHO SẮN:');
        if (yieldPerHa >= 20.0) {
          advice.writeln('   ✅ Năng suất xuất sắc!');
        } else if (yieldPerHa >= 15.0) {
          advice.writeln('   ✅ Năng suất tốt');
        }
        advice.writeln('   • Thu hoạch sau 8-12 tháng');
        advice.writeln('   • Làm cỏ 2-3 lần trong vụ');
        break;
        
      default:
        advice.writeln('🌱 KHUYẾN NGHỊ CHUNG:');
        advice.writeln('   • Theo dõi sâu bệnh thường xuyên');
        advice.writeln('   • Bón phân đúng liều lượng');
        advice.writeln('   • Tưới tiêu hợp lý');
    }
    
    advice.writeln('');
    advice.writeln('💡 Lưu ý: Dự đoán dựa trên dữ liệu lịch sử VN (2000-2013)');
    
    return advice.toString();
  }

  /// Giải phóng tài nguyên
  void dispose() {
    _session?.release();
    _session = null;
    _isInitialized = false;
  }
}

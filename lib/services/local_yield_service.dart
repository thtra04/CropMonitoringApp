import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';
import '../models/crop.dart';
import '../models/weather_info.dart';
import '../models/yield_prediction.dart';

/// LocalYieldService - DỰ ĐOÁN NĂNG SUẤT CÂY TRỒNG OFFLINE SỬ DỤNG ONNX MODEL
/// 
/// Chức năng chính:
/// - Dự đoán năng suất (tấn) dựa trên: loại cây, thời tiết, diện tích, phân bón
/// - SỬ DỤNG MÔ HÌNH ONNX (Bagging Regressor, 99.86% accuracy) từ 28,000+ mẫu dữ liệu
/// - Tích hợp dữ liệu lịch sử người dùng để cải thiện độ chính xác
/// - Tạo khuyến nghị kỹ thuật canh tác
class LocalYieldService {
  // Model metadata loaded from JSON
  Map<String, dynamic>? _metadata;
  List<String>? _areaClasses;
  List<String>? _itemClasses;
  
  // ONNX Runtime session - ĐÂY LÀ PHẦN QUAN TRỌNG ĐỂ CHẠY AI MODEL
  OrtSession? _session;
  bool _isInitialized = false;
  bool _onnxAvailable = false;

  /// Load model ONNX và metadata từ assets
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      // 1. Load metadata từ file JSON
      final jsonString = await rootBundle.loadString('assets/ml_model/model_metadata.json');
      _metadata = jsonDecode(jsonString);
      
      _areaClasses = List<String>.from(_metadata!['area_classes']);
      _itemClasses = List<String>.from(_metadata!['item_classes']);
      
      // 2. Load ONNX model - ĐÂY LÀ PHẦN CHẠY AI THỰC SỰ!
      try {
        OrtEnv.instance.init();
        final modelBytes = await rootBundle.load('assets/ml_model/crop_yield_model.onnx');
        final sessionOptions = OrtSessionOptions();
        _session = OrtSession.fromBuffer(modelBytes.buffer.asUint8List(), sessionOptions);
        _onnxAvailable = true;
        debugPrint('✅ ONNX Model loaded successfully!');
        debugPrint('🤖 Model: ${_metadata!['model_type']}, Accuracy: ${(_metadata!['accuracy'] * 100).toStringAsFixed(2)}%');
        debugPrint('📊 Features: ${_metadata!['features']}');
      } catch (onnxError) {
        debugPrint('⚠️ ONNX model not available, using rule-based fallback: $onnxError');
        _onnxAvailable = false;
      }
      
      _isInitialized = true;
    } catch (e) {
      debugPrint('❌ Failed to load ML model: $e');
      rethrow;
    }
  }

  /// ========================================
  /// HÀM CHÍNH: DỰ ĐOÁN NĂNG SUẤT CÂY TRỒNG
  /// ========================================
  /// 
  /// INPUT:
  /// - crop: Thông tin cây trồng (loại, giống, ngày gieo, diện tích)
  /// - weatherInfo: Thời tiết (nhiệt độ, mưa, độ ẩm đất, dự báo)
  /// - area: Diện tích trồng (hecta)
  /// - fertilizerAmount: Lượng phân bón (kg) - optional
  /// - historicalCrops: Dữ liệu lịch sử để cải thiện độ chính xác
  /// 
  /// OUTPUT:
  /// - YieldPrediction: Năng suất dự đoán (tấn), min/max, độ tin cậy, khuyến nghị
  Future<YieldPrediction> predictYield({
    required Crop crop,
    required WeatherInfo weatherInfo,
    required double area, // ha
    double? fertilizerAmount, // kg
    List<Crop> historicalCrops = const [],
  }) async {
    await initialize();
    
    try {
      // BƯỚC 1: Chuyển đổi loại cây Việt Nam sang tên trong dataset
      String itemName = _mapCropTypeToItem(crop.type, crop.variety);
      debugPrint('🌾 Dự đoán cho: ${crop.type} - ${crop.variety} -> Dataset: $itemName');
      
      // BƯỚC 2: Lấy thông số thời tiết
      double rainfall = _extractRainfall(weatherInfo);
      double temperature = weatherInfo.temperature;
      double pesticides = _estimatePesticides(crop, fertilizerAmount);
      
      // BƯỚC 3: DỰ ĐOÁN năng suất (hg/ha)
      double predictedYieldHgHa;
      
      if (_onnxAvailable && _session != null) {
        // ✅ SỬ DỤNG ONNX MODEL THỰC SỰ (AI đã train)
        predictedYieldHgHa = await _predictWithOnnx(
          itemName: itemName,
          rainfall: rainfall,
          temperature: temperature,
          pesticides: pesticides,
        );
        debugPrint('🤖 ONNX Prediction: ${predictedYieldHgHa.toStringAsFixed(2)} hg/ha');
      } else {
        // ⚠️ Fallback: rule-based nếu ONNX không khả dụng
        predictedYieldHgHa = _predictWithRules(
          itemName: itemName,
          rainfall: rainfall,
          temperature: temperature,
          pesticides: pesticides,
          area: area,
        );
        debugPrint('📋 Rule-based Prediction: ${predictedYieldHgHa.toStringAsFixed(2)} hg/ha');
      }
      
      // BƯỚC 4: ĐIỀU CHỈNH dựa trên lịch sử người dùng (nếu có)
      if (historicalCrops.isNotEmpty) {
        predictedYieldHgHa = _applyHistoricalCorrection(
          predictedYieldHgHa,
          crop.type,
          historicalCrops,
        );
      }
      
      // BƯỚC 5: CHUYỂN ĐỔI sang tấn (1 hecta = 10,000 hg)
      double predictedYieldTons = (predictedYieldHgHa / 10000) * area;
      
      // BƯỚC 6: TÍNH độ tin cậy (cao hơn nếu dùng ONNX)
      double confidence = _calculateConfidence(weatherInfo, historicalCrops);
      if (_onnxAvailable) {
        confidence = math.min(0.95, confidence + 0.10); // Bonus 10% cho ONNX
      }
      
      // BƯỚC 7: TẠO các yếu tố ảnh hưởng
      List<String> factors = _generateFactors(
        itemName: itemName,
        rainfall: rainfall,
        temperature: temperature,
        pesticides: pesticides,
        soilMoisture: weatherInfo.soilMoisture,
      );
      
      // Thêm info về model đang dùng
      if (_onnxAvailable) {
        factors.insert(0, '🤖 Dự đoán bởi AI Model (${(_metadata!['accuracy'] * 100).toStringAsFixed(1)}% accuracy)');
      }
      
      // BƯỚC 8: TẠO khuyến nghị kỹ thuật
      String advice = _generateAdvice(
        crop: crop,
        predictedYield: predictedYieldTons,
        factors: factors,
        historicalCrops: historicalCrops,
        useOnnx: _onnxAvailable,
      );
      
      // BƯỚC 9: TRẢ VỀ kết quả dự đoán
      return YieldPrediction(
        predictedYield: predictedYieldTons,
        minYield: predictedYieldTons * 0.85, // Kịch bản xấu: -15%
        maxYield: predictedYieldTons * 1.15, // Kịch bản tốt: +15%
        unit: 'tấn',
        confidence: confidence,
        factors: factors,
        advice: advice,
      );
    } catch (e) {
      debugPrint('❌ Lỗi dự đoán: $e');
      // Dự phòng: dùng phương pháp đơn giản nếu lỗi
      return _fallbackPrediction(crop, weatherInfo, area);
    }
  }

  /// ========================================
  /// DỰ ĐOÁN SỬ DỤNG ONNX MODEL (AI THỰC SỰ)
  /// ========================================
  /// 
  /// Input features theo metadata:
  /// ["Unnamed: 0", "Area", "Item", "Year", "average_rain_fall_mm_per_year", "pesticides_tonnes", "avg_temp"]
  Future<double> _predictWithOnnx({
    required String itemName,
    required double rainfall,
    required double temperature,
    required double pesticides,
  }) async {
    // Encode categorical features
    int areaEncoded = _encode('Vietnam', _areaClasses!, 62); // 62 = Vietnam nếu có, else India (phổ biến)
    int itemEncoded = _encode(itemName, _itemClasses!, 0);
    int year = DateTime.now().year;
    
    // Tạo input tensor [1, 7]: [index, area, item, year, rainfall, pesticides, temp]
    final inputData = Float32List.fromList([
      0.0,                      // Unnamed: 0 (index, không quan trọng)
      areaEncoded.toDouble(),   // Area (encoded country)
      itemEncoded.toDouble(),   // Item (encoded crop type)
      year.toDouble(),          // Year
      rainfall,                 // average_rain_fall_mm_per_year
      pesticides / 1000,        // pesticides_tonnes (convert kg -> tonnes)
      temperature,              // avg_temp
    ]);
    
    debugPrint('📥 ONNX Input: $inputData');
    
    // Chạy inference với ONNX Runtime
    final inputOrt = OrtValueTensor.createTensorWithDataList(inputData, [1, 7]);
    final inputs = {'float_input': inputOrt};
    final runOptions = OrtRunOptions();
    
    final outputs = _session!.run(runOptions, inputs);
    
    // Lấy kết quả (hg/ha)
    final outputTensor = outputs[0] as OrtValueTensor;
    final outputData = outputTensor.value as List;
    double predictedYieldHgHa;
    
    if (outputData.isNotEmpty) {
      if (outputData[0] is List) {
        predictedYieldHgHa = (outputData[0] as List)[0].toDouble();
      } else {
        predictedYieldHgHa = outputData[0].toDouble();
      }
    } else {
      throw Exception('ONNX output is empty');
    }
    
    // Release resources
    inputOrt.release();
    runOptions.release();
    for (var output in outputs) {
      output?.release();
    }
    
    return predictedYieldHgHa;
  }

  /// Map crop.type + variety sang Item trong dataset
  /// 
  /// CHIẾN LƯỢC:
  /// 1. Ưu tiên kiểm tra variety (giống cụ thể): "ST25", "Ngô ngọt", "Khoai tây Đà Lạt"
  /// 2. Nếu variety không khớp, dùng type (nhóm chung): "Lúa", "Rau màu"
  /// 
  /// HỖ TRỢ 10 LOẠI CÂY CHÍNH:
  /// Rice/Lúa (7t/ha), Maize/Ngô (6t/ha), Potatoes/Khoai tây (35t/ha),
  /// Sweet potatoes/Khoai lang (25t/ha), Cassava/Sắn (30t/ha), 
  /// Soybeans/Đậu tương (2.5t/ha), Wheat/Lúa mì (5t/ha),
  /// Sorghum/Kê (2t/ha), Plantains/Chuối (18t/ha), Yams/Khoai môn (20t/ha)
  String _mapCropTypeToItem(String cropType, String variety) {
    // Kiểm tra variety TRƯỚC (ưu tiên cao hơn)
    String normalizedVariety = variety.toLowerCase().trim();
    
    // Nếu variety chứa tên cây cụ thể, dùng nó
    if (normalizedVariety.isNotEmpty && normalizedVariety != 'không xác định') {
      // RICE varieties
      if (normalizedVariety.contains('st') || 
          normalizedVariety.contains('ir') ||
          normalizedVariety.contains('lúa') ||
          normalizedVariety.contains('lua') ||
          normalizedVariety.contains('rice') ||
          normalizedVariety.contains('jasmine') ||
          normalizedVariety.contains('nàng thơm') ||
          normalizedVariety.contains('nếp') ||
          normalizedVariety.contains('tẻ')) {
        return 'Rice, paddy';
      }
      
      // MAIZE varieties
      if (normalizedVariety.contains('ngô') ||
          normalizedVariety.contains('ngo') ||
          normalizedVariety.contains('bắp') ||
          normalizedVariety.contains('bap') ||
          normalizedVariety.contains('corn') ||
          normalizedVariety.contains('maize') ||
          normalizedVariety.contains('nk') || // NK varieties
          normalizedVariety.contains('pioneer')) {
        return 'Maize';
      }
      
      // POTATO varieties
      if (normalizedVariety.contains('khoai tây') ||
          normalizedVariety.contains('khoai tay') ||
          normalizedVariety.contains('potato') ||
          normalizedVariety.contains('đà lạt') ||
          normalizedVariety.contains('da lat') ||
          normalizedVariety.contains('russet') ||
          normalizedVariety.contains('solanum')) {
        return 'Potatoes';
      }
      
      // SWEET POTATO varieties
      if (normalizedVariety.contains('khoai lang') ||
          normalizedVariety.contains('sweet potato') ||
          normalizedVariety.contains('lang tím') ||
          normalizedVariety.contains('lang vàng')) {
        return 'Sweet potatoes';
      }
      
      // CASSAVA
      if (normalizedVariety.contains('sắn') ||
          normalizedVariety.contains('san') ||
          normalizedVariety.contains('cassava') ||
          normalizedVariety.contains('manioc') ||
          normalizedVariety.contains('khoai mì')) {
        return 'Cassava';
      }
      
      // SOYBEANS
      if (normalizedVariety.contains('đậu tương') ||
          normalizedVariety.contains('dau tuong') ||
          normalizedVariety.contains('soybean') ||
          normalizedVariety.contains('đậu nành')) {
        return 'Soybeans';
      }
      
      // WHEAT
      if (normalizedVariety.contains('lúa mì') ||
          normalizedVariety.contains('lua mi') ||
          normalizedVariety.contains('wheat')) {
        return 'Wheat';
      }
      
      // SORGHUM
      if (normalizedVariety.contains('kê') ||
          normalizedVariety.contains('ke') ||
          normalizedVariety.contains('sorghum')) {
        return 'Sorghum';
      }
      
      // PLANTAINS
      if (normalizedVariety.contains('chuối') ||
          normalizedVariety.contains('chuoi') ||
          normalizedVariety.contains('plantain') ||
          normalizedVariety.contains('banana') ||
          normalizedVariety.contains('tiêu')) {
        return 'Plantains and others';
      }
      
      // YAMS
      if (normalizedVariety.contains('khoai môn') ||
          normalizedVariety.contains('khoai mon') ||
          normalizedVariety.contains('yam')) {
        return 'Yams';
      }
    }
    
    // Nếu variety không khớp, dùng TYPE (nhóm chung)
    String normalizedType = cropType.toLowerCase().trim();
    
    switch (normalizedType) {
      // Nhóm LÚA -> Rice
      case 'lúa':
      case 'lua':
      case 'lúa nước':
      case 'lua nuoc':
      case 'rice':
        return 'Rice, paddy';
        
      // Nhóm RAU MÀU -> Maize (default cho rau)
      case 'rau màu':
      case 'rau mau':
      case 'rau':
      case 'ngô':
      case 'ngo':
      case 'bắp':
      case 'maize':
        return 'Maize';
        
      // Nhóm CÂY ĂN QUẢ -> Plantains (chuối phổ biến)
      case 'cây ăn quả':
      case 'cay an qua':
      case 'chuối':
      case 'chuoi':
      case 'fruit':
        return 'Plantains and others';
        
      // Nhóm CÂY CÔNG NGHIỆP -> Cassava (sắn phổ biến VN)
      case 'cây công nghiệp':
      case 'cay cong nghiep':
      case 'sắn':
      case 'san':
      case 'công nghiệp':
        return 'Cassava';
        
      // Specific crops
      case 'khoai tây':
      case 'khoai tay':
      case 'potato':
        return 'Potatoes';
        
      case 'khoai lang':
      case 'sweet potato':
        return 'Sweet potatoes';
        
      case 'lúa mì':
      case 'lua mi':
      case 'wheat':
        return 'Wheat';
        
      case 'đậu tương':
      case 'dau tuong':
      case 'soybean':
        return 'Soybeans';
        
      case 'kê':
      case 'ke':
      case 'sorghum':
        return 'Sorghum';
        
      case 'khoai môn':
      case 'khoai mon':
      case 'yam':
        return 'Yams';
        
      default:
        // FALLBACK cuối cùng
        debugPrint('⚠️ KHÔNG NHẬN DIỆN: type="$cropType", variety="$variety"');
        debugPrint('   -> Dùng Maize (Ngô) mặc định');
        debugPrint('   💡 GỢI Ý: Nhập variety cụ thể như "Ngô ngọt", "Khoai tây", "Lúa ST25"');
        return 'Maize';
    }
  }

  /// Encode categorical feature, return default if not found
  int _encode(String value, List<String> classes, int defaultValue) {
    int index = classes.indexOf(value);
    if (index == -1) {
      debugPrint('⚠️  Unknown value "$value", using default');
      return defaultValue;
    }
    return index;
  }

  /// Extract rainfall từ weather info (dự báo 90 ngày hoặc hiện tại)
  double _extractRainfall(WeatherInfo weatherInfo) {
    // Try to get seasonal data
    final seasonalData = weatherInfo.rawJson['seasonal_api_data'];
    if (seasonalData != null && seasonalData['daily'] != null) {
      final daily = seasonalData['daily'];
      final precipitations = daily['precipitation_sum'] as List?;
      if (precipitations != null && precipitations.isNotEmpty) {
        // Limit to 90 days (3 months)
        int limit = precipitations.length > 90 ? 90 : precipitations.length;
        double total = 0;
        for (int i = 0; i < limit; i++) {
          total += (precipitations[i] as num).toDouble();
        }
        return total / 90 * 365; // Convert to annual equivalent
      }
    }
    
    // Fallback: estimate from current + forecast
    double total = weatherInfo.precipitation;
    for (var day in weatherInfo.dailyForecast.take(7)) {
      total += day.precipitationSum;
    }
    return (total / 7) * 365; // Extrapolate to annual
  }

  /// Estimate pesticides usage (simplified)
  double _estimatePesticides(Crop crop, double? fertilizerAmount) {
    // Estimate based on area and fertilizer
    double basePerHa = 50.0; // Default 50kg/ha
    
    if (fertilizerAmount != null && fertilizerAmount > 0) {
      // More fertilizer often correlates with pesticide use
      basePerHa = math.min(100, fertilizerAmount / crop.area * 0.5);
    }
    
    return basePerHa * crop.area;
  }

  /// ========================================
  /// BƯỚC 3: DỰ ĐOÁN NĂNG SUẤT TỪ MÔ HÌNH
  /// ========================================
  /// 
  /// ⚠️ LƯU Ý: Dữ liệu gốc từ dataset toàn cầu (70 quốc gia, 1990-2013)
  /// ✅ ĐÃ ĐIỀU CHỈNH cho điều kiện Việt Nam:
  ///   - Khí hậu nhiệt đới gió mùa (temp 25-35°C, rain 1500-2500mm)
  ///   - Đất phù sa/đất đỏ bazan
  ///   - Kỹ thuật canh tác VN (nhiều phân bón, ít cơ giới hóa)
  /// 
  /// 📊 Năng suất điều chỉnh cho VN:
  /// - Rice (Lúa): 5-7 tấn/ha (đồng bằng), 4-5 tấn/ha (miền núi)
  /// - Maize (Ngô): 4-6 tấn/ha (giảm do ít cơ giới hóa)
  /// - Potatoes (Khoai tây): 15-25 tấn/ha (Đà Lạt), 10-15 tấn/ha (khác)
  /// - Cassava (Sắn): 18-25 tấn/ha (phổ biến VN)
  /// - Sweet potatoes (Khoai lang): 12-18 tấn/ha
  /// 
  /// 🔄 Model sẽ tự động cập nhật dựa trên:
  /// - Lịch sử thu hoạch của user
  /// - Thời tiết thực tế vùng
  /// - Lượng phân bón/BVTV
  double _predictWithRules({
    required String itemName,
    required double rainfall,
    required double temperature,
    required double pesticides,
    required double area,
  }) {
    // Base yield ĐIỀU CHỈNH CHO VIỆT NAM
    double baseYield = _getBaseYieldForItem(itemName);
    
    // ĐIỀU CHỈNH ĐỘNG dựa trên điều kiện thực tế
    double yieldModifier = 1.0;
    
    // === 1. NHIỆT ĐỘ (VN nhiệt đới: 25-35°C) ===
    if (temperature < 20) {
      yieldModifier *= 0.70; // Rất lạnh (hiếm ở VN, chỉ vùng cao)
    } else if (temperature < 25) {
      yieldModifier *= 0.90; // Hơi lạnh
    } else if (temperature >= 25 && temperature <= 32) {
      yieldModifier *= 1.10; // TỐI ƯU cho khí hậu VN
    } else if (temperature <= 35) {
      yieldModifier *= 1.00; // Nóng bình thường
    } else {
      yieldModifier *= 0.85; // Nóng quá (hạn hán)
    }
    
    // === 2. LƯỢNG MƯA (VN: 1500-2500mm/năm) ===
    if (itemName == 'Rice, paddy') {
      // LÚA: cần NHIỀU nước (ruộng ngập)
      if (rainfall < 1000) {
        yieldModifier *= 0.60; // Hạn nghiêm trọng
      } else if (rainfall < 1500) {
        yieldModifier *= 0.85; // Thiếu nước
      } else if (rainfall >= 1500 && rainfall <= 2500) {
        yieldModifier *= 1.15; // TỐI ƯU cho lúa nước VN
      } else if (rainfall <= 3000) {
        yieldModifier *= 1.05; // Hơi nhiều (vẫn OK)
      } else {
        yieldModifier *= 0.90; // Lũ lụt
      }
    } else if (itemName == 'Cassava' || itemName == 'Sweet potatoes') {
      // SẮN, KHOAI LANG: chịu hạn tốt
      if (rainfall < 800) {
        yieldModifier *= 0.85; // Hạn (vẫn chịu được)
      } else if (rainfall >= 1000 && rainfall <= 2000) {
        yieldModifier *= 1.10; // Tối ưu
      } else if (rainfall > 2500) {
        yieldModifier *= 0.80; // Úng rễ
      }
    } else if (itemName == 'Potatoes') {
      // KHOAI TÂY: cần độ ẩm ổn định (Đà Lạt: 1800-2200mm)
      if (rainfall < 1200) {
        yieldModifier *= 0.75;
      } else if (rainfall >= 1500 && rainfall <= 2200) {
        yieldModifier *= 1.12; // Đà Lạt ideal
      } else {
        yieldModifier *= 0.85;
      }
    } else {
      // CÁC CÂY KHÁC: vừa phải
      if (rainfall < 600) {
        yieldModifier *= 0.65; // Hạn hán
      } else if (rainfall >= 1200 && rainfall <= 2000) {
        yieldModifier *= 1.08; // Tối ưu
      } else if (rainfall > 2800) {
        yieldModifier *= 0.80; // Mưa quá nhiều
      }
    }
    
    // === 3. PHÂN BÓN / THUỐC BVTV (VN: thường dùng nhiều) ===
    double pesticidesPerHa = pesticides / area;
    if (pesticidesPerHa < 30) {
      yieldModifier *= 0.88; // Bảo vệ chưa đủ
    } else if (pesticidesPerHa >= 40 && pesticidesPerHa <= 80) {
      yieldModifier *= 1.08; // Tối ưu cho VN
    } else if (pesticidesPerHa > 120) {
      yieldModifier *= 0.92; // Lãng phí, gây ô nhiễm
    }
    
    return baseYield * yieldModifier;
  }

  /// ========================================
  /// NĂNG SUẤT CƠ SỞ THEO LOẠI CÂY
  /// ========================================
  /// (Đơn vị: hg/ha - hectogram/hecta, 1 tấn = 10,000 hg)
  /// 
  /// ⚠️ ĐÃ ĐIỀU CHỈNH CHO ĐIỀU KIỆN VIỆT NAM:
  /// - Khí hậu nhiệt đới gió mùa
  /// - Kỹ thuật canh tác nhỏ lẻ
  /// - Giống phổ biến tại VN
  /// 
  /// 📊 Nguồn tham khảo:
  /// - Tổng cục Thống kê VN 2020-2024
  /// - Dataset toàn cầu Kaggle (điều chỉnh -20% đến -40%)
  /// - Kinh nghiệm thực tế nông dân VN
  double _getBaseYieldForItem(String itemName) {
    switch (itemName) {
      // === CÂY LÚA (phổ biến nhất VN) ===
      case 'Rice, paddy':
        return 60000.0; // 6 tấn/ha (đồng bằng VN: 5.5-7, miền núi: 4-5)
      
      // === CÂY CỦNĂNG SUẤT CAO ===
      case 'Cassava':
        return 220000.0; // 22 tấn/ha (VN: 18-25, phổ biến miền Trung/Tây Nguyên)
      
      case 'Potatoes':
        return 180000.0; // 18 tấn/ha (Đà Lạt: 20-25, các vùng khác: 12-18)
      
      case 'Sweet potatoes':
        return 150000.0; // 15 tấn/ha (VN: 12-18, chịu hạn tốt)
      
      case 'Yams':
        return 140000.0; // 14 tấn/ha (miền Bắc: 12-16)
      
      // === CÂY ĂN QUẢ ===
      case 'Plantains and others':
        return 120000.0; // 12 tấn/ha (chuối tiêu VN: 10-15)
      
      // === NGŨCỐC & ĐẬU ===
      case 'Maize':
        return 45000.0; // 4.5 tấn/ha (VN: 4-6, thấp hơn toàn cầu do canh tác nhỏ)
      
      case 'Wheat':
        return 35000.0; // 3.5 tấn/ha (ít trồng ở VN, chỉ vùng Tây Bắc)
      
      case 'Soybeans':
        return 18000.0; // 1.8 tấn/ha (VN: 1.5-2.2)
      
      case 'Sorghum':
        return 15000.0; // 1.5 tấn/ha (ít phổ biến ở VN)
      
      default:
        return 80000.0; // Mặc định: 8 tấn/ha (trung bình các loại rau màu)
    }
  }

  /// Apply historical correction based on past yields
  double _applyHistoricalCorrection(
    double predicted,
    String cropType,
    List<Crop> historicalCrops,
  ) {
    final sameTypeCrops = historicalCrops
        .where((c) => c.type == cropType && c.isHarvested && c.actualYield > 0)
        .toList();
    
    if (sameTypeCrops.isEmpty) return predicted;
    
    // Calculate historical average yield per hectare
    double totalYieldPerHa = 0;
    for (var c in sameTypeCrops) {
      totalYieldPerHa += (c.actualYield / c.area);
    }
    double avgHistoricalYieldPerHa = totalYieldPerHa / sameTypeCrops.length;
    
    // Convert predicted to per hectare for comparison
    double predictedPerHa = predicted / 10000; // hg/ha to tons/ha
    
    // Blend: 70% model prediction + 30% historical
    double blendedPerHa = (predictedPerHa * 0.7) + (avgHistoricalYieldPerHa * 0.3);
    
    return blendedPerHa * 10000; // Back to hg/ha
  }

  /// Calculate confidence score
  double _calculateConfidence(WeatherInfo weatherInfo, List<Crop> historicalCrops) {
    double confidence = 0.70; // Base confidence
    
    // Increase if we have seasonal data
    if (weatherInfo.rawJson['seasonal_api_data'] != null) {
      confidence += 0.10;
    }
    
    // Increase if we have historical data
    if (historicalCrops.length >= 3) {
      confidence += 0.10;
    } else if (historicalCrops.isNotEmpty) {
      confidence += 0.05;
    }
    
    return confidence.clamp(0.5, 0.95);
  }

  /// Generate factors affecting prediction
  List<String> _generateFactors({
    required String itemName,
    required double rainfall,
    required double temperature,
    required double pesticides,
    double? soilMoisture,
  }) {
    List<String> factors = [];
    
    // Temperature factors
    if (temperature >= 20 && temperature <= 30) {
      factors.add('Nhiệt độ lý tưởng ($temperature°C) cho sinh trưởng');
    } else if (temperature < 15) {
      factors.add('Nhiệt độ thấp ($temperature°C) có thể ảnh hưởng sinh trưởng');
    } else if (temperature > 35) {
      factors.add('Nhiệt độ cao ($temperature°C) gây stress nhiệt');
    }
    
    // Rainfall factors
    if (rainfall < 500) {
      factors.add('Lượng mưa thấp (${rainfall.toStringAsFixed(0)}mm/năm) - nguy cơ hạn hán');
    } else if (rainfall > 2500 && itemName != 'Rice, paddy') {
      factors.add('Lượng mưa cao (${rainfall.toStringAsFixed(0)}mm/năm) - cần thoát nước tốt');
    } else if (rainfall >= 1000 && rainfall <= 2000) {
      factors.add('Lượng mưa phù hợp (${rainfall.toStringAsFixed(0)}mm/năm)');
    }
    
    // Soil moisture
    if (soilMoisture != null) {
      if (soilMoisture < 0.15) {
        factors.add('Độ ẩm đất thấp - cần tưới bổ sung');
      } else if (soilMoisture > 0.45) {
        factors.add('Độ ẩm đất cao - chú ý thoát nước');
      }
    }
    
    return factors;
  }

  /// Generate farming advice
  String _generateAdvice({
    required Crop crop,
    required double predictedYield,
    required List<String> factors,
    required List<Crop> historicalCrops,
    bool useOnnx = false,
  }) {
    StringBuffer advice = StringBuffer();
    
    advice.writeln('## Phân tích Năng suất Dự đoán\n');
    if (useOnnx) {
      advice.writeln('🤖 **Dự đoán bởi AI Model ONNX** (Bagging Regressor, ${(_metadata!['accuracy'] * 100).toStringAsFixed(2)}% accuracy) huấn luyện trên ${_metadata!['training_samples']} mẫu dữ liệu toàn cầu.\n');
    } else {
      advice.writeln('Dựa trên quy tắc tính toán điều chỉnh cho điều kiện Việt Nam.\n');
    }
    
    advice.writeln('**Năng suất ước tính**: ${predictedYield.toStringAsFixed(2)} tấn\n');
    
    if (factors.isNotEmpty) {
      advice.writeln('**Các yếu tố chính:**');
      for (var factor in factors) {
        advice.writeln('- $factor');
      }
      advice.writeln();
    }
    
    // Historical comparison
    if (historicalCrops.isNotEmpty) {
      final sameTypeCrops = historicalCrops
          .where((c) => c.type == crop.type && c.isHarvested && c.actualYield > 0)
          .toList();
      
      if (sameTypeCrops.isNotEmpty) {
        double avgHistorical = sameTypeCrops.fold(0.0, (sum, c) => sum + c.actualYield) / sameTypeCrops.length;
        double diff = ((predictedYield - avgHistorical) / avgHistorical * 100);
        
        advice.writeln('**So với lịch sử**: ');
        if (diff.abs() < 5) {
          advice.writeln('Tương đương với năng suất trung bình (${avgHistorical.toStringAsFixed(2)} tấn)');
        } else if (diff > 0) {
          advice.writeln('Cao hơn ${diff.toStringAsFixed(1)}% so với trung bình (${avgHistorical.toStringAsFixed(2)} tấn) ✨');
        } else {
          advice.writeln('Thấp hơn ${(-diff).toStringAsFixed(1)}% so với trung bình (${avgHistorical.toStringAsFixed(2)} tấn) ⚠️');
        }
        advice.writeln();
      }
    }
    
    advice.writeln('## Khuyến nghị Kỹ thuật\n');
    advice.writeln('**1. Quản lý Nước:**');
    advice.writeln('- Theo dõi độ ẩm đất thường xuyên');
    advice.writeln('- Điều chỉnh tưới tiêu theo giai đoạn sinh trưởng\n');
    
    advice.writeln('**2. Dinh dưỡng:**');
    advice.writeln('- Bón phân theo khuyến cáo (NPK cân đối)');
    advice.writeln('- Bổ sung vi lượng nếu cần\n');
    
    advice.writeln('**3. Bảo vệ thực vật:**');
    advice.writeln('- Giám sát sâu bệnh định kỳ');
    advice.writeln('- Sử dụng thuốc BVTV an toàn, đúng liều lượng\n');
    
    advice.writeln('**4. Thu hoạch:**');
    advice.writeln('- Theo dõi dấu hiệu chín');
    advice.writeln('- Thu hoạch đúng thời điểm để đảm bảo chất lượng');
    
    return advice.toString();
  }

  /// Fallback prediction using simple rules
  YieldPrediction _fallbackPrediction(Crop crop, WeatherInfo weatherInfo, double area) {
    double baseYield = _getBaseYieldForCropType(crop.type);
    double totalYield = (baseYield * area) / 10000; // Convert hg/ha to tons
    
    return YieldPrediction(
      predictedYield: totalYield,
      minYield: totalYield * 0.8,
      maxYield: totalYield * 1.2,
      unit: 'tấn',
      confidence: 0.60,
      factors: ['Dự đoán dựa trên quy tắc cơ bản'],
      advice: 'Không thể load mô hình ML. Đây là ước tính sơ bộ dựa trên năng suất trung bình.',
    );
  }

  double _getBaseYieldForCropType(String cropType) {
    switch (cropType.toLowerCase()) {
      case 'lúa':
        return 70000; // 7 tons/ha
      case 'rau màu':
        return 180000; // 18 tons/ha
      case 'cây ăn quả':
        return 120000; // 12 tons/ha
      case 'cây công nghiệp':
        return 40000; // 4 tons/ha
      default:
        return 100000; // 10 tons/ha
    }
  }
}

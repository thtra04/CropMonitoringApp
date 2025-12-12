import 'package:flutter/foundation.dart' show debugPrint;
import 'package:mongo_dart/mongo_dart.dart' as mongo;
import '../models/crop.dart';
import '../models/weather_info.dart';
import '../models/yield_prediction.dart';
import '../models/yield_prediction_record.dart';
import 'local_yield_service.dart';
import 'mongodb_service.dart';

class YieldService {
  static final LocalYieldService _localYieldService = LocalYieldService();
  static Future<void> savePrediction(YieldPredictionRecord record) async {
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.yieldPredictionCollection);
      await collection.insert(record.toJson());
      // print('✅ Saved yield prediction to MongoDB');
    } catch (e) {
      // print('❌ Failed to save yield prediction: $e');
    }
  }

  static Future<List<YieldPredictionRecord>> getPredictionHistory(String userId) async {
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.yieldPredictionCollection);
      
      final data = await collection.find(
        mongo.where.eq('userId', userId).sortBy('predictionDate', descending: true)
      ).toList();
      
      return data.map((json) => YieldPredictionRecord.fromJson(json)).toList();
    } catch (e) {
      // print('❌ Failed to get prediction history: $e');
      return [];
    }
  }

  static Future<void> deletePrediction(mongo.ObjectId id) async {
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.yieldPredictionCollection);
      await collection.remove(mongo.where.id(id));
      // print('✅ Deleted prediction record');
    } catch (e) {
      // print('❌ Failed to delete prediction: $e');
    }
  }

  static Future<YieldPrediction> predictYieldWithAI({
    required Crop crop,
    required WeatherInfo weatherInfo,
    required double area, // ha
    double? fertilizerAmount, // kg
    List<Crop> historicalCrops = const [],
    required String userId,
  }) async {
    // Use LOCAL ML MODEL instead of AI API
    try {
      final prediction = await _localYieldService.predictYield(
        crop: crop,
        weatherInfo: weatherInfo,
        area: area,
        fertilizerAmount: fertilizerAmount,
        historicalCrops: historicalCrops,
      );

      // Save to Database
      final record = YieldPredictionRecord(
        id: mongo.ObjectId(),
        cropId: crop.id,
        userId: userId,
        predictionDate: DateTime.now(),
        predictedYield: prediction.predictedYield,
        minYield: prediction.minYield,
        maxYield: prediction.maxYield,
        confidence: prediction.confidence,
        advice: prediction.advice,
        factors: {'factors_list': prediction.factors},
        inputSnapshot: {
          'area': area,
          'weather_temp': weatherInfo.temperature,
          'weather_rain': weatherInfo.precipitation,
        },
      );
      
      // Fire and forget save
      savePrediction(record);

      return prediction;
    } catch (e) {
      debugPrint('❌ Local ML Prediction Error: $e');
      // Fallback to rule-based if ML fails
      return predictYield(
        crop: crop,
        weatherInfo: weatherInfo,
        area: area,
        fertilizerAmount: fertilizerAmount,
      );
    }
  }

  static YieldPrediction predictYield({
    required Crop crop,
    required WeatherInfo weatherInfo,
    required double area, // ha
    double? fertilizerAmount, // kg
  }) {
    // 1. Determine Base Yield (tons/ha) based on Crop Type
    double baseYieldPerHa = _getBaseYield(crop.type);
    
    // 2. Extract Seasonal Data
    // We look for seasonal data in rawJson. If not present, we use current/daily as fallback proxy.
    final seasonalData = weatherInfo.rawJson['seasonal_api_data'];
    
    List<double> maxTemps = [];
    List<double> minTemps = [];
    List<double> precipitations = [];
    List<double> soilMoistures = [];

    if (seasonalData != null && seasonalData['daily'] != null) {
      final daily = seasonalData['daily'];
      maxTemps = List<double>.from(daily['temperature_2m_max']?.map((e) => (e as num).toDouble()) ?? []);
      minTemps = List<double>.from(daily['temperature_2m_min']?.map((e) => (e as num).toDouble()) ?? []);
      precipitations = List<double>.from(daily['precipitation_sum']?.map((e) => (e as num).toDouble()) ?? []);
      soilMoistures = List<double>.from(daily['soil_moisture_0_to_7cm_mean']?.map((e) => (e as num).toDouble()) ?? []);
    } else {
      // Fallback to 7-day forecast if seasonal not available
      for (var day in weatherInfo.dailyForecast) {
        maxTemps.add(day.maxTemp);
        minTemps.add(day.minTemp);
        precipitations.add(day.precipitationSum);
        // Soil moisture might not be in daily forecast, use current as constant
        if (weatherInfo.soilMoisture != null) {
          soilMoistures.add(weatherInfo.soilMoisture!);
        }
      }
    }

    // 3. Calculate Indices for the Crop Duration
    double totalRain = precipitations.isNotEmpty ? precipitations.reduce((a, b) => a + b) : 0.0;
    double avgSoilMoisture = soilMoistures.isNotEmpty ? soilMoistures.reduce((a, b) => a + b) / soilMoistures.length : 0.3;

    // 4. Apply Factors
    List<String> factors = [];
    double yieldModifier = 1.0;

    // --- Temperature Factor ---
    int heatDays = maxTemps.where((t) => t > 35).length;
    int coldDays = minTemps.where((t) => t < 15).length;

    if (heatDays > 5) {
      double penalty = heatDays * 0.01; // 1% per heat day
      yieldModifier -= penalty;
      factors.add('Giảm ${penalty * 100}% do có $heatDays ngày nắng nóng gay gắt (>35°C)');
    }

    if (coldDays > 5) {
      double penalty = coldDays * 0.01;
      yieldModifier -= penalty;
      factors.add('Giảm ${penalty * 100}% do có $coldDays ngày rét đậm (<15°C)');
    }

    // --- Water/Moisture Factor ---
    // Rice loves water. Others might drown.
    if (crop.type == 'Lúa') {
      if (avgSoilMoisture < 0.25) {
        yieldModifier -= 0.15;
        factors.add('Giảm 15% do độ ẩm đất thấp (${(avgSoilMoisture * 100).toStringAsFixed(1)}%), thiếu nước cho lúa');
      } else if (avgSoilMoisture > 0.6) {
        yieldModifier += 0.05; // Bonus for plenty of water for rice
        factors.add('Tăng 5% do nguồn nước dồi dào');
      }
    } else {
      // Other crops
      if (avgSoilMoisture < 0.15) {
        yieldModifier -= 0.20;
        factors.add('Giảm 20% do hạn hán/thiếu nước nghiêm trọng');
      } else if (avgSoilMoisture > 0.45) {
        yieldModifier -= 0.10;
        factors.add('Giảm 10% do đất quá ẩm ướt, nguy cơ ngập úng');
      }
    }

    // --- Rain Factor ---
    if (totalRain > 500 && crop.type != 'Lúa') {
       yieldModifier -= 0.1;
       factors.add('Giảm 10% do lượng mưa dự báo quá lớn (${totalRain.toStringAsFixed(0)}mm)');
    }

    // --- Fertilizer Factor (Simple Logarithmic Bonus) ---
    if (fertilizerAmount != null && fertilizerAmount > 0) {
      // Standard: 100kg/ha gives 100% potential.
      // More gives diminishing returns.
      double perHa = fertilizerAmount / area;
      if (perHa < 50) {
        yieldModifier -= 0.1;
        factors.add('Giảm 10% do lượng phân bón thấp (<50kg/ha)');
      } else if (perHa > 200) {
        yieldModifier += 0.1;
        factors.add('Tăng 10% do đầu tư phân bón cao');
      } else {
        factors.add('Lượng phân bón ở mức tiêu chuẩn');
      }
    }

    // --- Clamp Modifier ---
    yieldModifier = yieldModifier.clamp(0.5, 1.5); // Max +/- 50%

    // 5. Calculate Final Yield
    double estimatedYieldPerHa = baseYieldPerHa * yieldModifier;
    double totalYield = estimatedYieldPerHa * area;

    // 6. Confidence
    // More data points = higher confidence
    double confidence = seasonalData != null ? 0.85 : 0.60;

    return YieldPrediction(
      predictedYield: totalYield,
      minYield: totalYield * 0.9,
      maxYield: totalYield * 1.1,
      factors: factors,
      confidence: confidence,
    );
  }

  static double _getBaseYield(String type) {
    switch (type) {
      case 'Lúa': return 7.0; // 7 tons/ha
      case 'Rau màu': return 18.0;
      case 'Cây ăn quả': return 12.0;
      case 'Cây công nghiệp': return 4.0; // e.g. Coffee
      default: return 10.0;
    }
  }
}

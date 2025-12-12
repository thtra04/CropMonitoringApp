import 'daily_weather.dart';
import 'hourly_weather.dart';

class WeatherInfo {
  final double temperature;
  final double windSpeed;
  final int weatherCode;
  final int humidity;
  final double apparentTemperature;
  final double precipitation;
  final int isDay;
  final double? soilMoisture;
  final double? pressure;
  final int? cloudCover;
  final List<DailyWeather> dailyForecast;
  final List<HourlyWeather> hourlyForecast;
  final Map<String, dynamic> rawJson;

  WeatherInfo({
    required this.temperature,
    required this.windSpeed,
    required this.weatherCode,
    required this.humidity,
    required this.apparentTemperature,
    required this.precipitation,
    required this.isDay,
    this.soilMoisture,
    this.pressure,
    this.cloudCover,
    required this.dailyForecast,
    required this.hourlyForecast,
    required this.rawJson,
  });

  factory WeatherInfo.fromJson(Map<String, dynamic> json, {Map<String, dynamic>? floodData, Map<String, dynamic>? seasonalData}) {
    final current = json['current'];
    final dailyJson = json['daily'];
    final hourlyJson = json['hourly'];
    
    // Merge flood and seasonal data into raw json for complete storage
    Map<String, dynamic> fullData = Map<String, dynamic>.from(json);
    if (floodData != null) {
      fullData['flood_api_data'] = floodData;
    }
    if (seasonalData != null) {
      fullData['seasonal_api_data'] = seasonalData;
    }

    List<DailyWeather> dailyList = [];
    if (dailyJson != null) {
      final List<dynamic> times = dailyJson['time'];
      final List<dynamic>? discharges = floodData?['daily']?['river_discharge'];
      
      for (int i = 0; i < times.length; i++) {
        double? discharge;
        if (discharges != null && i < discharges.length) {
          discharge = (discharges[i] as num?)?.toDouble();
        }
        dailyList.add(DailyWeather.fromJson(dailyJson, i, discharge: discharge));
      }
    }

    List<HourlyWeather> hourlyList = [];
    if (hourlyJson != null) {
      final List<dynamic> times = hourlyJson['time'];
      // Limit to next 24-48 hours to save memory if needed, or take all. 
      // Taking all for now as requested "từng khung giờ" (hourly).
      for (int i = 0; i < times.length; i++) {
        hourlyList.add(HourlyWeather.fromJson(hourlyJson, i));
      }
    }

    return WeatherInfo(
      temperature: (current['temperature_2m'] as num).toDouble(),
      windSpeed: (current['wind_speed_10m'] as num).toDouble(),
      weatherCode: current['weather_code'] as int,
      humidity: (current['relative_humidity_2m'] as num).toInt(),
      apparentTemperature: (current['apparent_temperature'] as num).toDouble(),
      precipitation: (current['precipitation'] as num).toDouble(),
      isDay: current['is_day'] as int,
      soilMoisture: (current['soil_moisture_0_to_1cm'] as num?)?.toDouble(),
      pressure: (current['surface_pressure'] as num?)?.toDouble(),
      cloudCover: (current['cloud_cover'] as num?)?.toInt(),
      dailyForecast: dailyList,
      hourlyForecast: hourlyList,
      rawJson: fullData,
    );
  }

  String get weatherDescription {
    // WMO Weather interpretation codes (WW)
    switch (weatherCode) {
      case 0: return 'Trời quang';
      case 1: return 'Chủ yếu là nắng';
      case 2: return 'Có mây';
      case 3: return 'Nhiều mây';
      case 45: case 48: return 'Sương mù';
      case 51: case 53: case 55: return 'Mưa phùn';
      case 61: case 63: case 65: return 'Mưa';
      case 80: case 81: case 82: return 'Mưa rào';
      case 95: case 96: case 99: return 'Dông bão';
      default: return 'Không xác định';
    }
  }

  List<String> get warnings {
    List<String> warnings = [];
    
    // Cảnh báo Gió / Bão / Áp thấp
    if (windSpeed >= 89) {
      warnings.add('CẢNH BÁO ĐỎ: Bão lớn/Siêu bão! Gió rất mạnh ($windSpeed km/h).');
    } else if (windSpeed >= 62) {
      warnings.add('CẢNH BÁO CAM: Bão nhiệt đới. Gió mạnh ($windSpeed km/h).');
    } else if (windSpeed >= 40) {
      warnings.add('CẢNH BÁO VÀNG: Áp thấp nhiệt đới/Gió giật ($windSpeed km/h).');
    }

    // Cảnh báo Mưa / Lũ
    // Kiểm tra lượng mưa hiện tại hoặc tổng lượng mưa dự báo hôm nay
    double todayRain = dailyForecast.isNotEmpty ? dailyForecast[0].precipitationSum : 0.0;
    
    if (precipitation >= 10.0 || todayRain >= 100.0) {
      warnings.add('CẢNH BÁO ĐỎ: Nguy cơ lũ lụt/Sạt lở đất cao! Mưa rất to.');
    } else if (precipitation >= 5.0 || todayRain >= 50.0) {
      warnings.add('CẢNH BÁO CAM: Mưa lớn diện rộng. Đề phòng ngập úng.');
    }

    // Cảnh báo Dông sét
    if (weatherCode >= 95) {
      warnings.add('CẢNH BÁO: Có dông, sấm sét và khả năng mưa đá.');
    }

    return warnings;
  }
}

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/weather_info.dart';
import '../models/city_location.dart';

class WeatherService {
  // API Forecast
  static const String _forecastUrl = 'https://api.open-meteo.com/v1/forecast';
  // API Geocoding
  static const String _geocodingUrl = 'https://geocoding-api.open-meteo.com/v1/search';
  // API Flood
  static const String _floodUrl = 'https://flood-api.open-meteo.com/v1/flood';
  // API Seasonal
  static const String _seasonalUrl = 'https://seasonal-api.open-meteo.com/v1/seasonal';

  Future<WeatherInfo> fetchWeather(double lat, double long) async {
    try {
      final weatherUri = Uri.parse(_forecastUrl).replace(queryParameters: {
        'latitude': lat.toString(),
        'longitude': long.toString(),
        'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,wind_speed_10m,is_day,wind_direction_10m,wind_gusts_10m,rain,precipitation,showers,snowfall,weather_code,pressure_msl,cloud_cover,surface_pressure,soil_moisture_0_to_1cm',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,apparent_temperature_min,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant,shortwave_radiation_sum,et0_fao_evapotranspiration,sunrise,sunset,daylight_duration,sunshine_duration,uv_index_clear_sky_max,uv_index_max,rain_sum,showers_sum,snowfall_sum,precipitation_sum,precipitation_probability_max,precipitation_hours',
        'hourly': 'temperature_2m,relative_humidity_2m,dew_point_2m,precipitation_probability,apparent_temperature,precipitation,rain,snowfall,snow_depth,showers,weather_code,pressure_msl,cloud_cover,cloud_cover_low,surface_pressure,cloud_cover_mid,visibility,evapotranspiration,cloud_cover_high,et0_fao_evapotranspiration,vapour_pressure_deficit,wind_speed_80m,wind_speed_10m,wind_speed_120m,wind_direction_10m,wind_direction_80m,wind_direction_180m,wind_gusts_10m,temperature_80m,temperature_120m,temperature_180m,wind_direction_120m,wind_speed_180m,soil_temperature_0cm,soil_temperature_6cm,soil_temperature_54cm,soil_moisture_1_to_3cm,soil_moisture_27_to_81cm,soil_moisture_3_to_9cm,soil_moisture_9_to_27cm,soil_moisture_0_to_1cm,soil_temperature_18cm',
        'forecast_days': '14',
        'timezone': 'auto',
      });

      // Lấy dữ liệu thời tiết chính (bắt buộc)
      final weatherResponse = await http.get(weatherUri).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw Exception('Timeout khi tải dữ liệu thời tiết'),
      );

      if (weatherResponse.statusCode != 200) {
        throw Exception('Không thể tải dữ liệu thời tiết');
      }

      final weatherData = json.decode(weatherResponse.body);
      Map<String, dynamic>? floodData;
      Map<String, dynamic>? seasonalData;

      // Lấy dữ liệu lũ lụt (không bắt buộc)
      try {
        final floodUri = Uri.parse(_floodUrl).replace(queryParameters: {
          'latitude': lat.toString(),
          'longitude': long.toString(),
          'daily': 'river_discharge',
          'forecast_days': '14',
        });
        
        final floodResponse = await http.get(floodUri).timeout(
          const Duration(seconds: 5),
        );
        
        if (floodResponse.statusCode == 200) {
          floodData = json.decode(floodResponse.body);
        }
      } catch (e) {
        print('Không thể tải dữ liệu lũ lụt: $e');
        // Tiếp tục mà không có dữ liệu lũ lụt
      }

      // Lấy dữ liệu theo mùa (không bắt buộc)
      try {
        final seasonalUri = Uri.parse(_seasonalUrl).replace(queryParameters: {
          'latitude': lat.toString(),
          'longitude': long.toString(),
          'forecast_days': '183',
          'timezone': 'auto',
          'daily': 'temperature_2m_max,temperature_2m_min,temperature_2m_mean,precipitation_sum,rain_sum,snowfall_sum,wind_speed_10m_max,shortwave_radiation_sum,et0_fao_evapotranspiration,soil_moisture_0_to_7cm_mean,soil_moisture_7_to_28cm_mean,soil_moisture_28_to_100cm_mean,soil_moisture_100_to_255cm_mean',
          'hourly': 'temperature_2m,dew_point_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m,soil_temperature_0_to_7cm,soil_moisture_0_to_7cm',
        });
        
        final seasonalResponse = await http.get(seasonalUri).timeout(
          const Duration(seconds: 5),
        );
        
        if (seasonalResponse.statusCode == 200) {
          seasonalData = json.decode(seasonalResponse.body);
        }
      } catch (e) {
        print('Không thể tải dữ liệu theo mùa: $e');
        // Tiếp tục mà không có dữ liệu theo mùa
      }

      return WeatherInfo.fromJson(weatherData, floodData: floodData, seasonalData: seasonalData);
    } catch (e) {
      throw Exception('Lỗi kết nối: $e');
    }
  }

  Future<List<CityLocation>> searchCities(String query) async {
    if (query.length < 3) return [];
    try {
      final uri = Uri.parse(_geocodingUrl).replace(queryParameters: {
        'name': query,
        'count': '10',
        'language': 'en',
        'format': 'json',
      });

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null) {
          return (data['results'] as List)
              .map((json) => CityLocation.fromJson(json))
              .toList();
        }
        return [];
      } else {
        throw Exception('Lỗi tìm kiếm thành phố');
      }
    } catch (e) {
      throw Exception('Lỗi kết nối: $e');
    }
  }
}

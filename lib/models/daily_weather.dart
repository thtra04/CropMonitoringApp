class DailyWeather {
  final String date;
  final double maxTemp;
  final double minTemp;
  final int weatherCode;
  final double maxWindSpeed;
  final double precipitationSum;
  final int precipitationProbability;
  final double uvIndex;
  final double? riverDischarge;
  final double? evapotranspiration;

  DailyWeather({
    required this.date,
    required this.maxTemp,
    required this.minTemp,
    required this.weatherCode,
    required this.maxWindSpeed,
    required this.precipitationSum,
    required this.precipitationProbability,
    required this.uvIndex,
    this.riverDischarge,
    this.evapotranspiration,
  });

  factory DailyWeather.fromJson(Map<String, dynamic> daily, int index, {double? discharge}) {
    return DailyWeather(
      date: daily['time'][index],
      maxTemp: (daily['temperature_2m_max'][index] as num).toDouble(),
      minTemp: (daily['temperature_2m_min'][index] as num).toDouble(),
      weatherCode: daily['weather_code'][index] as int,
      maxWindSpeed: (daily['wind_speed_10m_max'][index] as num).toDouble(),
      precipitationSum: (daily['precipitation_sum']?[index] as num?)?.toDouble() ?? 0.0,
      precipitationProbability: (daily['precipitation_probability_max']?[index] as num?)?.toInt() ?? 0,
      uvIndex: (daily['uv_index_max']?[index] as num?)?.toDouble() ?? 0.0,
      evapotranspiration: (daily['et0_fao_evapotranspiration']?[index] as num?)?.toDouble(),
      riverDischarge: discharge,
    );
  }
  
  String get weatherDescription {
    switch (weatherCode) {
      case 0: return 'Trời quang';
      case 1: return 'Nắng';
      case 2: return 'Có mây';
      case 3: return 'Nhiều mây';
      case 45: case 48: return 'Sương mù';
      case 51: case 53: case 55: return 'Mưa nhỏ';
      case 61: case 63: case 65: return 'Mưa';
      case 80: case 81: case 82: return 'Mưa rào';
      case 95: case 96: case 99: return 'Dông bão';
      default: return 'K.X.Đ';
    }
  }
}

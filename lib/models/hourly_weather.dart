class HourlyWeather {
  final String time;
  final double temperature;
  final int weatherCode;
  final double precipitationProbability;
  final int humidity;
  final double? dewPoint;
  final double? soilMoisture;

  HourlyWeather({
    required this.time,
    required this.temperature,
    required this.weatherCode,
    required this.precipitationProbability,
    required this.humidity,
    this.dewPoint,
    this.soilMoisture,
  });

  factory HourlyWeather.fromJson(Map<String, dynamic> hourly, int index) {
    return HourlyWeather(
      time: hourly['time'][index],
      temperature: (hourly['temperature_2m'][index] as num).toDouble(),
      weatherCode: hourly['weather_code'][index] as int,
      precipitationProbability: (hourly['precipitation_probability']?[index] as num?)?.toDouble() ?? 0.0,
      humidity: (hourly['relative_humidity_2m']?[index] as num?)?.toInt() ?? 0,
      dewPoint: (hourly['dew_point_2m']?[index] as num?)?.toDouble(),
      soilMoisture: (hourly['soil_moisture_0_to_1cm']?[index] as num?)?.toDouble(),
    );
  }
}

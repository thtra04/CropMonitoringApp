import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/daily_weather.dart';
import '../models/hourly_weather.dart';
import 'weather_detail_screen.dart';

class DisasterListScreen extends StatelessWidget {
  final List<DailyWeather> forecast;
  final List<HourlyWeather> hourlyForecast;
  final String locationName;

  const DisasterListScreen({
    super.key,
    required this.forecast,
    required this.hourlyForecast,
    required this.locationName,
  });

  int _getSeverityLevel(DailyWeather day) {
    // Level 3: Dangerous (Red)
    if (day.maxWindSpeed >= 89 || day.precipitationSum >= 100 || day.weatherCode >= 95 || (day.riverDischarge != null && day.riverDischarge! >= 500)) {
      return 3;
    }
    // Level 2: Warning (Orange)
    if (day.maxWindSpeed >= 62 || day.precipitationSum >= 50 || (day.riverDischarge != null && day.riverDischarge! >= 200)) {
      return 2;
    }
    // Level 1: Caution (Yellow)
    if (day.maxWindSpeed >= 40 || day.precipitationSum >= 25) {
      return 1;
    }
    return 0;
  }

  Color _getSeverityColor(int level) {
    switch (level) {
      case 3: return Colors.red;
      case 2: return Colors.orange;
      case 1: return Colors.amber;
      default: return Colors.green;
    }
  }

  String _getSeverityText(int level) {
    switch (level) {
      case 3: return 'NGUY HIỂM';
      case 2: return 'CẢNH BÁO';
      case 1: return 'CHÚ Ý';
      default: return 'BÌNH THƯỜNG';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Filter and sort dangerous days
    final dangerousDays = forecast.where((day) => _getSeverityLevel(day) > 0).toList();
    dangerousDays.sort((a, b) => _getSeverityLevel(b).compareTo(_getSeverityLevel(a)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cảnh báo Thiên tai'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: dangerousDays.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
                  SizedBox(height: 16),
                  Text(
                    'Không có cảnh báo thiên tai trong 14 ngày tới',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: dangerousDays.length,
              itemBuilder: (context, index) {
                final day = dangerousDays[index];
                final level = _getSeverityLevel(day);
                final date = DateTime.parse(day.date);
                
                return Card(
                  elevation: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: _getSeverityColor(level), width: 2),
                  ),
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WeatherDetailScreen(
                            weather: day,
                            hourlyForecast: hourlyForecast.where((h) => h.time.startsWith(day.date)).toList(),
                            locationName: locationName,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                DateFormat('EEEE, dd/MM/yyyy', 'vi').format(date),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _getSeverityColor(level),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _getSeverityText(level),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(),
                          const SizedBox(height: 8),
                          if (day.maxWindSpeed >= 40)
                            _buildWarningRow(Icons.air, 'Gió mạnh: ${day.maxWindSpeed} km/h'),
                          if (day.precipitationSum >= 25)
                            _buildWarningRow(Icons.water_drop, 'Mưa lớn: ${day.precipitationSum} mm'),
                          if (day.weatherCode >= 95)
                            _buildWarningRow(Icons.flash_on, 'Dông bão, sấm sét'),
                          
                          const SizedBox(height: 8),
                          Text(
                            'Nhấn để xem chi tiết và khuyến cáo >',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildWarningRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, color: Colors.red[700], size: 20),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: Colors.red[900],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

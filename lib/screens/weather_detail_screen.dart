import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/daily_weather.dart';
import '../models/hourly_weather.dart';
import '../models/crop.dart';
import '../services/recommendation_service.dart';
import '../services/crop_service.dart';

class WeatherDetailScreen extends StatefulWidget {
  final DailyWeather weather;
  final List<HourlyWeather> hourlyForecast;
  final String locationName;

  const WeatherDetailScreen({
    super.key,
    required this.weather,
    required this.hourlyForecast,
    required this.locationName,
  });

  @override
  State<WeatherDetailScreen> createState() => _WeatherDetailScreenState();
}

class _WeatherDetailScreenState extends State<WeatherDetailScreen> {
  Crop? _selectedCrop;

  @override
  void initState() {
    super.initState();
    // Auto-select the first crop or primary crop type if available
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cropService = Provider.of<CropService>(context, listen: false);
      if (cropService.crops.isNotEmpty) {
        setState(() {
          _selectedCrop = cropService.crops.first;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(widget.weather.date);
    final formattedDate = DateFormat('EEEE, dd/MM/yyyy', 'vi').format(date);
    final cropService = Provider.of<CropService>(context);
    final crops = cropService.crops;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết thời tiết'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Section
            Center(
              child: Column(
                children: [
                  Text(
                    widget.locationName,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formattedDate,
                    style: const TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  Icon(
                    _getWeatherIcon(widget.weather.weatherCode),
                    size: 80,
                    color: Colors.orange,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.weather.weatherDescription,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${widget.weather.maxTemp.round()}°C / ${widget.weather.minTemp.round()}°C',
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Details Grid
            const Text(
              'Thông số chi tiết',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 2.5,
              children: [
                _buildDetailItem(Icons.air, 'Gió tối đa', '${widget.weather.maxWindSpeed} km/h'),
                _buildDetailItem(Icons.water_drop, 'Lượng mưa', '${widget.weather.precipitationSum} mm'),
                _buildDetailItem(Icons.cloud, 'Khả năng mưa', '${widget.weather.precipitationProbability}%'),
                _buildDetailItem(Icons.wb_sunny, 'Chỉ số UV', '${widget.weather.uvIndex}'),
                if (widget.weather.riverDischarge != null)
                  _buildDetailItem(Icons.waves, 'Lưu lượng sông', '${widget.weather.riverDischarge} m³/s'),
                if (widget.weather.evapotranspiration != null)
                  _buildDetailItem(Icons.water_damage, 'Bốc hơi (ET0)', '${widget.weather.evapotranspiration} mm'),
              ],
            ),
            const SizedBox(height: 30),

            // Disaster Warnings
            if (_getDisasterWarnings().isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CẢNH BÁO THIÊN TAI',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red),
                  ),
                  const SizedBox(height: 10),
                  ..._getDisasterWarnings().map((warning) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.warning, color: Colors.red, size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            warning,
                            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                  )),
                  const SizedBox(height: 30),
                ],
              ),

            // Expert Advice Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.psychology, color: Colors.green, size: 30),
                      SizedBox(width: 10),
                      Text(
                        'Khuyến cáo canh tác',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (crops.isNotEmpty)
                    DropdownButton<Crop>(
                      isExpanded: true,
                      value: _selectedCrop,
                      hint: const Text('Chọn cây trồng để xem khuyến cáo riêng'),
                      items: [
                        const DropdownMenuItem<Crop>(
                          value: null,
                          child: Text('Khuyến cáo chung'),
                        ),
                        ...crops.map((crop) => DropdownMenuItem(
                          value: crop,
                          child: Text(crop.name),
                        )),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedCrop = value;
                        });
                      },
                    ),
                  const Divider(color: Colors.green),
                  const SizedBox(height: 10),
                  ..._generateAdvice().map((advice) => Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle, color: Colors.green, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            advice,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.blue),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(color: Colors.grey)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
      ],
    );
  }

  List<String> _getDisasterWarnings() {
    List<String> warnings = [];
    
    // Cảnh báo Gió / Bão / Áp thấp
    if (widget.weather.maxWindSpeed >= 89) {
      warnings.add('CẢNH BÁO ĐỎ: Bão lớn/Siêu bão! Gió rất mạnh (${widget.weather.maxWindSpeed} km/h).');
    } else if (widget.weather.maxWindSpeed >= 62) {
      warnings.add('CẢNH BÁO CAM: Bão nhiệt đới. Gió mạnh (${widget.weather.maxWindSpeed} km/h).');
    } else if (widget.weather.maxWindSpeed >= 40) {
      warnings.add('CẢNH BÁO VÀNG: Áp thấp nhiệt đới/Gió giật (${widget.weather.maxWindSpeed} km/h).');
    }

    // Cảnh báo Mưa / Lũ
    if (widget.weather.precipitationSum >= 100.0) {
      warnings.add('CẢNH BÁO ĐỎ: Nguy cơ lũ lụt/Sạt lở đất cao! Mưa rất to (${widget.weather.precipitationSum} mm).');
    } else if (widget.weather.precipitationSum >= 50.0) {
      warnings.add('CẢNH BÁO CAM: Mưa lớn diện rộng. Đề phòng ngập úng.');
    }

    // Cảnh báo Lũ (River Discharge)
    if (widget.weather.riverDischarge != null) {
      if (widget.weather.riverDischarge! >= 500.0) {
         warnings.add('CẢNH BÁO ĐỎ: Lũ lụt nghiêm trọng! Lưu lượng nước sông rất cao (${widget.weather.riverDischarge} m³/s).');
      } else if (widget.weather.riverDischarge! >= 200.0) {
         warnings.add('CẢNH BÁO CAM: Nguy cơ lũ lụt. Lưu lượng nước sông tăng cao (${widget.weather.riverDischarge} m³/s).');
      }
    }

    // Cảnh báo Dông sét
    if (widget.weather.weatherCode >= 95) {
      warnings.add('CẢNH BÁO: Có dông, sấm sét và khả năng mưa đá.');
    }

    return warnings;
  }

  List<String> _generateAdvice() {
    final cropService = Provider.of<CropService>(context, listen: false);
    return RecommendationService.generateAdvice(
      daily: widget.weather,
      hourly: widget.hourlyForecast,
      crop: _selectedCrop,
      cropType: cropService.primaryCropType,
    );
  }

  IconData _getWeatherIcon(int code) {
    switch (code) {
      case 0: return Icons.wb_sunny;
      case 1: case 2: case 3: return Icons.cloud;
      case 45: case 48: return Icons.blur_on;
      case 51: case 53: case 55: return Icons.grain;
      case 61: case 63: case 65: return Icons.water_drop;
      case 80: case 81: case 82: return Icons.umbrella;
      case 95: case 96: case 99: return Icons.flash_on;
      default: return Icons.help_outline;
    }
  }
}

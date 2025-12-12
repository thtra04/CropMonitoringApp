import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/weather_service.dart';
import '../services/notification_service.dart';
import '../services/location_service.dart';
import '../services/crop_service.dart';
import '../services/recommendation_service.dart';
import '../services/mongodb_service.dart';
import '../repositories/reminder_repository.dart';
import '../models/weather_info.dart';
import '../models/city_location.dart';
import '../models/hourly_weather.dart';
import '../models/reminder.dart';
import 'crop_dashboard_screen.dart';
import 'yield_prediction_screen.dart';
import 'weather_search_screen.dart';
import 'reminder_log_screen.dart';
import 'settings_screen.dart';
import 'weather_detail_screen.dart';
import 'disaster_list_screen.dart';
import 'global_diary_screen.dart';
import 'ndvi_map_screen.dart';
import 'vietnam_yield_demo_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final WeatherService _weatherService = WeatherService();
  final LocationService _locationService = LocationService();
  late Future<WeatherInfo> _weatherFuture;
  
  CityLocation? _currentLocation;

  @override
  void initState() {
    super.initState();
    _checkLocation();
  }

  void _checkLocation() async {
    final savedLocation = await _locationService.getSavedLocation();
    if (!mounted) return;
    if (savedLocation == null) {
      // Nếu chưa có vị trí, yêu cầu chọn ngay
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _promptForLocation();
      });
    } else {
      setState(() {
        _currentLocation = savedLocation;
        _loadWeather();
      });
    }
  }

  void _promptForLocation() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const WeatherSearchScreen()),
    );

    if (!mounted) return;

    if (result != null && result is CityLocation) {
      await _locationService.saveLocation(result);
      if (mounted) {
        setState(() {
          _currentLocation = result;
          _loadWeather();
        });
      }
    } else {
      // Nếu người dùng không chọn, mặc định về Cần Thơ nhưng không lưu
      setState(() {
        _currentLocation = CityLocation(
          name: 'Cần Thơ',
          country: 'Vietnam',
          latitude: 10.0452,
          longitude: 105.7469,
        );
        _loadWeather();
      });
    }
  }

  void _loadWeather() {
    if (_currentLocation == null) return;
    _weatherFuture = _weatherService.fetchWeather(
      _currentLocation!.latitude,
      _currentLocation!.longitude,
    ).timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        throw Exception('Không thể kết nối đến máy chủ thời tiết. Vui lòng kiểm tra kết nối mạng.');
      },
    ).then((weather) {
      // Tự động tạo nhắc nhở cho cảnh báo thời tiết
      _autoCreateWeatherAlerts(weather);
      return weather;
    });
  }

  Future<void> _autoCreateWeatherAlerts(WeatherInfo weather) async {
    try {
      // Chạy trong background, không block UI
      final mongoService = await MongoDBService.getInstance().timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          print('MongoDB timeout - skipping weather alerts');
          return null;
        },
      );
      
      if (mongoService == null || !mounted) return;
      final reminderRepo = ReminderRepository(mongoService);
      final cropService = Provider.of<CropService>(context, listen: false);
      
      // Lọc các ngày có cảnh báo
      for (int i = 0; i < weather.dailyForecast.length; i++) {
        final day = weather.dailyForecast[i];
        final forecastDate = DateTime.parse(day.date);
        
        // Chỉ tạo nhắc nhở cho các ngày có cảnh báo nghiêm trọng
        if (day.maxWindSpeed >= 40 || day.precipitationSum >= 25 || day.weatherCode >= 95) {
          // Kiểm tra xem đã có nhắc nhở cho ngày này chưa
          final existingReminders = await reminderRepo.getRemindersInRange(
            cropService.userId,
            DateTime(forecastDate.year, forecastDate.month, forecastDate.day),
            DateTime(forecastDate.year, forecastDate.month, forecastDate.day, 23, 59),
          );
          
          // Nếu đã có nhắc nhở cảnh báo cho ngày này thì skip
          if (existingReminders.any((r) => r.type == 'issue' && r.title.contains('Cảnh báo thời tiết'))) {
            continue;
          }
          
          String alertTitle = 'Cảnh báo thời tiết';
          String alertBody = '';
          
          if (day.maxWindSpeed >= 40) {
            alertBody += 'Gió mạnh ${day.maxWindSpeed.toStringAsFixed(0)} km/h. ';
          }
          if (day.precipitationSum >= 25) {
            alertBody += 'Mưa lớn ${day.precipitationSum.toStringAsFixed(0)} mm. ';
          }
          if (day.weatherCode >= 95) {
            alertBody += 'Thời tiết xấu (bão/giông). ';
          }
          alertBody += 'Hãy chuẩn bị biện pháp bảo vệ cây trồng!';
          
          // Tạo nhắc nhở vào 6h sáng ngày hôm đó
          final reminderTime = DateTime(
            forecastDate.year,
            forecastDate.month,
            forecastDate.day,
            6, // 6h sáng
            0,
          );
          
          // Chỉ tạo nếu thời gian trong tương lai
          if (reminderTime.isAfter(DateTime.now())) {
            final reminder = Reminder(
              userId: cropService.userId,
              title: alertTitle,
              body: '$alertBody\n⏰ Cảnh báo cho: ${DateFormat('dd/MM/yyyy').format(forecastDate)}',
              scheduledTime: reminderTime,
              type: 'issue',
            );
            
            await reminderRepo.createReminder(reminder);
            
            // Schedule notification with HIGH priority for weather alerts
            await NotificationService().scheduleNotification(
              id: reminder.notificationId,
              title: '⚠️ ${reminder.title}',
              body: reminder.body,
              scheduledDate: reminderTime,
              priority: true, // Weather alerts are always urgent
            );
            
            debugPrint('✓ Đã tạo nhắc nhở cảnh báo cho ${DateFormat('dd/MM').format(forecastDate)}');
          }
        }
      }
    } catch (e) {
      debugPrint('Lỗi tạo nhắc nhở tự động: $e');
    }
  }

  // Hàm này được gọi khi quay lại từ màn hình Cài đặt để cập nhật nếu vị trí thay đổi
  void _refreshLocation() async {
    final savedLocation = await _locationService.getSavedLocation();
    if (savedLocation != null && 
        (_currentLocation == null || savedLocation.name != _currentLocation!.name)) {
      setState(() {
        _currentLocation = savedLocation;
        _loadWeather();
      });
    }
  }

  void _showReminderDialog(BuildContext context, String dateStr) async {
    final DateTime date = DateTime.parse(dateStr);
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
      helpText: 'Chọn giờ nhắc nhở cho ngày ${DateFormat('dd/MM').format(date)}',
    );

    if (pickedTime != null) {
      final DateTime scheduledDate = DateTime(
        date.year,
        date.month,
        date.day,
        pickedTime.hour,
        pickedTime.minute,
      );

      if (scheduledDate.isBefore(DateTime.now())) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể đặt nhắc nhở cho thời gian trong quá khứ!')),
          );
        }
        return;
      }

      // Show confirmation dialog
      if (!context.mounted) return;
      
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xác nhận nhắc nhở'),
          content: Text(
            'Bạn muốn được nhắc nhở lúc ${pickedTime.format(context)} ngày ${DateFormat('dd/MM/yyyy').format(date)}?\n\nNội dung: Kiểm tra thời tiết và lên kế hoạch canh tác.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      );

      if (confirmed != true || !context.mounted) return;

      try {
        final mongoService = await MongoDBService.getInstance();
        if (!context.mounted) return;
        final reminderRepo = ReminderRepository(mongoService);
        final cropService = Provider.of<CropService>(context, listen: false);
        
        final reminder = Reminder(
          userId: cropService.userId,
          title: 'Nhắc nhở thời tiết',
          body: 'Đừng quên kiểm tra thời tiết và lên kế hoạch canh tác cho ngày hôm nay!',
          scheduledTime: scheduledDate,
          type: 'custom',
        );
        
        // Save to database
        await reminderRepo.createReminder(reminder);
        
        // Schedule notification
        await NotificationService().scheduleNotification(
          id: reminder.notificationId,
          title: reminder.title,
          body: reminder.body,
          scheduledDate: scheduledDate,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✓ Đã đặt nhắc nhở lúc ${pickedTime.format(context)} ngày ${DateFormat('dd/MM').format(date)}'),
              action: SnackBarAction(
                label: 'Xem',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReminderLogScreen()),
                  );
                },
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Lỗi: $e')),
          );
        }
      }
    }
  }

  void _showHourlyForecast(BuildContext context, List<HourlyWeather> hourlyForecast) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Dự báo từng giờ (24h tới)',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: hourlyForecast.length > 24 ? 24 : hourlyForecast.length,
                  itemBuilder: (context, index) {
                    final hour = hourlyForecast[index];
                    final time = DateTime.parse(hour.time);
                    return ListTile(
                      leading: Text(
                        DateFormat('HH:mm').format(time),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      title: Row(
                        children: [
                          Icon(_getWeatherIcon(hour.weatherCode), color: Colors.blueGrey),
                          const SizedBox(width: 10),
                          Text('${hour.temperature}°C'),
                        ],
                      ),
                      trailing: Text('${hour.precipitationProbability}% mưa'),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentLocation == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nông Nghiệp Thông Minh'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ReminderLogScreen()),
            ),
            tooltip: 'Nhật ký nhắc nhở',
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(
                color: Colors.green,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.agriculture, size: 48, color: Colors.white),
                  SizedBox(height: 10),
                  Text(
                    'Menu',
                    style: TextStyle(color: Colors.white, fontSize: 24),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Cài đặt'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
                _refreshLocation();
              },
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: _buildDashboardContent(),
      ),
    );
  }

  Widget _buildDashboardContent() {
    return FutureBuilder<WeatherInfo>(
      future: _weatherFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Đang tải dữ liệu thời tiết...'),
              ],
            ),
          );
        } else if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  'Không thể kết nối',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Vui lòng kiểm tra kết nối mạng và thử lại',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _loadWeather();
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          );
        } else if (snapshot.hasData) {
          final weather = snapshot.data!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWeatherInfoCard(weather),
              const SizedBox(height: 20),
              const Text(
                'Chức năng chính',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildFeatureCard(
                    context,
                    icon: Icons.grass,
                    title: 'Quản lý Vụ Mùa',
                    color: Colors.green,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CropDashboardScreen(
                        dailyWeather: weather.dailyForecast[0],
                        hourlyWeather: weather.hourlyForecast,
                      )),
                    ),
                  ),
                  _buildFeatureCard(
                    context,
                    icon: Icons.analytics,
                    title: 'Dự báo Năng suất',
                    color: Colors.orange,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const YieldPredictionScreen()),
                    ),
                  ),
                  _buildFeatureCard(
                    context,
                    icon: Icons.map,
                    title: 'Bản đồ NDVI',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NDVIMapScreen(),
                        ),
                      );
                    },
                  ),
                  _buildFeatureCard(
                    context,
                    icon: Icons.book,
                    title: 'Nhật ký Canh tác',
                    color: Colors.purple,
                    onTap: () {
                       Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const GlobalDiaryScreen()),
                      );
                    },
                  ),
                  _buildFeatureCard(
                    context,
                    icon: Icons.flag,
                    title: '🇻🇳 Model VN',
                    color: Colors.red,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const VietnamYieldDemoScreen()),
                      );
                    },
                  ),

                ],
              ),
            ],
          );
        } else {
          return const Text('Không có dữ liệu');
        }
      },
    );
  }

  Widget _buildWeatherInfoCard(WeatherInfo weather) {
    final adviceList = _getWeatherAdvice(weather);

    return Card(
      elevation: 4,
      color: Colors.lightBlue[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.redAccent),
                          const SizedBox(width: 4),
                          Text(
                            '${_currentLocation!.name}, ${_currentLocation!.country}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(),
                  // Cảnh báo thời tiết
                  if (weather.warnings.isNotEmpty)
                    ...weather.warnings.map((warning) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              warning,
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    )),
                  
                  // Nút cảnh báo thiên tai trong tháng (14 ngày tới)
                  if (weather.dailyForecast.any((day) => day.maxWindSpeed >= 40 || day.precipitationSum >= 25 || day.weatherCode >= 95))
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DisasterListScreen(
                                forecast: weather.dailyForecast,
                                hourlyForecast: weather.hourlyForecast,
                                locationName: _currentLocation?.name ?? '',
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.campaign, size: 28),
                        label: const Text(
                          'CẢNH BÁO THIÊN TAI SẮP TỚI\n(Bấm để xem chi tiết)',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),

                  InkWell(
                    onTap: () => _showHourlyForecast(context, weather.hourlyForecast),
                    child: Row(
                      children: [
                        Icon(
                          weather.isDay == 1 ? Icons.wb_sunny : Icons.nightlight_round,
                          size: 48,
                          color: weather.isDay == 1 ? Colors.orangeAccent : Colors.indigo,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${weather.temperature}°C',
                                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                weather.weatherDescription,
                                style: const TextStyle(fontSize: 16),
                              ),
                              const Text(
                                '(Chạm để xem từng giờ)',
                                style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildWeatherDetail(Icons.water_drop, '${weather.humidity}%', 'Độ ẩm'),
                      _buildWeatherDetail(Icons.air, '${weather.windSpeed} km/h', 'Gió'),
                      if (weather.soilMoisture != null)
                        _buildWeatherDetail(Icons.grass, '${weather.soilMoisture} m³/m³', 'Độ ẩm đất')
                      else
                        _buildWeatherDetail(Icons.thermostat, '${weather.apparentTemperature}°C', 'Cảm giác'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Farming Advice Section
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.tips_and_updates, color: Colors.orange),
                            SizedBox(width: 8),
                            Text('Khuyến cáo canh tác hôm nay', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                        const Divider(),
                        ...adviceList.map((advice) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                              Expanded(child: Text(advice)),
                            ],
                          ),
                        )),
                        const SizedBox(height: 8),
                        const Text(
                          '* Lưu ý: Các khuyến cáo chỉ mang tính chất tham khảo dựa trên dữ liệu thời tiết.',
                          style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  const Text('Dự báo 14 ngày tới:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 100,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: weather.dailyForecast.length,
                      itemBuilder: (context, index) {
                        final day = weather.dailyForecast[index];
                          return Card(
                            color: Colors.white.withValues(alpha: 0.8),
                            child: InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => WeatherDetailScreen(
                                      weather: day,
                                      hourlyForecast: weather.hourlyForecast.where((h) => h.time.startsWith(day.date)).toList(),
                                      locationName: _currentLocation?.name ?? 'Unknown',
                                    ),
                                  ),
                                );
                              },
                              onLongPress: () => _showReminderDialog(context, day.date),
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      DateFormat('dd/MM').format(DateTime.parse(day.date)),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    const SizedBox(height: 4),
                                    Icon(_getWeatherIcon(day.weatherCode), size: 24, color: Colors.blueGrey),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${day.maxTemp.round()}° / ${day.minTemp.round()}°',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                      },
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  List<String> _getWeatherAdvice(WeatherInfo weather) {
    final cropService = Provider.of<CropService>(context, listen: false);
    final crop = cropService.crops.isNotEmpty ? cropService.crops.first : null;
    final cropType = cropService.primaryCropType;

    if (weather.dailyForecast.isEmpty) return ['Không có dữ liệu dự báo để đưa ra lời khuyên.'];

    return RecommendationService.generateAdvice(
      daily: weather.dailyForecast[0],
      hourly: weather.hourlyForecast,
      crop: crop,
      cropType: cropType,
    );
  }

  IconData _getWeatherIcon(int code) {
    if (code == 0 || code == 1) return Icons.wb_sunny;
    if (code == 2 || code == 3) return Icons.cloud;
    if (code >= 51 && code <= 67) return Icons.grain;
    if (code >= 80 && code <= 82) return Icons.umbrella;
    if (code >= 95) return Icons.flash_on;
    return Icons.help_outline;
  }

  Widget _buildWeatherDetail(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, size: 20, color: Colors.grey[700]),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildFeatureCard(BuildContext context, {required IconData icon, required String title, required Color color, required VoidCallback onTap}) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

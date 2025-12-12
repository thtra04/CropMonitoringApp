import 'package:flutter/material.dart';
import '../models/city_location.dart';
import '../services/location_service.dart';
import 'weather_search_screen.dart';
import 'mongodb_test_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocationService _locationService = LocationService();
  CityLocation? _currentLocation;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  void _loadCurrentLocation() async {
    try {
      final location = await _locationService.getSavedLocation();
      setState(() {
        _currentLocation = location;
      });
    } catch (e) {
      debugPrint('Error loading location: $e');
    }
  }

  void _changeLocation() async {
    try {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const WeatherSearchScreen()),
      );

      if (result != null && result is CityLocation) {
        await _locationService.saveLocation(result);
        setState(() {
          _currentLocation = result;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã cập nhật vị trí mặc định')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt'),
      ),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Vị trí & Thời tiết',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.location_on),
            title: const Text('Vị trí hiện tại'),
            subtitle: Text(_currentLocation != null 
              ? '${_currentLocation!.name}, ${_currentLocation!.country}' 
              : 'Chưa thiết lập (Chạm để chọn)'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: _changeLocation,
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Thông tin ứng dụng',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info),
            title: Text('Phiên bản'),
            subtitle: Text('1.0.0'),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Cơ sở dữ liệu',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.storage, color: Colors.teal),
            title: const Text('Kiểm tra kết nối MongoDB'),
            subtitle: const Text('Test kết nối và dữ liệu'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MongoDBTestScreen()),
              );
            },
          ),
        ],
      ),
    );
  }
}

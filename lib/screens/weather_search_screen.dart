import 'dart:async';
import 'package:flutter/material.dart';
import '../models/city_location.dart';
import '../services/weather_service.dart';

class WeatherSearchScreen extends StatefulWidget {
  const WeatherSearchScreen({super.key});

  @override
  State<WeatherSearchScreen> createState() => _WeatherSearchScreenState();
}

class _WeatherSearchScreenState extends State<WeatherSearchScreen> {
  final _searchController = TextEditingController();
  final _weatherService = WeatherService();
  List<CityLocation> _results = [];
  bool _isLoading = false;
  Timer? _debounce;

  // Danh sách gợi ý mặc định
  final List<CityLocation> _defaultCities = [
    CityLocation(name: 'Hà Nội', country: 'Vietnam', latitude: 21.0285, longitude: 105.8542),
    CityLocation(name: 'TP. Hồ Chí Minh', country: 'Vietnam', latitude: 10.8231, longitude: 106.6297),
    CityLocation(name: 'Đà Nẵng', country: 'Vietnam', latitude: 16.0544, longitude: 108.2022),
    CityLocation(name: 'Cần Thơ', country: 'Vietnam', latitude: 10.0452, longitude: 105.7469),
    CityLocation(name: 'Hải Phòng', country: 'Vietnam', latitude: 20.8449, longitude: 106.6881),
    CityLocation(name: 'Nha Trang', country: 'Vietnam', latitude: 12.2388, longitude: 109.1967),
    CityLocation(name: 'Đà Lạt', country: 'Vietnam', latitude: 11.9404, longitude: 108.4583),
    CityLocation(name: 'Huế', country: 'Vietnam', latitude: 16.4637, longitude: 107.5909),
  ];

  @override
  void initState() {
    super.initState();
    _results = _defaultCities;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    
    if (query.isEmpty) {
      setState(() {
        _results = _defaultCities;
        _isLoading = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 500), () {
      _search(query);
    });
  }

  void _search(String query) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final results = await _weatherService.searchCities(query);
      setState(() {
        _results = results;
      });
    } catch (e) {
      // Ignore error for better UX while typing
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tìm kiếm địa điểm'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Nhập tên thành phố (VD: Hà Nội, Tokyo)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          if (_isLoading) const LinearProgressIndicator(),
          Expanded(
            child: _results.isEmpty && _searchController.text.isNotEmpty && !_isLoading
                ? const Center(child: Text('Không tìm thấy kết quả'))
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final city = _results[index];
                      return ListTile(
                        leading: const Icon(Icons.location_city),
                        title: Text(city.name),
                        subtitle: Text('${city.country} (Lat: ${city.latitude}, Long: ${city.longitude})'),
                        onTap: () {
                          Navigator.pop(context, city);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:provider/provider.dart';
import '../services/nasa_gibs_service.dart';
import '../services/mongodb_service.dart';
import '../services/crop_service.dart';
import '../repositories/field_repository.dart';
import '../models/field_polygon.dart';
import '../models/crop.dart';

class NDVIMapScreen extends StatefulWidget {
  final bool enableNDVIByDefault;
  final String screenTitle;
  final Crop? contextCrop; // Optional crop context for auto-fill
  
  const NDVIMapScreen({
    super.key,
    this.enableNDVIByDefault = true,
    this.screenTitle = 'Bản đồ Nông trại',
    this.contextCrop,
  });

  @override
  State<NDVIMapScreen> createState() => _NDVIMapScreenState();
}

class _NDVIMapScreenState extends State<NDVIMapScreen> {
  final LatLng _initialCenter = const LatLng(10.7769, 106.7009); 
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  
  late bool _showNDVI;
  bool _isDrawingMode = false;
  bool _showLegend = true;
  bool _showCoordinates = true;
  // Removed _useNasaGibs toggle - forcing NASA GIBS as it is the only working free source
  
  // Satellite data services
  // Removed SentinelHubService as it requires a paid API key
  final NasaGibsService _nasaService = NasaGibsService();
  
  // Database
  FieldRepository? _fieldRepository;
  final String _userId = 'user_default'; // Hardcoded for now
  
  // Drawing
  final List<LatLng> _currentDrawingPoints = [];
  List<FieldPolygon> _savedPolygons = [];
  
  // Map state
  LatLng? _currentCenter;
  double _currentZoom = 13.0;
  LatLng? _cursorPosition;

  @override
  void initState() {
    super.initState();
    _currentCenter = _initialCenter;
    _showNDVI = widget.enableNDVIByDefault; // Khởi tạo từ parameter
    // print('🌍 NDVI Map initialized - Using NASA GIBS');
    _initDatabase();
  }
  
  Future<void> _initDatabase() async {
    try {
      final mongoService = await MongoDBService.getInstance();
      _fieldRepository = FieldRepository(mongoService);
      await _loadFields();
    } catch (e) {
      // print('❌ Database initialization error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi kết nối CSDL: $e')),
        );
      }
    }
  }
  
  Future<void> _loadFields() async {
    if (_fieldRepository == null) return;
    try {
      final fields = await _fieldRepository!.getFieldsByUserId(_userId);
      setState(() {
        _savedPolygons = fields;
      });
      // print('✅ Loaded ${_savedPolygons.length} fields from MongoDB');
    } catch (e) {
      // print('❌ Error loading fields: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // No sign-in needed for Sentinel Hub public instance

  // Search location
  Future<void> _searchLocation() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    // Check if coordinates (format: lat,lng)
    if (query.contains(',')) {
      final parts = query.split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0].trim());
        final lng = double.tryParse(parts[1].trim());
        if (lat != null && lng != null) {
          _mapController.move(LatLng(lat, lng), 15);
          setState(() {
            _currentCenter = LatLng(lat, lng);
          });
          return;
        }
      }
    }

    // Use Nominatim for address search
    try {
      final url = Uri.parse(
          'https://nominatim.openstreetmap.org/search?q=$query&format=json&limit=1&accept-language=vi');
      final response = await http.get(url, headers: {
        'User-Agent': 'CropMonitoringApp/1.0'
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List && data.isNotEmpty) {
          final lat = double.parse(data[0]['lat']);
          final lon = double.parse(data[0]['lon']);
          _mapController.move(LatLng(lat, lon), 15);
          setState(() {
            _currentCenter = LatLng(lat, lon);
          });
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Tìm thấy: ${data[0]['display_name']}')),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không tìm thấy địa điểm')),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi tìm kiếm: $e')),
      );
    }
  }

  // Handle map tap
  void _handleTap(TapPosition tapPosition, LatLng point) {
    setState(() {
      _cursorPosition = point;
      if (_isDrawingMode) {
        _currentDrawingPoints.add(point);
      }
    });
  }

  // Toggle drawing mode
  void _toggleDrawing() {
    setState(() {
      _isDrawingMode = !_isDrawingMode;
      if (!_isDrawingMode && _currentDrawingPoints.isNotEmpty) {
        // Auto save if points exist
        _finishDrawing();
      }
    });
  }

  // Finish drawing
  void _finishDrawing() {
    if (_currentDrawingPoints.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cần ít nhất 3 điểm để tạo vùng')),
      );
      setState(() {
        _currentDrawingPoints.clear();
        _isDrawingMode = false;
      });
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        final nameController = TextEditingController(
          text: widget.contextCrop != null ? widget.contextCrop!.name : '',
        );
        final cropController = TextEditingController(
          text: widget.contextCrop?.type ?? '',
        );
        return AlertDialog(
          title: const Text('Lưu Thửa Đất'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Tên thửa đất',
                  hintText: 'VD: Thửa A1',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: cropController,
                decoration: const InputDecoration(
                  labelText: 'Loại cây trồng',
                  hintText: 'VD: Lúa, Ngô, Cà phê...',
                ),
              ),
              const SizedBox(height: 8),
              Text('Số điểm: ${_currentDrawingPoints.length}'),
              Text('Diện tích: ${_calculateArea(_currentDrawingPoints).toStringAsFixed(2)} ha'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  _currentDrawingPoints.clear();
                  _isDrawingMode = false;
                });
                Navigator.pop(context);
              },
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_fieldRepository == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Chưa kết nối được CSDL')),
                  );
                  return;
                }
                
                final newField = FieldPolygon(
                  userId: _userId,
                  name: nameController.text.isEmpty ? 'Thửa ${_savedPolygons.length + 1}' : nameController.text,
                  cropType: cropController.text,
                  coordinates: List.from(_currentDrawingPoints),
                  area: _calculateArea(_currentDrawingPoints),
                  createdAt: DateTime.now(),
                );
                
                try {
                  final fieldId = await _fieldRepository!.createField(newField);
                  await _loadFields(); // Reload from DB
                  
                  // If this field was created from a crop context, update the crop's fieldId
                  if (widget.contextCrop != null && context.mounted) {
                    final cropService = Provider.of<CropService>(context, listen: false);
                    
                    // Create updated crop with new fieldId and matching area
                    final updatedCrop = Crop(
                      id: widget.contextCrop!.id,
                      name: widget.contextCrop!.name,
                      type: widget.contextCrop!.type,
                      variety: widget.contextCrop!.variety,
                      plantingDate: widget.contextCrop!.plantingDate,
                      area: _calculateArea(_currentDrawingPoints), // Update area to match field
                      status: widget.contextCrop!.status,
                      durationDays: widget.contextCrop!.durationDays,
                      fieldId: fieldId, // Link to the new field
                      expenses: widget.contextCrop!.expenses,
                      tasks: widget.contextCrop!.tasks,
                      images: widget.contextCrop!.images,
                      issues: widget.contextCrop!.issues,
                      isHarvested: widget.contextCrop!.isHarvested,
                      isFailed: widget.contextCrop!.isFailed,
                      actualYield: widget.contextCrop!.actualYield,
                      sellingPrice: widget.contextCrop!.sellingPrice,
                      harvestDate: widget.contextCrop!.harvestDate,
                      harvestStartDate: widget.contextCrop!.harvestStartDate,
                    );
                    
                    cropService.updateCrop(updatedCrop);
                    // Wait a bit for CropService to sync to MongoDB
                    await Future.delayed(const Duration(milliseconds: 500));
                  }
                  
                  setState(() {
                    _currentDrawingPoints.clear();
                    _isDrawingMode = false;
                  });
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(widget.contextCrop != null 
                          ? 'Đã lưu thửa đất và gắn vào cây trồng'
                          : 'Đã lưu thửa đất vào MongoDB'
                        ),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Lỗi khi lưu: $e')),
                    );
                  }
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        );
      },
    );
  }

  // Edit existing field
  void _showEditFieldDialog(FieldPolygon field) {
    showDialog(
      context: context,
      builder: (context) {
        final nameController = TextEditingController(text: field.name);
        final cropController = TextEditingController(text: field.cropType ?? '');
        return AlertDialog(
          title: const Text('Sửa Thông Tin Thửa Đất'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Tên thửa đất',
                  hintText: 'VD: Thửa A1',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: cropController,
                decoration: const InputDecoration(
                  labelText: 'Loại cây trồng',
                  hintText: 'VD: Lúa, Ngô, Cà phê...',
                ),
              ),
              const SizedBox(height: 8),
              Text('Diện tích: ${field.area.toStringAsFixed(2)} ha'),
              Text('Số điểm: ${field.coordinates.length}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_fieldRepository == null || field.id == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Không thể cập nhật')),
                  );
                  return;
                }
                
                try {
                  await _fieldRepository!.updateField(
                    field.id!,
                    {
                      'name': nameController.text.isEmpty ? field.name : nameController.text,
                      'cropType': cropController.text,
                      'updatedAt': DateTime.now().toIso8601String(),
                    },
                  );
                  await _loadFields(); // Reload from DB
                  
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã cập nhật thửa đất')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Lỗi khi cập nhật: $e')),
                    );
                  }
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        );
      },
    );
  }

  // Calculate area in hectares (simplified)
  double _calculateArea(List<LatLng> points) {
    if (points.length < 3) return 0;
    
    double area = 0;
    for (int i = 0; i < points.length; i++) {
      int j = (i + 1) % points.length;
      area += points[i].longitude * points[j].latitude;
      area -= points[j].longitude * points[i].latitude;
    }
    area = (area.abs() / 2.0);
    
    // Convert to hectares (rough approximation)
    // 1 degree ≈ 111km, so 1 square degree ≈ 12,321 km² = 1,232,100 ha
    return area * 1232100;
  }

  // Undo last point
  void _undoLastPoint() {
    if (_currentDrawingPoints.isNotEmpty) {
      setState(() {
        _currentDrawingPoints.removeLast();
      });
    }
  }

  // NDVI is loaded automatically from Sentinel Hub tiles
  // No need to manually fetch or calculate

  // NDVI visualization is handled directly by Sentinel Hub WMS tiles
  // No need to generate circles or polygons - the API returns pre-rendered images

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.screenTitle),
        backgroundColor: Colors.green,
        actions: [
          // Layer selection dropdown
          PopupMenuButton<String>(
            icon: const Icon(Icons.palette),
            tooltip: 'Chọn lớp dữ liệu',
            onSelected: (String layerId) {
              setState(() {
                _nasaService.setLayer(layerId);
              });
            },
            itemBuilder: (BuildContext context) {
              return NasaGibsService.availableLayers.entries.map((entry) {
                final isSelected = _nasaService.currentLayer == entry.key;
                return PopupMenuItem<String>(
                  value: entry.key,
                  child: Row(
                    children: [
                      Icon(
                        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                        color: isSelected ? Colors.green : Colors.grey,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.value.name,
                              style: TextStyle(
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            Text(
                              entry.value.description,
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList();
            },
          ),
          // Toggle NDVI Layer
          IconButton(
            icon: Icon(_showNDVI ? Icons.layers : Icons.layers_outlined),
            onPressed: () {
              setState(() {
                _showNDVI = !_showNDVI;
              });
            },
            tooltip: _showNDVI ? 'Ẩn NDVI' : 'Hiện NDVI',
          ),
          IconButton(
            icon: Icon(_showLegend ? Icons.visibility : Icons.visibility_off),
            onPressed: () {
              setState(() {
                _showLegend = !_showLegend;
              });
            },
            tooltip: 'Chú thích',
          ),
          IconButton(
            icon: Icon(_showCoordinates ? Icons.gps_fixed : Icons.gps_off),
            onPressed: () {
              setState(() {
                _showCoordinates = !_showCoordinates;
              });
            },
            tooltip: 'Tọa độ',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: _currentZoom,
              onTap: _handleTap,
              onPositionChanged: (position, hasGesture) {
                setState(() {
                  _currentCenter = position.center;
                  _currentZoom = position.zoom;
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.crop_monitoring_app',
              ),
              // NDVI Layer - NASA GIBS (free)
              if (_showNDVI)
                // NASA GIBS - Free MODIS NDVI (250m resolution, global coverage)
                Opacity(
                  opacity: 0.6, // Reduce opacity to show roads/labels underneath
                  child: TileLayer(
                    urlTemplate: _nasaService.getTileUrl(),
                    userAgentPackageName: 'com.example.crop_monitoring_app',
                    tileProvider: NetworkTileProvider(),
                    maxNativeZoom: 9, // MODIS 250m resolution only supports up to zoom level 9
                  ),
                ),
              // Saved polygons
              if (_savedPolygons.isNotEmpty)
                PolygonLayer(
                  polygons: _savedPolygons.map((field) => Polygon(
                    points: field.coordinates,
                    color: Colors.blue.withValues(alpha: 0.3),
                    borderColor: Colors.blue,
                    borderStrokeWidth: 2,
                    label: field.name,
                  )).toList(),
                ),
              // Current drawing
              if (_currentDrawingPoints.isNotEmpty)
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: _currentDrawingPoints,
                      color: Colors.yellow.withValues(alpha: 0.3),
                      borderColor: Colors.yellow,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
              // Drawing points markers
              if (_currentDrawingPoints.isNotEmpty)
                MarkerLayer(
                  markers: _currentDrawingPoints.asMap().entries.map((entry) {
                    return Marker(
                      point: entry.value,
                      width: 30,
                      height: 30,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.yellow,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black, width: 2),
                        ),
                        child: Center(
                          child: Text(
                            '${entry.key + 1}',
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
          
          // Search Bar
          Positioned(
            top: 10,
            left: 10,
            right: 10,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    const Icon(Icons.search),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: const InputDecoration(
                          hintText: 'Tìm địa điểm hoặc tọa độ (lat,lng)',
                          border: InputBorder.none,
                        ),
                        onSubmitted: (_) => _searchLocation(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send),
                      onPressed: _searchLocation,
                    ),
                  ],
                ),
              ),
            ),
          ),
          
          // Coordinates Display
          if (_showCoordinates && _cursorPosition != null)
            Positioned(
              top: 70,
              right: 10,
              child: Card(
                color: Colors.black87,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Tọa độ:',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Lat: ${_cursorPosition!.latitude.toStringAsFixed(6)}',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      Text(
                        'Lng: ${_cursorPosition!.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      if (_currentCenter != null)
                        Text(
                          'Zoom: ${_currentZoom.toStringAsFixed(1)}',
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          
          // Modern Legend with Gradient Bar
          if (_showLegend && _showNDVI)
            Positioned(
              bottom: 100,
              right: 10,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16.0),
                child: SizedBox(
                  width: 220,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.public, 
                          size: 18, 
                          color: Color(0xFF2E7D32)
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _nasaService.currentLayerInfo.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Color(0xFF1B5E20),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_outlined, size: 12, color: Colors.green),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'NASA GIBS (${_nasaService.currentLayerInfo.resolution})',
                            style: const TextStyle(fontSize: 10, color: Colors.green),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Only show gradient for NDVI/EVI layers
                    if (_nasaService.currentLayer.contains('NDVI') || _nasaService.currentLayer.contains('EVI')) ...[
                      // Gradient Bar - NASA MODIS NDVI Color Scheme
                      Container(
                        width: 180,
                        height: 20,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFA67C52), // Tan/Brown (bare soil)
                              Color(0xFFD4C19C), // Light tan
                              Color(0xFFFFFFBF), // Pale yellow
                              Color(0xFFFFFF00), // Yellow
                              Color(0xFFCEE86A), // Yellow-green
                              Color(0xFF8FBF4B), // Light green
                              Color(0xFF4D9221), // Green
                              Color(0xFF276419), // Dark green
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Labels - MODIS NDVI range
                      const SizedBox(
                        width: 180,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('-0.1', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                            Text('0.2', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                            Text('0.5', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                            Text('0.9+', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      _modernLegendItem('Rừng rậm', '0.8-1.0', const Color(0xFF276419)),
                      _modernLegendItem('Cây trồng tốt', '0.6-0.8', const Color(0xFF4D9221)),
                      _modernLegendItem('Thảm thực vật', '0.4-0.6', const Color(0xFF8FBF4B)),
                      _modernLegendItem('Cỏ/Cây thưa', '0.2-0.4', const Color(0xFFCEE86A)),
                      _modernLegendItem('Đất hở/Cây non', '0.0-0.2', const Color(0xFFFFFFBF)),
                      _modernLegendItem('Đất trống/Nước', '<0.0', const Color(0xFFA67C52)),
                    ] else ...[
                      // For True Color and other non-vegetation index layers
                      const SizedBox(height: 4),
                      Text(
                        _nasaService.currentLayerInfo.description,
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Lớp ảnh màu tự nhiên từ vệ tinh',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],

                  ],
                ),
              ),
            ),
          ),
          
          // Drawing Tools
          if (_isDrawingMode)
            Positioned(
              bottom: 20,
              left: 10,
              child: Card(
                color: Colors.orange,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.info, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        'Chạm vào bản đồ để vẽ (${_currentDrawingPoints.length} điểm)',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      
      // Bottom Action Buttons
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(8),
        color: Colors.white,
        child: SafeArea(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (!_isDrawingMode) ...[
                ElevatedButton.icon(
                  onPressed: _toggleDrawing,
                  icon: const Icon(Icons.draw),
                  label: const Text('Vẽ Thửa Đất'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                ),
                if (_savedPolygons.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: () => _showSavedPolygons(),
                    icon: const Icon(Icons.list),
                    label: Text('Danh sách (${_savedPolygons.length})'),
                  ),
              ] else ...[
                ElevatedButton.icon(
                  onPressed: _undoLastPoint,
                  icon: const Icon(Icons.undo),
                  label: const Text('Hoàn tác'),
                ),
                ElevatedButton.icon(
                  onPressed: _finishDrawing,
                  icon: const Icon(Icons.check),
                  label: const Text('Hoàn thành'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _currentDrawingPoints.clear();
                      _isDrawingMode = false;
                    });
                  },
                  icon: const Icon(Icons.close),
                  label: const Text('Hủy'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _modernLegendItem(String label, String range, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            range,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  void _showSavedPolygons() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return ListView.builder(
          itemCount: _savedPolygons.length,
          itemBuilder: (context, index) {
            final field = _savedPolygons[index];
            return ListTile(
              leading: const Icon(Icons.terrain, color: Colors.green),
              title: Text(field.name),
              subtitle: Text(
                '${field.cropType == null || field.cropType!.isEmpty ? "Chưa có loại cây" : field.cropType} • '
                '${field.area.toStringAsFixed(2)} ha • '
                '${field.coordinates.length} điểm',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    tooltip: 'Sửa',
                    onPressed: () {
                      Navigator.pop(context);
                      _showEditFieldDialog(field);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    tooltip: 'Xóa',
                    onPressed: () async {
                      if (_fieldRepository != null && field.id != null) {
                        await _fieldRepository!.deleteField(field.id!);
                        await _loadFields();
                      }
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                ],
              ),
              onTap: () {
                // Zoom to polygon
                if (field.coordinates.isNotEmpty) {
                  _mapController.move(field.coordinates.first, 15);
                }
                Navigator.pop(context);
              },
            );
          },
        );
      },
    );
  }
}


/// NASA GIBS (Global Imagery Browse Services) - Free NDVI Data
/// Provides MODIS NDVI at 250m resolution, updated daily
/// No authentication required!
class NasaGibsService {
  // Available NASA GIBS layers
  static const Map<String, LayerInfo> availableLayers = {
    'MODIS_NDVI': LayerInfo(
      id: 'MODIS_Terra_NDVI_8Day',
      name: 'MODIS NDVI (8-Day)',
      description: 'Chỉ số thực vật NDVI - 250m',
      resolution: '250m',
      level: 'GoogleMapsCompatible_Level9',
    ),
    'MODIS_EVI': LayerInfo(
      id: 'MODIS_Terra_EVI_8Day',
      name: 'MODIS EVI (8-Day)',
      description: 'Chỉ số thực vật nâng cao - 250m',
      resolution: '250m',
      level: 'GoogleMapsCompatible_Level9',
    ),
    'MODIS_TRUE_COLOR': LayerInfo(
      id: 'MODIS_Terra_CorrectedReflectance_TrueColor',
      name: 'MODIS True Color',
      description: 'Ảnh màu thực - 250m',
      resolution: '250m',
      level: 'GoogleMapsCompatible_Level9',
    ),
    'VIIRS_NDVI': LayerInfo(
      id: 'VIIRS_NOAA20_CorrectedReflectance_TrueColor',
      name: 'VIIRS True Color',
      description: 'Ảnh VIIRS độ phân giải cao - 375m',
      resolution: '375m',
      level: 'GoogleMapsCompatible_Level9',
    ),
    'LANDSAT_NDVI': LayerInfo(
      id: 'HLS_NDVI',
      name: 'Landsat NDVI',
      description: 'NDVI độ phân giải siêu cao - 30m',
      resolution: '30m',
      level: 'GoogleMapsCompatible_Level12',
    ),
  };

  String _currentLayer = 'MODIS_NDVI';
  
  String get currentLayer => _currentLayer;
  
  void setLayer(String layerId) {
    if (availableLayers.containsKey(layerId)) {
      _currentLayer = layerId;
    }
  }
  
  LayerInfo get currentLayerInfo => availableLayers[_currentLayer]!;
  
  /// Get NDVI tile URL for flutter_map TileLayer
  /// Uses NASA GIBS WMTS endpoint (completely free, no limits)
  String getTileUrl() {
    final layerInfo = availableLayers[_currentLayer]!;
    
    // Calculate the most recent 8-day period start date
    // MODIS 8-day products are indexed by the start day of the 8-day period (Day of Year: 1, 9, 17...)
    final now = DateTime.now();
    // Go back 20 days to be safe (ensure data is processed and available)
    final targetDate = now.subtract(const Duration(days: 20));
    
    // Calculate Day of Year (1-366)
    final startOfYear = DateTime(targetDate.year, 1, 1);
    final dayOfYear = targetDate.difference(startOfYear).inDays + 1;
    
    // Find the start of the 8-day period
    // (DOY - 1) ~/ 8 * 8 + 1 gives the start DOY
    final startDayOfYear = ((dayOfYear - 1) ~/ 8) * 8 + 1;
    
    // Convert back to DateTime
    final periodStartDate = startOfYear.add(Duration(days: startDayOfYear - 1));
    
    final dateStr = '${periodStartDate.year}-${periodStartDate.month.toString().padLeft(2, '0')}-${periodStartDate.day.toString().padLeft(2, '0')}';
    
    // Use specified level from layer info
    return 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/${layerInfo.id}/default/$dateStr/${layerInfo.level}/{z}/{y}/{x}.png';
  }
  
  /// Get tile URL for a specific date
  String getTileUrlForDate(DateTime date) {
    final layerInfo = availableLayers[_currentLayer]!;
    final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/${layerInfo.id}/default/$dateStr/${layerInfo.level}/{z}/{y}/{x}.png';
  }
  
  /// Alternative: Higher resolution Landsat NDVI (30m)
  /// Note: May have gaps in coverage compared to MODIS
  String getLandsatNDVIUrl() {
    // Use a date 10 days ago to ensure data availability
    final today = DateTime.now().subtract(const Duration(days: 10));
    final dateStr = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    
    return 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/HLS_NDVI/default/$dateStr/GoogleMapsCompatible_Level12/{z}/{y}/{x}.png';
  }
}

class LayerInfo {
  final String id;
  final String name;
  final String description;
  final String resolution;
  final String level;

  const LayerInfo({
    required this.id,
    required this.name,
    required this.description,
    required this.resolution,
    required this.level,
  });
}

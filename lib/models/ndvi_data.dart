import 'package:mongo_dart/mongo_dart.dart';

class NDVIData {
  final String? id;
  final String fieldId;
  final double ndviValue; // -1.0 to 1.0
  final DateTime date;
  final double latitude;
  final double longitude;
  final String? satelliteSource; // 'Sentinel-2', 'Landsat-8', etc.
  final Map<String, dynamic>? metadata;
  
  NDVIData({
    this.id,
    required this.fieldId,
    required this.ndviValue,
    required this.date,
    required this.latitude,
    required this.longitude,
    this.satelliteSource,
    this.metadata,
  });
  
  // Phân loại sức khỏe cây trồng dựa trên NDVI
  String get healthStatus {
    if (ndviValue < 0.2) return 'Rất yếu';
    if (ndviValue < 0.4) return 'Yếu';
    if (ndviValue < 0.6) return 'Trung bình';
    if (ndviValue < 0.8) return 'Tốt';
    return 'Rất tốt';
  }
  
  String get category {
    if (ndviValue < 0.0) return 'Nước/Đất trống';
    if (ndviValue < 0.2) return 'Đất trống/Thực vật rất thưa';
    if (ndviValue < 0.4) return 'Thực vật thưa';
    if (ndviValue < 0.6) return 'Thực vật vừa phải';
    if (ndviValue < 0.8) return 'Thực vật khỏe mạnh';
    return 'Thực vật rất khỏe mạnh';
  }
  
  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': ObjectId.fromHexString(id!),
      'fieldId': fieldId,
      'ndviValue': ndviValue,
      'date': date.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'satelliteSource': satelliteSource,
      'metadata': metadata,
    };
  }
  
  factory NDVIData.fromJson(Map<String, dynamic> json) {
    return NDVIData(
      id: (json['_id'] as ObjectId).oid,
      fieldId: json['fieldId'],
      ndviValue: (json['ndviValue'] as num).toDouble(),
      date: DateTime.parse(json['date']),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      satelliteSource: json['satelliteSource'],
      metadata: json['metadata'],
    );
  }
}

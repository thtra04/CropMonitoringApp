import 'package:latlong2/latlong.dart';
import 'package:mongo_dart/mongo_dart.dart';

class FieldPolygon {
  final String? id;
  final String userId;
  final String name;
  final List<LatLng> coordinates;
  final double area; // Diện tích (hectares)
  final String? cropType;
  final DateTime createdAt;
  final DateTime? updatedAt;
  
  FieldPolygon({
    this.id,
    required this.userId,
    required this.name,
    required this.coordinates,
    required this.area,
    this.cropType,
    DateTime? createdAt,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();
  
  // Convert to JSON for MongoDB
  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': ObjectId.fromHexString(id!),
      'userId': userId,
      'name': name,
      'coordinates': coordinates.map((point) => {
        'lat': point.latitude,
        'lng': point.longitude,
      }).toList(),
      'area': area,
      'cropType': cropType,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }
  
  // Create from MongoDB document
  factory FieldPolygon.fromJson(Map<String, dynamic> json) {
    return FieldPolygon(
      id: (json['_id'] as ObjectId).oid,
      userId: json['userId'],
      name: json['name'],
      coordinates: (json['coordinates'] as List).map((point) {
        return LatLng(
          (point['lat'] as num).toDouble(),
          (point['lng'] as num).toDouble(),
        );
      }).toList(),
      area: (json['area'] as num).toDouble(),
      cropType: json['cropType'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: json['updatedAt'] != null 
        ? DateTime.parse(json['updatedAt']) 
        : null,
    );
  }
  
  FieldPolygon copyWith({
    String? id,
    String? userId,
    String? name,
    List<LatLng>? coordinates,
    double? area,
    String? cropType,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FieldPolygon(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      coordinates: coordinates ?? this.coordinates,
      area: area ?? this.area,
      cropType: cropType ?? this.cropType,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/city_location.dart';
import 'mongodb_service.dart';
import 'package:mongo_dart/mongo_dart.dart';

class LocationService {
  static const String _locationKey = 'saved_location';
  // Hardcoded user ID for now, similar to CropService
  final String _userId = 'default_user'; 

  Future<void> saveLocation(CityLocation location) async {
    // Save to local storage (backup/offline)
    final prefs = await SharedPreferences.getInstance();
    final String jsonString = json.encode(location.toJson());
    await prefs.setString(_locationKey, jsonString);
    
    // Save to MongoDB
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.userCollection);
      
      await collection.update(
        where.eq('userId', _userId),
        modify.set('location', location.toJson()).set('updatedAt', DateTime.now().toIso8601String()),
        upsert: true,
      );
      // print('✅ Location saved to MongoDB');
    } catch (e) {
      // print('❌ Error saving location to MongoDB: $e');
    }
  }

  Future<CityLocation?> getSavedLocation() async {
    // Try MongoDB first
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.userCollection);
      final userDoc = await collection.findOne(where.eq('userId', _userId));
      
      if (userDoc != null && userDoc['location'] != null) {
        return CityLocation.fromJson(userDoc['location']);
      }
    } catch (e) {
      // print('⚠️ MongoDB location fetch failed, falling back to local: $e');
    }

    // Fallback to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString(_locationKey);
    
    if (jsonString != null) {
      return CityLocation.fromJson(json.decode(jsonString));
    }
    return null;
  }

  Future<void> clearLocation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_locationKey);
  }
}

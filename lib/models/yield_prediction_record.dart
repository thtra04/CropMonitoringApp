import 'package:mongo_dart/mongo_dart.dart' as mongo;

class YieldPredictionRecord {
  mongo.ObjectId? id;
  String cropId;
  String userId;
  DateTime predictionDate;
  double predictedYield; // tons/ha
  double minYield;
  double maxYield;
  double confidence; // 0.0 to 1.0
  String advice;
  Map<String, dynamic> factors; // e.g., {"weather_score": 0.8, "pest_impact": "low"}
  Map<String, dynamic> inputSnapshot; // Snapshot of data used for prediction

  YieldPredictionRecord({
    this.id,
    required this.cropId,
    required this.userId,
    required this.predictionDate,
    required this.predictedYield,
    required this.minYield,
    required this.maxYield,
    required this.confidence,
    required this.advice,
    required this.factors,
    required this.inputSnapshot,
  });

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'cropId': cropId,
      'userId': userId,
      'predictionDate': predictionDate.toIso8601String(),
      'predictedYield': predictedYield,
      'minYield': minYield,
      'maxYield': maxYield,
      'confidence': confidence,
      'advice': advice,
      'factors': factors,
      'inputSnapshot': inputSnapshot,
    };
  }

  factory YieldPredictionRecord.fromJson(Map<String, dynamic> json) {
    return YieldPredictionRecord(
      id: json['_id'] as mongo.ObjectId?,
      cropId: json['cropId'] as String,
      userId: json['userId'] as String,
      predictionDate: DateTime.parse(json['predictionDate'] as String),
      predictedYield: (json['predictedYield'] as num).toDouble(),
      minYield: (json['minYield'] as num).toDouble(),
      maxYield: (json['maxYield'] as num).toDouble(),
      confidence: (json['confidence'] as num).toDouble(),
      advice: json['advice'] as String,
      factors: json['factors'] as Map<String, dynamic>,
      inputSnapshot: json['inputSnapshot'] as Map<String, dynamic>,
    );
  }
}

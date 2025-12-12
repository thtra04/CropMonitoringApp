class YieldPrediction {
  final double predictedYield; // in tons
  final double minYield;
  final double maxYield;
  final String unit; // "tấn" or "kg"
  final List<String> factors; // Explanations
  final double confidence; // 0.0 to 1.0
  final String advice; // Detailed advice from AI

  YieldPrediction({
    required this.predictedYield,
    required this.minYield,
    required this.maxYield,
    this.unit = 'tấn',
    required this.factors,
    required this.confidence,
    this.advice = '',
  });
}

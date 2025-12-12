# Hướng dẫn Sử dụng AI Database trong MongoDB

## 📊 Tổng quan Database Structure

Database `crop_monitoring` đã được mở rộng với các collections sau cho AI/ML:

### 1. **ai_training_data** - Dữ liệu Training cho AI
Lưu trữ các case study thực tế từ vụ mùa đã hoàn thành để AI học hỏi.

**Schema:**
```json
{
  "_id": ObjectId,
  "userId": String,
  "cropId": String,
  "cropType": String,  // "Lúa", "Ngô", "Cà chua", etc.
  "recordDate": DateTime,
  "inputFeatures": {
    "area": Number,
    "plantingDate": String,
    "harvestDate": String,
    "growingDays": Number,
    "totalExpenses": Number,
    "fertilizerAmount": Number,
    "totalIssues": Number,
    "unresolvedIssues": Number,
    "completedTasks": Number,
    "totalTasks": Number
  },
  "actualYield": Number,  // Năng suất thực tế (tấn)
  "actualYieldPerHa": Number,
  "predictedYield": Number,  // Dự đoán trước đó (nếu có)
  "predictionError": Number,  // Sai số
  "notes": String,
  "isVerified": Boolean,
  "dataQuality": String,  // "high", "medium", "low"
  "environmentalFactors": {
    "weatherData": Object
  },
  "managementPractices": {
    "fertilizerSchedule": Array,
    "pestManagement": Array
  },
  "challengesFaced": Array<String>
}
```

**Indexes:**
- `{userId: 1, cropType: 1, recordDate: -1}` - Tìm data theo user và loại cây
- `{isVerified: 1, dataQuality: 1}` - Lọc data chất lượng cao

**Use Cases:**
- Lưu kết quả vụ mùa đã hoàn thành
- Training AI model để dự đoán chính xác hơn
- Phân tích xu hướng năng suất theo loại cây

---

### 2. **ai_prediction_feedback** - Feedback về Độ Chính Xác
Lưu đánh giá của người dùng về độ chính xác của dự đoán AI.

**Schema:**
```json
{
  "_id": ObjectId,
  "userId": String,
  "predictionId": ObjectId,  // Link đến yield_predictions
  "cropId": String,
  "feedbackDate": DateTime,
  "accuracyRating": Number,  // 1-5 sao
  "feedbackText": String,
  "predictedYield": Number,
  "actualYield": Number,  // Kết quả thực tế
  "yieldDifference": Number,
  "accuracyPercentage": Number,
  "incorrectFactors": Array<String>,  // Các yếu tố dự đoán sai
  "missedFactors": Array<String>,  // Các yếu tố bị bỏ sót
  "additionalData": Object
}
```

**Indexes:**
- `{userId: 1, feedbackDate: -1}` - Lịch sử feedback
- `{predictionId: 1}` - Tìm feedback cho prediction cụ thể

**Use Cases:**
- Người dùng đánh giá sau khi thu hoạch
- Tracking độ chính xác của AI
- Cải thiện model dựa trên feedback

---

### 3. **ai_model_metrics** - Metrics và Performance
Tracking hiệu suất và độ chính xác của AI model theo thời gian.

**Schema:**
```json
{
  "_id": ObjectId,
  "calculatedDate": DateTime,
  "modelVersion": String,  // "v1.0", "v1.1", etc.
  "totalPredictions": Number,
  "predictionsWithFeedback": Number,
  "averageAccuracyRating": Number,
  "meanAbsoluteError": Number,  // MAE
  "meanAbsolutePercentageError": Number,  // MAPE
  "rootMeanSquaredError": Number,  // RMSE
  "r2Score": Number,  // R² coefficient
  "cropTypeMetrics": {
    "Lúa": {
      "cropType": "Lúa",
      "predictionCount": Number,
      "averageAccuracy": Number,
      "mae": Number,
      "mape": Number
    }
  },
  "confidenceAnalysis": Object,
  "accuracyTrend": [
    {"date": DateTime, "value": Number}
  ],
  "commonPredictionErrors": Array<String>
}
```

**Indexes:**
- `{calculatedDate: -1}` - Metrics mới nhất
- `{modelVersion: 1}` - Theo dõi từng version

**Use Cases:**
- Dashboard hiển thị performance AI
- So sánh giữa các phiên bản model
- Phát hiện vấn đề và cải thiện

---

## 🚀 Cách Sử dụng trong Code

### 1. Lưu Training Data từ Crop đã Thu Hoạch

```dart
import 'package:crop_monitoring_app/services/ai_training_service.dart';

// Tự động tạo training data khi crop được thu hoạch
await AITrainingService.createTrainingDataFromCrop(
  crop: harvestedCrop,
  userId: currentUserId,
  relatedPrediction: previousPrediction,  // Nếu có
  weatherData: weatherInfo.rawJson,
  dataQuality: 'high',  // or 'medium', 'low'
  notes: 'Vụ mùa thành công, không có sâu bệnh nghiêm trọng',
);
```

### 2. Lưu Feedback về Prediction

```dart
// Sau khi người dùng thu hoạch và so sánh với dự đoán
final feedback = AIPredictionFeedback(
  userId: userId,
  predictionId: predictionRecord.id!,
  cropId: crop.id,
  feedbackDate: DateTime.now(),
  accuracyRating: 4,  // 1-5 sao
  feedbackText: 'Dự đoán khá chính xác nhưng chưa tính đến mưa bão',
  predictedYield: predictionRecord.predictedYield,
  actualYield: crop.actualYield,
  yieldDifference: crop.actualYield - predictionRecord.predictedYield,
  accuracyPercentage: (1 - ((crop.actualYield - predictionRecord.predictedYield).abs() / crop.actualYield)) * 100,
  incorrectFactors: ['Không dự đoán được mưa bão'],
  missedFactors: ['Ảnh hưởng của sâu đục thân'],
);

await AITrainingService.savePredictionFeedback(feedback);
```

### 3. Tính toán và Lưu Metrics

```dart
// Chạy định kỳ (ví dụ: mỗi tuần) để cập nhật metrics
final metrics = await AITrainingService.calculateAndSaveMetrics(
  modelVersion: 'v1.0',
  userId: null,  // null = global metrics, hoặc userId cho metrics cá nhân
);

print('Average Accuracy: ${metrics.averageAccuracyRating}/5');
print('MAPE: ${metrics.meanAbsolutePercentageError}%');
```

### 4. Lấy Training Data để Improve AI

```dart
// Lấy tất cả training data chất lượng cao cho Lúa
final trainingData = await AITrainingService.getAllVerifiedTrainingData(
  cropType: 'Lúa',
  minQuality: 'high',
);

// Sử dụng data này để cải thiện prompt hoặc train local model
for (var data in trainingData) {
  print('Case: ${data.cropType}');
  print('Input: ${data.inputFeatures}');
  print('Actual Yield: ${data.actualYield} tấn');
  print('Yield per Ha: ${data.actualYieldPerHa}');
}
```

### 5. Tracking Performance Dashboard

```dart
// Lấy metrics history để vẽ chart
final metricsHistory = await AITrainingService.getMetricsHistory(
  modelVersion: 'v1.0',
  limit: 30,  // 30 records gần nhất
);

// Hiển thị trend
for (var metric in metricsHistory) {
  print('${metric.calculatedDate}: MAPE = ${metric.meanAbsolutePercentageError}%');
}
```

---

## 📈 Workflow Hoàn Chỉnh

### Phase 1: Dự đoán Năng suất
1. User yêu cầu dự đoán năng suất
2. System tạo `YieldPredictionRecord` và lưu vào `yield_predictions`
3. Hiển thị kết quả cho user

### Phase 2: Thu hoạch và Feedback
4. User thu hoạch và nhập `actualYield`
5. System tự động:
   - Tạo `AITrainingData` từ crop đã hoàn thành
   - Prompt user để rate prediction (tạo `AIPredictionFeedback`)

### Phase 3: Continuous Improvement
6. Background job (chạy định kỳ):
   - Tính toán `AIModelMetrics`
   - Phân tích common errors
   - Update AI prompt/model dựa trên insights

---

## 🔍 MongoDB Queries Hữu Ích

### Tìm predictions có sai số lớn
```javascript
db.ai_prediction_feedback.find({
  accuracyPercentage: { $lt: 70 }  // Chính xác < 70%
}).sort({ yieldDifference: -1 })
```

### Lấy training data chất lượng cao nhất
```javascript
db.ai_training_data.find({
  isVerified: true,
  dataQuality: "high",
  actualYieldPerHa: { $gt: 0 }
}).sort({ recordDate: -1 })
```

### Tracking accuracy improvement over time
```javascript
db.ai_model_metrics.find({
  modelVersion: "v1.0"
}).sort({ calculatedDate: 1 }).project({
  calculatedDate: 1,
  meanAbsolutePercentageError: 1,
  averageAccuracyRating: 1
})
```

---

## 🛠️ Maintenance Tasks

### Weekly Tasks
- Chạy `calculateAndSaveMetrics()` để update metrics
- Review feedback mới từ users
- Identify common prediction errors

### Monthly Tasks
- Analyze training data quality
- Update AI prompts based on insights
- Clean up old/duplicate data

### Quarterly Tasks
- Major model version update
- Deep analysis of prediction patterns
- Publish accuracy reports to users

---

## 📊 Expected Data Growth

| Collection | Records/Month (per 100 users) | Storage Impact |
|------------|-------------------------------|----------------|
| ai_training_data | ~200-400 | ~5-10 MB |
| ai_prediction_feedback | ~150-300 | ~2-5 MB |
| ai_model_metrics | ~4 | < 1 MB |

---

## 🎯 Success Metrics

**Target KPIs:**
- MAPE < 15% (trong vòng 6 tháng)
- R² Score > 0.75
- User Satisfaction Rating > 4.0/5.0
- Prediction Coverage: > 80% users sử dụng feature

---

## 📝 Notes

- Tất cả datetime được lưu dưới dạng ISO 8601 string
- ObjectId relationships giữa collections để maintain data integrity
- Indexes được tạo tự động khi khởi động app
- Data quality tự động được grade dựa trên completeness của input features

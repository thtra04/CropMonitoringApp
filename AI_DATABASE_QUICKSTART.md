# 🤖 AI Database Setup - Hướng dẫn Nhanh

## ✅ Đã Hoàn Thành

Bạn đã có **database AI dự đoán hoàn chỉnh** với:

### 📦 Models Created:
1. **`ai_training_data.dart`** - Lưu dữ liệu training từ vụ mùa đã hoàn thành
2. **`ai_prediction_feedback.dart`** - Lưu feedback người dùng về dự đoán
3. **`ai_model_metrics.dart`** - Tracking performance và accuracy

### 🔧 Services Created:
1. **`ai_training_service.dart`** - Service quản lý toàn bộ AI data
   - Save/Get training data
   - Save/Get feedback
   - Calculate metrics (MAE, MAPE, RMSE, R²)

### 🗄️ MongoDB Collections:
```
crop_monitoring/
├── ai_training_data          (Training data cho AI)
├── ai_prediction_feedback    (Feedback từ users)
└── ai_model_metrics          (Performance tracking)
```

### 📊 Indexes Created:
- `ai_training_data`: `{userId, cropType, recordDate}`, `{isVerified, dataQuality}`
- `ai_prediction_feedback`: `{userId, feedbackDate}`, `{predictionId}`
- `ai_model_metrics`: `{calculatedDate}`, `{modelVersion}`

---

## 🚀 Cách Chạy

### Bước 1: Start MongoDB
```bash
# Nếu dùng local MongoDB
mongod --dbpath C:\data\db

# Hoặc dùng MongoDB Atlas (Cloud) - xem MONGODB_SETUP.md
```

### Bước 2: Test Database
Trong app Flutter, navigate đến **AIDataInitializationScreen**:

```dart
// Thêm vào routes hoặc navigation
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => const AIDataInitializationScreen(),
  ),
);
```

Nhấn nút **"Initialize Database"** để:
- ✅ Tạo 10 sample training data
- ✅ Tạo 5 sample feedback
- ✅ Calculate metrics
- ✅ Verify indexes

### Bước 3: Sử dụng trong App

#### 1. Khi Crop được Thu Hoạch → Tạo Training Data
```dart
import 'package:crop_monitoring_app/services/ai_training_service.dart';

// Tự động lưu vào database
await AITrainingService.createTrainingDataFromCrop(
  crop: harvestedCrop,
  userId: currentUserId,
  relatedPrediction: previousPrediction,  // Optional
  weatherData: weatherInfo.rawJson,
  dataQuality: 'high',
  notes: 'Vụ mùa thành công',
);
```

#### 2. Khi User Đánh Giá Dự Đoán → Save Feedback
```dart
final feedback = AIPredictionFeedback(
  userId: userId,
  predictionId: predictionRecord.id!,
  cropId: crop.id,
  feedbackDate: DateTime.now(),
  accuracyRating: 4,  // 1-5 stars
  predictedYield: predictionRecord.predictedYield,
  actualYield: crop.actualYield,
  yieldDifference: crop.actualYield - predictionRecord.predictedYield,
  accuracyPercentage: calculateAccuracy(),
);

await AITrainingService.savePredictionFeedback(feedback);
```

#### 3. Định Kỳ Update Metrics (Weekly)
```dart
// Chạy background task mỗi tuần
final metrics = await AITrainingService.calculateAndSaveMetrics(
  modelVersion: 'v1.0',
);

print('MAPE: ${metrics.meanAbsolutePercentageError}%');
print('Average Rating: ${metrics.averageAccuracyRating}/5.0');
```

#### 4. Lấy Training Data để Improve AI
```dart
// Lấy all high-quality data cho Lúa
final data = await AITrainingService.getAllVerifiedTrainingData(
  cropType: 'Lúa',
  minQuality: 'high',
);

// Use this data to improve AI prompts or train models
```

---

## 📈 Workflow Hoàn Chỉnh

```
1. User tạo dự đoán
   ↓
   [Save to yield_predictions]
   
2. User thu hoạch
   ↓
   [Auto create AITrainingData]
   ↓
   [Prompt user for feedback → AIPredictionFeedback]
   
3. Weekly background job
   ↓
   [Calculate AIModelMetrics]
   ↓
   [Analyze & Improve AI]
```

---

## 🔍 Queries Hữu Ích

### MongoDB Compass Queries:

**1. Xem training data chất lượng cao:**
```javascript
{
  isVerified: true,
  dataQuality: "high"
}
```

**2. Xem feedback có độ chính xác thấp:**
```javascript
{
  accuracyPercentage: { $lt: 70 }
}
```

**3. Xem metrics gần nhất:**
```javascript
// Sort by calculatedDate descending
```

### Dart Queries:

```dart
// Get user's training history
final myData = await AITrainingService.getTrainingDataByUser(userId);

// Get user's feedback
final myFeedback = await AITrainingService.getFeedbackByUser(userId);

// Get latest metrics
final metrics = await AITrainingService.getLatestMetrics(
  modelVersion: 'v1.0'
);
```

---

## 📊 Expected Results

Sau khi run initialization script, bạn sẽ có:

✅ **10 training records** với data realistic  
✅ **5 feedback records** với ratings 2-5 sao  
✅ **1 metrics record** với calculated stats  
✅ **All indexes** properly created  

---

## 🎯 Next Steps

1. **Integrate vào Yield Prediction Flow:**
   - Modify `yield_prediction_screen.dart` để tự động save training data
   - Add feedback UI sau khi user harvest

2. **Create Dashboard:**
   - Screen hiển thị AI metrics
   - Charts showing accuracy trend over time
   - Performance by crop type

3. **Improve AI Prompts:**
   - Use training data để fine-tune prompts
   - Add more context from historical data
   - Implement learning from feedback

4. **Background Jobs:**
   - Schedule weekly metrics calculation
   - Auto-generate training data from harvested crops
   - Send notifications về AI improvements

---

## 📚 References

- **Full Documentation:** `AI_DATABASE_GUIDE.md`
- **MongoDB Setup:** `MONGODB_SETUP.md`
- **Models:** `lib/models/ai_*.dart`
- **Service:** `lib/services/ai_training_service.dart`
- **Test Screen:** `lib/screens/ai_data_initialization_screen.dart`

---

## ⚠️ Troubleshooting

**Error: MongoDB not connected**
```bash
# Start MongoDB service
mongod --dbpath C:\data\db

# Or check MongoDB Atlas connection string
```

**Error: Collection not found**
```dart
// Run initialization screen first to create indexes
```

**Error: Duplicate key**
```dart
// Check if data already exists
// Clear test data if needed
```

---

## 🎉 Kết Luận

Database AI của bạn đã sẵn sàng! Giờ bạn có thể:

✅ Lưu trữ training data từ vụ mùa thực tế  
✅ Thu thập feedback để improve AI  
✅ Track performance và accuracy  
✅ Continuous improvement qua thời gian  

**Good luck! 🌾🤖**

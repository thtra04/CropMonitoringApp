# ✅ AI Database Installation Checklist

Sử dụng checklist này để verify AI database đã được setup đúng cách.

## 📋 Pre-Installation

- [ ] MongoDB đã được cài đặt (local hoặc Atlas)
- [ ] MongoDB service đang chạy
- [ ] Có thể connect được từ app

## 📦 Files Installation

### Models Created
- [ ] `lib/models/ai_training_data.dart` exists
- [ ] `lib/models/ai_prediction_feedback.dart` exists
- [ ] `lib/models/ai_model_metrics.dart` exists

### Services Created
- [ ] `lib/services/ai_training_service.dart` exists
- [ ] `lib/services/data_migration_utils.dart` exists
- [ ] `lib/services/mongodb_service.dart` updated với AI collections

### Screens Created
- [ ] `lib/screens/ai_data_initialization_screen.dart` exists

### Documentation Created
- [ ] `AI_DATABASE_GUIDE.md` exists
- [ ] `AI_DATABASE_QUICKSTART.md` exists
- [ ] `AI_DATABASE_BUILD_SUMMARY.md` exists
- [ ] `AI_DATABASE_INSTALLATION_CHECKLIST.md` exists (this file)

## 🔧 Configuration

- [ ] MongoDB connection string correct trong `mongodb_service.dart`
- [ ] Collection names defined:
  - [ ] `aiTrainingDataCollection = 'ai_training_data'`
  - [ ] `aiPredictionFeedbackCollection = 'ai_prediction_feedback'`
  - [ ] `aiModelMetricsCollection = 'ai_model_metrics'`

## 🗄️ Database Verification

### Run Initialization Screen
- [ ] Navigate to `AIDataInitializationScreen`
- [ ] Click "Initialize Database"
- [ ] No errors in console
- [ ] Logs show:
  - [ ] ✅ Connected to MongoDB
  - [ ] ✅ Created sample training data (10 records)
  - [ ] ✅ Created sample feedback (5 records)
  - [ ] ✅ Calculated metrics
  - [ ] ✅ Verified indexes

### Click "View Stats"
- [ ] Training Data count > 0
- [ ] Feedback count > 0
- [ ] Metrics count > 0
- [ ] Latest metrics hiển thị:
  - [ ] Model version
  - [ ] Average rating
  - [ ] MAPE (if available)
  - [ ] R² Score (if available)

## 🔍 MongoDB Compass Verification

### Connect to Database
- [ ] Open MongoDB Compass
- [ ] Connect to `crop_monitoring` database
- [ ] See 3 new collections:
  - [ ] `ai_training_data`
  - [ ] `ai_prediction_feedback`
  - [ ] `ai_model_metrics`

### Check ai_training_data Collection
- [ ] Has ~10 sample documents
- [ ] Documents have fields:
  - [ ] userId
  - [ ] cropId
  - [ ] cropType
  - [ ] actualYield
  - [ ] actualYieldPerHa
  - [ ] inputFeatures (object)
  - [ ] isVerified
  - [ ] dataQuality
- [ ] Indexes created:
  - [ ] `{userId: 1, cropType: 1, recordDate: -1}`
  - [ ] `{isVerified: 1, dataQuality: 1}`

### Check ai_prediction_feedback Collection
- [ ] Has ~5 sample documents
- [ ] Documents have fields:
  - [ ] userId
  - [ ] predictionId
  - [ ] cropId
  - [ ] accuracyRating (1-5)
  - [ ] predictedYield
  - [ ] actualYield
  - [ ] accuracyPercentage
- [ ] Indexes created:
  - [ ] `{userId: 1, feedbackDate: -1}`
  - [ ] `{predictionId: 1}`

### Check ai_model_metrics Collection
- [ ] Has 1 document
- [ ] Document has fields:
  - [ ] modelVersion
  - [ ] totalPredictions
  - [ ] predictionsWithFeedback
  - [ ] averageAccuracyRating
  - [ ] meanAbsolutePercentageError (optional)
- [ ] Indexes created:
  - [ ] `{calculatedDate: -1}`
  - [ ] `{modelVersion: 1}`

## 🧪 Code Integration Tests

### Test AITrainingService
```dart
// In a test screen or debug console:

// 1. Save training data
final data = AITrainingData(
  userId: 'test_user',
  cropId: 'test_crop',
  cropType: 'Lúa',
  recordDate: DateTime.now(),
  inputFeatures: {'area': 1.0},
  actualYield: 5.0,
  actualYieldPerHa: 5.0,
);
await AITrainingService.saveTrainingData(data);
```
- [ ] No errors
- [ ] Data appears in MongoDB

### Test Get Methods
```dart
// Get training data
final trainData = await AITrainingService.getTrainingDataByUser('test_user');
print('Training data count: ${trainData.length}');

// Get feedback
final feedback = await AITrainingService.getFeedbackByUser('sample_user_xxx');
print('Feedback count: ${feedback.length}');

// Get metrics
final metrics = await AITrainingService.getLatestMetrics();
print('Latest MAPE: ${metrics?.meanAbsolutePercentageError}');
```
- [ ] All methods return data
- [ ] No runtime errors

## 🎯 Functional Tests

### Scenario 1: Crop Harvest → Training Data
```dart
// When user harvests crop:
await AITrainingService.createTrainingDataFromCrop(
  crop: harvestedCrop,
  userId: userId,
  dataQuality: 'high',
);
```
- [ ] Training data created
- [ ] Appears in database
- [ ] All fields populated correctly

### Scenario 2: User Feedback
```dart
// When user rates prediction:
final feedback = AIPredictionFeedback(
  userId: userId,
  predictionId: predictionId,
  cropId: cropId,
  feedbackDate: DateTime.now(),
  accuracyRating: 4,
  predictedYield: 5.0,
  actualYield: 4.8,
  yieldDifference: -0.2,
  accuracyPercentage: 96.0,
);
await AITrainingService.savePredictionFeedback(feedback);
```
- [ ] Feedback saved
- [ ] Appears in database

### Scenario 3: Calculate Metrics
```dart
// Weekly metrics update:
final metrics = await AITrainingService.calculateAndSaveMetrics(
  modelVersion: 'v1.0',
);
print('Average rating: ${metrics.averageAccuracyRating}');
```
- [ ] Metrics calculated
- [ ] Saved to database
- [ ] Values make sense

## 🚨 Error Handling

### Test Error Cases
- [ ] MongoDB disconnected → graceful error
- [ ] Invalid data → validation error
- [ ] Duplicate data → handled correctly
- [ ] Missing required fields → clear error message

## 🧹 Cleanup (Optional)

### If you want to start fresh:
```dart
// Remove sample data
await DataMigrationUtils.cleanupSampleData();
```
- [ ] Sample data removed
- [ ] Real data preserved

## 📊 Performance Check

### Query Performance
- [ ] Get training data < 100ms
- [ ] Get feedback < 100ms
- [ ] Calculate metrics < 500ms
- [ ] Indexes used (check in MongoDB Compass Explain Plan)

### Memory Usage
- [ ] No memory leaks after multiple operations
- [ ] Connection pool stable

## 📝 Documentation Review

- [ ] Read `AI_DATABASE_QUICKSTART.md`
- [ ] Understand workflow in `AI_DATABASE_GUIDE.md`
- [ ] Know how to use APIs
- [ ] Understand database schema

## 🎓 Team Knowledge Transfer

- [ ] Team members understand purpose
- [ ] Know how to run initialization
- [ ] Can query data in MongoDB Compass
- [ ] Understand integration points

## 🚀 Production Readiness

### Before Production Deploy:
- [ ] Remove or disable `AIDataInitializationScreen` 
- [ ] Clean up all test/sample data
- [ ] Set up MongoDB backup strategy
- [ ] Configure MongoDB Atlas (if using cloud)
- [ ] Set proper security rules
- [ ] Monitor database size
- [ ] Set up alerts for errors

### Post-Deploy Monitoring:
- [ ] Check database growth rate
- [ ] Monitor query performance
- [ ] Track AI accuracy improvement
- [ ] Review user feedback regularly

---

## ✅ Installation Complete!

Nếu tất cả items trên đã checked:

🎉 **Congratulations! AI Database đã được setup thành công!**

Bạn có thể:
- ✅ Lưu training data từ harvested crops
- ✅ Collect user feedback
- ✅ Track AI performance
- ✅ Continuously improve predictions

---

## 📞 Troubleshooting

Nếu có vấn đề:

1. **MongoDB Connection Errors**
   - Verify MongoDB đang chạy
   - Check connection string
   - Test với MongoDB Compass

2. **No Data Appears**
   - Re-run initialization
   - Check console logs
   - Verify indexes created

3. **Performance Issues**
   - Check indexes
   - Review query patterns
   - Monitor database size

4. **Code Errors**
   - Check imports
   - Verify package versions
   - Clear build cache: `flutter clean`

---

*Last Updated: 22/11/2025*  
*Version: 1.0*

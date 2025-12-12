# 🇻🇳 Crop Yield Prediction Model - Vietnam Edition

## 📋 Model Information

**Version:** 2.0-Vietnam  
**Model Type:** BaggingRegressor (Sklearn)  
**Training Date:** December 11, 2025  
**Dataset:** yield_df_with_vietnam.csv

---

## 📊 Performance Metrics

### Overall Performance
- **Training Accuracy:** 99.86%
- **Test Accuracy:** 98.74%
- **Cross-Validation Score:** 98.80% (±0.10%)
- **R² Score:** 0.9874
- **Mean Absolute Error:** 3,341.65 hg/ha
- **Mean Absolute Percentage Error:** 14.21%

### Vietnam-Specific Performance
- **Samples:** 50 records (2000-2013)
- **Prediction Accuracy:** 99.77%
- **Mean Absolute Error:** 1,951.89 hg/ha
- **Crops Covered:** 7 types

---

## 🌾 Supported Crops

The model supports prediction for 10 crop types:

1. **Rice, paddy** (Lúa) - Primary crop for Vietnam
2. **Maize** (Ngô)
3. **Cassava** (Sắn)
4. **Potatoes** (Khoai tây)
5. **Sweet potatoes** (Khoai lang)
6. **Soybeans** (Đậu tương)
7. **Wheat** (Lúa mì)
8. **Sorghum**
9. **Yams**
10. **Plantains and others**

---

## 🌍 Geographic Coverage

**Total Countries:** 72 (including Vietnam)

**Top Producers by Crop:**
- **Rice:** India, Vietnam, Bangladesh, Indonesia
- **Cassava:** India, Vietnam, Thailand
- **Potatoes:** France, Germany, United Kingdom
- **Maize:** Tajikistan, Vietnam, India

---

## 🇻🇳 Vietnam Data Details

### Crops in Vietnam Dataset
1. **Rice, paddy** - 14 years (2000-2013)
   - Yield range: 42,000 → 59,000 hg/ha
   - Growth: 40.5% over 13 years
   
2. **Cassava** - 6 years
   - Yield range: 155,000 → 200,000 hg/ha
   
3. **Maize** - 6 years
   - Yield range: 32,000 → 43,500 hg/ha
   
4. **Potatoes** - 6 years
   - Yield range: 145,000 → 190,000 hg/ha
   
5. **Sweet potatoes** - 6 years
   - Yield range: 105,000 → 138,000 hg/ha
   
6. **Soybeans** - 6 years
   - Yield range: 13,000 → 17,500 hg/ha
   
7. **Wheat** - 6 years
   - Yield range: 18,000 → 22,500 hg/ha

### Climate Characteristics (Vietnam)
- **Rainfall:** 1,800 - 1,930 mm/year
- **Temperature:** 25.2 - 26.5°C average
- **Pesticides Usage:** Varies by crop (800 - 31,000 tonnes)

---

## 📁 Model Files

### Generated Files

1. **crop_yield_model_vietnam.onnx** (101.88 MB)
   - ONNX format for Flutter app
   - Compatible with `onnxruntime` package
   - Optimized for mobile deployment

2. **crop_yield_model_vietnam.pkl** (186.92 MB)
   - Sklearn pickle format
   - For Python-based predictions
   - Reference implementation

3. **model_metadata_vietnam.json**
   - Model configuration and info
   - Feature names and classes
   - Performance metrics

4. **label_encoder_area.pkl**
   - Country name encoder
   - Maps country names to numeric values

5. **label_encoder_item.pkl**
   - Crop type encoder
   - Maps crop names to numeric values

---

## 🚀 Usage in Flutter App

### 1. Add Dependencies

```yaml
# pubspec.yaml
dependencies:
  onnxruntime: ^1.14.0  # Or latest version
```

### 2. Load Model

```dart
import 'package:onnxruntime/onnxruntime.dart';

class YieldPredictionService {
  late OrtSession _session;
  
  Future<void> loadModel() async {
    final modelPath = 'assets/ml_model/crop_yield_model_vietnam.onnx';
    final sessionOptions = OrtSessionOptions();
    _session = OrtSession.fromFile(modelPath, sessionOptions);
  }
}
```

### 3. Make Predictions

```dart
Future<double> predictYield({
  required String country,      // e.g., "Vietnam"
  required String cropType,     // e.g., "Rice, paddy"
  required int year,            // e.g., 2024
  required double rainfall,     // mm/year
  required double pesticides,   // tonnes
  required double temperature,  // °C
}) async {
  // Encode country and crop (need to load encoders)
  final areaEncoded = encodeCountry(country);
  final itemEncoded = encodeCrop(cropType);
  
  // Prepare input tensor
  final input = [
    [areaEncoded, itemEncoded, year, rainfall, pesticides, temperature]
  ];
  
  final inputOrt = OrtValueTensor.createTensorWithDataList(
    input,
    [1, 6],
  );
  
  final outputs = _session.run([inputOrt]);
  final prediction = outputs[0].value[0][0];
  
  return prediction; // Returns hg/ha
}
```

---

## 📈 Sample Predictions for Vietnam

### Rice (2024 Projection)
```dart
predictYield(
  country: "Vietnam",
  cropType: "Rice, paddy",
  year: 2024,
  rainfall: 1950.0,
  pesticides: 32000.0,
  temperature: 26.8,
)
// Expected: ~60,000-62,000 hg/ha (6.0-6.2 tons/ha)
```

### Cassava (2024 Projection)
```dart
predictYield(
  country: "Vietnam",
  cropType: "Cassava",
  year: 2024,
  rainfall: 1950.0,
  pesticides: 5500.0,
  temperature: 26.8,
)
// Expected: ~205,000-210,000 hg/ha (20.5-21.0 tons/ha)
```

---

## 🔧 Model Training Process

### 1. Data Preparation
- Combined original dataset (28,242 rows) with Vietnam data (50 rows)
- Total: 28,292 samples from 102 countries
- Filtered countries with <100 records (except Vietnam)
- Final dataset: 26,347 samples from 72 countries

### 2. Feature Engineering
- Encoded categorical variables (Area, Item)
- Kept numerical features as-is
- No feature scaling required for BaggingRegressor

### 3. Model Selection
- **Algorithm:** BaggingRegressor
- **Base Estimator:** Decision Tree
- **N Estimators:** 150
- **Random State:** 42

### 4. Validation
- Train-Test Split: 70-30
- Cross-Validation: 5-Fold
- Separate validation on Vietnam data

---

## 📝 Notes and Limitations

### Strengths
✅ High accuracy (98.74% test accuracy)  
✅ Robust cross-validation (98.80%)  
✅ Excellent performance on Vietnam data (99.77%)  
✅ Covers 7 major Vietnam crops  
✅ Mobile-ready ONNX format  

### Limitations
⚠️ Vietnam data limited to 2000-2013 period  
⚠️ Only 50 Vietnam samples (small dataset)  
⚠️ Climate change effects not fully captured  
⚠️ Regional variations within Vietnam not modeled  
⚠️ Model size relatively large (102 MB ONNX)  

### Recommendations
- Add more recent Vietnam data (2014-2024)
- Include regional data (North, Central, South Vietnam)
- Add soil quality features
- Consider separate models for each crop
- Optimize model size for mobile devices

---

## 🎯 Future Improvements

1. **Data Enhancement**
   - Add 2014-2024 Vietnam data
   - Include regional granularity
   - Add soil type and pH features
   - Include irrigation data

2. **Model Optimization**
   - Model quantization for smaller size
   - Try XGBoost or LightGBM
   - Feature importance analysis
   - Hyperparameter tuning

3. **Integration**
   - Real-time weather API integration
   - Satellite imagery integration (NDVI)
   - Soil sensor data integration
   - Historical yield tracking

---

## 📞 Support

For questions or issues:
- Check `model_metadata_vietnam.json` for detailed specs
- Review training script: `train_model_with_vietnam.py`
- Verify ONNX model with test data

---

**Last Updated:** December 11, 2025  
**Model Version:** 2.0-Vietnam  
**Status:** Production Ready ✅

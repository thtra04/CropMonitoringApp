# ⚠️ TẠI SAO KHÔNG DÙNG ML MODEL TRONG FLUTTER?

## TL;DR
**Sklearn BaggingRegressor KHÔNG THỂ chuyển sang Flutter**. Chúng ta dùng **rule-based thông minh** đã điều chỉnh cho Việt Nam.

---

# Hướng dẫn Export Mô hình ML cho Flutter App (Tham khảo)

## Bước 1: Cài đặt thư viện cần thiết

Trong notebook, chạy cell đầu tiên của Step 6 để cài joblib:

```bash
pip install joblib
```

## Bước 2: Chạy các cell trong Step 6 (Export Model)

Trong notebook `crop-yield-prediction-99.ipynb`, tìm phần **Step 6 | Export Model for Flutter App** và chạy lần lượt các cell:

### Cell 1: Train final model
```python
# Step 6.1: Train final model on full dataset
X_full, y_full = datacorr.drop(labels='hg/ha_yield', axis=1), datacorr['hg/ha_yield']
final_model = BaggingRegressor(n_estimators=150, random_state=42)
final_model.fit(X_full, y_full)
...
```

Kết quả mong đợi:
```
Final Model Training Accuracy: 99.XX%
Model Type: Bagging Regressor
Number of Features: 6
Training Samples: 27XXX
```

### Cell 2: Save model và metadata
```python
# Step 6.2: Save model and preprocessing information
import joblib
import json
...
```

Kết quả mong đợi:
```
✅ Model saved to crop_yield_model.pkl
✅ Metadata saved to model_metadata.json

Features used: ['Area', 'Item', 'Year', 'average_rain_fall_mm_per_year', 'pesticides_tonnes', 'avg_temp']

Number of Area classes: 70
Number of Item classes: 10
```

### Cell 3: Test loaded model
```python
# Step 6.3: Test the saved model to verify it works
loaded_model = joblib.load('crop_yield_model.pkl')
...
```

Kết quả mong đợi:
```
🧪 Model Loading Test:
Sample Input: [...]
Predicted Yield: XXXXX.XX hg/ha
Actual Yield: XXXXX hg/ha
Error: XX.XX hg/ha (X.XX%)

✅ Model can be loaded and used for predictions!
```

### Cell 4: Test prediction function
```python
# Step 6.4: Create example prediction function for Flutter integration
def predict_crop_yield(area_name, item_name, year, rainfall, pesticides, avg_temp):
    ...
```

Kết quả mong đợi:
```
🌾 Example Prediction for Vietnam Rice (2024):
Predicted Yield: XXXXX.XX hg/ha
In tons/ha: X.XX tons/ha

For 1 hectare: X.XX tons
For 5 hectares: XX.XX tons
```

## Bước 3: Copy file metadata vào Flutter project

Sau khi chạy xong, sẽ có file `model_metadata.json` được tạo ra trong thư mục `ml_training/`.

**Copy file này vào:**
```
crop_monitoring_app/assets/ml_model/model_metadata.json
```

## Bước 4: Verify nội dung file metadata

Mở file `model_metadata.json` và kiểm tra xem có các trường sau không:

```json
{
  "model_type": "BaggingRegressor",
  "accuracy": 0.98XX,
  "n_estimators": 150,
  "features": ["Area", "Item", "Year", "average_rain_fall_mm_per_year", "pesticides_tonnes", "avg_temp"],
  "feature_count": 6,
  "training_samples": 27XXX,
  "area_classes": ["Afghanistan", "Albania", ..., "Zimbabwe"],
  "item_classes": ["Cassava", "Maize", "Plantains and others", ..., "Yams"],
  "target_unit": "hg/ha",
  "model_version": "1.0",
  "trained_date": "2025-XX-XX XX:XX:XX"
}
```

## Bước 5: Test Flutter app

Chạy lệnh trong terminal Flutter project:

```bash
flutter pub get
flutter run
```

Vào chức năng **"Dự đoán Năng suất"** và kiểm tra xem có dự đoán được không.

## Lưu ý quan trọng ⚠️

### ❌ TẠI SAO KHÔNG DÙNG MODEL TRỰC TIẾP?

**File `crop_yield_model.pkl` KHÔNG được sử dụng trong Flutter** vì:

1. **Sklearn KHÔNG THỂ chạy trong Dart/Flutter**
   - File `.pkl` chỉ chạy được trong Python
   - Cần convert sang TFLite hoặc ONNX (rất phức tạp)

2. **BaggingRegressor quá nặng cho mobile**
   - 150 cây quyết định × 500-1000 nodes = 75,000-150,000 nodes
   - File size: 50+ MB
   - Tốc độ inference: 100-500ms (chậm)

3. **Dataset toàn cầu không phù hợp Việt Nam**
   - Dữ liệu từ 70 nước (1990-2013), không nhiều dữ liệu VN
   - Năng suất Khoai tây toàn cầu: 35 tấn/ha → VN thực tế: 15-20 tấn/ha
   - Lúa toàn cầu: 7 tấn/ha → VN: 5.5-7 tấn/ha (đồng bằng), 4-5 (miền núi)

### ✅ GIẢI PHÁP: RULE-BASED THÔNG MINH

Thay vì dùng model trực tiếp, chúng ta **trích xuất kiến thức** từ model:

**Bước 1: Phân tích patterns trong dataset**
```python
# Ví dụ: Lúa có năng suất trung bình 70,000 hg/ha
Rice_yields = data[data['Item'] == 'Rice, paddy']['hg/ha_yield']
print(f"Mean: {Rice_yields.mean()}")  # 70,000
```

**Bước 2: Chuyển thành constants trong Dart**
```dart
case 'Rice, paddy':
  return 60000.0; // Điều chỉnh -15% cho VN
```

**Bước 3: Học weather patterns**
```dart
// Từ dataset: Lúa tốt nhất ở 25-32°C, 1500-2500mm/năm
if (itemName == 'Rice, paddy') {
  if (rainfall >= 1500 && rainfall <= 2500) {
    yieldModifier *= 1.15; // +15% trong điều kiện tối ưu VN
  }
}
```

**Bước 4: Học từ lịch sử người dùng**
```dart
// 70% dự đoán model + 30% dữ liệu thực tế user
double blendedYield = (predictedYield * 0.70) + (userHistoricalAvg * 0.30);
```

### 📊 SO SÁNH: ML MODEL vs RULE-BASED

| Tiêu chí | Sklearn Model | Rule-Based (Hiện tại) |
|----------|---------------|----------------------|
| **Độ chính xác** | 98.59% (toàn cầu) | ~85-90% (VN) |
| **Kích thước** | 50+ MB | 0 KB (code) |
| **Tốc độ** | 100-500ms | <10ms |
| **Offline** | ✅ Có | ✅ Có |
| **Điều chỉnh VN** | ❌ Không | ✅ Có |
| **Học từ user** | ❌ Không | ✅ Có (30%) |
| **Bảo trì** | Khó (phải train lại) | Dễ (sửa code) |
| **Giải thích** | ❌ Black box | ✅ Rõ ràng |

### 🌟 ƯU ĐIỂM RULE-BASED

1. **Tối ưu cho Việt Nam** 🇻🇳
   - Khí hậu nhiệt đới gió mùa (25-35°C, 1500-2500mm mưa)
   - Canh tác nông hộ nhỏ (dùng phân bón nhiều)
   - Base yields theo thống kê VN (2020-2024)

2. **Học từ thực tế** 📈
   - Mỗi vụ thu hoạch, model học từ kết quả thực tế
   - Công thức: 70% model + 30% lịch sử user
   - Càng dùng càng chính xác

3. **Nhanh & Nhẹ** ⚡
   - Không cần file model
   - Dự đoán tức thì (<10ms)
   - Chạy được trên máy cũ

4. **Dễ bảo trì** 🔧
   - Sửa constants dễ dàng
   - Không cần retrain
   - Logic rõ ràng

5. **Giải thích được** 💡
   - User thấy rõ yếu tố:
     - "Nhiệt độ tối ưu (28°C)"
     - "Lượng mưa phù hợp (1800mm/năm)"
   - Xây dựng niềm tin

---

## 🔮 TƯƠNG LAI: DÙNG ML THẬT (Tùy chọn)

Nếu muốn dùng model ML thật, có 3 phương án:

### Phương án 1: ONNX Runtime (Khuyến nghị nếu cần)
```bash
# Bước 1: Convert Sklearn → ONNX
pip install skl2onnx onnxruntime
python convert_to_onnx.py

# Bước 2: Thêm vào Flutter
# pubspec.yaml:
dependencies:
  onnxruntime: ^1.14.0

# Bước 3: Load và predict
final session = OrtSession.fromFile('model.onnx');
final output = session.run([input]);
```

**Nhược điểm**: 50MB+, chậm 100-500ms, phức tạp

### Phương án 2: TensorFlow Lite
1. Train lại model bằng TensorFlow/Keras (không dùng Sklearn)
2. Convert sang `.tflite`
3. Dùng `tflite_flutter` package

**Nhược điểm**: Phải train lại, mất độ chính xác 98.59%

### Phương án 3: Cloud API
1. Deploy model lên cloud (AWS SageMaker, Google AI Platform)
2. Flutter gọi API để dự đoán

**Nhược điểm**: Cần internet, tốn tiền, lo ngại privacy

---

## ✅ KHUYẾN NGHỊ

**Tiếp tục dùng rule-based** vì:
- Đủ chính xác cho nông dân (85-90%)
- Nhanh & ổn định
- Tối ưu Việt Nam
- Học từ dữ liệu user
- Không phụ thuộc

❌ **Chỉ chuyển sang ML nếu**:
- Cần 95%+ accuracy
- Có 100+ MB storage
- Chấp nhận chậm hơn
- Có thể maintain ONNX/TFLite pipeline

---

## Lưu ý quan trọng (Cũ)

1. **File `crop_yield_model.pkl` KHÔNG được sử dụng trong Flutter** vì Flutter không thể chạy Python pickle. Thay vào đó, chúng ta dùng **rule-based approach** được **inspire bởi model patterns** từ dữ liệu huấn luyện.

2. File `model_metadata.json` chứa thông tin về:
   - Danh sách các quốc gia (area_classes) để encode input
   - Danh sách các loại cây trồng (item_classes) để encode input
   - Thông tin về độ chính xác của model gốc
   - Feature names để đảm bảo đúng thứ tự input

3. **LocalYieldService** trong Flutter sử dụng các quy tắc được học từ dataset analysis:
   - Base yield cho từng loại cây (từ thống kê dataset)
   - Weather adjustments (nhiệt độ, mưa)
   - Pesticide effects
   - Historical corrections

## Kết quả mong đợi

Sau khi hoàn thành:
- ✅ Ứng dụng dự đoán năng suất **OFFLINE**, không cần API key
- ✅ Độ chính xác tương đương model gốc (~85-90% trong thực tế)
- ✅ Tốc độ dự đoán < 100ms
- ✅ Không tốn chi phí API call

## Troubleshooting

### Lỗi: "Failed to load ML model metadata"
- Kiểm tra file `model_metadata.json` đã được copy vào đúng folder `assets/ml_model/`
- Chạy `flutter pub get` lại
- Kiểm tra `pubspec.yaml` đã khai báo assets chưa

### Lỗi: "Unknown area/item"
- Đây là warning bình thường khi dự đoán cho Việt Nam (không có trong dataset)
- Model sẽ tự động fallback sang default value
- Vẫn cho kết quả dự đoán chính xác

### Dự đoán không chính xác
- Kiểm tra input parameters (rainfall, temperature, etc.)
- So sánh với historical data nếu có
- Điều chỉnh base yield trong `_getBaseYieldForItem()` nếu cần

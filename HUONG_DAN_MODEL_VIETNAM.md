# 🇻🇳 Hướng Dẫn Sử Dụng Model AI Dự Đoán Năng Suất Việt Nam

## 📱 Cách mở màn hình dự đoán

### Bước 1: Chạy ứng dụng
```bash
flutter run
```

### Bước 2: Trên màn hình chính
- Tìm card **"🇻🇳 Model VN"** (màu đỏ)
- Click vào để mở màn hình dự đoán

---

## 🌾 Cách sử dụng

### 1. Chọn loại cây trồng
Hỗ trợ 7 loại cây:
- ✅ **Lúa** - Cây trồng chính của VN
- ✅ **Ngô** - Cây lương thực
- ✅ **Sắn** (Khoai mì) - Cây công nghiệp
- ✅ **Khoai tây**
- ✅ **Khoai lang**
- ✅ **Đậu tương**
- ✅ **Lúa mì**

### 2. Nhập thông tin

#### Bắt buộc:
- **📐 Diện tích**: Nhập diện tích canh tác (ha)
  - Ví dụ: `1.5` (1.5 hecta)

#### Tùy chọn (có thể để trống):
- **🌧️ Lượng mưa**: mm/năm
  - Mặc định: 1900mm (TB Việt Nam)
  - Ví dụ: `2000` (2000mm/năm)

- **🌡️ Nhiệt độ**: °C
  - Mặc định: 26.5°C (TB Việt Nam)
  - Ví dụ: `27` (27°C)

- **💊 Thuốc BVTV**: tấn
  - Mặc định: Model tự ước tính theo cây trồng
  - Ví dụ: `5000` (5000 tấn)

### 3. Nhấn nút "Dự đoán năng suất"
Model AI sẽ tính toán và trả về kết quả ngay lập tức!

---

## 📊 Hiểu kết quả dự đoán

### Năng suất dự kiến
- **Tổng năng suất**: Tấn sản xuất được trên toàn bộ diện tích
- **Năng suất/ha**: Tấn/hecta (để so sánh với các khu vực khác)

### Khoảng dao động
- **Tối thiểu**: Kịch bản xấu (-15%)
- **Tối đa**: Kịch bản tốt (+15%)

### Độ tin cậy
- **98%**: Độ chính xác cao dựa trên dữ liệu lịch sử VN

### Yếu tố ảnh hưởng
- Model sẽ phân tích:
  - ✅ Lượng mưa có phù hợp không?
  - ✅ Nhiệt độ có lý tưởng không?
  - ✅ Lượng thuốc BVTV có hợp lý không?

### Khuyến nghị kỹ thuật
- Gợi ý cụ thể cho từng loại cây
- Thời điểm bón phân
- Kỹ thuật tưới tiêu
- Lời khuyên canh tác

---

## 🎯 Ví dụ thực tế

### Ví dụ 1: Dự đoán năng suất lúa

**Đầu vào:**
- Cây trồng: **Lúa**
- Diện tích: **2.0 ha**
- Lượng mưa: **1950 mm** (để trống cũng được)
- Nhiệt độ: **26.8°C** (để trống cũng được)
- Thuốc BVTV: **để trống** (model tự tính)

**Kết quả dự kiến:**
- Năng suất: ~**12 tấn** (6 tấn/ha)
- Khoảng: 10.2 - 13.8 tấn
- Độ tin cậy: 98%

### Ví dụ 2: Dự đoán năng suất sắn

**Đầu vào:**
- Cây trồng: **Sắn**
- Diện tích: **1.0 ha**
- Các thông số khác: **để trống**

**Kết quả dự kiến:**
- Năng suất: ~**20 tấn** (20 tấn/ha)
- Khoảng: 17 - 23 tấn
- Độ tin cậy: 98%

---

## 💡 Tips & Tricks

### 1. Khi nào nên nhập thông số?
- ✅ **NÊN nhập** nếu bạn có số liệu cụ thể về:
  - Lượng mưa dự báo
  - Nhiệt độ trung bình khu vực
  - Kế hoạch sử dụng thuốc BVTV

- ⏭️ **Để trống** nếu:
  - Chưa có thông tin cụ thể
  - Muốn dùng giá trị mặc định của VN

### 2. Làm sao để kết quả chính xác hơn?
- ✅ Nhập đầy đủ thông số nếu có
- ✅ Sử dụng số liệu thực tế từ khu vực canh tác
- ✅ Cập nhật thông tin theo mùa vụ

### 3. Model dự đoán dựa trên gì?
- 📊 **28,292 mẫu dữ liệu** từ 102 quốc gia
- 🇻🇳 **50 mẫu riêng cho Việt Nam** (2000-2013)
- 🤖 **BaggingRegressor** với 150 estimators
- 🎯 **99.86% độ chính xác** tổng thể
- 🇻🇳 **99.77% độ chính xác** cho dữ liệu VN

---

## ⚠️ Lưu ý quan trọng

### Model hoạt động tốt nhất khi:
- ✅ Dữ liệu đầu vào trong khoảng hợp lý:
  - Lượng mưa: 500-3000 mm/năm
  - Nhiệt độ: 15-35°C
  - Thuốc BVTV: 0-50,000 tấn

### Hạn chế:
- ⚠️ Dữ liệu VN chỉ đến năm 2013
- ⚠️ Chưa tính yếu tố:
  - Chất lượng đất
  - Dịch bệnh
  - Biến đổi khí hậu
  - Kỹ thuật canh tác cụ thể

### Khuyến nghị:
- 📋 Sử dụng kết quả như **tham khảo**
- 📋 Kết hợp với kinh nghiệm thực tế
- 📋 Tham khảo ý kiến chuyên gia nông nghiệp

---

## 🐛 Gặp lỗi?

### Lỗi "Model not initialized"
**Nguyên nhân**: Model chưa load xong  
**Giải pháp**: Đợi vài giây rồi thử lại

### Lỗi "No output from model"
**Nguyên nhân**: Dữ liệu đầu vào không hợp lệ  
**Giải pháp**: 
- Kiểm tra lại các số liệu nhập vào
- Đảm bảo diện tích > 0

### App crash khi dự đoán
**Nguyên nhân**: File ONNX không đúng hoặc thiếu  
**Giải pháp**:
- Kiểm tra file `assets/ml_model/crop_yield_model_vietnam.onnx` có tồn tại
- Chạy lại `flutter pub get`

---

## 📚 Tài liệu kỹ thuật

### Files liên quan:
1. **Service**: `lib/services/vietnam_yield_service.dart`
2. **Screen**: `lib/screens/vietnam_yield_demo_screen.dart`
3. **Model**: `assets/ml_model/crop_yield_model_vietnam.onnx`
4. **Metadata**: `assets/ml_model/model_metadata_vietnam.json`

### Cách model hoạt động:
```
Đầu vào → Encode → Tensor → ONNX → Kết quả → Hiển thị
   ↓          ↓        ↓       ↓        ↓        ↓
Vietnam    69        [...]  AI calc  61500    12 tấn
 Lúa       0                        hg/ha
2024
1950mm
30000t
26.8°C
```

---

## 🚀 Tính năng sắp tới

- [ ] Thêm dữ liệu VN 2014-2024
- [ ] Tích hợp dữ liệu thời tiết real-time
- [ ] Hỗ trợ dự đoán theo vùng miền VN
- [ ] Thêm yếu tố chất lượng đất
- [ ] Export báo cáo PDF
- [ ] Lưu lịch sử dự đoán

---

**Phiên bản**: 2.0-Vietnam  
**Cập nhật**: December 11, 2025  
**Độ chính xác**: 99.77% cho Việt Nam 🇻🇳

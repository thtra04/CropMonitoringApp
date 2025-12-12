# Xây Dựng Ứng Dụng Theo Dõi Vụ Mùa & Năng Suất Cây Trồng

Đồ án chuyên ngành - Công nghệ phần mềm

SVTH: Hoàng Thanh Trà - 1150080120

GVHD: TS. Dương Thị Thúy Nga

## Yêu cầu hệ thống
- Flutter SDK: >=3.0.0
- Dart SDK: >=3.0.0
- Android Studio (để chạy máy ảo) hoặc thiết bị Android thật.

## Cài đặt và Chạy ứng dụng

### 1. Cài đặt môi trường
Nếu gặp lỗi "flutter is not recognized", hãy đảm bảo bạn đã cài Flutter và thêm vào Path của Windows.

### 2. Khởi chạy dự án
Mở terminal tại thư mục dự án và chạy các lệnh sau:

```bash
# Tải các thư viện cần thiết
flutter pub get

# Chạy ứng dụng (đảm bảo đã bật máy ảo hoặc cắm điện thoại)
flutter run
```

## Cấu trúc dự án
- `lib/models`: Chứa các lớp dữ liệu (Crop, ActivityLog).
- `lib/screens`: Chứa các màn hình (Danh sách vụ mùa, Dự báo năng suất).
- `lib/services`: Xử lý logic và dữ liệu giả lập.
- `lib/widgets`: Các widget tái sử dụng.

## Chức năng chính
1. **Quản lý vụ mùa**: Theo dõi danh sách các vụ lúa, ngày gieo, giống lúa.
2. **Dự báo năng suất**: Nhập diện tích, phân bón, lượng mưa để dự báo sản lượng (AI-powered).
3. **Nhật ký canh tác**: Ghi lại các hoạt động chăm sóc.
4. **AI Database**: Hệ thống database lưu trữ training data và cải thiện độ chính xác dự đoán.

## 🤖 AI Database System

Ứng dụng đã được tích hợp hệ thống database AI hoàn chỉnh:

### Collections
- **ai_training_data**: Lưu dữ liệu từ vụ mùa đã hoàn thành để train AI
- **ai_prediction_feedback**: Lưu đánh giá của người dùng về độ chính xác
- **ai_model_metrics**: Tracking performance và accuracy của AI

### Quick Start
```bash
# 1. Start MongoDB
mongod --dbpath C:\data\db

# 2. Trong app, navigate to AIDataInitializationScreen
# 3. Click "Initialize Database" để tạo sample data
```

### Documentation
- 📘 `AI_DATABASE_QUICKSTART.md` - Hướng dẫn nhanh
- 📗 `AI_DATABASE_GUIDE.md` - Hướng dẫn chi tiết
- 📙 `AI_DATABASE_BUILD_SUMMARY.md` - Tổng quan hệ thống
- ✅ `AI_DATABASE_INSTALLATION_CHECKLIST.md` - Checklist verify

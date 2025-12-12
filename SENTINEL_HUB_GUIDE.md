# Hướng Dẫn Sử Dụng Sentinel Hub NDVI

## ✅ Đã Cấu Hình Thành Công

Ứng dụng đã được tích hợp **Sentinel Hub** - dịch vụ ảnh vệ tinh thực tế từ Sentinel-2 (độ phân giải 10m).

### Thông tin cấu hình:
- **Instance ID**: `fcb85faa-aca6-4569-b895-f59514ab18f1`
- **Layer Name**: `3_NDVI`
- **Satellite**: Sentinel-2 (ESA - European Space Agency)
- **Resolution**: 10 mét/pixel (rất chi tiết)
- **Cloud Coverage**: Tối đa 20% (tự động lọc ảnh có nhiều mây)

## 🎯 Cách Sử Dụng

### 1. Bật/Tắt Dữ Liệu Vệ Tinh Thật

Trong màn hình **Bản Đồ NDVI**, bạn sẽ thấy 3 nút ở góc phải AppBar:

1. **Nút Vệ Tinh** (icon 📡):
   - Tắt (outline): Dùng dữ liệu local (nhanh, offline)
   - Bật (filled): Dùng **Sentinel-2 thực tế** (cần internet)

2. **Nút Mắt** (icon 👁️): Bật/tắt chú thích màu

3. **Nút GPS** (icon 📍): Hiện/ẩn tọa độ hiện tại

### 2. Ưu/Nhược Điểm

| Tính năng | Local Data | Sentinel Hub (Real) |
|-----------|------------|---------------------|
| **Tốc độ** | ⚡ Cực nhanh | 🐌 Chậm (tải từ server) |
| **Độ chính xác** | 🎨 Mô phỏng | ✅ **100% thật** |
| **Phạm vi** | ❌ Giới hạn khu vực | 🌍 **Toàn cầu** |
| **Cần Internet** | ❌ Không | ✅ Bắt buộc |
| **Cập nhật** | Không | 🔄 Mỗi 5 ngày |
| **Chi phí** | Miễn phí | Có giới hạn (Trial 30 ngày) |

### 3. Ví Dụ Sử Dụng

**Scenario 1: Xem nhanh (Demo/Offline)**
```
1. Để nút satellite ở chế độ outline (tắt)
2. Bấm "Tải NDVI" → Dữ liệu hiện ngay
3. Kéo map tự do, không cần internet
```

**Scenario 2: Kiểm tra thực tế (Production/Real data)**
```
1. Bấm nút satellite để bật (icon filled)
2. Legend sẽ hiển thị "NDVI - Sentinel-2" và "Real Satellite Data"
3. Kéo map đến khu vực cần xem (ví dụ: Đồng bằng sông Cửu Long)
4. Chờ 2-5 giây để ảnh vệ tinh tải về
5. Zoom in/out tự do - dữ liệu tải tự động
```

## 🌍 Khu Vực Hỗ Trợ

**Sentinel-2 phủ toàn cầu**, bạn có thể xem NDVI ở bất cứ đâu:
- ✅ Việt Nam (mọi tỉnh thành)
- ✅ Đông Nam Á
- ✅ Châu Á, Châu Âu, Châu Mỹ, Châu Phi
- ✅ Mọi vùng đất có cây xanh

**Không hỗ trợ:**
- ❌ Biển khơi (chỉ có nước)
- ❌ Sa mạc hoàn toàn (không có thực vật)

## 🎨 Hiểu Màu Sắc NDVI

Khi bật Sentinel Hub, bạn sẽ thấy các màu sắc này:

| Màu | Giá trị NDVI | Ý Nghĩa |
|-----|--------------|---------|
| 🔴 Đỏ đậm | -0.2 → 0.0 | Nước, đất trống, đá |
| 🟠 Cam | 0.0 → 0.2 | Đất cằn, thực vật rất thưa |
| 🟡 Vàng | 0.2 → 0.4 | Cỏ khô, cây non |
| 🟢 Xanh nhạt | 0.4 → 0.6 | Cây trồng khỏe mạnh |
| 🟩 Xanh đậm | 0.6 → 0.9 | Rừng rậm, cây rất khỏe |

## ⚙️ Kỹ Thuật (Cho Dev)

### API Endpoint
```
https://services.sentinel-hub.com/ogc/wms/fcb85faa-aca6-4569-b895-f59514ab18f1
```

### Parameters
```yaml
SERVICE: WMS
REQUEST: GetMap
VERSION: 1.3.0
LAYERS: 3_NDVI
MAXCC: 20          # Lọc mây 20%
TIME: 2024-01-01/2024-12-31
FORMAT: image/png
WIDTH: 256
HEIGHT: 256
CRS: EPSG:3857     # Web Mercator
```

### Code Integration
```dart
// File: lib/services/sentinel_hub_service.dart
final _sentinelService = SentinelHubService();

// In flutter_map:
TileLayer(
  wmsOptions: WMSTileLayerOptions(
    baseUrl: 'https://services.sentinel-hub.com/ogc/wms/${_sentinelService.instanceId}',
    layers: [_sentinelService.layerName],
    otherParameters: {
      'maxcc': '20',
      'time': '2024-01-01/2024-12-31',
    },
  ),
)
```

## 🔐 Bảo Mật

**Instance ID đã được nhúng vào code** (`fcb85faa-aca6-4569-b895-f59514ab18f1`)

⚠️ **Lưu ý:**
- ID này là **Public Instance** của Sentinel Hub
- Chỉ dùng cho **Development/Testing**
- Nếu deploy lên Production, cần:
  1. Tạo OAuth authentication
  2. Giấu Instance ID trong environment variables
  3. Sử dụng Backend proxy để bảo vệ API key

## 📊 Giới Hạn Sử Dụng

### Sentinel Hub Trial (30 ngày miễn phí):
- **Processing Units**: 30,000 PU/tháng
- Mỗi request ảnh 256x256: ~1-2 PU
- ➡️ Khoảng **15,000 - 30,000 requests/tháng**

### Khuyến nghị:
- Development: Thoải mái test
- Demo: OK cho 10-50 người dùng đồng thời
- Production: Cần upgrade plan hoặc cache ảnh

## 🐛 Xử Lý Lỗi

### Lỗi thường gặp:

**1. Màn hình đen/trắng:**
```
→ Khu vực đó có quá nhiều mây hoặc không có dữ liệu
→ Giải pháp: Di chuyển map sang vùng khác
```

**2. "Timeout" hoặc tải chậm:**
```
→ Kết nối internet yếu
→ Server Sentinel Hub đang bận
→ Giải pháp: Chờ 30s hoặc reload app
```

**3. Ảnh bị vỡ (pixelated):**
```
→ Zoom quá sâu (>17-18)
→ Sentinel-2 chỉ có 10m/pixel
→ Giải pháp: Zoom out một chút
```

## 🔄 Cập Nhật Dữ Liệu

Sentinel-2 có **2 vệ tinh** (A & B) quay quanh Trái Đất:
- Chu kỳ: **5 ngày/lần chụp** cho cùng một khu vực
- Dữ liệu mới nhất: Trễ khoảng **2-3 ngày** so với thực tế

➡️ **Ví dụ:** Nếu hôm nay là 22/11/2024, ảnh mới nhất sẽ là từ ngày 19-20/11/2024.

## 📚 Tài Liệu Tham Khảo

- [Sentinel Hub Documentation](https://docs.sentinel-hub.com/)
- [Sentinel-2 Satellite Info](https://sentinel.esa.int/web/sentinel/missions/sentinel-2)
- [NDVI Theory (NASA)](https://earthobservatory.nasa.gov/features/MeasuringVegetation/measuring_vegetation_2.php)

---

**Tóm tắt:** Bạn đã tích hợp thành công Sentinel-2! Chỉ cần bấm nút 📡 là có ảnh vệ tinh thật trên toàn thế giới! 🌍✨

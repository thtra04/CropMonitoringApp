# Hướng dẫn Cài đặt và Sử dụng MongoDB

## 📌 Bạn đã có MongoDB Compass rồi!

Tôi thấy bạn đã cài **MongoDB Compass** (công cụ GUI để quản lý MongoDB). Tuy nhiên, để sử dụng được, bạn cần cài thêm **MongoDB Server**.

---

## 🚀 Cách 1: Sử dụng MongoDB Atlas (Cloud - MIỄN PHÍ - KHUYẾN NGHỊ)

### Ưu điểm:
- ✅ Không cần cài đặt gì thêm
- ✅ Miễn phí 512MB lưu trữ
- ✅ Truy cập từ mọi nơi
- ✅ Tự động backup

### Các bước:

1. **Đăng ký MongoDB Atlas**
   - Truy cập: https://www.mongodb.com/cloud/atlas/register
   - Đăng ký tài khoản miễn phí (có thể dùng Google để đăng ký nhanh)

2. **Tạo Cluster miễn phí**
   - Sau khi đăng nhập, nhấn "Build a Database"
   - Chọn **FREE** (M0 Sandbox)
   - Chọn Provider: **AWS** hoặc **Google Cloud**
   - Chọn Region: **Singapore** (gần Việt Nam nhất)
   - Cluster Name: `crop-monitoring`
   - Nhấn "Create Cluster"

3. **Tạo Database User**
   - Trong mục Security → Database Access
   - Nhấn "Add New Database User"
   - Username: `admin`
   - Password: Tạo mật khẩu mạnh (ví dụ: `Admin@12345`)
   - Database User Privileges: **Read and write to any database**
   - Nhấn "Add User"

4. **Cho phép kết nối từ mọi IP**
   - Trong mục Security → Network Access
   - Nhấn "Add IP Address"
   - Chọn "Allow Access from Anywhere" (0.0.0.0/0)
   - Nhấn "Confirm"

5. **Lấy Connection String**
   - Quay lại Database → Nhấn "Connect" 
   - Chọn "Connect your application"
   - Chọn Driver: **Dart** (hoặc **Node.js** nếu không có)
   - Copy connection string, ví dụ:
     ```
     mongodb+srv://admin:<password>@crop-monitoring.xxxxx.mongodb.net/?retryWrites=true&w=majority
     ```
   - **Thay `<password>` bằng mật khẩu bạn đã tạo ở bước 3**

6. **Cập nhật Connection String trong App**
   - Mở file: `lib/services/mongodb_service.dart`
   - Tìm dòng 11:
     ```dart
     static const String _connectionString = 'mongodb://localhost:27017/crop_monitoring';
     ```
   - Thay bằng:
     ```dart
     static const String _connectionString = 'mongodb+srv://admin:Admin@12345@crop-monitoring.xxxxx.mongodb.net/crop_monitoring?retryWrites=true&w=majority';
     ```
   - **LƯU Ý**: Thay `Admin@12345` bằng mật khẩu thực của bạn, thay `xxxxx` bằng cluster ID thực

7. **Kết nối từ Compass**
   - Mở MongoDB Compass
   - Dán connection string vào ô "New Connection"
   - Nhấn "Connect"
   - Bạn sẽ thấy database `crop_monitoring` xuất hiện!

---

## 🖥️ Cách 2: Cài MongoDB Server trên máy (Local)

### Ưu điểm:
- ✅ Hoạt động offline
- ✅ Không giới hạn dung lượng
- ✅ Tốc độ nhanh

### Nhược điểm:
- ❌ Phải cài đặt thêm phần mềm
- ❌ Chỉ dùng được trên máy cài

### Các bước:

1. **Download MongoDB Community Server**
   - Truy cập: https://www.mongodb.com/try/download/community
   - Version: 8.0.4 (Current)
   - Platform: Windows
   - Package: msi
   - Nhấn "Download"

2. **Cài đặt MongoDB**
   - Chạy file `.msi` vừa tải
   - Chọn "Complete" installation
   - **QUAN TRỌNG**: Tick vào "Install MongoDB as a Service"
   - Tick "Install MongoDB Compass" (nhưng bạn đã có rồi nên có thể bỏ tick)
   - Nhấn "Next" và "Install"

3. **Tạo thư mục lưu trữ dữ liệu**
   - Mở PowerShell với quyền Admin
   - Chạy lệnh:
     ```powershell
     New-Item -Path "C:\data\db" -ItemType Directory -Force
     ```

4. **Chạy MongoDB**
   - MongoDB sẽ tự động chạy như Windows Service
   - Hoặc chạy thủ công bằng lệnh:
     ```powershell
     mongod --dbpath C:\data\db
     ```

5. **Kiểm tra MongoDB đang chạy**
   - Mở PowerShell mới
   - Chạy:
     ```powershell
     mongosh
     ```
   - Nếu thấy dòng `test>` là thành công!

6. **Kết nối từ Compass**
   - Mở MongoDB Compass
   - Connection String: `mongodb://localhost:27017`
   - Nhấn "Connect"

7. **Connection String cho App**
   - Dùng mặc định trong code:
     ```dart
     static const String _connectionString = 'mongodb://localhost:27017/crop_monitoring';
     ```
   - **KHÔNG CẦN SỬA GÌ** nếu dùng Local!

---

## 📱 Sử dụng MongoDB trong App

### 1. Chạy App
```powershell
flutter run
```

### 2. Truy cập MongoDB Test
- Mở app
- Nhấn vào nút **"MongoDB Database"** (màu xanh ngọc)
- Màn hình kiểm tra MongoDB sẽ hiển thị

### 3. Test các chức năng

#### a. Kiểm tra kết nối
- Nhấn nút **"Kiểm tra kết nối"**
- Nếu thành công: `✅ Đã kết nối MongoDB`
- Nếu lỗi: Xem phần Xử lý lỗi bên dưới

#### b. Tạo dữ liệu test
- Nhấn **"Tạo vụ mùa"** → Tạo vụ mùa mẫu
- Nhấn **"Tạo ruộng"** → Tạo ruộng mẫu
- Kiểm tra trong MongoDB Compass:
  - Database: `crop_monitoring`
  - Collections: `crops`, `fields`

#### c. Đọc dữ liệu
- Nhấn **"Xem vụ mùa"** → Hiển thị danh sách vụ mùa
- Nhấn **"Xem ruộng"** → Hiển thị danh sách ruộng và tổng diện tích

#### d. Xóa dữ liệu test
- Nhấn **"Xóa test"** → Xóa toàn bộ dữ liệu test

### 4. Xem dữ liệu trong Compass
- Mở MongoDB Compass
- Expand `crop_monitoring` database
- Xem các collections:
  - `crops`: Vụ mùa
  - `fields`: Ruộng đất
  - `ndvi_data`: Dữ liệu NDVI (sẽ có sau khi dùng bản đồ)
  - `users`: Người dùng
  - `weather_history`: Lịch sử thời tiết

---

## 🔧 Xử lý Lỗi Thường Gặp

### ❌ Lỗi: "MongoDB connection error"

**Nguyên nhân**: MongoDB server chưa chạy

**Giải quyết**:

#### Nếu dùng **MongoDB Atlas**:
1. Kiểm tra connection string có đúng không
2. Kiểm tra password có đặc biệt ký tự → Cần URL encode
   - Ví dụ: `Admin@123` → `Admin%40123`
3. Kiểm tra Network Access đã cho phép 0.0.0.0/0 chưa

#### Nếu dùng **MongoDB Local**:
1. Kiểm tra MongoDB Service:
   ```powershell
   Get-Service MongoDB
   ```
   - Nếu Status = Stopped:
     ```powershell
     Start-Service MongoDB
     ```

2. Hoặc chạy thủ công:
   ```powershell
   mongod --dbpath C:\data\db
   ```

3. Test kết nối:
   ```powershell
   mongosh
   ```

### ❌ Lỗi: "mongod : The term 'mongod' is not recognized"

**Nguyên nhân**: MongoDB chưa được thêm vào PATH

**Giải quyết**:
1. Thêm MongoDB vào PATH:
   - Mở "Environment Variables"
   - Edit "Path" variable
   - Thêm: `C:\Program Files\MongoDB\Server\8.0\bin`
   - Khởi động lại PowerShell

2. Hoặc dùng đường dẫn đầy đủ:
   ```powershell
   & "C:\Program Files\MongoDB\Server\8.0\bin\mongod.exe" --dbpath C:\data\db
   ```

### ❌ Lỗi: "Exception: Data directory C:\data\db not found"

**Giải quyết**:
```powershell
New-Item -Path "C:\data\db" -ItemType Directory -Force
mongod --dbpath C:\data\db
```

---

## 📊 Cấu trúc Database

### Database: `crop_monitoring`

#### Collection: `crops`
```javascript
{
  _id: ObjectId,
  userId: String,
  name: String,
  cropType: String,
  variety: String,
  area: Number,
  plantingDate: ISODate,
  expectedHarvestDate: ISODate,
  status: String, // 'active', 'harvested'
  expenses: Array,
  tasks: Array,
  images: Array,
  createdAt: ISODate,
  updatedAt: ISODate
}
```

#### Collection: `fields`
```javascript
{
  _id: ObjectId,
  userId: String,
  name: String,
  coordinates: [
    { lat: Number, lng: Number }
  ],
  area: Number, // hectares
  cropType: String,
  createdAt: ISODate,
  updatedAt: ISODate
}
```

#### Collection: `ndvi_data`
```javascript
{
  _id: ObjectId,
  fieldId: String,
  ndviValue: Number, // -1.0 to 1.0
  date: ISODate,
  latitude: Number,
  longitude: Number,
  satelliteSource: String,
  metadata: Object
}
```

---

## 🎯 Bước tiếp theo

1. ✅ Chọn **Cách 1** (MongoDB Atlas - khuyến nghị) hoặc **Cách 2** (Local)
2. ✅ Cập nhật connection string trong `lib/services/mongodb_service.dart`
3. ✅ Chạy app và test kết nối
4. ✅ Tích hợp MongoDB vào các màn hình chính

---

## 💡 Tips

### Bảo mật
- **KHÔNG** commit connection string có password lên Git
- Dùng environment variables hoặc config file riêng
- Với production: Tạo user riêng với quyền hạn chế

### Performance
- Indexes đã được tự động tạo khi khởi động app
- NDVI data sẽ tự động xóa dữ liệu cũ hơn 90 ngày

### Backup (chỉ Local)
```powershell
mongodump --db=crop_monitoring --out=C:\backup\
```

### Restore (chỉ Local)
```powershell
mongorestore --db=crop_monitoring C:\backup\crop_monitoring\
```

---

## 📞 Cần trợ giúp?

Nếu gặp lỗi, hãy:
1. Kiểm tra nhật ký trong app (màn hình MongoDB Test)
2. Xem logs trong MongoDB Compass
3. Check PowerShell output nếu chạy mongod thủ công

**Khuyến nghị**: Dùng MongoDB Atlas (Cloud) để đơn giản và không lo cài đặt!

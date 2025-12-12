import '../models/daily_weather.dart';
import '../models/hourly_weather.dart';
import '../models/crop.dart';

class RecommendationService {
  static List<String> generateAdvice({
    required DailyWeather daily,
    required List<HourlyWeather> hourly,
    Crop? crop,
    String? cropType,
  }) {
    List<String> advice = [];

    // 0. Cảnh báo nguy hiểm (Critical Warnings) - Ưu tiên cao nhất
    if (daily.riverDischarge != null && daily.riverDischarge! > 300) {
      advice.add('🌊 CẢNH BÁO LŨ: Lưu lượng nước sông cao (${daily.riverDischarge} m³/s). Nguy cơ ngập lụt vùng trũng thấp.');
    }

    if (daily.weatherCode >= 95) {
       advice.add('⛈️ CẢNH BÁO DÔNG SÉT: Hạn chế ra đồng, tìm nơi trú ẩn an toàn.');
    }

    if (daily.precipitationSum > 50) {
      advice.add('🌧️ CẢNH BÁO MƯA LỚN: Lượng mưa cao (${daily.precipitationSum} mm). Đề phòng ngập úng cục bộ.');
    }

    // 1. Phân tích dữ liệu cơ bản (Basic Analysis)
    double avgTemp = (daily.maxTemp + daily.minTemp) / 2;
    double maxHumidity = 0;
    double minHumidity = 100;
    double avgHumidity = 0;
    double avgDewPoint = 0;
    double avgSoilMoisture = 0;
    int soilMoistureCount = 0;
    bool hasRain = daily.precipitationSum > 0;
    
    if (hourly.isNotEmpty) {
      // Tính toán độ ẩm từ dữ liệu hàng giờ
      for (var h in hourly) {
        if (h.humidity > maxHumidity) maxHumidity = h.humidity.toDouble();
        if (h.humidity < minHumidity) minHumidity = h.humidity.toDouble();
        avgHumidity += h.humidity;
        if (h.dewPoint != null) avgDewPoint += h.dewPoint!;
        if (h.soilMoisture != null) {
          avgSoilMoisture += h.soilMoisture!;
          soilMoistureCount++;
        }
      }
      avgHumidity /= hourly.length;
      avgDewPoint /= hourly.length;
      if (soilMoistureCount > 0) avgSoilMoisture /= soilMoistureCount;
    } else {
      // Giá trị mặc định nếu không có dữ liệu giờ
      avgHumidity = 70; 
      maxHumidity = 80;
    }

    // 2. Khuyến cáo chung về thời tiết (General Weather Advice) - Đồng bộ với Home Screen
    // Temperature
    if (daily.maxTemp > 35) {
      advice.add('🔥 Nhiệt độ cao (>35°C): Cần tưới nước thường xuyên để giữ ẩm, tránh bón phân vào buổi trưa nắng gắt.');
    } else if (daily.minTemp < 15) {
      advice.add('❄️ Nhiệt độ thấp (<15°C): Hạn chế tưới nước vào chiều tối, có thể ủ gốc để giữ ấm cho cây.');
    }

    // Humidity
    if (avgHumidity > 85) {
      advice.add('💧 Độ ẩm cao (>85%): Nguy cơ nấm bệnh cao. Cần thăm đồng thường xuyên, tỉa cành tạo độ thông thoáng.');
    } else if (avgHumidity < 40) {
      advice.add('🌵 Độ ẩm thấp (<40%): Cây dễ mất nước. Cần tưới đủ nước và có biện pháp che phủ đất.');
    }

    // Wind
    if (daily.maxWindSpeed > 20) {
      advice.add('💨 Gió mạnh (>20km/h): Cần chằng chống cây trồng, hạn chế phun thuốc vì dễ bị bay hơi.');
    }

    // Rain
    if (daily.precipitationSum > 5) {
      advice.add('🌧️ Dự báo có mưa (${daily.precipitationSum}mm): Nên hoãn bón phân và phun thuốc. Kiểm tra hệ thống thoát nước.');
    }

    // Soil Moisture
    if (avgSoilMoisture > 0) {
      if (avgSoilMoisture < 0.2) {
        advice.add('🌱 Độ ẩm đất thấp (<0.2): Đất khô, cần tưới nước ngay để đảm bảo cây sinh trưởng.');
      } else if (avgSoilMoisture > 0.4) {
        advice.add('🌊 Độ ẩm đất cao (>0.4): Đất ướt, hạn chế tưới và kiểm tra thoát nước.');
      }
    }

    // 3. Khuyến cáo theo loại cây trồng (Crop Specific Advice)
    if (crop != null) {
      advice.addAll(_getCropSpecificAdvice(crop, daily, avgTemp, hasRain, avgSoilMoisture));
    } else if (cropType != null) {
      advice.addAll(_getCropTypeAdvice(cropType, daily, avgTemp, hasRain, avgSoilMoisture));
    } else {
      // Khuyến cáo chung nếu không chọn cây
      if (hasRain && daily.precipitationSum > 20 && daily.precipitationSum <= 50) { // Chỉ hiện nếu chưa có cảnh báo mưa lớn
        advice.add('🌧️ Mưa vừa: Khơi thông dòng chảy.');
      }
    }

    // 4. Dự báo sâu bệnh (Pest & Disease Prediction)
    if (avgHumidity > 85 && avgTemp >= 25 && avgTemp <= 30) {
      advice.add('🦠 Nguy cơ cao bệnh đạo ôn, khô vằn do ẩm độ cao (>85%) và nhiệt độ ấm.');
    } else if (avgDewPoint > 24) {
      advice.add('🦠 Điểm sương cao (>24°C): Nguy cơ bùng phát nấm bệnh cực cao. Kiểm tra đồng ruộng thường xuyên.');
    }
    
    if (avgHumidity < 60 && avgTemp > 32) {
      advice.add('🐛 Trời nóng khô (ẩm độ <60%): Đề phòng bọ trĩ, nhện đỏ bùng phát.');
    }

    if (hasRain && avgHumidity > 90) {
      advice.add('🍄 Độ ẩm bão hòa: Cảnh báo bệnh thối nhũn trên rau màu.');
    }

    if (advice.isEmpty) {
      advice.add('✅ Thời tiết thuận lợi cho canh tác.');
    }

    return advice;
  }

  static List<String> _getCropSpecificAdvice(Crop crop, DailyWeather daily, double avgTemp, bool hasRain, double avgSoilMoisture) {
    List<String> cropAdvice = [];
    String name = crop.name.toLowerCase();
    String type = crop.type;
    
    // Tính tuổi cây
    final days = DateTime.now().difference(crop.plantingDate).inDays;
    
    // --- LÚA ---
    if (type == 'Lúa' || name.contains('lúa')) {
      // 1. Theo giai đoạn sinh trưởng
      if (days <= 10) { // Mạ
        if (daily.minTemp < 20) cropAdvice.add('🌾 Lúa (Mạ): Trời lạnh, che phủ nilon hoặc tro bếp giữ ấm cho mạ.');
        if (hasRain) cropAdvice.add('🌾 Lúa (Mạ): Mưa lớn có thể làm trôi mạ, cần tháo nước kịp thời.');
      } else if (days <= 40) { // Đẻ nhánh
        if (daily.maxTemp > 35) cropAdvice.add('🌾 Lúa (Đẻ nhánh): Nắng nóng, duy trì mực nước 3-5cm để điều hòa nhiệt độ.');
        if (avgTemp < 20) cropAdvice.add('🌾 Lúa (Đẻ nhánh): Trời lạnh, giữ nước cao để giữ ấm, giúp lúa đẻ nhánh tốt.');
      } else if (days <= 60) { // Làm đòng
        if (hasRain) cropAdvice.add('🌾 Lúa (Làm đòng): Mưa nhiều dễ phát sinh đạo ôn, cần thăm đồng thường xuyên.');
      } else if (days <= 80) { // Trổ bông
        if (hasRain) cropAdvice.add('⚠️ Lúa (Trổ bông): Mưa vào thời điểm này rất nguy hiểm, gây lem lép hạt. Hạn chế tác động.');
        if (daily.maxWindSpeed > 15) cropAdvice.add('⚠️ Lúa (Trổ bông): Gió mạnh làm tăng tỷ lệ hạt lép, cần giữ mực nước hợp lý.');
      } else { // Chín
        if (hasRain) cropAdvice.add('🌾 Lúa (Chín): Mưa gây đổ ngã và nảy mầm trên bông. Tranh thủ thu hoạch nếu lúa đã chín >85%.');
      }

      // 2. Theo điều kiện bất lợi chung
      if (daily.maxWindSpeed > 40 && days > 60) {
        cropAdvice.add('🌾 Cảnh báo: Gió lớn nguy cơ gây đổ ngã lúa giai đoạn cuối. Tháo cạn nước để cứng đất.');
      }
    } 
    
    // --- RAU MÀU ---
    else if (type == 'Rau màu' || name.contains('rau') || name.contains('cải')) {
      if (hasRain) {
        cropAdvice.add('🥬 Rau màu: Mưa dễ gây dập nát và thối nhũn. Cần che chắn hoặc khơi rãnh thoát nước ngay.');
      }
      if (daily.maxTemp > 35) {
        cropAdvice.add('🥬 Rau màu: Nắng gắt gây héo rũ. Nên tưới vào sáng sớm và chiều mát, che lưới đen.');
      }
      if (avgSoilMoisture > 0 && avgSoilMoisture < 0.15) {
        cropAdvice.add('🥬 Rau màu: Đất quá khô. Cây rau rất mẫn cảm, cần tưới ngay.');
      }
      if (days < 15 && daily.maxWindSpeed > 20) {
        cropAdvice.add('🥬 Rau màu (Cây con): Gió mạnh dễ làm gãy đổ cây con. Cần chắn gió.');
      }
    }

    // --- CÂY ĂN QUẢ ---
    else if (type == 'Cây ăn quả') {
      if (days > 365 * 2) { // Cây trưởng thành
         if (daily.maxWindSpeed > 40) cropAdvice.add('🍎 Cây ăn quả: Gió bão. Cần cắt tỉa cành, chằng chống cây để tránh gãy đổ.');
         if (hasRain && daily.precipitationSum > 50) cropAdvice.add('🍎 Cây ăn quả: Mưa lớn gây ngập úng cục bộ. Khơi thông mương vườn.');
      } else { // Cây con
         if (daily.maxTemp > 35) cropAdvice.add('🍎 Cây con: Nắng nóng gay gắt. Cần tủ gốc và tưới đủ ẩm.');
      }
    }

    return cropAdvice;
  }

  static List<String> _getCropTypeAdvice(String type, DailyWeather daily, double avgTemp, bool hasRain, double avgSoilMoisture) {
    List<String> advice = [];
    bool isFloodRisk = daily.riverDischarge != null && daily.riverDischarge! > 300;
    
    switch (type) {
      case 'Lúa':
        if (isFloodRisk) advice.add('🌾 Lúa: Cảnh báo lũ, kiểm tra đê bao, cống thoát nước.');
        if (daily.maxWindSpeed > 40) advice.add('🌾 Lúa: Gió lớn, giữ mực nước ruộng cao để hạn chế đổ ngã.');
        if (hasRain && daily.precipitationSum > 50) advice.add('🌾 Lúa: Mưa lớn, ngưng bón phân, tháo nước đệm.');
        if (daily.minTemp < 20) advice.add('🌾 Lúa: Trời lạnh (<20°C), giữ nước ấm chân, không bón đạm.');
        if (daily.maxTemp > 35) advice.add('🌾 Lúa: Nắng nóng (>35°C), bổ sung nước để điều hòa nhiệt độ ruộng.');
        if (daily.evapotranspiration != null && daily.evapotranspiration! > 6) {
           advice.add('🌾 Lúa: Bốc hơi mạnh, cần bơm nước bù vào ruộng ngay.');
        }
        if (avgSoilMoisture > 0 && avgSoilMoisture < 0.3) advice.add('🌾 Lúa: Độ ẩm đất thấp, cần tưới bổ sung.');
        break;
        
      case 'Rau màu':
        if (isFloodRisk) advice.add('🥬 Rau màu: Nguy cơ ngập úng cao, khơi thông rãnh thoát nước ngay lập tức.');
        if (hasRain) advice.add('🥬 Rau màu: Mưa nhiều, lên luống cao, che phủ nilon tránh dập nát.');
        if (daily.uvIndex > 8) advice.add('🥬 Rau màu: Nắng gắt (UV cao), tưới phun sương, che lưới đen giảm nhiệt.');
        if (daily.maxWindSpeed > 30) advice.add('🥬 Rau màu: Gió mạnh, chằng chống giàn leo, chắn gió cho cây con.');
        if (daily.precipitationProbability > 80) advice.add('🥬 Rau màu: Nguy cơ nấm bệnh cao, phun phòng thuốc sinh học.');
        if (avgSoilMoisture > 0 && avgSoilMoisture < 0.2) advice.add('🥬 Rau màu: Đất khô hạn, tưới nước vào sáng sớm hoặc chiều mát.');
        break;
        
      case 'Cây ăn quả':
        if (isFloodRisk) advice.add('🍎 Cây ăn quả: Nguy cơ ngập gốc, chuẩn bị máy bơm, vun gốc cao.');
        if (daily.maxWindSpeed > 50) advice.add('🍎 Cây ăn quả: Gió giật mạnh, cắt tỉa cành, chằng chống cây để tránh gãy đổ.');
        if (hasRain && daily.precipitationSum > 30) advice.add('🍎 Cây ăn quả: Mưa nhiều, khơi rãnh thoát nước, quét vôi gốc phòng nấm bệnh.');
        if (daily.maxTemp > 35) advice.add('🍎 Cây ăn quả: Nắng nóng (>35°C), tủ gốc giữ ẩm, tưới nước đầy đủ.');
        if (daily.minTemp < 15) advice.add('🍎 Cây ăn quả: Rét đậm (<15°C), ủ ấm gốc, không tỉa cành lúc này.');
        if (avgSoilMoisture > 0 && avgSoilMoisture < 0.25) advice.add('🍎 Cây ăn quả: Thiếu nước, tưới đẫm vùng rễ.');
        break;
        
      case 'Cây công nghiệp':
        if (hasRain && daily.precipitationSum > 50) advice.add('☕ Cây công nghiệp (Cà phê/Tiêu): Mưa lớn, kiểm tra rệp sáp, tuyến trùng rễ.');
        if (daily.maxTemp > 35 && !hasRain) advice.add('☕ Cây công nghiệp: Khô hạn, tưới nước tiết kiệm, tủ gốc.');
        if (daily.maxWindSpeed > 40) advice.add('☕ Cây công nghiệp: Gió mạnh, trồng cây che bóng tạm thời.');
        if (avgSoilMoisture > 0 && avgSoilMoisture < 0.2) advice.add('☕ Cây công nghiệp: Đất khô, tưới nước kết hợp bón phân hòa tan.');
        break;
        
      default:
        if (hasRain) advice.add('🌧️ Mưa: Chú ý thoát nước.');
    }
    
    return advice;
  }

  static List<String> generateTimeBasedAdvice(Crop crop) {
    List<String> advice = [];
    final days = DateTime.now().difference(crop.plantingDate).inDays;
    final progress = days / crop.durationDays;

    if (crop.isHarvested) {
      advice.add('✅ Vụ mùa đã kết thúc. Hãy vệ sinh đồng ruộng để chuẩn bị cho vụ tiếp theo.');
      return advice;
    }

    if (days < 0) {
      advice.add('🌱 Chưa đến ngày gieo trồng. Hãy chuẩn bị đất và giống.');
      return advice;
    }

    if (crop.type == 'Lúa') {
      if (days <= 10) {
        advice.add('🌱 Giai đoạn mạ (0-10 ngày): Giữ nước nông, phòng ốc bươu vàng.');
      } else if (days <= 25) {
        advice.add('🌿 Giai đoạn đẻ nhánh (11-25 ngày): Bón phân thúc lần 1, duy trì mực nước 3-5cm.');
      } else if (days <= 45) {
        advice.add('🌿 Giai đoạn đẻ nhánh rộ (26-45 ngày): Tỉa dặm, bón phân thúc lần 2. Phòng bệnh đạo ôn.');
      } else if (days <= 60) {
        advice.add('🌾 Giai đoạn làm đòng (46-60 ngày): Bón đón đòng, giữ nước, phòng sâu cuốn lá.');
      } else if (days <= 80) {
        advice.add('🌾 Giai đoạn trổ bông (61-80 ngày): Phun phòng lem lép hạt, giữ ẩm cho lúa trổ đều.');
      } else {
        advice.add('🌾 Giai đoạn chín (80+ ngày): Rút nước trước thu hoạch 10 ngày để đất cứng, dễ thu hoạch.');
      }
    } else if (crop.type == 'Rau màu') {
      if (progress < 0.2) {
        advice.add('🌱 Giai đoạn cây con: Tưới nước nhẹ, che nắng nếu cần.');
      } else if (progress < 0.5) {
        advice.add('🌿 Giai đoạn phát triển thân lá: Bón phân đạm, vun gốc.');
      } else if (progress < 0.8) {
        advice.add('🌸 Giai đoạn ra hoa/tạo củ: Tăng cường Kali, tưới đủ ẩm.');
      } else {
        advice.add('🧺 Giai đoạn thu hoạch: Ngưng phun thuốc BVTV trước 7-10 ngày.');
      }
    } else {
      // Generic advice
      if (progress < 0.3) {
        advice.add('🌱 Giai đoạn đầu: Chăm sóc cây con, phòng trừ sâu bệnh.');
      } else if (progress < 0.7) {
        advice.add('🌿 Giai đoạn phát triển mạnh: Bón phân cân đối, tỉa cành tạo tán.');
      } else {
        advice.add('🧺 Giai đoạn cuối: Chuẩn bị thu hoạch, ngưng bón phân hóa học.');
      }
    }

    return advice;
  }
}

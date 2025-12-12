import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart' as mime;
import '../models/crop.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? imagePath;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.imagePath,
  });
}

class AIService {
  // ⚠️ API KEY REMOVED - Now using LOCAL ML MODEL for yield prediction
  // See: LocalYieldService for offline predictions
  // AI service is still available for chat features if needed
  
  // static const String _baseUrl = 'https://gpt1.shupremium.com/v1';
  // static const String _apiKey = 'REMOVED_FOR_SECURITY';
  // static const String _model = 'claude-sonnet-4-5-20250929-thinking';
  
  // Temporary keys for chat feature only (not used in yield prediction anymore)
  static const String _baseUrl = '';  // Leave empty to disable
  static const String _apiKey = '';  // Leave empty to disable
  static const String _model = '';

  Future<String> sendMessage(String message, {File? image, Crop? crop, String? systemInstruction}) async {
    // Check if API is configured
    if (_baseUrl.isEmpty || _apiKey.isEmpty) {
      throw Exception('AI API không khả dụng. Ứng dụng đang sử dụng mô hình ML offline để dự đoán năng suất.');
    }
    
    final url = Uri.parse('$_baseUrl/chat/completions');
    
    String systemPrompt = systemInstruction ?? """Bạn là một chuyên gia nông nghiệp AI (Trợ lý Canh tác) giàu kinh nghiệm.
Nhiệm vụ của bạn là giúp bà con nông dân chẩn đoán sâu bệnh, tư vấn kỹ thuật canh tác và đề xuất giải pháp xử lý (thuốc, phân bón).
Phong cách trả lời:
- Tự nhiên, thân thiện, như một người bạn đồng hành.
- Tránh dùng quá nhiều ký tự định dạng (như dấu sao, gạch đầu dòng) nếu không cần thiết. Hãy viết thành đoạn văn mạch lạc, dễ đọc.
- Tập trung vào giải pháp thực tế.
- Luôn trả lời bằng Tiếng Việt.""";

    if (crop != null && systemInstruction == null) {
      systemPrompt += """
\n\nThông tin cây trồng hiện tại của bà con:
- Tên cây: ${crop.name}
- Loại: ${crop.type}
- Giống: ${crop.variety}
- Ngày gieo: ${crop.plantingDate.toString().split(' ')[0]}
- Giai đoạn: ${crop.currentStage}
- Diện tích: ${crop.area} ha
Hãy sử dụng thông tin này để tư vấn chính xác hơn.""";
    }

    List<Map<String, dynamic>> messages = [
      {
        "role": "system",
        "content": systemPrompt
      }
    ];
    
    if (image != null) {
      var bytes = await image.readAsBytes();
      
      // Giảm kích thước ảnh nếu quá lớn (> 1MB) để tiết kiệm token
      if (bytes.length > 1024 * 1024) {
        // For now, just limit to first 1MB
        debugPrint('Warning: Image size is ${(bytes.length / 1024 / 1024).toStringAsFixed(2)}MB, may consume more tokens');
      }
      
      final base64Image = base64Encode(bytes);
      final mimeType = mime.lookupMimeType(image.path) ?? 'image/jpeg';
      
      messages.add({
        "role": "user",
        "content": [
          {
            "type": "text",
            "text": message.isEmpty ? "Hãy phân tích hình ảnh này và cho tôi biết cây trồng đang gặp vấn đề gì, cách xử lý (thuốc, phân bón) phù hợp." : message
          },
          {
            "type": "image_url",
            "image_url": {
              "url": "data:$mimeType;base64,$base64Image"
            }
          }
        ]
      });
    } else {
      messages.add({
        "role": "user",
        "content": message
      });
    }

    final body = jsonEncode({
      "model": _model,
      "messages": messages,
    });

    int maxRetries = 3;
    for (int i = 0; i < maxRetries; i++) {
      try {
        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_apiKey',
          },
          body: body,
        ).timeout(const Duration(seconds: 120));

        if (response.statusCode == 200) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          return data['choices'][0]['message']['content'];
        } else if (response.statusCode == 503 || response.statusCode == 429 || response.statusCode == 403) {
          if (i == maxRetries - 1) {
            // Xử lý lỗi quota cụ thể
            if (response.body.contains('quota')) {
              throw Exception('Hết quota API. Vui lòng thử lại sau hoặc nâng cấp gói dịch vụ.');
            }
            throw Exception('Server overloaded. Please try again later.');
          }
          await Future.delayed(Duration(seconds: 2 * (i + 1))); // Exponential backoff
          continue;
        } else {
          throw Exception('Failed to load response: ${response.statusCode} - ${response.body}');
        }
      } catch (e) {
        if (i == maxRetries - 1) rethrow;
        await Future.delayed(Duration(seconds: 2 * (i + 1)));
      }
    }
    throw Exception('Failed to connect to AI service after multiple attempts.');
  }
}

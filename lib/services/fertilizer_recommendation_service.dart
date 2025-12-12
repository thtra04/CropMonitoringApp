import '../models/crop.dart';

class FertilizerRecommendationService {
  static List<Map<String, dynamic>> getRecommendations(Crop crop) {
    List<Map<String, dynamic>> events = [];
    DateTime start = crop.plantingDate;

    if (crop.type == 'Lúa') {
      // Lúa (Rice) Schedule
      events.add({
        'date': start.add(const Duration(days: 10)),
        'title': 'Bón lót (Đợt 1)',
        'description': 'Bón phân đạm và lân để kích thích ra rễ.',
        'type': 'Fertilizer_Rec'
      });
      events.add({
        'date': start.add(const Duration(days: 20)),
        'title': 'Bón thúc đẻ nhánh (Đợt 2)',
        'description': 'Bón đạm và kali giúp lúa đẻ nhánh khỏe.',
        'type': 'Fertilizer_Rec'
      });
      events.add({
        'date': start.add(const Duration(days: 45)),
        'title': 'Bón đón đòng (Đợt 3)',
        'description': 'Bón kali để nuôi hạt chắc.',
        'type': 'Fertilizer_Rec'
      });
    } else if (crop.type == 'Rau màu') {
      // Rau (Vegetables) - Every 10 days
      for (int i = 10; i < crop.durationDays; i += 10) {
        events.add({
          'date': start.add(Duration(days: i)),
          'title': 'Bón thúc định kỳ (Ngày $i)',
          'description': 'Bổ sung NPK để rau phát triển thân lá.',
          'type': 'Fertilizer_Rec'
        });
      }
    } else if (crop.type == 'Cây ăn quả') {
       events.add({
        'date': start.add(const Duration(days: 30)),
        'title': 'Bón thúc ra lộc',
        'description': 'Bón đạm cao.',
        'type': 'Fertilizer_Rec'
      });
       events.add({
        'date': start.add(const Duration(days: 90)),
        'title': 'Bón thúc ra hoa',
        'description': 'Bón lân và kali cao.',
        'type': 'Fertilizer_Rec'
      });
    }

    return events;
  }
}

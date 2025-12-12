import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/crop_service.dart';
import '../models/crop.dart';
import 'crop_detail_screen.dart';

class GlobalDiaryScreen extends StatefulWidget {
  const GlobalDiaryScreen({super.key});

  @override
  State<GlobalDiaryScreen> createState() => _GlobalDiaryScreenState();
}

class _GlobalDiaryScreenState extends State<GlobalDiaryScreen> {
  final Map<String, String> _taskTypeTranslations = {
    'Sowing': 'Gieo hạt',
    'Fertilizing': 'Bón phân',
    'Spraying': 'Phun thuốc',
    'Harvesting': 'Thu hoạch',
    'Other': 'Khác',
  };

  final Map<String, String> _expenseTypeTranslations = {
    'Seed': 'Giống',
    'Fertilizer': 'Phân bón',
    'Pesticide': 'Thuốc BVTV',
    'Labor': 'Nhân công',
    'Other': 'Khác',
  };

  @override
  Widget build(BuildContext context) {
    final cropService = Provider.of<CropService>(context);
    final crops = cropService.crops;

    // Aggregate all activities
    List<Map<String, dynamic>> allActivities = [];

    for (var crop in crops) {
      // Add Tasks
      for (var task in crop.tasks) {
        allActivities.add({
          'date': task.date,
          'activity': task.title,
          'details': _taskTypeTranslations[task.type] ?? task.type,
          'cost': task.cost,
          'isTask': true,
          'originalObject': task,
          'status': task.isCompleted,
          'type': task.type,
          'cropName': crop.name,
          'cropId': crop.id,
          'crop': crop,
        });
      }

      // Add Expenses
      for (var expense in crop.expenses) {
        allActivities.add({
          'date': expense.date,
          'activity': 'Chi phí: ${_expenseTypeTranslations[expense.type] ?? expense.type}',
          'details': expense.description,
          'cost': expense.amount,
          'isTask': false,
          'originalObject': expense,
          'status': true,
          'type': expense.type,
          'cropName': crop.name,
          'cropId': crop.id,
          'crop': crop,
        });
      }
    }

    // Sort by date descending (newest first)
    allActivities.sort((a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));

    // Group by Date
    Map<String, List<Map<String, dynamic>>> groupedActivities = {};
    for (var item in allActivities) {
      String dateKey = DateFormat('dd/MM/yyyy').format(item['date']);
      if (!groupedActivities.containsKey(dateKey)) {
        groupedActivities[dateKey] = [];
      }
      groupedActivities[dateKey]!.add(item);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhật ký Canh tác Toàn bộ'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Summary Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.purple.withValues(alpha: 0.1),
              border: Border(bottom: BorderSide(color: Colors.purple.withValues(alpha: 0.2))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tổng hợp hoạt động', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.purple)),
                    Text('${allActivities.length} hoạt động từ ${crops.length} vụ mùa', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ],
            ),
          ),
          
          // Timeline List
          Expanded(
            child: allActivities.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.history_edu, size: 64, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        Text('Chưa có nhật ký nào', style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: groupedActivities.keys.length,
                    itemBuilder: (context, index) {
                      String dateKey = groupedActivities.keys.elementAt(index);
                      List<Map<String, dynamic>> items = groupedActivities[dateKey]!;
                      
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Date Header
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12, top: 8),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 16, color: Colors.purple),
                                const SizedBox(width: 8),
                                Text(
                                  dateKey == DateFormat('dd/MM/yyyy').format(DateTime.now()) ? 'Hôm nay, $dateKey' : dateKey,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87),
                                ),
                              ],
                            ),
                          ),
                          // Timeline Items
                          ...items.map((item) => _buildTimelineItem(context, item)).toList(),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(BuildContext context, Map<String, dynamic> item) {
    final bool isTask = item['isTask'];
    final DateTime date = item['date'];
    final String timeStr = DateFormat('HH:mm').format(date);
    final double cost = item['cost'];
    final String cropName = item['cropName'];
    final Crop crop = item['crop'];

    Color itemColor = isTask ? Colors.blue : Colors.orange;
    IconData itemIcon = isTask ? Icons.assignment : Icons.monetization_on;

    if (isTask) {
      if (item['type'] == 'Harvesting') {
        itemColor = Colors.amber;
        itemIcon = Icons.agriculture;
      } else if (item['type'] == 'Fertilizing') {
        itemColor = Colors.brown;
        itemIcon = Icons.eco;
      } else if (item['type'] == 'Spraying') {
        itemColor = Colors.redAccent;
        itemIcon = Icons.bug_report;
      }
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Time Column
          SizedBox(
            width: 50,
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                timeStr,
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                textAlign: TextAlign.right,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Timeline Line
          Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 16),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: itemColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [BoxShadow(color: itemColor.withValues(alpha: 0.3), blurRadius: 4, spreadRadius: 2)],
                ),
              ),
              Expanded(
                child: Container(
                  width: 2,
                  color: Colors.grey[200],
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          // Content Card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: InkWell(
                  onTap: () {
                    // Navigate to Crop Detail Screen focused on this crop
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CropDetailScreen(crop: crop)),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(itemIcon, size: 20, color: itemColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item['activity'],
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.grey[200],
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                cropName,
                                style: const TextStyle(fontSize: 10, color: Colors.black54),
                              ),
                            ),
                          ],
                        ),
                        if (item['details'] != null && item['details'].toString().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4, bottom: 4),
                            child: Text(
                              item['details'],
                              style: TextStyle(color: Colors.grey[700]),
                            ),
                          ),
                        if (cost > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '- ${NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(cost)}',
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

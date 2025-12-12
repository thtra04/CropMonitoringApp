import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/crop_service.dart';
import '../services/recommendation_service.dart';
import '../models/crop.dart';
import '../models/daily_weather.dart';
import '../models/hourly_weather.dart';
import 'crop_detail_screen.dart';

class CropDashboardScreen extends StatelessWidget {
  final DailyWeather dailyWeather;
  final List<HourlyWeather> hourlyWeather;

  const CropDashboardScreen({
    super.key,
    required this.dailyWeather,
    required this.hourlyWeather,
  });

  @override
  Widget build(BuildContext context) {
    final cropService = Provider.of<CropService>(context);
    final crops = cropService.crops;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý cây trồng'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddEditCropDialog(context),
          ),
        ],
      ),
      body: crops.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.grass, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('Chưa có cây trồng nào.', style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _showAddEditCropDialog(context),
                    child: const Text('Thêm cây trồng mới'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: crops.length,
              itemBuilder: (context, index) {
                final crop = crops[index];
                return _buildCropCard(context, crop);
              },
            ),
    );
  }

  Widget _buildCropCard(BuildContext context, Crop crop) {
    final advice = RecommendationService.generateAdvice(
      daily: dailyWeather,
      hourly: hourlyWeather,
      crop: crop,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green[100],
          child: Icon(_getCropIcon(crop.type), color: Colors.green),
        ),
        title: Text(
          crop.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        subtitle: Text('${crop.type} - ${crop.variety}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Diện tích: ${crop.area.toStringAsFixed(2)} ha'),
                    Text('Ngày gieo: ${DateFormat('dd/MM/yyyy').format(crop.plantingDate)}'),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Trạng thái: ${_translateStatus(crop.status)}', style: const TextStyle(fontStyle: FontStyle.italic)),
                const Divider(),
                const Text('🌱 Khuyến cáo hôm nay:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                const SizedBox(height: 8),
                ...advice.map((a) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.arrow_right, size: 20, color: Colors.green),
                      Expanded(child: Text(a)),
                    ],
                  ),
                )),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => CropDetailScreen(crop: crop)),
                        );
                      },
                      icon: const Icon(Icons.settings),
                      label: const Text('Quản lý'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.orange),
                      onPressed: () => _showAddEditCropDialog(context, crop: crop),
                      tooltip: 'Chỉnh sửa',
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _confirmDelete(context, crop),
                      tooltip: 'Xóa',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getCropIcon(String type) {
    switch (type) {
      case 'Lúa': return Icons.grass;
      case 'Rau màu': return Icons.local_florist;
      case 'Cây ăn quả': return Icons.apple;
      case 'Cây công nghiệp': return Icons.coffee;
      default: return Icons.agriculture;
    }
  }

  String _translateStatus(String status) {
    switch (status) {
      case 'Growing': return 'Đang phát triển';
      case 'Harvested': return 'Đã thu hoạch';
      case 'Pest Alert': return 'Cảnh báo sâu bệnh';
      default: return status;
    }
  }

  void _confirmDelete(BuildContext context, Crop crop) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa cây trồng?'),
        content: Text('Bạn có chắc muốn xóa "${crop.name}" không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          TextButton(
            onPressed: () {
              Provider.of<CropService>(context, listen: false).removeCrop(crop.id);
              Navigator.pop(ctx);
            },
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showAddEditCropDialog(BuildContext context, {Crop? crop}) {
    final nameController = TextEditingController(text: crop?.name ?? '');
    final varietyController = TextEditingController(text: crop?.variety ?? '');
    final areaController = TextEditingController(text: crop?.area.toString() ?? '');
    final durationController = TextEditingController(text: crop?.durationDays.toString() ?? '90');
    String selectedType = crop?.type ?? 'Lúa';
    DateTime selectedDate = crop?.plantingDate ?? DateTime.now();

    final List<String> cropTypes = ['Lúa', 'Rau màu', 'Cây ăn quả', 'Cây công nghiệp', 'Khác'];
    if (!cropTypes.contains(selectedType)) {
      selectedType = 'Khác';
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(crop == null ? 'Thêm cây trồng mới' : 'Chỉnh sửa cây trồng'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Tên ruộng/vườn (VD: Ruộng lúa 1)'),
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Loại cây'),
                  items: cropTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setState(() => selectedType = v!),
                ),
                TextField(
                  controller: varietyController,
                  decoration: const InputDecoration(labelText: 'Giống (VD: ST25)'),
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                TextField(
                  controller: areaController,
                  decoration: const InputDecoration(labelText: 'Diện tích (ha)'),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: durationController,
                  decoration: const InputDecoration(labelText: 'Thời gian sinh trưởng (ngày)'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('Ngày gieo: '),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) setState(() => selectedDate = picked);
                      },
                      child: Text(DateFormat('dd/MM/yyyy').format(selectedDate)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isEmpty) return;
                
                final double area = double.tryParse(areaController.text) ?? 0.0;
                final int duration = int.tryParse(durationController.text) ?? 90;

                if (crop == null) {
                  // Add new
                  final newCrop = Crop(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: nameController.text,
                    type: selectedType,
                    variety: varietyController.text,
                    plantingDate: selectedDate,
                    area: area,
                    status: 'Đang phát triển',
                    durationDays: duration,
                  );
                  Provider.of<CropService>(context, listen: false).addCrop(newCrop);
                } else {
                  // Update existing
                  final updatedCrop = Crop(
                    id: crop.id,
                    name: nameController.text,
                    type: selectedType,
                    variety: varietyController.text,
                    plantingDate: selectedDate,
                    area: area,
                    status: crop.status,
                    expenses: crop.expenses,
                    tasks: crop.tasks,
                    isHarvested: crop.isHarvested,
                    actualYield: crop.actualYield,
                    sellingPrice: crop.sellingPrice,
                    harvestDate: crop.harvestDate,
                    durationDays: duration,
                  );
                  Provider.of<CropService>(context, listen: false).updateCrop(updatedCrop);
                }
                Navigator.pop(ctx);
              },
              child: Text(crop == null ? 'Thêm' : 'Lưu'),
            ),
          ],
        ),
      ),
    );
  }
}

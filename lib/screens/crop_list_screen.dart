import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/crop_service.dart';
import '../services/mongodb_service.dart';
import '../repositories/field_repository.dart';
import '../models/crop.dart';
import '../models/field_polygon.dart';
import 'crop_detail_screen.dart';
import 'ndvi_map_screen.dart';

class CropListScreen extends StatefulWidget {
  const CropListScreen({super.key});

  @override
  State<CropListScreen> createState() => _CropListScreenState();
}

class _CropListScreenState extends State<CropListScreen> {
  Map<String, FieldPolygon> _fieldsMap = {};
  
  @override
  void initState() {
    super.initState();
    _loadFields();
  }
  
  Future<void> _loadFields() async {
    try {
      final mongoService = await MongoDBService.getInstance();
      if (!mounted) return;
      final fieldRepository = FieldRepository(mongoService);
      final cropService = Provider.of<CropService>(context, listen: false);
      final fields = await fieldRepository.getFieldsByUserId(cropService.userId);
      
      setState(() {
        _fieldsMap = {for (var field in fields) if (field.id != null) field.id!: field};
      });
    } catch (e) {
      // Không load được fields
    }
  }
  
  void _showAddEditCropDialog(BuildContext context, {Crop? crop}) async {
    final nameController = TextEditingController(text: crop?.name ?? '');
    final varietyController = TextEditingController(text: crop?.variety ?? '');
    final areaController = TextEditingController(text: crop?.area.toString() ?? '');
    final durationController = TextEditingController(text: crop?.durationDays.toString() ?? '90');
    
    String selectedType = crop?.type ?? 'Lúa';
    DateTime selectedDate = crop?.plantingDate ?? DateTime.now();
    String? selectedFieldId = crop?.fieldId;
    String? selectedFieldName;
    
    // Load danh sách thửa ruộng từ MongoDB
    List<FieldPolygon> fields = [];
    try {
      final mongoService = await MongoDBService.getInstance();
      if (!context.mounted) return;
      final fieldRepository = FieldRepository(mongoService);
      final cropService = Provider.of<CropService>(context, listen: false);
      fields = await fieldRepository.getFieldsByUserId(cropService.userId);
      
      // Nếu đã có fieldId, tìm tên
      if (selectedFieldId != null) {
        final field = fields.firstWhere((f) => f.id == selectedFieldId, orElse: () => fields.first);
        selectedFieldName = field.name;
      }
    } catch (e) {
      // Không load được, tiếp tục với danh sách trống
    }

    if (!context.mounted) return;

    final List<String> cropTypes = ['Lúa', 'Rau màu', 'Cây ăn quả', 'Cây công nghiệp'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(crop == null ? 'Thêm Vụ Mùa Mới' : 'Chỉnh Sửa Vụ Mùa'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Tên vụ mùa (VD: Lúa Đông Xuân)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Loại cây trồng'),
                  items: cropTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (val) => setState(() => selectedType = val!),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: varietyController,
                  decoration: const InputDecoration(labelText: 'Giống cây (VD: ST25)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaController,
                  decoration: const InputDecoration(labelText: 'Diện tích (ha)'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: durationController,
                  decoration: const InputDecoration(labelText: 'Thời gian sinh trưởng (ngày)'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                ListTile(
                  title: Text('Ngày gieo trồng: ${DateFormat('dd/MM/yyyy').format(selectedDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => selectedDate = picked);
                  },
                ),
                const SizedBox(height: 10),
                // Chọn thửa ruộng
                Card(
                  color: Colors.green[50],
                  child: ListTile(
                    leading: const Icon(Icons.terrain, color: Colors.green),
                    title: Text(selectedFieldName ?? 'Chọn thửa ruộng'),
                    subtitle: Text(
                      selectedFieldId == null 
                        ? fields.isEmpty 
                          ? 'Chưa có thửa ruộng. Vui lòng tạo trong Bản đồ Nông trại'
                          : 'Nhấn để chọn thửa ruộng'
                        : 'Đã chọn thửa ruộng',
                      style: TextStyle(fontSize: 12, color: selectedFieldId == null ? Colors.red : Colors.green),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: fields.isEmpty ? null : () async {
                      // Hiện danh sách thửa ruộng để chọn
                      final selected = await showDialog<FieldPolygon>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Chọn thửa ruộng'),
                          content: SizedBox(
                            width: double.maxFinite,
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: fields.length,
                              itemBuilder: (context, index) {
                                final field = fields[index];
                                return ListTile(
                                  leading: const Icon(Icons.terrain, color: Colors.green),
                                  title: Text(field.name),
                                  subtitle: Text(
                                    '${field.cropType ?? "Chưa xác định"} • ${field.area.toStringAsFixed(2)} ha',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  trailing: selectedFieldId == field.id 
                                    ? const Icon(Icons.check_circle, color: Colors.green) 
                                    : null,
                                  onTap: () {
                                    Navigator.pop(ctx, field);
                                  },
                                );
                              },
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Hủy'),
                            ),
                          ],
                        ),
                      );
                      
                      if (selected != null && context.mounted) {
                        setState(() {
                          selectedFieldId = selected.id;
                          selectedFieldName = selected.name;
                          // Tự động điền diện tích từ thửa ruộng
                          areaController.text = selected.area.toStringAsFixed(2);
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isEmpty || varietyController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vui lòng điền đầy đủ thông tin')),
                  );
                  return;
                }
                
                // Bắt buộc chọn thửa ruộng khi tạo mới
                if (crop == null && selectedFieldId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Vui lòng chọn thửa ruộng để gắn với vụ mùa này'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                  return;
                }

                final double area = double.tryParse(areaController.text) ?? 0.0;
                final int duration = int.tryParse(durationController.text) ?? 90;

                if (crop == null) {
                  // Add New
                  final newCrop = Crop(
                    id: DateTime.now().toString(),
                    name: nameController.text,
                    type: selectedType,
                    variety: varietyController.text,
                    plantingDate: selectedDate,
                    area: area,
                    durationDays: duration,
                    fieldId: selectedFieldId,
                  );
                  Provider.of<CropService>(context, listen: false).addCrop(newCrop);
                } else {
                  // Update Existing
                  final updatedCrop = Crop(
                    id: crop.id,
                    name: nameController.text,
                    type: selectedType,
                    variety: varietyController.text,
                    plantingDate: selectedDate,
                    area: area,
                    durationDays: duration,
                    fieldId: selectedFieldId,
                    status: crop.status,
                    expenses: crop.expenses,
                    tasks: crop.tasks,
                    isHarvested: crop.isHarvested,
                    actualYield: crop.actualYield,
                    sellingPrice: crop.sellingPrice,
                    harvestDate: crop.harvestDate,
                  );
                  Provider.of<CropService>(context, listen: false).updateCrop(updatedCrop);
                }
                Navigator.pop(ctx);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cropService = Provider.of<CropService>(context);
    final crops = cropService.crops;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Danh sách Vụ Mùa'),
      ),
      body: crops.isEmpty
          ? const Center(child: Text('Chưa có vụ mùa nào.'))
          : ListView.builder(
              itemCount: crops.length,
              itemBuilder: (context, index) {
                final crop = crops[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CropDetailScreen(crop: crop)),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.green[50],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.grass, color: Colors.green, size: 32),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      crop.name,
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${crop.type} - ${crop.variety}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Diện tích: ${crop.area.toStringAsFixed(2)} ha',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, color: Colors.blue),
                                    onPressed: () => _showAddEditCropDialog(context, crop: crop),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Xóa vụ mùa?'),
                                          content: const Text('Bạn có chắc chắn muốn xóa vụ mùa này không? Dữ liệu sẽ không thể khôi phục.'),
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
                                    },
                                  ),
                                ],
                              )
                            ],
                          ),
                          const Divider(),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Ngày gieo: ${DateFormat('dd/MM/yyyy').format(crop.plantingDate)}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                constraints: const BoxConstraints(maxWidth: 120),
                                child: Chip(
                                  label: Text(
                                    crop.currentStage,
                                    style: const TextStyle(fontSize: 11, color: Colors.white),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                  backgroundColor: crop.isHarvested ? Colors.grey : Colors.green,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ],
                          ),
                          if (crop.fieldId != null) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.terrain, size: 16, color: Colors.green),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    _fieldsMap[crop.fieldId!]?.name ?? 'Thửa ruộng không tồn tại',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _fieldsMap[crop.fieldId!] != null ? Colors.green[700] : Colors.red,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (_fieldsMap[crop.fieldId!] != null)
                                  IconButton(
                                    icon: const Icon(Icons.map, size: 18, color: Colors.blue),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'Xem trên bản đồ',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => const NDVIMapScreen(
                                            enableNDVIByDefault: false,
                                            screenTitle: 'Bản đồ Nông trại',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ] else ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.warning_amber, size: 16, color: Colors.orange),
                                const SizedBox(width: 4),
                                Text(
                                  'Chưa gắn thửa ruộng',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange[700],
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          ]
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEditCropDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

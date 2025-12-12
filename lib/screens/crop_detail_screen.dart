import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:image_picker/image_picker.dart';
import '../models/crop.dart';
import '../models/crop_expense.dart';
import '../models/crop_image.dart';
import '../models/crop_issue.dart';
import '../models/crop_task.dart';
import '../models/field_polygon.dart';
import '../models/reminder.dart';
import '../services/crop_service.dart';
import '../services/mongodb_service.dart';
import '../services/notification_service.dart';
import '../repositories/field_repository.dart';
import '../repositories/reminder_repository.dart';
import 'fertilizer_calendar_screen.dart';
import 'chat_screen.dart';
import '../services/recommendation_service.dart';
import 'ndvi_map_screen.dart';

class CropDetailScreen extends StatefulWidget {
  final Crop crop;

  const CropDetailScreen({super.key, required this.crop});

  @override
  State<CropDetailScreen> createState() => _CropDetailScreenState();
}

class _CropDetailScreenState extends State<CropDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  FieldPolygon? _fieldPolygon;
  bool _isLoadingField = true;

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

  int _touchedIndex = -1;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    // Load field info after first build
    // debugPrint('📱 CropDetailScreen initState - crop.fieldId: ${widget.crop.fieldId}');
    if (widget.crop.fieldId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        // debugPrint('⏰ PostFrameCallback - loading field: ${widget.crop.fieldId}');
        try {
          final mongoService = await MongoDBService.getInstance();
          _loadFieldInfoWithService(widget.crop.fieldId, mongoService);
        } catch (e) {
          // debugPrint('❌ Failed to get MongoDBService in initState: $e');
        }
      });
    }
  }

  // Load field info with MongoDBService passed directly
  Future<void> _loadFieldInfoWithService(String? fieldId, MongoDBService mongoService) async {
    if (fieldId == null) return;
    
    // debugPrint('🔍 _loadFieldInfoWithService called with fieldId: $fieldId');
    
    try {
      final fieldRepo = FieldRepository(mongoService);
      final field = await fieldRepo.getFieldById(fieldId);
      
      // debugPrint('✅ Field loaded: ${field?.name}, area: ${field?.area}, coords: ${field?.coordinates.length}');
      
      if (mounted) {
        setState(() {
          _fieldPolygon = field;
          _isLoadingField = false;
        });
      }
    } catch (e) {
      // debugPrint('❌ Error loading field with service: $e');
      if (mounted) {
        setState(() {
          _fieldPolygon = null;
          _isLoadingField = false;
        });
      }
    }
  }

  // Tự động tạo reminder cho crop task
  Future<void> _createReminderForTask(Crop crop, CropTask task) async {
    try {
      final mongoService = await MongoDBService.getInstance();
      if (!mounted) return;
      final reminderRepo = ReminderRepository(mongoService);
      final cropService = Provider.of<CropService>(context, listen: false);
      final notificationService = NotificationService();
      
      // Map task type to reminder type
      String reminderType = 'task';
      String icon = '✓';
      if (task.type == 'Fertilizing') {
        reminderType = 'fertilizer';
        icon = '🌱';
      } else if (task.type == 'Spraying') {
        reminderType = 'task';
        icon = '💧';
      } else if (task.type == 'Harvesting') {
        reminderType = 'task';
        icon = '🌾';
      }
      
      final timeStr = DateFormat('HH:mm, dd/MM/yyyy').format(task.date);
      final isToday = DateUtils.isSameDay(task.date, DateTime.now());
      final isTomorrow = DateUtils.isSameDay(task.date, DateTime.now().add(const Duration(days: 1)));
      
      String timePrefix = '';
      if (isToday) {
        timePrefix = '⚡ HÔM NAY ${DateFormat('HH:mm').format(task.date)} - ';
      } else if (isTomorrow) {
        timePrefix = '📅 NGÀY MAI ${DateFormat('HH:mm').format(task.date)} - ';
      }
      
      final reminder = Reminder(
        userId: cropService.userId,
        title: '$timePrefix$icon ${task.title}',
        body: 'Công việc: ${_taskTypeTranslations[task.type] ?? task.type}\n🌱 Vụ mùa: ${crop.name}\n⏰ Thời gian: $timeStr',
        scheduledTime: task.date,
        type: reminderType,
        cropId: crop.id,
        cropName: crop.name,
        taskId: task.id, // Link to task
      );
      
      await reminderRepo.createReminder(reminder);
      
      // Schedule notification with priority for today/tomorrow
      final isUrgent = isToday || isTomorrow;
      await notificationService.scheduleNotification(
        id: reminder.notificationId,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: task.date,
        priority: isUrgent,
      );
      
      // print('✅ Created reminder for task: ${task.title}');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Đã tạo nhắc nhở: ${task.title}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      // print('❌ Error creating reminder for task: $e');
    }
  }

  // Reload crop data from CropService (gets updated crop with fieldId)
  Future<void> _reloadCropData() async {
    // Give CropService time to update
    await Future.delayed(const Duration(milliseconds: 300));
    
    if (!mounted) return;
    
    final cropService = Provider.of<CropService>(context, listen: false);
    final updatedCrop = cropService.crops.firstWhere(
      (c) => c.id == widget.crop.id,
      orElse: () => widget.crop,
    );
    
    // Load field info with the updated crop's fieldId
    if (updatedCrop.fieldId != null) {
      setState(() {
        _isLoadingField = true;
      });
      try {
        final mongoService = await MongoDBService.getInstance();
        await _loadFieldInfoWithService(updatedCrop.fieldId, mongoService);
      } catch (e) {
        // print('❌ Failed to reload field data: $e');
        if (mounted) {
          setState(() {
            _isLoadingField = false;
          });
        }
      }
    } else {
      setState(() {
        _fieldPolygon = null;
        _isLoadingField = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Re-fetch crop from provider to get updates
    final crop = Provider.of<CropService>(context).crops.firstWhere((c) => c.id == widget.crop.id, orElse: () => widget.crop);

    return Scaffold(
      appBar: AppBar(
        title: Text(crop.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.smart_toy_outlined),
            tooltip: 'Trợ lý AI',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ChatScreen(crop: crop),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            tooltip: 'Lịch bón phân',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => FertilizerCalendarScreen(crop: crop),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Tổng quan'),
            Tab(text: 'Nhật ký'),
            Tab(text: 'Thống kê'),
            Tab(text: 'Hình ảnh'),
            Tab(text: 'Sâu bệnh'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(crop),
          _buildTasksTab(crop),
          _buildExpensesTab(crop),
          _buildImagesTab(crop),
          _buildIssuesTab(crop),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(Crop crop) {
    final daysPlanted = DateTime.now().difference(crop.plantingDate).inDays;
    final double progress = (crop.durationDays > 0) 
        ? (daysPlanted / crop.durationDays).clamp(0.0, 1.0)
        : 0.0;
    final daysLeft = crop.durationDays - daysPlanted;
    final timeAdvice = RecommendationService.generateTimeBasedAdvice(crop);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Status Card
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Trạng thái:', style: TextStyle(fontSize: 16)),
                      Chip(
                        label: Text(crop.currentStage, style: const TextStyle(color: Colors.white)),
                        backgroundColor: crop.isFailed 
                            ? Colors.red 
                            : (crop.isHarvested ? Colors.grey : Colors.green),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!crop.isHarvested) ...[
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: Colors.grey[300],
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Ngày $daysPlanted / ${crop.durationDays}'),
                        Text('Còn ${daysLeft > 0 ? daysLeft : 0} ngày'),
                      ],
                    ),
                    const Divider(height: 24),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('💡 Khuyến cáo canh tác:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                    ),
                    const SizedBox(height: 8),
                    ...timeAdvice.map((advice) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle_outline, size: 16, color: Colors.orange),
                          const SizedBox(width: 8),
                          Expanded(child: Text(advice, style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                    )),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Đã thu hoạch: ${DateFormat('dd/MM/yyyy').format(crop.harvestDate ?? DateTime.now())}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit, size: 20, color: Colors.blue),
                          tooltip: 'Chỉnh sửa thông tin thu hoạch',
                          onPressed: () => _showEditHarvestDialog(context, crop),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),

          // AI Assistant Card
          Card(
            color: Colors.blue[50],
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatScreen(crop: crop),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue[100],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.smart_toy, color: Colors.blue, size: 24),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Trợ lý Canh tác AI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue)),
                          SizedBox(height: 4),
                          Text('Chẩn đoán sâu bệnh & tư vấn kỹ thuật', style: TextStyle(fontSize: 13, color: Colors.black87)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.blue),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // NDVI Map Card
          Card(
            color: Colors.green[50],
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: InkWell(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => NDVIMapScreen(
                      enableNDVIByDefault: false,
                      screenTitle: 'Bản đồ Nông trại',
                      contextCrop: crop,
                    ),
                  ),
                );
                // Reload field info when returning from map
                if (mounted) {
                  _reloadCropData();
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green[100],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.map, color: Colors.green, size: 24),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bản đồ Nông trại', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green)),
                          SizedBox(height: 4),
                          Text('Theo dõi sức khỏe cây trồng qua vệ tinh', style: TextStyle(fontSize: 13, color: Colors.black87)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.green),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 2. Financial Summary
          const Text('Tài chính & Hiệu quả', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Card(
                  color: Colors.red[50],
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tổng chi phí', style: TextStyle(color: Colors.red)),
                        const SizedBox(height: 4),
                        Text(
                          NumberFormat.compact(locale: 'vi_VN').format(crop.totalCost),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Card(
                  color: crop.isHarvested ? (crop.profit >= 0 ? Colors.green[50] : Colors.orange[50]) : Colors.grey[100],
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(crop.isHarvested ? 'Lợi nhuận' : 'Dự kiến', style: TextStyle(color: crop.isHarvested ? Colors.green : Colors.grey)),
                        const SizedBox(height: 4),
                        Text(
                          crop.isHarvested 
                            ? NumberFormat.compact(locale: 'vi_VN').format(crop.profit)
                            : '---',
                          style: TextStyle(
                            fontSize: 18, 
                            fontWeight: FontWeight.bold, 
                            color: crop.isHarvested ? (crop.profit >= 0 ? Colors.green : Colors.orange) : Colors.grey
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 3. Actions (Harvest)
          if (!crop.isHarvested)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => _showHarvestDialog(context, crop),
                icon: const Icon(Icons.agriculture),
                label: const Text('THU HOẠCH & KẾT THÚC VỤ', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),

          const SizedBox(height: 20),
          
          // 4. Details
          const Text('Thông tin chi tiết', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Column(
              children: [
                _buildInfoRow(Icons.grass, 'Loại cây', crop.type),
                const Divider(height: 1),
                _buildInfoRow(Icons.category, 'Giống', crop.variety),
                const Divider(height: 1),
                _buildInfoRow(Icons.calendar_today, 'Ngày gieo', DateFormat('dd/MM/yyyy').format(crop.plantingDate)),
                const Divider(height: 1),
                _buildInfoRow(Icons.aspect_ratio, 'Diện tích', '${crop.area} ha'),
                const Divider(height: 1),
                _buildFieldInfoRow(crop),
                if (crop.isHarvested) ...[
                  const Divider(height: 1),
                  _buildInfoRow(Icons.scale, 'Sản lượng', '${crop.actualYield} tấn'),
                  const Divider(height: 1),
                  _buildInfoRow(Icons.attach_money, 'Giá bán', '${NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(crop.sellingPrice)}/tấn'),
                  const Divider(height: 1),
                  _buildInfoRow(Icons.monetization_on, 'Doanh thu', NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(crop.totalRevenue)),
                ]
              ],
            ),
          ),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  void _showHarvestDialog(BuildContext context, Crop crop) {
    final yieldController = TextEditingController();
    final priceController = TextEditingController();
    
    // Initialize with Planting Date and Current Date (Harvest Date)
    DateTime plantingDate = crop.plantingDate;
    DateTime harvestDate = DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Xác nhận thu hoạch'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Chúc mừng bạn đã hoàn thành vụ mùa! Hãy xác nhận thời gian và nhập thông tin thực tế.'),
                const SizedBox(height: 16),
                TextField(
                  controller: yieldController,
                  decoration: const InputDecoration(labelText: 'Sản lượng thực tế (Tấn)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceController,
                  decoration: const InputDecoration(labelText: 'Giá bán (VNĐ/Tấn)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                ListTile(
                  title: Text('Ngày gieo trồng: ${DateFormat('dd/MM/yyyy').format(plantingDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: plantingDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => plantingDate = picked);
                  },
                ),
                ListTile(
                  title: Text('Ngày thu hoạch: ${DateFormat('dd/MM/yyyy').format(harvestDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: harvestDate,
                      firstDate: plantingDate, // Cannot harvest before planting
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => harvestDate = picked);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () {
                final yieldVal = double.tryParse(yieldController.text) ?? 0;
                final priceVal = double.tryParse(priceController.text) ?? 0;
                
                if (yieldVal > 0 && priceVal > 0) {
                  Provider.of<CropService>(context, listen: false).harvestCrop(
                    crop.id, 
                    yieldVal, 
                    priceVal,
                    harvestDate, // Use harvestDate as startDate (1-day harvest assumption)
                    harvestDate,
                    plantingDate: plantingDate, // Update planting date
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Hoàn tất'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditHarvestDialog(BuildContext context, Crop crop) {
    final yieldController = TextEditingController(text: crop.actualYield.toString());
    final priceController = TextEditingController(text: crop.sellingPrice.toString());
    
    DateTime plantingDate = crop.plantingDate;
    DateTime harvestDate = crop.harvestDate ?? DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Chỉnh sửa thông tin thu hoạch'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: yieldController,
                  decoration: const InputDecoration(labelText: 'Sản lượng thực tế (Tấn)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceController,
                  decoration: const InputDecoration(labelText: 'Giá bán (VNĐ/Tấn)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                ListTile(
                  title: Text('Ngày gieo trồng: ${DateFormat('dd/MM/yyyy').format(plantingDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: plantingDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => plantingDate = picked);
                  },
                ),
                ListTile(
                  title: Text('Ngày thu hoạch: ${DateFormat('dd/MM/yyyy').format(harvestDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: harvestDate,
                      firstDate: plantingDate,
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => harvestDate = picked);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () {
                final yieldVal = double.tryParse(yieldController.text) ?? 0;
                final priceVal = double.tryParse(priceController.text) ?? 0;
                
                if (yieldVal > 0 && priceVal > 0) {
                  Provider.of<CropService>(context, listen: false).harvestCrop(
                    crop.id, 
                    yieldVal, 
                    priceVal,
                    harvestDate,
                    harvestDate,
                    plantingDate: plantingDate,
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Cập nhật'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(value),
        ],
      ),
    );
  }

  Widget _buildFieldInfoRow(Crop crop) {
    // debugPrint('🎨 _buildFieldInfoRow - crop.fieldId: ${crop.fieldId}, _fieldPolygon: ${_fieldPolygon?.name}, _isLoadingField: $_isLoadingField');
    
    // If crop has fieldId but _fieldPolygon is null and not loading, trigger load
    if (crop.fieldId != null && _fieldPolygon == null && !_isLoadingField) {
      Future.microtask(() async {
        if (mounted) {
          // debugPrint('🔄 Triggering field load from _buildFieldInfoRow');
          setState(() {
            _isLoadingField = true;
          });
          try {
            final mongoService = await MongoDBService.getInstance();
            _loadFieldInfoWithService(crop.fieldId, mongoService);
          } catch (e) {
            // debugPrint('❌ Failed to get MongoDBService: $e');
            if (mounted) {
              setState(() {
                _isLoadingField = false;
              });
            }
          }
        }
      });
    }
    
    if (_isLoadingField) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(Icons.terrain, color: Colors.grey),
            SizedBox(width: 10),
            Text('Thửa ruộng: ', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      );
    }

    if (crop.fieldId == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.warning_amber, color: Colors.orange),
            const SizedBox(width: 10),
            const Text('Thửa ruộng: ', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('Chưa gắn thửa ruộng', style: TextStyle(color: Colors.orange[700], fontStyle: FontStyle.italic)),
          ],
        ),
      );
    }

    if (_fieldPolygon == null) {
      // If we're here, it means: crop has fieldId, but field not found in DB
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red[50],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red[200]!, width: 1),
          ),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thửa ruộng không tồn tại',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Thửa ruộng đã bị xóa hoặc không tìm thấy. Vui lòng vẽ lại thửa mới.',
                      style: TextStyle(
                        color: Colors.red[700],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => NDVIMapScreen(
                        enableNDVIByDefault: false,
                        screenTitle: 'Bản đồ Nông trại',
                        contextCrop: crop,
                      ),
                    ),
                  );
                  if (mounted) {
                    _reloadCropData();
                  }
                },
                child: const Text('Vẽ lại'),
              ),
            ],
          ),
        ),
      );
    }

    // Calculate center coordinates from polygon
    double centerLat = 0;
    double centerLng = 0;
    if (_fieldPolygon!.coordinates.isNotEmpty) {
      for (var point in _fieldPolygon!.coordinates) {
        centerLat += point.latitude;
        centerLng += point.longitude;
      }
      centerLat /= _fieldPolygon!.coordinates.length;
      centerLng /= _fieldPolygon!.coordinates.length;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green[200]!, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.terrain, color: Colors.green, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Thửa ruộng',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        _fieldPolygon!.name,
                        style: TextStyle(
                          color: Colors.green[800],
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.map_outlined, size: 22, color: Colors.blue),
                  tooltip: 'Xem vị trí trên bản đồ',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => NDVIMapScreen(
                          enableNDVIByDefault: false,
                          screenTitle: 'Bản đồ Nông trại',
                          contextCrop: crop,
                        ),
                      ),
                    );
                    // Reload field info when returning
                    if (mounted) {
                      _reloadCropData();
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1, thickness: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.green),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Tọa độ: ${centerLat.toStringAsFixed(6)}, ${centerLng.toStringAsFixed(6)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green[700],
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.crop_square, size: 16, color: Colors.green),
                const SizedBox(width: 4),
                Text(
                  'Diện tích: ${_fieldPolygon!.area.toStringAsFixed(2)} ha',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green[700],
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.pin_drop, size: 16, color: Colors.green),
                const SizedBox(width: 4),
                Text(
                  '${_fieldPolygon!.coordinates.length} điểm',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green[700],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTasksTab(Crop crop) {
    // Combine Tasks and Fertilizer Expenses into a single list
    List<Map<String, dynamic>> allActivities = [];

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
      });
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

    return Column(
      children: [
        // Summary Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.1),
            border: Border(bottom: BorderSide(color: Colors.green.withValues(alpha: 0.2))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Nhật ký canh tác', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                  Text('${allActivities.length} hoạt động đã ghi nhận', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddActivityDialog(context, crop),
                icon: const Icon(Icons.add),
                label: const Text('Ghi nhật ký'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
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
                              const Icon(Icons.calendar_today, size: 16, color: Colors.green),
                              const SizedBox(width: 8),
                              Text(
                                dateKey == DateFormat('dd/MM/yyyy').format(DateTime.now()) ? 'Hôm nay, $dateKey' : dateKey,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87),
                              ),
                            ],
                          ),
                        ),
                        // Timeline Items
                        ...items.map((item) => _buildTimelineItem(item, crop)).toList(),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTimelineItem(Map<String, dynamic> item, Crop crop) {
    final bool isTask = item['isTask'];
    final DateTime date = item['date'];
    final String timeStr = DateFormat('HH:mm').format(date);
    final double cost = item['cost'];
    final bool isCompleted = item['status'];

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
                  onTap: () => _showAddActivityDialog(context, crop, existingItem: item['originalObject']),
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
                            if (isTask)
                              Checkbox(
                                value: isCompleted,
                                onChanged: (val) {
                                  final task = item['originalObject'] as CropTask;
                                  Provider.of<CropService>(context, listen: false).toggleTaskCompletion(crop.id, task.id);
                                },
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
                        
                        // Action Buttons (Small)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18, color: Colors.blueGrey),
                              onPressed: () => _showAddActivityDialog(context, crop, existingItem: item['originalObject']),
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(8),
                              tooltip: 'Sửa',
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, size: 18, color: Colors.redAccent),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Xóa hoạt động?'),
                                    content: const Text('Bạn có chắc chắn muốn xóa hoạt động này không?'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                                      TextButton(
                                        onPressed: () {
                                          if (isTask) {
                                            final task = item['originalObject'] as CropTask;
                                            Provider.of<CropService>(context, listen: false).deleteTask(crop.id, task.id);
                                          } else {
                                            final expense = item['originalObject'] as CropExpense;
                                            Provider.of<CropService>(context, listen: false).deleteExpense(crop.id, expense.id);
                                          }
                                          Navigator.pop(ctx);
                                        },
                                        child: const Text('Xóa', style: TextStyle(color: Colors.red)),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(8),
                              tooltip: 'Xóa',
                            ),
                          ],
                        )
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



  Widget _buildExpensesTab(Crop crop) {
    // Check if there are any expenses or tasks with cost
    bool hasData = crop.expenses.isNotEmpty || crop.tasks.any((t) => t.cost > 0);

    // Calculate Durations
    String plantingDuration = 'Đang cập nhật';
    String harvestDuration = 'Chưa thu hoạch';
    
    if (crop.isHarvested && crop.harvestDate != null) {
      final pDuration = crop.harvestDate!.difference(crop.plantingDate).inDays;
      plantingDuration = '$pDuration ngày';
      
      if (crop.harvestStartDate != null) {
        final hDuration = crop.harvestDate!.difference(crop.harvestStartDate!).inDays + 1; // +1 to include start day
        harvestDuration = '$hDuration ngày';
      } else {
        harvestDuration = '1 ngày';
      }
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          // 1. General Statistics Card
          Card(
            margin: const EdgeInsets.all(16),
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('📊 Thống kê tổng quan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(),
                  _buildStatRow('Tổng chi phí', NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(crop.totalCost), Colors.red),
                  _buildStatRow('Tổng doanh thu', NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(crop.totalRevenue), Colors.green),
                  const Divider(),
                  _buildStatRow('Lợi nhuận', NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(crop.profit), crop.profit >= 0 ? Colors.blue : Colors.orange),
                  const SizedBox(height: 16),
                  const Text('⏳ Thời gian canh tác', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  _buildStatRow('Thời gian gieo trồng', plantingDuration, Colors.black87),
                  _buildStatRow('Thời gian thu hoạch', harvestDuration, Colors.black87),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ElevatedButton.icon(
              onPressed: () => _showAddActivityDialog(context, crop),
              icon: const Icon(Icons.add),
              label: const Text('Thêm chi phí'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45)),
            ),
          ),
          
          if (hasData)
            SizedBox(
              height: 250,
              child: PieChart(
                PieChartData(
                  pieTouchData: PieTouchData(
                    touchCallback: (FlTouchEvent event, pieTouchResponse) {
                      setState(() {
                        if (!event.isInterestedForInteractions ||
                            pieTouchResponse == null ||
                            pieTouchResponse.touchedSection == null) {
                          _touchedIndex = -1;
                          return;
                        }
                        _touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
                      });
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  sectionsSpace: 0,
                  centerSpaceRadius: 40,
                  sections: _getExpenseSections(crop),
                ),
              ),
            ),
          
          // List of expenses
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: crop.expenses.length,
            itemBuilder: (context, index) {
              final expense = crop.expenses[index];
              return ListTile(
                leading: const Icon(Icons.attach_money, color: Colors.green),
                title: Text(expense.description),
                subtitle: Text('${DateFormat('dd/MM/yyyy').format(expense.date)} - ${_expenseTypeTranslations[expense.type] ?? expense.type}'),
                trailing: Text(
                  NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(expense.amount),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 15)),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  List<PieChartSectionData> _getExpenseSections(Crop crop) {
    Map<String, double> totals = {};
    // Add expenses
    for (var e in crop.expenses) {
      totals[e.type] = (totals[e.type] ?? 0) + e.amount;
    }
    // Add task costs
    for (var t in crop.tasks) {
      if (t.cost > 0) {
        // Map task types to expense types roughly
        String expenseType = 'Other';
        if (t.type == 'Sowing') {
          expenseType = 'Seed';
        } else if (t.type == 'Fertilizing') {
          expenseType = 'Fertilizer';
        } else if (t.type == 'Spraying') {
          expenseType = 'Pesticide';
        } else if (t.type == 'Harvesting') {
          expenseType = 'Labor';
        }
        
        totals[expenseType] = (totals[expenseType] ?? 0) + t.cost;
      }
    }

    final List<Color> colors = [Colors.blue, Colors.red, Colors.green, Colors.orange, Colors.purple];
    int i = 0;
    return totals.entries.map((entry) {
      final isTouched = i == _touchedIndex;
      final fontSize = isTouched ? 16.0 : 12.0;
      final radius = isTouched ? 60.0 : 50.0;
      final color = colors[i % colors.length];
      
      final value = entry.value;
      final title = _expenseTypeTranslations[entry.key] ?? entry.key;
      final percentage = (value / crop.totalCost * 100).toStringAsFixed(1);

      i++;
      return PieChartSectionData(
        color: color,
        value: value,
        title: isTouched 
            ? '$title\n$percentage%' 
            : '$percentage%',
        radius: radius,
        titleStyle: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: Colors.white,
          shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
        ),
      );
    }).toList();
  }

  void _showAddActivityDialog(BuildContext context, Crop crop, {dynamic existingItem}) {
    final titleController = TextEditingController();
    final costController = TextEditingController();
    final noteController = TextEditingController();
    String selectedType = 'Other';
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.now();

    // Pre-fill data if editing
    if (existingItem != null) {
      if (existingItem is CropTask) {
        titleController.text = existingItem.title;
        costController.text = existingItem.cost > 0 ? existingItem.cost.toString() : '';
        selectedType = existingItem.type;
        selectedDate = existingItem.date;
        selectedTime = TimeOfDay.fromDateTime(existingItem.date);
      } else if (existingItem is CropExpense) {
        noteController.text = existingItem.description;
        costController.text = existingItem.amount.toString();
        selectedDate = existingItem.date;
        selectedTime = TimeOfDay.fromDateTime(existingItem.date);
        // Map expense type back to task type if possible
        if (existingItem.type == 'Seed') {
          selectedType = 'Sowing';
        } else if (existingItem.type == 'Fertilizer') {
          selectedType = 'Fertilizing';
        } else if (existingItem.type == 'Pesticide') {
          selectedType = 'Spraying';
        } else if (existingItem.type == 'Labor') {
          selectedType = 'Harvesting';
        } else {
          selectedType = 'Other';
        }
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(existingItem == null ? 'Thêm hoạt động / Chi phí' : 'Chỉnh sửa hoạt động'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Tên công việc (Để trống nếu chỉ nhập chi phí)',
                    hintText: 'VD: Làm cỏ, Phun thuốc...',
                  ),
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Loại hoạt động'),
                  items: _taskTypeTranslations.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (val) => setState(() => selectedType = val!),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costController,
                  decoration: const InputDecoration(labelText: 'Chi phí (VNĐ) - Không bắt buộc'),
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(labelText: 'Ghi chú / Chi tiết'),
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Ngày: ${DateFormat('dd/MM/yyyy').format(selectedDate)}'),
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
                    ),
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Giờ: ${selectedTime.format(context)}'),
                        trailing: const Icon(Icons.access_time),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (picked != null) setState(() => selectedTime = picked);
                        },
                      ),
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
                final double cost = double.tryParse(costController.text) ?? 0.0;
                final String title = titleController.text.trim();
                final String note = noteController.text.trim();
                
                // Combine Date and Time
                final DateTime finalDateTime = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  selectedDate.day,
                  selectedTime.hour,
                  selectedTime.minute,
                );

                if (title.isNotEmpty) {
                  // Case 1: Task
                  final task = CropTask(
                    id: existingItem is CropTask ? existingItem.id : DateTime.now().toString(),
                    date: finalDateTime,
                    title: title,
                    type: selectedType,
                    cost: cost,
                    isCompleted: existingItem is CropTask ? existingItem.isCompleted : false,
                  );
                  
                  if (existingItem is CropTask) {
                    Provider.of<CropService>(context, listen: false).updateTask(crop.id, task);
                  } else {
                    Provider.of<CropService>(context, listen: false).addTask(crop.id, task);
                    // Tự động tạo nhắc nhở cho công việc mới
                    _createReminderForTask(crop, task);
                  }
                } else if (cost > 0 || note.isNotEmpty) {
                  // Case 2: Expense
                  String expenseType = 'Other';
                  if (selectedType == 'Sowing') {
                    expenseType = 'Seed';
                  } else if (selectedType == 'Fertilizing') {
                    expenseType = 'Fertilizer';
                  } else if (selectedType == 'Spraying') {
                    expenseType = 'Pesticide';
                  } else if (selectedType == 'Harvesting') {
                    expenseType = 'Labor';
                  }

                  final expense = CropExpense(
                    id: existingItem is CropExpense ? existingItem.id : DateTime.now().toString(),
                    date: finalDateTime,
                    description: note.isEmpty ? 'Chi phí khác' : note,
                    amount: cost,
                    type: expenseType,
                  );

                  if (existingItem is CropExpense) {
                    Provider.of<CropService>(context, listen: false).updateExpense(crop.id, expense);
                  } else {
                    Provider.of<CropService>(context, listen: false).addExpense(crop.id, expense);
                  }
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

  Widget _buildImagesTab(Crop crop) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddImageDialog(context, crop),
        child: const Icon(Icons.add_a_photo),
      ),
      body: crop.images.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.image_not_supported, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text('Chưa có hình ảnh nào', style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 0.8,
              ),
              itemCount: crop.images.length,
              itemBuilder: (context, index) {
                final image = crop.images[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: InkWell(
                    onTap: () => _showFullScreenImage(context, image.imagePath),
                    onLongPress: () {
                      // Option to delete or edit image
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Tùy chọn'),
                          content: const Text('Bạn muốn làm gì với ảnh này?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                            TextButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                final picker = ImagePicker();
                                
                                // Show options to choose from camera or gallery
                                showModalBottomSheet(
                                  context: context,
                                  builder: (ctx2) => SafeArea(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ListTile(
                                          leading: const Icon(Icons.camera_alt),
                                          title: const Text('Chụp ảnh mới'),
                                          onTap: () async {
                                            Navigator.pop(ctx2);
                                            final XFile? photo = await picker.pickImage(source: ImageSource.camera);
                                            if (photo != null && context.mounted) {
                                              Provider.of<CropService>(context, listen: false)
                                                  .updateCropImage(crop.id, image.id, photo.path);
                                            }
                                          },
                                        ),
                                        ListTile(
                                          leading: const Icon(Icons.photo_library),
                                          title: const Text('Chọn từ thư viện'),
                                          onTap: () async {
                                            Navigator.pop(ctx2);
                                            final XFile? photo = await picker.pickImage(source: ImageSource.gallery);
                                            if (photo != null && context.mounted) {
                                              Provider.of<CropService>(context, listen: false)
                                                  .updateCropImage(crop.id, image.id, photo.path);
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Sửa ảnh', style: TextStyle(color: Colors.blue)),
                            ),
                            TextButton(
                              onPressed: () {
                                Provider.of<CropService>(context, listen: false).deleteCropImage(crop.id, image.id);
                                Navigator.pop(ctx);
                              },
                              child: const Text('Xóa', style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Image.file(
                            File(image.imagePath),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.grey[200],
                                child: const Icon(Icons.broken_image, color: Colors.grey),
                              );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat('dd/MM/yyyy').format(image.date),
                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                              if (image.note != null && image.note!.isNotEmpty)
                                Text(
                                  image.note!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _showFullScreenImage(BuildContext context, String imagePath) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.file(File(imagePath)),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddImageDialog(BuildContext context, Crop crop) async {
    final picker = ImagePicker();
    
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Chụp ảnh'),
              onTap: () async {
                Navigator.pop(ctx);
                final XFile? photo = await picker.pickImage(source: ImageSource.camera);
                if (photo != null && context.mounted) {
                  _showImageNoteDialog(context, crop, photo.path);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Chọn từ thư viện'),
              onTap: () async {
                Navigator.pop(ctx);
                final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                if (image != null && context.mounted) {
                  _showImageNoteDialog(context, crop, image.path);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showImageNoteDialog(BuildContext context, Crop crop, String imagePath) {
    final noteController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Thêm ảnh mới'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 150,
                  width: double.infinity,
                  child: Image.file(File(imagePath), fit: BoxFit.cover),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Ngày chụp: ${DateFormat('dd/MM/yyyy').format(selectedDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => selectedDate = picked);
                  },
                ),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú (Tùy chọn)',
                    hintText: 'VD: Cây phát triển tốt, lá vàng...',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () {
                final newImage = CropImage(
                  id: DateTime.now().toString(),
                  date: selectedDate,
                  imagePath: imagePath,
                  note: noteController.text.trim(),
                );
                Provider.of<CropService>(context, listen: false).addCropImage(crop.id, newImage);
                Navigator.pop(ctx);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIssuesTab(Crop crop) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showReportIssueDialog(context, crop),
        backgroundColor: Colors.redAccent,
        child: const Icon(Icons.report_problem),
      ),
      body: crop.issues.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.bug_report_outlined, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text('Chưa có vấn đề nào được ghi nhận', style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: crop.issues.length,
              itemBuilder: (context, index) {
                final issue = crop.issues[index];
                Color severityColor = Colors.orange;
                if (issue.severity == 'Nhẹ') {
                  severityColor = Colors.yellow[700]!;
                }
                if (issue.severity == 'Nghiêm trọng') {
                  severityColor = Colors.red;
                }
                if (issue.severity == 'Mất trắng') {
                  severityColor = Colors.black;
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: issue.isResolved ? Colors.green : severityColor.withValues(alpha: 0.2),
                      child: Icon(
                        issue.isResolved ? Icons.check : Icons.warning, 
                        color: issue.isResolved ? Colors.white : severityColor
                      ),
                    ),
                    title: Text(
                      issue.type, 
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: issue.isResolved ? TextDecoration.lineThrough : null,
                        color: issue.isResolved ? Colors.grey : null,
                      )
                    ),
                    subtitle: Text('${DateFormat('dd/MM/yyyy').format(issue.date)} - ${issue.severity}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: issue.isResolved,
                          onChanged: (val) {
                            Provider.of<CropService>(context, listen: false)
                                .toggleIssueResolution(crop.id, issue.id, val ?? false);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit, size: 20, color: Colors.blueGrey),
                          onPressed: () => _showReportIssueDialog(context, crop, existingIssue: issue),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, size: 20, color: Colors.redAccent),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Xóa vấn đề?'),
                                content: const Text('Bạn có chắc chắn muốn xóa báo cáo này không?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                                  TextButton(
                                    onPressed: () {
                                      Provider.of<CropService>(context, listen: false).deleteCropIssue(crop.id, issue.id);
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
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (issue.description.isNotEmpty) ...[
                              const Text('Mô tả:', style: TextStyle(fontWeight: FontWeight.bold)),
                              Text(issue.description),
                              const SizedBox(height: 8),
                            ],
                            if (issue.solution.isNotEmpty) ...[
                              const Text('Giải pháp:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                              Text(issue.solution),
                              const SizedBox(height: 8),
                            ],
                            if (issue.imagePath != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: GestureDetector(
                                  onTap: () => _showFullScreenImage(context, issue.imagePath!),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      File(issue.imagePath!),
                                      height: 150,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  void _showReportIssueDialog(BuildContext context, Crop crop, {CropIssue? existingIssue}) {
    final descriptionController = TextEditingController(text: existingIssue?.description);
    final solutionController = TextEditingController(text: existingIssue?.solution);
    String selectedType = existingIssue?.type ?? 'Sâu bệnh';
    String selectedSeverity = existingIssue?.severity ?? 'Trung bình';
    DateTime selectedDate = existingIssue?.date ?? DateTime.now();
    String? imagePath = existingIssue?.imagePath;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(existingIssue == null ? 'Báo cáo vấn đề' : 'Chỉnh sửa vấn đề'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Loại vấn đề'),
                  items: ['Sâu bệnh', 'Thiên tai', 'Dinh dưỡng', 'Khác']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (val) => setState(() => selectedType = val!),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedSeverity,
                  decoration: const InputDecoration(labelText: 'Mức độ'),
                  items: ['Nhẹ', 'Trung bình', 'Nghiêm trọng', 'Mất trắng']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (val) => setState(() => selectedSeverity = val!),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(labelText: 'Mô tả chi tiết', border: OutlineInputBorder()),
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: solutionController,
                  decoration: const InputDecoration(labelText: 'Giải pháp (nếu có)', border: OutlineInputBorder()),
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Ngày phát hiện: ${DateFormat('dd/MM/yyyy').format(selectedDate)}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => selectedDate = picked);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(imagePath == null ? 'Đính kèm ảnh' : 'Đã chọn ảnh'),
                  trailing: const Icon(Icons.add_photo_alternate),
                  onTap: () async {
                    // Show bottom sheet to choose camera or gallery
                    showModalBottomSheet(
                      context: context,
                      builder: (ctx2) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.camera_alt),
                              title: const Text('Chụp ảnh'),
                              onTap: () async {
                                Navigator.pop(ctx2);
                                final picker = ImagePicker();
                                final XFile? photo = await picker.pickImage(source: ImageSource.camera);
                                if (photo != null) {
                                  setState(() => imagePath = photo.path);
                                }
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.photo_library),
                              title: const Text('Chọn từ thư viện'),
                              onTap: () async {
                                Navigator.pop(ctx2);
                                final picker = ImagePicker();
                                final XFile? photo = await picker.pickImage(source: ImageSource.gallery);
                                if (photo != null) {
                                  setState(() => imagePath = photo.path);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
              onPressed: () {
                if (selectedSeverity == 'Mất trắng' && (existingIssue == null || existingIssue.severity != 'Mất trắng')) {
                  // Show confirmation for total failure
                  showDialog(
                    context: context,
                    builder: (confirmCtx) => AlertDialog(
                      title: const Text('Xác nhận thất thu?'),
                      content: const Text('Bạn đã chọn mức độ "Mất trắng". Điều này sẽ đánh dấu vụ mùa là thất bại và kết thúc vụ mùa. Bạn có chắc chắn không?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(confirmCtx), child: const Text('Không')),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(confirmCtx); // Close confirm dialog
                            _submitIssue(
                              context, 
                              crop, 
                              selectedType, 
                              selectedSeverity, 
                              selectedDate, 
                              descriptionController.text, 
                              solutionController.text, 
                              imagePath,
                              existingIssue: existingIssue
                            );
                            Navigator.pop(ctx); // Close report dialog
                          },
                          child: const Text('Có, xác nhận', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );
                } else {
                  _submitIssue(
                    context, 
                    crop, 
                    selectedType, 
                    selectedSeverity, 
                    selectedDate, 
                    descriptionController.text, 
                    solutionController.text, 
                    imagePath,
                    existingIssue: existingIssue
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  void _submitIssue(
    BuildContext context, 
    Crop crop, 
    String type, 
    String severity, 
    DateTime date, 
    String description, 
    String solution, 
    String? imagePath,
    {CropIssue? existingIssue}
  ) {
    final issue = CropIssue(
      id: existingIssue?.id ?? DateTime.now().toString(),
      date: date,
      type: type,
      severity: severity,
      description: description,
      solution: solution,
      imagePath: imagePath,
      isResolved: existingIssue?.isResolved ?? false,
    );
    
    if (existingIssue != null) {
      Provider.of<CropService>(context, listen: false).updateCropIssue(crop.id, issue);
    } else {
      Provider.of<CropService>(context, listen: false).addCropIssue(crop.id, issue);
    }
  }
}
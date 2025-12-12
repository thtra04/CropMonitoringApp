import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/notification_service.dart';
import '../services/mongodb_service.dart';
import '../services/crop_service.dart';
import '../repositories/reminder_repository.dart';
import '../models/reminder.dart';

class ReminderLogScreen extends StatefulWidget {
  const ReminderLogScreen({super.key});

  @override
  State<ReminderLogScreen> createState() => _ReminderLogScreenState();
}

class _ReminderLogScreenState extends State<ReminderLogScreen> with SingleTickerProviderStateMixin {
  final NotificationService _notificationService = NotificationService();
  List<Reminder> _reminders = [];
  bool _isLoading = true;
  String _filterType = 'all'; // 'all', 'pending', 'completed', 'today'
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          switch (_tabController.index) {
            case 0: _filterType = 'all'; break;
            case 1: _filterType = 'today'; break;
            case 2: _filterType = 'pending'; break;
            case 3: _filterType = 'completed'; break;
          }
        });
        _loadReminders();
      }
    });
    _loadReminders();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReminders() async {
    setState(() => _isLoading = true);
    
    try {
      final mongoService = await MongoDBService.getInstance();
      if (!mounted) return;
      final reminderRepo = ReminderRepository(mongoService);
      final cropService = Provider.of<CropService>(context, listen: false);
      
      List<Reminder> reminders;
      
      switch (_filterType) {
        case 'pending':
          reminders = await reminderRepo.getPendingReminders(cropService.userId);
          break;
        case 'completed':
          final all = await reminderRepo.getRemindersByUserId(cropService.userId);
          reminders = all.where((r) => r.isCompleted).toList();
          break;
        case 'today':
          final now = DateTime.now();
          final start = DateTime(now.year, now.month, now.day);
          final end = start.add(const Duration(days: 1));
          reminders = await reminderRepo.getRemindersInRange(
            cropService.userId, start, end
          );
          break;
        default:
          reminders = await reminderRepo.getRemindersByUserId(cropService.userId);
      }
      
      // Sort by scheduledTime
      reminders.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
      
      debugPrint('📋 Loaded ${reminders.length} reminders from database');
      for (var r in reminders.take(3)) {
        debugPrint('   - ${r.id}: ${r.title} | isCompleted=${r.isCompleted}');
      }
      
      setState(() {
        _reminders = reminders;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading reminders: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteReminder(Reminder reminder) async {
    try {
      final mongoService = await MongoDBService.getInstance();
      final reminderRepo = ReminderRepository(mongoService);
      
      await reminderRepo.deleteReminder(reminder.id!);
      await _notificationService.cancelNotification(reminder.notificationId);
      
      if (!mounted) return;
      _loadReminders();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✓ Đã xóa nhắc nhở')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  Future<void> _toggleComplete(Reminder reminder) async {
    if (reminder.id == null) {
      debugPrint('❌ Cannot toggle - reminder has no ID');
      return;
    }
    
    final newCompletedState = !reminder.isCompleted;
    debugPrint('🔄 Toggling reminder ${reminder.id}: ${reminder.isCompleted} -> $newCompletedState');
    
    try {
      final mongoService = await MongoDBService.getInstance();
      final reminderRepo = ReminderRepository(mongoService);
      
      // Update MongoDB
      await reminderRepo.updateReminder(
        reminder.id!, 
        {'isCompleted': newCompletedState}
      );
      debugPrint('✅ MongoDB updated successfully');
      
      if (!mounted) return;

      // If linked to crop task, update task completion too
      if (reminder.taskId != null && reminder.cropId != null) {
        debugPrint('🔗 Updating linked crop task ${reminder.taskId}');
        await _updateCropTaskCompletion(reminder.cropId!, reminder.taskId!, newCompletedState);
      }
      
      if (!mounted) return;

      // Reload reminders to get fresh data from DB
      await _loadReminders();
      debugPrint('💾 Reminders reloaded from database');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newCompletedState 
              ? '✓ Đã hoàn thành nhắc nhở' 
              : '↩️ Đã đặt lại chưa hoàn thành'
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error toggling reminder: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _updateCropTaskCompletion(String cropId, String taskId, bool isCompleted) async {
    try {
      final cropService = Provider.of<CropService>(context, listen: false);
      final crop = cropService.crops.firstWhere((c) => c.id == cropId, orElse: () => throw 'Crop not found');
      
      final taskIndex = crop.tasks.indexWhere((t) => t.id == taskId);
      if (taskIndex == -1) {
        debugPrint('⚠️ Task $taskId not found in crop $cropId');
        return;
      }
      
      crop.tasks[taskIndex].isCompleted = isCompleted;
      cropService.updateCrop(crop);
      debugPrint('✅ Crop task updated: ${crop.tasks[taskIndex].title} -> $isCompleted');
    } catch (e) {
      debugPrint('❌ Error updating crop task: $e');
    }
  }

  void _showAddReminderDialog({Reminder? editReminder}) async {
    final titleController = TextEditingController(text: editReminder?.title ?? '');
    final bodyController = TextEditingController(text: editReminder?.body ?? '');
    DateTime selectedDate = editReminder?.scheduledTime ?? DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(editReminder?.scheduledTime ?? DateTime.now());
    String selectedType = editReminder?.type ?? 'custom';
    String? selectedCropId = editReminder?.cropId;
    
    final cropService = Provider.of<CropService>(context, listen: false);
    final crops = cropService.crops;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(editReminder == null ? 'Tạo Nhắc Nhở' : 'Sửa Nhắc Nhở'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
                  value: selectedType,
                  decoration: const InputDecoration(
                    labelText: 'Loại nhắc nhở',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'custom', child: Text('📝 Tùy chỉnh')),
                    DropdownMenuItem(value: 'task', child: Text('✓ Công việc')),
                    DropdownMenuItem(value: 'fertilizer', child: Text('🌱 Bón phân')),
                    DropdownMenuItem(value: 'issue', child: Text('⚠️ Cảnh báo')),
                  ],
                  onChanged: (val) => setDialogState(() => selectedType = val!),
                ),
                const SizedBox(height: 12),
                if (crops.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: selectedCropId,
                    decoration: const InputDecoration(
                      labelText: 'Vụ mùa (tùy chọn)',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Không chọn')),
                      ...crops.map((c) => DropdownMenuItem(
                        value: c.id,
                        child: Text(c.name),
                      )),
                    ],
                    onChanged: (val) => setDialogState(() => selectedCropId = val),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Tiêu đề',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.title),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bodyController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.notes),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.calendar_today, color: Colors.blue),
                  title: const Text('Ngày'),
                  subtitle: Text(DateFormat('dd/MM/yyyy').format(selectedDate)),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (date != null) {
                      setDialogState(() => selectedDate = date);
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.access_time, color: Colors.orange),
                  title: const Text('Giờ'),
                  subtitle: Text(selectedTime.format(context)),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: selectedTime,
                    );
                    if (time != null) {
                      setDialogState(() => selectedTime = time);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (titleController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vui lòng nhập tiêu đề')),
                  );
                  return;
                }
                
                final scheduledDateTime = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  selectedDate.day,
                  selectedTime.hour,
                  selectedTime.minute,
                );
                
                if (scheduledDateTime.isBefore(DateTime.now())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Thời gian phải trong tương lai')),
                  );
                  return;
                }
                
                try {
                  final mongoService = await MongoDBService.getInstance();
                  final reminderRepo = ReminderRepository(mongoService);
                  
                  String? cropName;
                  if (selectedCropId != null) {
                    final crop = crops.firstWhere((c) => c.id == selectedCropId);
                    cropName = crop.name;
                  }
                  
                  final reminder = Reminder(
                    id: editReminder?.id,
                    userId: cropService.userId,
                    title: titleController.text,
                    body: bodyController.text,
                    scheduledTime: scheduledDateTime,
                    type: selectedType,
                    cropId: selectedCropId,
                    cropName: cropName,
                  );
                  
                  if (editReminder == null) {
                    await reminderRepo.createReminder(reminder);
                  } else {
                    await reminderRepo.updateReminder(editReminder.id!, {
                      'title': reminder.title,
                      'body': reminder.body,
                      'scheduledTime': reminder.scheduledTime.toIso8601String(),
                      'type': reminder.type,
                      'cropId': reminder.cropId,
                      'cropName': reminder.cropName,
                    });
                  }
                  
                  // Schedule notification with formatted time
                  final timeStr = DateFormat('HH:mm, dd/MM/yyyy').format(scheduledDateTime);
                  final isToday = DateUtils.isSameDay(scheduledDateTime, DateTime.now());
                  
                  final notificationBody = reminder.body.isNotEmpty 
                    ? '${reminder.body}\n⏰ Thời gian: $timeStr'
                    : '⏰ Thời gian: $timeStr';
                  
                  await _notificationService.scheduleNotification(
                    id: reminder.notificationId,
                    title: isToday ? '⚡ ${reminder.title}' : reminder.title,
                    body: notificationBody,
                    scheduledDate: scheduledDateTime,
                    priority: isToday,
                  );
                  
                  if (!context.mounted) return;
                  Navigator.pop(ctx);
                  _loadReminders();
                  
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(editReminder == null 
                        ? '✓ Đã tạo nhắc nhở' 
                        : '✓ Đã cập nhật nhắc nhở'
                      )),
                    );
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lỗi: $e')),
                  );
                }
              },
              child: Text(editReminder == null ? 'Tạo' : 'Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'task': return Icons.task_alt;
      case 'fertilizer': return Icons.eco;
      case 'issue': return Icons.warning_amber;
      default: return Icons.notifications_active;
    }
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'task': return Colors.blue;
      case 'fertilizer': return Colors.green;
      case 'issue': return Colors.orange;
      default: return Colors.purple;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhật ký Nhắc nhở'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.all_inclusive), text: 'Tất cả'),
            Tab(icon: Icon(Icons.today), text: 'Hôm nay'),
            Tab(icon: Icon(Icons.schedule), text: 'Chờ xử lý'),
            Tab(icon: Icon(Icons.check_circle), text: 'Hoàn thành'),
          ],
          isScrollable: false,
          labelStyle: const TextStyle(fontSize: 11),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _reminders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _filterType == 'completed' 
                          ? Icons.check_circle_outline 
                          : Icons.notifications_off, 
                        size: 80, 
                        color: Colors.grey[300]
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _filterType == 'completed'
                          ? 'Chưa có nhắc nhở nào hoàn thành'
                          : _filterType == 'today'
                            ? 'Không có nhắc nhở nào hôm nay'
                            : 'Chưa có nhắc nhở nào',
                        style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => _showAddReminderDialog(),
                        icon: const Icon(Icons.add),
                        label: const Text('Tạo nhắc nhở mới'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadReminders,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _reminders.length,
                    itemBuilder: (context, index) {
                      final reminder = _reminders[index];
                      final isPast = reminder.scheduledTime.isBefore(DateTime.now());
                      final isToday = DateUtils.isSameDay(reminder.scheduledTime, DateTime.now());
                      
                      return Card(
                        key: ValueKey('${reminder.id}_${reminder.isCompleted}'),
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        elevation: reminder.isCompleted ? 0 : 2,
                        color: reminder.isCompleted 
                          ? Colors.grey[100]
                          : isToday 
                            ? Colors.blue[50]
                            : isPast
                              ? Colors.red[50]
                              : Colors.white,
                        child: InkWell(
                          onTap: () => _showAddReminderDialog(editReminder: reminder),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: _getTypeColor(reminder.type).withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        _getTypeIcon(reminder.type),
                                        color: _getTypeColor(reminder.type),
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            reminder.title,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              decoration: reminder.isCompleted 
                                                ? TextDecoration.lineThrough 
                                                : null,
                                              color: reminder.isCompleted
                                                ? Colors.grey
                                                : Colors.black,
                                            ),
                                          ),
                                          if (reminder.cropName != null) ...[
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Icon(Icons.grass, size: 14, color: Colors.green[700]),
                                                const SizedBox(width: 4),
                                                Text(
                                                  reminder.cropName!,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.green[700],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Checkbox(
                                      value: _reminders[index].isCompleted,
                                      onChanged: (_) => _toggleComplete(_reminders[index]),
                                      activeColor: Colors.green,
                                    ),
                                  ],
                                ),
                                if (reminder.body.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    reminder.body,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: reminder.isCompleted 
                                        ? Colors.grey 
                                        : Colors.black87,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      isPast ? Icons.event_busy : Icons.schedule,
                                      size: 16,
                                      color: isPast 
                                        ? Colors.red 
                                        : isToday 
                                          ? Colors.blue 
                                          : Colors.grey,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      DateFormat('HH:mm - dd/MM/yyyy').format(reminder.scheduledTime),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isPast 
                                          ? Colors.red[700]
                                          : isToday
                                            ? Colors.blue[700]
                                            : Colors.grey[700],
                                        fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                    if (isPast && !reminder.isCompleted) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.red,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'Quá hạn',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20),
                                      color: Colors.red,
                                      onPressed: () {
                                        showDialog(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Xóa nhắc nhở?'),
                                            content: const Text('Bạn có chắc chắn muốn xóa nhắc nhở này?'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx),
                                                child: const Text('Hủy'),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  Navigator.pop(ctx);
                                                  _deleteReminder(reminder);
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
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'test_notification',
            onPressed: () async {
              // Check permission first
              final hasPermission = await _notificationService.checkPermissions();
              debugPrint('📱 Has notification permission: $hasPermission');
              
              if (!mounted) return;
              
              if (!hasPermission) {
                if (!mounted) return;
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                      title: const Text('⚠️ Chưa có quyền thông báo'),
                      content: const Text(
                        'App cần quyền để gửi thông báo nhắc nhở.\n\n'
                        'Vui lòng:\n'
                        '1. Vào Settings điện thoại\n'
                        '2. Tìm app "crop_monitoring_app"\n'
                        '3. Bật Notifications\n'
                        '4. Bật "Show notifications"\n'
                        '5. Quay lại và test lại'
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Đóng'),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _notificationService.requestPermissions();
                          },
                          child: const Text('Thử request lại'),
                        ),
                      ],
                    ),
                  );
                return;
              }
              
              await _notificationService.testNotification();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('🧪 Đã gửi test notification! Kiểm tra notification tray ↓'),
                  duration: Duration(seconds: 3),
                ),
              );
            },
            tooltip: 'Test Notification',
            child: const Icon(Icons.bug_report),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            heroTag: 'create_reminder',
            onPressed: () => _showAddReminderDialog(),
            icon: const Icon(Icons.add_alert),
            label: const Text('Tạo nhắc nhở'),
          ),
        ],
      ),
    );
  }
}

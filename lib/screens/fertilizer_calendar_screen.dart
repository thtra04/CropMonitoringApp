import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/crop.dart';
import '../models/crop_expense.dart';
import '../services/crop_service.dart';
import '../services/fertilizer_recommendation_service.dart';

// Helper class to wrap recommendation data
class FertilizerRecommendation {
  final DateTime date;
  final String title;
  final String description;

  FertilizerRecommendation({
    required this.date,
    required this.title,
    required this.description,
  });

  factory FertilizerRecommendation.fromMap(Map<String, dynamic> map) {
    return FertilizerRecommendation(
      date: map['date'],
      title: map['title'],
      description: map['description'],
    );
  }
}

class FertilizerCalendarScreen extends StatefulWidget {
  final Crop crop;

  const FertilizerCalendarScreen({super.key, required this.crop});

  @override
  State<FertilizerCalendarScreen> createState() => _FertilizerCalendarScreenState();
}

class _FertilizerCalendarScreenState extends State<FertilizerCalendarScreen> {
  late final ValueNotifier<List<dynamic>> _selectedEvents;
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _selectedEvents = ValueNotifier(_getEventsForDay(_selectedDay!));
  }

  @override
  void dispose() {
    _selectedEvents.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<dynamic> _getEventsForDay(DateTime day) {
    final cropService = Provider.of<CropService>(context, listen: false);
    
    // 1. Get Recommendations
    final rawRecommendations = FertilizerRecommendationService.getRecommendations(widget.crop);
    final recommendations = rawRecommendations
        .map((map) => FertilizerRecommendation.fromMap(map))
        .where((rec) => _isSameDay(rec.date, day))
        .toList();

    // 2. Get Actual Expenses (Logs)
    // Find the current crop in the service to ensure we have the latest data
    final currentCrop = cropService.crops.firstWhere(
      (c) => c.id == widget.crop.id, 
      orElse: () => widget.crop
    );
    
    final expenses = currentCrop.expenses;
    final dayExpenses = expenses.where((exp) => 
      exp.type == 'Fertilizer' && _isSameDay(exp.date, day)
    ).toList();

    return [...recommendations, ...dayExpenses];
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    if (!_isSameDay(_selectedDay, selectedDay)) {
      setState(() {
        _selectedDay = selectedDay;
        _focusedDay = focusedDay;
      });

      _selectedEvents.value = _getEventsForDay(selectedDay);
    }
  }

  void _addFertilizerLog() {
    if (_selectedDay == null) return;

    final costController = TextEditingController();
    final noteController = TextEditingController();
    final quantityController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ghi nhật ký bón phân\n${DateFormat('dd/MM/yyyy').format(_selectedDay!)}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: quantityController,
                decoration: const InputDecoration(labelText: 'Số lượng (kg)'),
                keyboardType: TextInputType.number,
                autocorrect: false,
                enableSuggestions: false,
              ),
              TextField(
                controller: costController,
                decoration: const InputDecoration(labelText: 'Chi phí (VNĐ)'),
                keyboardType: TextInputType.number,
                autocorrect: false,
                enableSuggestions: false,
              ),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(labelText: 'Ghi chú (Loại phân bón...)'),
                autocorrect: false,
                enableSuggestions: false,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              if (costController.text.isEmpty || quantityController.text.isEmpty) return;

              final newExpense = CropExpense(
                id: DateTime.now().toString(),
                date: _selectedDay!,
                type: 'Fertilizer',
                amount: double.tryParse(costController.text) ?? 0,
                quantity: double.tryParse(quantityController.text) ?? 0,
                description: noteController.text,
              );

              // Pass cropId as the first argument
              Provider.of<CropService>(context, listen: false).addExpense(widget.crop.id, newExpense);
              
              // Refresh events
              _selectedEvents.value = _getEventsForDay(_selectedDay!);
              setState(() {}); // Trigger rebuild to show marker

              Navigator.of(ctx).pop();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Calculate safe range ensuring 'now' is included to prevent crashes
    final now = DateTime.now();
    var firstDay = widget.crop.plantingDate.subtract(const Duration(days: 30));
    var lastDay = widget.crop.plantingDate.add(Duration(days: widget.crop.durationDays + 30));

    if (now.isBefore(firstDay)) firstDay = now.subtract(const Duration(days: 1));
    if (now.isAfter(lastDay)) lastDay = now.add(const Duration(days: 1));

    // Ensure focusedDay is within range (in case it was set to a date that is now out of bounds)
    DateTime validFocusedDay = _focusedDay;
    if (validFocusedDay.isBefore(firstDay)) validFocusedDay = firstDay;
    if (validFocusedDay.isAfter(lastDay)) validFocusedDay = lastDay;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch bón phân'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addFertilizerLog,
        tooltip: 'Thêm nhật ký bón phân',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          TableCalendar(
            firstDay: firstDay,
            lastDay: lastDay,
            focusedDay: validFocusedDay,
            calendarFormat: _calendarFormat,
            selectedDayPredicate: (day) => _isSameDay(_selectedDay, day),
            onDaySelected: _onDaySelected,
            onFormatChanged: (format) {
              if (_calendarFormat != format) {
                setState(() {
                  _calendarFormat = format;
                });
              }
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
            eventLoader: _getEventsForDay,
            calendarStyle: const CalendarStyle(
              markerDecoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
              ),
            ),
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, date, events) {
                if (events.isEmpty) return null;
                
                bool hasRecommendation = events.any((e) => e is FertilizerRecommendation);
                bool hasLog = events.any((e) => e is CropExpense);

                List<Widget> markers = [];
                if (hasRecommendation) {
                  markers.add(
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.orange, // Recommendation color
                      ),
                      width: 7.0,
                      height: 7.0,
                    ),
                  );
                }
                if (hasLog) {
                  markers.add(
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.green, // Log color
                      ),
                      width: 7.0,
                      height: 7.0,
                    ),
                  );
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: markers,
                );
              },
            ),
          ),
          const SizedBox(height: 8.0),
          Expanded(
            child: ValueListenableBuilder<List<dynamic>>(
              valueListenable: _selectedEvents,
              builder: (context, value, _) {
                if (value.isEmpty) {
                  return const Center(child: Text('Không có sự kiện nào.'));
                }
                return ListView.builder(
                  itemCount: value.length,
                  itemBuilder: (context, index) {
                    final event = value[index];
                    
                    if (event is FertilizerRecommendation) {
                      return Card(
                        color: Colors.orange[50],
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: ListTile(
                          leading: const Icon(Icons.lightbulb, color: Colors.orange),
                          title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(event.description),
                        ),
                      );
                    } else if (event is CropExpense) {
                      return Card(
                        color: Colors.green[50],
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: ListTile(
                          leading: const Icon(Icons.check_circle, color: Colors.green),
                          title: Text('Đã bón: ${event.description}'),
                          subtitle: Text('${event.quantity} kg - ${NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(event.amount)}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () {
                              // Confirm delete
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Xóa nhật ký?'),
                                  content: const Text('Bạn có chắc muốn xóa nhật ký này không?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(),
                                      child: const Text('Hủy'),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        Provider.of<CropService>(context, listen: false).deleteExpense(widget.crop.id, event.id);
                                        Navigator.of(ctx).pop();
                                        _selectedEvents.value = _getEventsForDay(_selectedDay!);
                                        setState(() {});
                                      },
                                      child: const Text('Xóa', style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }
                    return const SizedBox();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

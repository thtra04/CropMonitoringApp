import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/crop.dart';
import '../models/yield_prediction.dart';
import '../models/yield_prediction_record.dart';
import '../services/crop_service.dart';
import '../services/weather_service.dart';
import '../services/location_service.dart';
import '../services/yield_service.dart';

class YieldPredictionScreen extends StatefulWidget {
  const YieldPredictionScreen({super.key});

  @override
  State<YieldPredictionScreen> createState() => _YieldPredictionScreenState();
}

class _YieldPredictionScreenState extends State<YieldPredictionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _areaController = TextEditingController();
  final _fertilizerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  
  Crop? _selectedCrop;
  bool _isLoading = false;
  // String? _error; // Unused field removed
  
  // Chat state
  final List<PredictionChatMessage> _messages = [];
  List<YieldPredictionRecord> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    // Auto-select first crop if available
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final crops = Provider.of<CropService>(context, listen: false).crops;
      if (crops.isNotEmpty) {
        setState(() {
          _selectedCrop = crops.first;
          _areaController.text = _selectedCrop!.area.toString();
          double totalFertilizer = _selectedCrop!.expenses
              .where((e) => e.type == 'Fertilizer')
              .fold(0.0, (sum, e) => sum + e.quantity);
          _fertilizerController.text = totalFertilizer > 0 ? totalFertilizer.toString() : '';
        });
      }
    });
  }

  Future<void> _loadHistory() async {
    final userId = Provider.of<CropService>(context, listen: false).userId;
    final history = await YieldService.getPredictionHistory(userId);
    setState(() {
      _history = history;
    });
  }

  Future<void> _deleteHistoryItem(YieldPredictionRecord record) async {
    if (record.id != null) {
      await YieldService.deletePrediction(record.id!);
      await _loadHistory();
      
      // Clear chat if we deleted the current view
      // Simple logic: just clear chat if user deletes anything for now, or check ID
      // For now, let's just reload history.
    }
  }

  void _restoreChatFromHistory(YieldPredictionRecord record) {
    setState(() {
      _messages.clear();
      
      // Reconstruct User Message
      // Try to find crop name from ID or snapshot
      String cropName = "Cây trồng";
      final crops = Provider.of<CropService>(context, listen: false).crops;
      final crop = crops.where((c) => c.id == record.cropId).firstOrNull;
      if (crop != null) {
        cropName = crop.name;
        _selectedCrop = crop;
        _areaController.text = record.inputSnapshot['area']?.toString() ?? crop.area.toString();
      }

      _messages.add(PredictionChatMessage(
        text: "Xem lại dự báo ngày ${DateFormat('dd/MM/yyyy HH:mm').format(record.predictionDate)} cho $cropName.",
        isUser: true,
      ));

      // Reconstruct AI Message
      final prediction = YieldPrediction(
        predictedYield: record.predictedYield,
        minYield: record.minYield,
        maxYield: record.maxYield,
        confidence: record.confidence,
        advice: record.advice,
        factors: List<String>.from(record.factors['factors_list'] ?? []),
        unit: 'tấn', // Default or save in record
      );

      _messages.add(PredictionChatMessage(
        text: record.advice,
        isUser: false,
        prediction: prediction,
      ));
    });
    
    // Close drawer
    if (_scaffoldKey.currentState?.isEndDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _predictYield() async {
    if (!_formKey.currentState!.validate()) return;

    final cropService = Provider.of<CropService>(context, listen: false);

    setState(() {
      _isLoading = true;
      // _error = null; // Unused field removed
      _messages.clear(); // Clear old chat
      // Add User Message
      _messages.add(PredictionChatMessage(
        text: "Yêu cầu phân tích năng suất cho vụ mùa ${_selectedCrop?.name ?? 'này'} với toàn bộ dữ liệu lịch sử và thời tiết.",
        isUser: true,
      ));
    });

    try {
      // 1. Get Location
      final locationService = LocationService();
      final location = await locationService.getSavedLocation();
      
      if (location == null) {
        throw Exception('Vui lòng chọn vị trí trong Cài đặt trước.');
      }

      // 2. Fetch Weather Data (including seasonal)
      final weatherService = WeatherService();
      final weatherInfo = await weatherService.fetchWeather(location.latitude, location.longitude);

      // 3. Prepare Crop Data
      Crop cropToPredict;
      if (_selectedCrop != null) {
        cropToPredict = _selectedCrop!;
      } else {
        cropToPredict = Crop(
          id: 'temp',
          name: 'Cây trồng tạm',
          type: 'Lúa',
          variety: 'Unknown',
          plantingDate: DateTime.now(),
          area: double.parse(_areaController.text),
          durationDays: 90,
        );
      }

      // 4. Calculate Yield with AI
      // final cropService = Provider.of<CropService>(context, listen: false); // Moved to top
      final allCrops = cropService.crops;
      
      final result = await YieldService.predictYieldWithAI(
        crop: cropToPredict,
        weatherInfo: weatherInfo,
        area: double.parse(_areaController.text),
        fertilizerAmount: double.tryParse(_fertilizerController.text),
        historicalCrops: allCrops,
        userId: cropService.userId,
      );

      setState(() {
        // Add AI Message with Prediction Data
        _messages.add(PredictionChatMessage(
          text: result.advice.isNotEmpty ? result.advice : "Đã hoàn tất phân tích.",
          isUser: false,
          prediction: result,
        ));
      });
      
      // Reload history to show the new item
      await _loadHistory();

    } catch (e) {
      String errorMessage = e.toString();
      if (errorMessage.contains('quota') || errorMessage.contains('403')) {
        errorMessage = "Hệ thống AI đang quá tải hoặc hết hạn mức. Vui lòng thử lại sau hoặc liên hệ admin.";
      } else if (errorMessage.contains('timeout') || errorMessage.contains('503')) {
        errorMessage = "Kết nối đến AI bị gián đoạn. Vui lòng kiểm tra mạng và thử lại.";
      }

      setState(() {
        // _error = errorMessage; // Unused field removed
        _messages.add(PredictionChatMessage(
          text: "Có lỗi xảy ra: $errorMessage",
          isUser: false,
          isError: true,
        ));
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
      // Scroll to bottom
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final crops = Provider.of<CropService>(context).crops;

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: const Text('Trợ lý AI Dự báo'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              _scaffoldKey.currentState?.openEndDrawer();
            },
          ),
        ],
      ),
      endDrawer: Drawer(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.only(top: 50, bottom: 20, left: 20, right: 20),
              color: Colors.green,
              width: double.infinity,
              child: const Text(
                'Lịch sử Dự báo',
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            Expanded(
              child: _history.isEmpty
                  ? const Center(child: Text("Chưa có lịch sử"))
                  : ListView.builder(
                      itemCount: _history.length,
                      itemBuilder: (context, index) {
                        final item = _history[index];
                        return Dismissible(
                          key: Key(item.id?.oid ?? index.toString()),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Colors.red,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: const Icon(Icons.delete, color: Colors.white),
                          ),
                          onDismissed: (direction) {
                            _deleteHistoryItem(item);
                          },
                          child: ListTile(
                            title: Text(
                              DateFormat('dd/MM/yyyy HH:mm').format(item.predictionDate),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${item.predictedYield.toStringAsFixed(1)} tấn - Độ tin cậy ${(item.confidence * 100).toInt()}%',
                            ),
                            onTap: () => _restoreChatFromHistory(item),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Input Section (Collapsible or Fixed)
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.green[50],
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (crops.isNotEmpty)
                    DropdownButtonFormField<Crop>(
                      // value: _selectedCrop, // Deprecated
                      initialValue: _selectedCrop,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Chọn cây trồng',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        fillColor: Colors.white,
                        filled: true,
                      ),
                      items: crops.map((c) => DropdownMenuItem(
                        value: c,
                        child: Text('${c.name} (${c.type})', overflow: TextOverflow.ellipsis),
                      )).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedCrop = val;
                          if (val != null) {
                            _areaController.text = val.area.toString();
                            double totalFertilizer = val.expenses
                                .where((e) => e.type == 'Fertilizer')
                                .fold(0.0, (sum, e) => sum + e.quantity);
                            _fertilizerController.text = totalFertilizer > 0 ? totalFertilizer.toString() : '';
                          }
                        });
                      },
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _areaController,
                          decoration: const InputDecoration(
                            labelText: 'Diện tích (ha)',
                            border: OutlineInputBorder(),
                            fillColor: Colors.white,
                            filled: true,
                          ),
                          keyboardType: TextInputType.number,
                          validator: (v) => v!.isEmpty ? 'Nhập diện tích' : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _predictYield,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: _isLoading
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Text('PHÂN TÍCH NGAY'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // Chat Area
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                return _buildChatMessage(msg);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatMessage(PredictionChatMessage msg) {
    return Column(
      crossAxisAlignment: msg.isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: msg.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!msg.isUser) 
              const CircleAvatar(
                backgroundColor: Colors.green,
                child: Icon(Icons.smart_toy, color: Colors.white),
              ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: msg.isUser ? Colors.blue[100] : (msg.isError ? Colors.red[100] : Colors.white),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      spreadRadius: 1,
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (msg.prediction != null) ...[
                      _buildPredictionSummary(msg.prediction!),
                      const Divider(),
                    ],
                    if (msg.isUser)
                      Text(msg.text, style: const TextStyle(fontSize: 16))
                    else
                      MarkdownBody(data: msg.text),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (msg.isUser) 
              const CircleAvatar(
                backgroundColor: Colors.blue,
                child: Icon(Icons.person, color: Colors.white),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildPredictionSummary(YieldPrediction prediction) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Column(
        children: [
          const Text("DỰ BÁO NĂNG SUẤT", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
          const SizedBox(height: 4),
          Text(
            '${prediction.predictedYield.toStringAsFixed(1)} ${prediction.unit}',
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.green),
          ),
          Text(
            'Khoảng: ${prediction.minYield.toStringAsFixed(1)} - ${prediction.maxYield.toStringAsFixed(1)} ${prediction.unit}',
            style: TextStyle(color: Colors.grey[700], fontSize: 12),
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: prediction.confidence,
            backgroundColor: Colors.grey[300],
            color: Colors.green,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          Text(
            'Độ tin cậy: ${(prediction.confidence * 100).toInt()}%',
            style: TextStyle(color: Colors.grey[600], fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class PredictionChatMessage {
  final String text;
  final bool isUser;
  final bool isError;
  final YieldPrediction? prediction;

  PredictionChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
    this.prediction,
  });
}

import 'package:flutter/material.dart';
import '../services/vietnam_yield_service.dart';
import '../models/yield_prediction.dart';

/// Màn hình demo dự đoán năng suất với Model Vietnam
class VietnamYieldDemoScreen extends StatefulWidget {
  const VietnamYieldDemoScreen({super.key});

  @override
  State<VietnamYieldDemoScreen> createState() => _VietnamYieldDemoScreenState();
}

class _VietnamYieldDemoScreenState extends State<VietnamYieldDemoScreen> {
  final _service = VietnamYieldService();
  final _formKey = GlobalKey<FormState>();
  
  // Form controllers
  String _selectedCrop = 'Lúa';
  double _area = 1.0;
  double? _rainfall;
  double? _temperature;
  double? _pesticides;
  
  YieldPrediction? _prediction;
  bool _isLoading = false;
  String? _errorMessage;
  
  final List<String> _crops = [
    'Lúa',
    'Ngô',
    'Sắn',
    'Khoai tây',
    'Khoai lang',
    'Đậu tương',
    'Lúa mì',
  ];
  
  @override
  void initState() {
    super.initState();
    _initializeService();
  }
  
  Future<void> _initializeService() async {
    try {
      await _service.initialize();
    } catch (e) {
      setState(() {
        _errorMessage = 'Lỗi khởi tạo model: $e';
      });
    }
  }
  
  Future<void> _predict() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _prediction = null;
    });
    
    try {
      final prediction = await _service.predictYield(
        cropType: _selectedCrop,
        area: _area,
        rainfall: _rainfall,
        temperature: _temperature,
        pesticides: _pesticides,
      );
      
      setState(() {
        _prediction = prediction;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Lỗi dự đoán: $e';
        _isLoading = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🇻🇳 Dự Đoán Năng Suất VN'),
        backgroundColor: Colors.green,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Icon(Icons.agriculture, size: 48, color: Colors.green),
                      const SizedBox(height: 8),
                      const Text(
                        'Model AI Dự Đoán Năng Suất',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Độ chính xác: 99.77% cho dữ liệu Việt Nam',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Loại cây
              const Text('🌾 Loại cây trồng *', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedCrop,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.grass),
                ),
                items: _crops.map((crop) {
                  return DropdownMenuItem(
                    value: crop,
                    child: Text(crop),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedCrop = value!;
                  });
                },
              ),
              
              const SizedBox(height: 16),
              
              // Diện tích
              const Text('📐 Diện tích (ha) *', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: _area.toString(),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.square_foot),
                  suffixText: 'ha',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Vui lòng nhập diện tích';
                  final area = double.tryParse(value);
                  if (area == null || area <= 0) return 'Diện tích phải > 0';
                  return null;
                },
                onChanged: (value) {
                  _area = double.tryParse(value) ?? 1.0;
                },
              ),
              
              const SizedBox(height: 16),
              
              // Lượng mưa (tùy chọn)
              const Text('🌧️ Lượng mưa (mm/năm) - Tùy chọn', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Để trống để dùng giá trị mặc định VN (1900mm)', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 8),
              TextFormField(
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.water_drop),
                  suffixText: 'mm',
                  hintText: '1900 (mặc định)',
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  _rainfall = value.isEmpty ? null : double.tryParse(value);
                },
              ),
              
              const SizedBox(height: 16),
              
              // Nhiệt độ (tùy chọn)
              const Text('🌡️ Nhiệt độ TB (°C) - Tùy chọn', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Để trống để dùng giá trị mặc định VN (26.5°C)', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 8),
              TextFormField(
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.thermostat),
                  suffixText: '°C',
                  hintText: '26.5 (mặc định)',
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  _temperature = value.isEmpty ? null : double.tryParse(value);
                },
              ),
              
              const SizedBox(height: 16),
              
              // Thuốc BVTV (tùy chọn)
              const Text('💊 Thuốc BVTV (tấn) - Tùy chọn', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Để trống để model tự ước tính', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 8),
              TextFormField(
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.medical_services),
                  suffixText: 'tấn',
                  hintText: 'Tự động',
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  _pesticides = value.isEmpty ? null : double.tryParse(value);
                },
              ),
              
              const SizedBox(height: 24),
              
              // Nút dự đoán
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _predict,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.psychology),
                label: Text(_isLoading ? 'Đang dự đoán...' : 'Dự đoán năng suất'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Kết quả
              if (_errorMessage != null)
                Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.error, color: Colors.red),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              
              if (_prediction != null) ...[
                Card(
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.analytics, color: Colors.green),
                            SizedBox(width: 8),
                            Text(
                              'KẾT QUẢ DỰ ĐOÁN',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        
                        // Năng suất
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Năng suất dự kiến:', style: TextStyle(fontSize: 16)),
                            Text(
                              '${_prediction!.predictedYield.toStringAsFixed(2)} ${_prediction!.unit}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 12),
                        
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Năng suất/ha:', style: TextStyle(color: Colors.grey.shade700)),
                            Text(
                              '${(_prediction!.predictedYield / _area).toStringAsFixed(3)} tấn/ha',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Khoảng
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Tối thiểu', style: TextStyle(fontSize: 12)),
                                  Text(
                                    _prediction!.minYield.toStringAsFixed(2),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const Icon(Icons.arrow_forward, size: 20),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text('Tối đa', style: TextStyle(fontSize: 12)),
                                  Text(
                                    _prediction!.maxYield.toStringAsFixed(2),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Độ tin cậy
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Độ tin cậy:'),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.green,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${(_prediction!.confidence * 100).toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Yếu tố ảnh hưởng
                        const Text(
                          'Yếu tố ảnh hưởng:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ..._prediction!.factors.map((factor) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('• ', style: TextStyle(fontSize: 16)),
                              Expanded(child: Text(factor)),
                            ],
                          ),
                        )),
                        
                        const SizedBox(height: 16),
                        const Divider(),
                        
                        // Khuyến nghị
                        Text(
                          _prediction!.advice,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
  
  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}

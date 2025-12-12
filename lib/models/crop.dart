import 'crop_expense.dart';
import 'crop_task.dart';
import 'crop_image.dart';
import 'crop_issue.dart';

class Crop {
  final String id;
  final String name; // e.g., "Ruộng Lúa Mùa Thu"
  final String type; // e.g., "Lúa", "Rau màu", "Cây ăn quả", "Cây công nghiệp"
  final String variety; // e.g., "ST25"
  final DateTime plantingDate;
  final double area; // in hectares or m2
  final String status; // "Growing", "Harvested", "Pest Alert", "Failed"
  final int durationDays; // Estimated days to harvest
  final String? fieldId; // ID của thửa ruộng từ bản đồ nông trại
  final List<CropExpense> expenses;
  final List<CropTask> tasks;
  final List<CropImage> images;
  final List<CropIssue> issues;
  
  // New fields for Harvest & Financials
  bool isHarvested;
  bool isFailed; // New field for crop failure
  double actualYield; // in tons or kg
  double sellingPrice; // per unit
  DateTime? harvestDate; // Completion date
  DateTime? harvestStartDate; // Start of harvest

  Crop({
    required this.id,
    required this.name,
    required this.type,
    required this.variety,
    required this.plantingDate,
    required this.area,
    this.status = 'Đang phát triển',
    this.durationDays = 90, // Default value
    this.fieldId,
    List<CropExpense>? expenses,
    List<CropTask>? tasks,
    List<CropImage>? images,
    List<CropIssue>? issues,
    this.isHarvested = false,
    this.isFailed = false,
    this.actualYield = 0.0,
    this.sellingPrice = 0.0,
    this.harvestDate,
    this.harvestStartDate,
  }) : expenses = expenses ?? [],
       tasks = tasks ?? [],
       images = images ?? [],
       issues = issues ?? [];

  DateTime get estimatedHarvestDate => plantingDate.add(Duration(days: durationDays));

  // Updated totalCost to include task costs
  double get totalCost {
    double expenseTotal = expenses.fold(0, (sum, item) => sum + item.amount);
    double taskTotal = tasks.fold(0, (sum, item) => sum + item.cost);
    return expenseTotal + taskTotal;
  }

  double get totalRevenue => isHarvested ? actualYield * sellingPrice : 0.0;
  double get profit => totalRevenue - totalCost;

  // Dynamic Stage Calculation
  String get currentStage {
    if (isFailed) return 'Thất thu';
    if (isHarvested) return 'Đã thu hoạch';
    
    final days = DateTime.now().difference(plantingDate).inDays;
    if (days < 0) return 'Chưa gieo';
    
    double progress = days / durationDays;
    
    if (type == 'Lúa') {
      if (progress < 0.2) return 'Mạ (Cây con)';
      if (progress < 0.5) return 'Đẻ nhánh';
      if (progress < 0.8) return 'Làm đòng - Trổ';
      if (progress < 1.0) return 'Chín';
      return 'Quá hạn thu hoạch';
    } else {
      // Generic stages
      if (progress < 0.25) return 'Cây con';
      if (progress < 0.5) return 'Phát triển thân lá';
      if (progress < 0.8) return 'Ra hoa / Tạo quả';
      if (progress < 1.0) return 'Chín / Thu hoạch';
      return 'Quá hạn';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'variety': variety,
      'plantingDate': plantingDate.toIso8601String(),
      'area': area,
      'status': status,
      'durationDays': durationDays,
      'fieldId': fieldId,
      'expenses': expenses.map((e) => e.toJson()).toList(),
      'tasks': tasks.map((t) => t.toJson()).toList(),
      'images': images.map((i) => i.toJson()).toList(),
      'issues': issues.map((i) => i.toJson()).toList(),
      'isHarvested': isHarvested,
      'isFailed': isFailed,
      'actualYield': actualYield,
      'sellingPrice': sellingPrice,
      'harvestDate': harvestDate?.toIso8601String(),
      'harvestStartDate': harvestStartDate?.toIso8601String(),
    };
  }

  factory Crop.fromJson(Map<String, dynamic> json) {
    return Crop(
      id: json['id'],
      name: json['name'],
      type: json['type'],
      variety: json['variety'],
      plantingDate: DateTime.parse(json['plantingDate']),
      area: (json['area'] ?? 0).toDouble(),
      status: json['status'],
      durationDays: json['durationDays'],
      fieldId: json['fieldId'],
      expenses: (json['expenses'] as List<dynamic>?)
          ?.map((e) => CropExpense.fromJson(e))
          .toList(),
      tasks: (json['tasks'] as List<dynamic>?)
          ?.map((t) => CropTask.fromJson(t))
          .toList(),
      images: (json['images'] as List<dynamic>?)
          ?.map((i) => CropImage.fromJson(i))
          .toList(),
      issues: (json['issues'] as List<dynamic>?)
          ?.map((i) => CropIssue.fromJson(i))
          .toList(),
      isHarvested: json['isHarvested'] ?? false,
      isFailed: json['isFailed'] ?? false,
      actualYield: (json['actualYield'] ?? 0.0).toDouble(),
      sellingPrice: (json['sellingPrice'] ?? 0.0).toDouble(),
      harvestDate: json['harvestDate'] != null ? DateTime.parse(json['harvestDate']) : null,
      harvestStartDate: json['harvestStartDate'] != null ? DateTime.parse(json['harvestStartDate']) : null,
    );
  }
}

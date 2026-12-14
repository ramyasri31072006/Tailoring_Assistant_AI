import 'garment_item.dart';

enum OrderCategory { newStitching, alteration }

enum OrderStatus { pending, completed }

enum PriorityUrgency { redUrgent, yellowSoon, greenNormal }

class OrderModel {
  final String id;
  final String phone;
  final String familyMemberId;
  final String customerName;
  final OrderCategory category;
  final List<GarmentItem> garments;
  final DateTime createdAt;
  final DateTime deadlineDate;
  final DateTime? completedAt;
  final DateTime? pickedUpAt;
  final OrderStatus status;
  final double paidAmount;

  const OrderModel({
    required this.id,
    required this.phone,
    required this.familyMemberId,
    required this.customerName,
    required this.category,
    required this.garments,
    required this.createdAt,
    required this.deadlineDate,
    this.completedAt,
    this.pickedUpAt,
    this.status = OrderStatus.pending,
    this.paidAmount = 0,
  });

  double get totalPrice =>
      garments.fold(0.0, (sum, item) => sum + item.price);

  double get balanceDue => (totalPrice - paidAmount).clamp(0, double.infinity);

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(deadlineDate.year, deadlineDate.month, deadlineDate.day);
    return due.difference(today).inDays;
  }

  PriorityUrgency get urgency {
    final days = daysRemaining;
    if (days <= 1) return PriorityUrgency.redUrgent; // Overdue or Due Today/Tomorrow
    if (days <= 3) return PriorityUrgency.yellowSoon; // Due in 2-3 days
    return PriorityUrgency.greenNormal; // 4+ days
  }

  OrderModel copyWith({
    String? id,
    String? phone,
    String? familyMemberId,
    String? customerName,
    OrderCategory? category,
    List<GarmentItem>? garments,
    DateTime? createdAt,
    DateTime? deadlineDate,
    DateTime? completedAt,
    DateTime? pickedUpAt,
    OrderStatus? status,
    double? paidAmount,
  }) {
    return OrderModel(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      familyMemberId: familyMemberId ?? this.familyMemberId,
      customerName: customerName ?? this.customerName,
      category: category ?? this.category,
      garments: garments ?? this.garments,
      createdAt: createdAt ?? this.createdAt,
      deadlineDate: deadlineDate ?? this.deadlineDate,
      completedAt: completedAt ?? this.completedAt,
      pickedUpAt: pickedUpAt ?? this.pickedUpAt,
      status: status ?? this.status,
      paidAmount: paidAmount ?? this.paidAmount,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'phone': phone,
        'familyMemberId': familyMemberId,
        'customerName': customerName,
        'category': category.name,
        'garments': garments.map((g) => g.toMap()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'deadlineDate': deadlineDate.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'pickedUpAt': pickedUpAt?.toIso8601String(),
        'status': status.name,
        'paidAmount': paidAmount,
      };

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    final rawGarments = map['garments'] as List<dynamic>? ?? [];
    return OrderModel(
      id: (map['id'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      familyMemberId: (map['familyMemberId'] ?? '').toString(),
      customerName: (map['customerName'] ?? '').toString(),
      category: map['category'] == OrderCategory.alteration.name
          ? OrderCategory.alteration
          : OrderCategory.newStitching,
      garments: rawGarments
          .whereType<Map<String, dynamic>>()
          .map(GarmentItem.fromMap)
          .toList(),
      createdAt: DateTime.tryParse((map['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      deadlineDate: DateTime.tryParse((map['deadlineDate'] ?? '').toString()) ??
          DateTime.now().add(const Duration(days: 3)),
      completedAt: map['completedAt'] != null
          ? DateTime.tryParse(map['completedAt'].toString())
          : null,
      pickedUpAt: map['pickedUpAt'] != null
          ? DateTime.tryParse(map['pickedUpAt'].toString())
          : null,
      status: map['status'] == OrderStatus.completed.name
          ? OrderStatus.completed
          : OrderStatus.pending,
      paidAmount:
          (map['paidAmount'] is num) ? (map['paidAmount'] as num).toDouble() : 0.0,
    );
  }
}

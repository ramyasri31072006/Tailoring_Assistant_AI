import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';

class SupabaseService extends ChangeNotifier {
  final SupabaseClient client;
  final String ownerId;
  final List<CustomerModel> _customers = [];
  final List<OrderModel> _orders = [];

  SupabaseService({required this.client, required this.ownerId});

  List<CustomerModel> get customers => List.unmodifiable(_customers);

  List<OrderModel> get activeOrdersSorted {
    final pending = _orders.where((o) => o.status == OrderStatus.pending).toList();
    pending.sort((a, b) => a.deadlineDate.compareTo(b.deadlineDate));
    return pending;
  }

  List<OrderModel> get allOrders => List.unmodifiable(_orders);

  Future<void> load() async {
    final customerRows =
        await client.from('customers').select().eq('owner_id', ownerId);
    final orderRows =
        await client.from('orders').select().eq('owner_id', ownerId);
    _customers
      ..clear()
      ..addAll(customerRows.map(_customerFromRow));
    _orders
      ..clear()
      ..addAll(orderRows.map(_orderFromRow));
    notifyListeners();
  }

  CustomerModel _customerFromRow(Map<String, dynamic> row) {
    final familyMembers =
        (row['family_members'] as List<dynamic>? ?? []).whereType<Map<String, dynamic>>().map((member) {
      final savedGarments =
          (member['savedGarments'] as List<dynamic>? ?? []).whereType<Map<String, dynamic>>();
      return {
        ...member,
        'savedGarments': savedGarments.map(_garmentFromRow).toList(),
      };
    }).toList();
    return CustomerModel.fromMap({
      'phone': row['phone'],
      'primaryContactName': row['primary_contact_name'],
      'familyMembers': familyMembers,
      'updatedAt': row['updated_at'],
    });
  }

  OrderModel _orderFromRow(Map<String, dynamic> row) {
    final garments =
        (row['garments'] as List<dynamic>? ?? []).whereType<Map<String, dynamic>>();
    return OrderModel.fromMap({
      'id': row['id'],
      'phone': row['phone'],
      'familyMemberId': row['family_member_id'],
      'customerName': row['customer_name'],
      'category': row['category'],
      'garments': garments.map(_garmentFromRow).toList(),
      'createdAt': row['created_at'],
      'deadlineDate': row['deadline_date'],
      'completedAt': row['completed_at'],
      'pickedUpAt': row['picked_up_at'],
      'status': row['status'],
      'paidAmount': row['paid_amount'],
    });
  }

  Map<String, dynamic> _garmentFromRow(Map<String, dynamic> garment) => {
        ...garment,
        'samplePhotoPathOrUrl':
            garment['samplePhotoPathOrUrl'] ?? garment['samplePhotoUrl'],
      };

  Map<String, dynamic> _garmentToRow(GarmentItem garment) {
    final row = garment.toMap();
    final photoPath = row.remove('samplePhotoPathOrUrl');
    if (photoPath != null) row['samplePhotoUrl'] = photoPath;
    return row;
  }

  Map<String, dynamic> _customerToRow(CustomerModel customer) => {
        'owner_id': ownerId,
        'phone': customer.phone,
        'primary_contact_name': customer.primaryContactName,
        'family_members': customer.familyMembers.map((member) {
          final row = member.toMap();
          row['savedGarments'] =
              member.savedGarments.map(_garmentToRow).toList();
          return row;
        }).toList(),
        'updated_at': customer.updatedAt.toIso8601String(),
      };

  Map<String, dynamic> _orderToRow(OrderModel order) {
    final row = <String, dynamic>{
      'owner_id': ownerId,
      'id': order.id,
      'phone': order.phone,
      'family_member_id': order.familyMemberId,
      'customer_name': order.customerName,
      'category': order.category == OrderCategory.alteration
          ? 'alteration'
          : 'new_stitching',
      'garments': order.garments.map(_garmentToRow).toList(),
      'created_at': _dateOnly(order.createdAt),
      'deadline_date': _dateOnly(order.deadlineDate),
      'completed_at':
          order.completedAt == null ? null : _dateOnly(order.completedAt!),
      'status': order.status.name,
      'paid_amount': order.paidAmount,
    };
    if (order.pickedUpAt != null) {
      row['picked_up_at'] = _dateOnly(order.pickedUpAt!);
    }
    return row;
  }

  String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  CustomerModel? findCustomerByPhone(String phone) {
    var normalized = phone.replaceAll(RegExp(r'\D'), '');
    if (normalized.length > 10) {
      normalized = normalized.substring(normalized.length - 10);
    }
    if (normalized.length != 10) return null;
    for (final customer in _customers) {
      if (customer.phone == normalized) return customer;
    }
    return null;
  }

  /// Searches customers STRICTLY by mobile number digits only.
  List<CustomerModel> searchCustomers(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return customers;
    var digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0091') && digits.length > 10) {
      digits = digits.substring(4);
    } else if (digits.startsWith('91') && digits.length > 10) {
      digits = digits.substring(2);
    }
    if (digits.isEmpty) return const [];
    return _customers.where((customer) => customer.phone.contains(digits)).toList();
  }

  static const String samplePhotosBucket = 'sample-photos';

  /// Uploads sample garment photo bytes directly to Supabase Storage so images
  /// persist across devices and display in both Flutter and Web apps.
  Future<String?> uploadSamplePhoto(String localFilePath, String orderId) async {
    final file = File(localFilePath);
    if (!file.existsSync()) {
      throw FileSystemException('Sample photo file does not exist', localFilePath);
    }
    final bytes = await file.readAsBytes();
    final safeOrder =
        orderId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final lower = localFilePath.toLowerCase();
    final ext = lower.endsWith('.png')
        ? 'png'
        : lower.endsWith('.webp')
            ? 'webp'
            : 'jpg';
    final contentType = ext == 'png'
        ? 'image/png'
        : ext == 'webp'
            ? 'image/webp'
            : 'image/jpeg';
    final storagePath =
        '$ownerId/$safeOrder/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await client.storage.from(samplePhotosBucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return client.storage.from(samplePhotosBucket).getPublicUrl(storagePath);
  }

  Future<void> saveOrder(
    OrderModel order, {
    String relationLabel = 'కుటుంబ సభ్యుడు',
  }) async {
    final existing = findCustomerByPhone(order.phone);
    final members = existing == null
        ? <FamilyMemberProfile>[]
        : [...existing.familyMembers];
    final memberIndex =
        members.indexWhere((member) => member.memberId == order.familyMemberId);
    if (memberIndex >= 0) {
      final member = members[memberIndex];
      members[memberIndex] = member.copyWith(
        name: order.customerName,
        savedGarments: [...order.garments, ...member.savedGarments],
      );
    } else {
      members.add(FamilyMemberProfile(
        memberId: order.familyMemberId,
        name: order.customerName,
        relationLabel: relationLabel,
        savedGarments: order.garments,
      ));
    }

    final customer = CustomerModel(
      phone: order.phone,
      primaryContactName: existing?.primaryContactName ?? order.customerName,
      familyMembers: members,
      updatedAt: DateTime.now(),
    );
    await client
        .from('orders')
        .upsert(_orderToRow(order), onConflict: 'owner_id,id');
    await client
        .from('customers')
        .upsert(_customerToRow(customer), onConflict: 'owner_id,phone');

    _orders.removeWhere((item) => item.id == order.id);
    _orders.insert(0, order);
    _customers.removeWhere((item) => item.phone == customer.phone);
    _customers.insert(0, customer);
    notifyListeners();
  }

  Future<OrderModel?> markOrderCompleted(String orderId) async {
    final idx = _orders.indexWhere((order) => order.id == orderId);
    if (idx < 0) return null;
    final completed = _orders[idx].copyWith(
      status: OrderStatus.completed,
      completedAt: DateTime.now(),
    );
    await client
        .from('orders')
        .upsert(_orderToRow(completed), onConflict: 'owner_id,id');
    _orders[idx] = completed;
    notifyListeners();
    return completed;
  }

  Future<OrderModel?> markOrderPickedUp(String orderId) async {
    final idx = _orders.indexWhere((order) => order.id == orderId);
    if (idx < 0 ||
        _orders[idx].status != OrderStatus.completed ||
        _orders[idx].pickedUpAt != null) {
      return null;
    }
    final pickedUp = _orders[idx].copyWith(pickedUpAt: DateTime.now());
    await client
        .from('orders')
        .upsert(_orderToRow(pickedUp), onConflict: 'owner_id,id');
    _orders[idx] = pickedUp;
    notifyListeners();
    return pickedUp;
  }

  Future<void> updateCustomer(CustomerModel updated) async {
    final customer = updated.copyWith(updatedAt: DateTime.now());
    await client
        .from('customers')
        .upsert(_customerToRow(customer), onConflict: 'owner_id,phone');
    final idx = _customers.indexWhere((item) => item.phone == customer.phone);
    if (idx >= 0) _customers[idx] = customer;
    notifyListeners();
  }
}

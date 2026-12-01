import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../data/seed_data.dart';
import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';

/// Unified repository supporting live Cloud Firestore (with offline persistence)
/// and instant Demo Mode fallback before Firebase keys are connected.
class FirestoreService extends ChangeNotifier {
  final bool demoMode;
  final List<CustomerModel> _customers = SeedData.initialCustomers();
  final List<OrderModel> _orders = SeedData.initialOrders();

  FirestoreService({this.demoMode = true}) {
    if (!demoMode) {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      _listenLiveCollections();
    }
  }

  List<CustomerModel> get customers => List.unmodifiable(_customers);

  List<OrderModel> get activeOrdersSorted {
    final pending =
        _orders.where((o) => o.status == OrderStatus.pending).toList();
    pending.sort((a, b) => a.deadlineDate.compareTo(b.deadlineDate));
    return pending;
  }

  List<OrderModel> get allOrders => List.unmodifiable(_orders);

  void _listenLiveCollections() {
    FirebaseFirestore.instance
        .collection('customers')
        .snapshots()
        .listen((snap) {
      _customers
        ..clear()
        ..addAll(snap.docs.map((d) => CustomerModel.fromMap(d.data())));
      notifyListeners();
    });

    FirebaseFirestore.instance.collection('orders').snapshots().listen((snap) {
      _orders
        ..clear()
        ..addAll(snap.docs.map((d) => OrderModel.fromMap(d.data())));
      notifyListeners();
    });
  }

  CustomerModel? findCustomerByPhone(String phone) {
    final normalized = phone.replaceAll(RegExp(r'\D'), '');
    if (normalized.length < 10) return null;
    try {
      return _customers.firstWhere((c) => c.phone == normalized);
    } catch (_) {
      return null;
    }
  }

  List<CustomerModel> searchCustomers(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return customers;
    return _customers.where((c) {
      final phoneMatch = c.phone.contains(q);
      final primaryMatch = c.primaryContactName.toLowerCase().contains(q);
      final memberMatch =
          c.familyMembers.any((m) => m.name.toLowerCase().contains(q));
      return phoneMatch || primaryMatch || memberMatch;
    }).toList();
  }

  Future<String?> uploadSamplePhoto(String localFilePath, String orderId) async {
    if (demoMode) return localFilePath;
    final file = File(localFilePath);
    final ref = FirebaseStorage.instance
        .ref()
        .child('sample_garments/$orderId/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  Future<void> saveOrder(OrderModel order, {String relationLabel = 'Member'}) async {
    _orders.removeWhere((o) => o.id == order.id);
    _orders.insert(0, order);

    // Upsert Phone -> FamilyMember -> Saved Garments
    final existingIdx = _customers.indexWhere((c) => c.phone == order.phone);
    if (existingIdx >= 0) {
      final existing = _customers[existingIdx];
      final updatedMembers = [...existing.familyMembers];
      final mIdx =
          updatedMembers.indexWhere((m) => m.memberId == order.familyMemberId);
      if (mIdx >= 0) {
        final member = updatedMembers[mIdx];
        updatedMembers[mIdx] = member.copyWith(
          name: order.customerName,
          savedGarments: [...order.garments, ...member.savedGarments],
        );
      } else {
        updatedMembers.add(FamilyMemberProfile(
          memberId: order.familyMemberId,
          name: order.customerName,
          relationLabel: relationLabel,
          savedGarments: order.garments,
        ));
      }
      _customers[existingIdx] = existing.copyWith(
        familyMembers: updatedMembers,
        updatedAt: DateTime.now(),
      );
    } else {
      _customers.insert(
        0,
        CustomerModel(
          phone: order.phone,
          primaryContactName: order.customerName,
          updatedAt: DateTime.now(),
          familyMembers: [
            FamilyMemberProfile(
              memberId: order.familyMemberId,
              name: order.customerName,
              relationLabel: relationLabel,
              savedGarments: order.garments,
            ),
          ],
        ),
      );
    }

    if (!demoMode) {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(order.id)
          .set(order.toMap());
      final cust = findCustomerByPhone(order.phone);
      if (cust != null) {
        await FirebaseFirestore.instance
            .collection('customers')
            .doc(cust.phone)
            .set(cust.toMap());
      }
    }
    notifyListeners();
  }

  Future<OrderModel?> markOrderCompleted(String orderId) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return null;
    final completed = _orders[idx].copyWith(
      status: OrderStatus.completed,
      completedAt: DateTime.now(),
      paidAmount: _orders[idx].totalPrice,
    );
    _orders[idx] = completed;

    if (!demoMode) {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .update(completed.toMap());
    }
    notifyListeners();
    return completed;
  }

  Future<void> updateCustomer(CustomerModel updated) async {
    final idx = _customers.indexWhere((c) => c.phone == updated.phone);
    if (idx >= 0) {
      _customers[idx] = updated.copyWith(updatedAt: DateTime.now());
    }
    if (!demoMode) {
      await FirebaseFirestore.instance
          .collection('customers')
          .doc(updated.phone)
          .set(updated.toMap());
    }
    notifyListeners();
  }
}

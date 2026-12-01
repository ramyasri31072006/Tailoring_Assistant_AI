import 'garment_item.dart';

class FamilyMemberProfile {
  final String memberId;
  final String name;
  final String relationLabel;
  final List<GarmentItem> savedGarments;

  const FamilyMemberProfile({
    required this.memberId,
    required this.name,
    this.relationLabel = 'కుటుంబ సభ్యులు (Member)',
    this.savedGarments = const [],
  });

  FamilyMemberProfile copyWith({
    String? memberId,
    String? name,
    String? relationLabel,
    List<GarmentItem>? savedGarments,
  }) {
    return FamilyMemberProfile(
      memberId: memberId ?? this.memberId,
      name: name ?? this.name,
      relationLabel: relationLabel ?? this.relationLabel,
      savedGarments: savedGarments ?? this.savedGarments,
    );
  }

  Map<String, dynamic> toMap() => {
        'memberId': memberId,
        'name': name,
        'relationLabel': relationLabel,
        'savedGarments': savedGarments.map((g) => g.toMap()).toList(),
      };

  factory FamilyMemberProfile.fromMap(Map<String, dynamic> map) {
    final rawGarments = map['savedGarments'] as List<dynamic>? ?? [];
    return FamilyMemberProfile(
      memberId: (map['memberId'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      relationLabel: (map['relationLabel'] ?? 'Member').toString(),
      savedGarments: rawGarments
          .whereType<Map<String, dynamic>>()
          .map(GarmentItem.fromMap)
          .toList(),
    );
  }
}

/// Nested Phone -> FamilyMembers -> Garments customer record
class CustomerModel {
  final String phone; // 10-digit primary document key
  final String primaryContactName;
  final List<FamilyMemberProfile> familyMembers;
  final DateTime updatedAt;

  const CustomerModel({
    required this.phone,
    required this.primaryContactName,
    this.familyMembers = const [],
    required this.updatedAt,
  });

  CustomerModel copyWith({
    String? phone,
    String? primaryContactName,
    List<FamilyMemberProfile>? familyMembers,
    DateTime? updatedAt,
  }) {
    return CustomerModel(
      phone: phone ?? this.phone,
      primaryContactName: primaryContactName ?? this.primaryContactName,
      familyMembers: familyMembers ?? this.familyMembers,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'phone': phone,
        'primaryContactName': primaryContactName,
        'familyMembers': familyMembers.map((m) => m.toMap()).toList(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    final rawMembers = map['familyMembers'] as List<dynamic>? ?? [];
    return CustomerModel(
      phone: (map['phone'] ?? '').toString(),
      primaryContactName: (map['primaryContactName'] ?? '').toString(),
      familyMembers: rawMembers
          .whereType<Map<String, dynamic>>()
          .map(FamilyMemberProfile.fromMap)
          .toList(),
      updatedAt: DateTime.tryParse((map['updatedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';

class SeedData {
  static List<CustomerModel> initialCustomers() {
    final now = DateTime.now();
    return [
      CustomerModel(
        phone: '9848012345',
        primaryContactName: 'లక్ష్మి గారు (Lakshmi)',
        updatedAt: now.subtract(const Duration(days: 1)),
        familyMembers: [
          FamilyMemberProfile(
            memberId: 'fam_lakshmi_1',
            name: 'లక్ష్మి (Lakshmi)',
            relationLabel: 'Self',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_1',
                garmentTypeAndModel: '1. Maggam Bridal Blouse (మగ్గం బ్లౌజ్)',
                useSampleGarment: true,
                measurements: GarmentMeasurements(
                  chest: '36',
                  waist: '30',
                  length: '14.5',
                  sleeve: '10',
                ),
                price: 1200,
              ),
            ],
          ),
          FamilyMemberProfile(
            memberId: 'fam_lakshmi_2',
            name: 'హారిక (Harika - Daughter)',
            relationLabel: 'Daughter (కూతురు)',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_2',
                garmentTypeAndModel: '2. Teal Anarkali Dress (అనార్కలీ డ్రెస్)',
                useSampleGarment: false,
                measurements: GarmentMeasurements(
                  chest: '34',
                  waist: '28',
                  length: '48',
                  sleeve: '16',
                ),
                price: 850,
              ),
            ],
          ),
        ],
      ),
      CustomerModel(
        phone: '9912345678',
        primaryContactName: 'సుబ్బారావు గారు (Subba Rao)',
        updatedAt: now.subtract(const Duration(days: 2)),
        familyMembers: [
          FamilyMemberProfile(
            memberId: 'fam_subba_1',
            name: 'సుబ్బారావు (Subba Rao)',
            relationLabel: 'Self',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_3',
                garmentTypeAndModel: 'Cotton Kurta & Shirt Tightening',
                useSampleGarment: false,
                measurements: GarmentMeasurements(
                  chest: '40',
                  waist: '36',
                  length: '29',
                  sleeve: '24',
                ),
                price: 180,
                alterationType: 'Tightening',
              ),
            ],
          ),
        ],
      ),
      CustomerModel(
        phone: '9701122334',
        primaryContactName: 'పద్మావతి గారు (Padmavathi)',
        updatedAt: now.subtract(const Duration(days: 3)),
        familyMembers: [
          FamilyMemberProfile(
            memberId: 'fam_padma_1',
            name: 'పద్మావతి (Padmavathi)',
            relationLabel: 'Self',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_4',
                garmentTypeAndModel: 'Pattu Saree Fall & Pico (ఫాల్ & పికో)',
                useSampleGarment: false,
                price: 150,
                alterationType: 'Fall & Pico',
              ),
            ],
          ),
        ],
      ),
    ];
  }

  static List<OrderModel> initialOrders() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      OrderModel(
        id: 'ord_101',
        phone: '9848012345',
        familyMemberId: 'fam_lakshmi_1',
        customerName: 'లక్ష్మి (Lakshmi)',
        category: OrderCategory.newStitching,
        createdAt: today.subtract(const Duration(days: 4)),
        deadlineDate: today, // Due Today -> Red Priority
        paidAmount: 500,
        garments: const [
          GarmentItem(
            id: 'og_1',
            garmentTypeAndModel: '1. Maggam Work Silk Blouse (మగ్గం బ్లౌజ్)',
            useSampleGarment: true,
            measurements: GarmentMeasurements(
              chest: '36',
              waist: '30',
              length: '14.5',
              sleeve: '10',
            ),
            price: 1200,
          ),
        ],
      ),
      OrderModel(
        id: 'ord_102',
        phone: '9701122334',
        familyMemberId: 'fam_padma_1',
        customerName: 'పద్మావతి (Padmavathi)',
        category: OrderCategory.alteration,
        createdAt: today.subtract(const Duration(days: 2)),
        deadlineDate: today.subtract(const Duration(days: 1)), // Overdue -> Red Priority
        paidAmount: 0,
        garments: const [
          GarmentItem(
            id: 'og_2',
            garmentTypeAndModel: 'Pattu Saree Fall & Pico + Zip Change',
            alterationType: 'Fall & Pico',
            price: 220,
          ),
        ],
      ),
      OrderModel(
        id: 'ord_103',
        phone: '9848012345',
        familyMemberId: 'fam_lakshmi_2',
        customerName: 'హారిక (Harika)',
        category: OrderCategory.newStitching,
        createdAt: today.subtract(const Duration(days: 1)),
        deadlineDate: today.add(const Duration(days: 2)), // 2 days -> Yellow Priority
        paidAmount: 300,
        garments: const [
          GarmentItem(
            id: 'og_3',
            garmentTypeAndModel: '1. Anarkali Long Dress (అనార్కలీ డ్రెస్)',
            measurements: GarmentMeasurements(
              chest: '34',
              waist: '28',
              length: '48',
              sleeve: '16',
            ),
            price: 850,
          ),
          GarmentItem(
            id: 'og_4',
            garmentTypeAndModel: '2. Lining Boat Neck Blouse',
            measurements: GarmentMeasurements(
              chest: '34',
              waist: '28',
              length: '14',
              sleeve: '9',
            ),
            price: 550,
          ),
        ],
      ),
      OrderModel(
        id: 'ord_104',
        phone: '9912345678',
        familyMemberId: 'fam_subba_1',
        customerName: 'సుబ్బారావు (Subba Rao)',
        category: OrderCategory.alteration,
        createdAt: today,
        deadlineDate: today.add(const Duration(days: 5)), // 5 days -> Green Priority
        paidAmount: 180,
        garments: const [
          GarmentItem(
            id: 'og_5',
            garmentTypeAndModel: 'Handloom Cotton Shirt Tightening',
            alterationType: 'Tightening',
            price: 180,
          ),
        ],
      ),
      // Completed order for Income Dashboard seed
      OrderModel(
        id: 'ord_100',
        phone: '9848012345',
        familyMemberId: 'fam_lakshmi_1',
        customerName: 'లక్ష్మి (Lakshmi)',
        category: OrderCategory.newStitching,
        createdAt: today.subtract(const Duration(days: 5)),
        deadlineDate: today.subtract(const Duration(days: 1)),
        completedAt: today,
        status: OrderStatus.completed,
        paidAmount: 750,
        garments: const [
          GarmentItem(
            id: 'og_0',
            garmentTypeAndModel: 'Princess Cut Blouse (ప్రిన్సెస్ కట్)',
            price: 750,
          ),
        ],
      ),
    ];
  }
}

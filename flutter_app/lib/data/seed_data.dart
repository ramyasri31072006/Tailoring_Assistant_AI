import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';

class SeedData {
  static List<CustomerModel> initialCustomers() {
    final now = DateTime.now();
    return [
      CustomerModel(
        phone: '9848012345',
        primaryContactName: 'లక్ష్మి గారు',
        updatedAt: now.subtract(const Duration(days: 1)),
        familyMembers: [
          FamilyMemberProfile(
            memberId: 'fam_lakshmi_1',
            name: 'లక్ష్మి',
            relationLabel: 'స్వయం',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_1',
                garmentTypeAndModel: 'మగ్గం పని పట్టుబ్లౌజు',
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
            name: 'హారిక',
            relationLabel: 'కుమార్తె',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_2',
                garmentTypeAndModel: 'నీలి అనార్కలీ దుస్తులు',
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
        primaryContactName: 'సుబ్బారావు గారు',
        updatedAt: now.subtract(const Duration(days: 2)),
        familyMembers: [
          FamilyMemberProfile(
            memberId: 'fam_subba_1',
            name: 'సుబ్బారావు',
            relationLabel: 'స్వయం',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_3',
                garmentTypeAndModel: 'పత్తి కుర్తా చొక్కా బిగింపు',
                useSampleGarment: false,
                measurements: GarmentMeasurements(
                  chest: '40',
                  waist: '36',
                  length: '29',
                  sleeve: '24',
                ),
                price: 180,
                alterationType: 'బిగింపు',
              ),
            ],
          ),
        ],
      ),
      CustomerModel(
        phone: '9701122334',
        primaryContactName: 'పద్మావతి గారు',
        updatedAt: now.subtract(const Duration(days: 3)),
        familyMembers: [
          FamilyMemberProfile(
            memberId: 'fam_padma_1',
            name: 'పద్మావతి',
            relationLabel: 'స్వయం',
            savedGarments: const [
              GarmentItem(
                id: 'g_seed_4',
                garmentTypeAndModel: 'పట్టు చీర అంచు మరియు పికో',
                useSampleGarment: false,
                price: 150,
                alterationType: 'ఫాల్ మరియు పికో',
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
        customerName: 'లక్ష్మి',
        category: OrderCategory.newStitching,
        createdAt: today.subtract(const Duration(days: 4)),
        deadlineDate: today, // Due Today -> Red Priority
        paidAmount: 500,
        garments: const [
          GarmentItem(
            id: 'og_1',
            garmentTypeAndModel: 'మగ్గం పని పట్టుబ్లౌజు',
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
        customerName: 'పద్మావతి',
        category: OrderCategory.alteration,
        createdAt: today.subtract(const Duration(days: 2)),
        deadlineDate: today.subtract(const Duration(days: 1)), // Overdue -> Red Priority
        paidAmount: 0,
        garments: const [
          GarmentItem(
            id: 'og_2',
            garmentTypeAndModel: 'పట్టు చీర అంచు, పికో మరియు జిప్ మార్పు',
            alterationType: 'ఫాల్ మరియు పికో',
            price: 220,
          ),
        ],
      ),
      OrderModel(
        id: 'ord_103',
        phone: '9848012345',
        familyMemberId: 'fam_lakshmi_2',
        customerName: 'హారిక',
        category: OrderCategory.newStitching,
        createdAt: today.subtract(const Duration(days: 1)),
        deadlineDate: today.add(const Duration(days: 2)), // 2 days -> Yellow Priority
        paidAmount: 300,
        garments: const [
          GarmentItem(
            id: 'og_3',
            garmentTypeAndModel: 'అనార్కలీ పొడవు దుస్తులు',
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
            garmentTypeAndModel: 'లైనింగ్ పడవ మెడ బ్లౌజు',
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
        customerName: 'సుబ్బారావు',
        category: OrderCategory.alteration,
        createdAt: today,
        deadlineDate: today.add(const Duration(days: 5)), // 5 days -> Green Priority
        paidAmount: 180,
        garments: const [
          GarmentItem(
            id: 'og_5',
            garmentTypeAndModel: 'చేనేత పత్తి చొక్కా బిగింపు',
            alterationType: 'బిగింపు',
            price: 180,
          ),
        ],
      ),
      // Completed order for Income Dashboard seed
      OrderModel(
        id: 'ord_100',
        phone: '9848012345',
        familyMemberId: 'fam_lakshmi_1',
        customerName: 'లక్ష్మి',
        category: OrderCategory.newStitching,
        createdAt: today.subtract(const Duration(days: 5)),
        deadlineDate: today.subtract(const Duration(days: 1)),
        completedAt: today,
        pickedUpAt: today,
        status: OrderStatus.completed,
        paidAmount: 750,
        garments: const [
          GarmentItem(
            id: 'og_0',
            garmentTypeAndModel: 'ప్రిన్సెస్ కట్ బ్లౌజు',
            price: 750,
          ),
        ],
      ),
    ];
  }
}

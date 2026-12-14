import { CustomerModel, OrderModel } from '../types/tailor';

function offsetIsoDate(daysOffset: number): string {
  const d = new Date();
  d.setDate(d.getDate() + daysOffset);
  const yyyy = d.getFullYear();
  const mm = String(d.getMonth() + 1).padStart(2, '0');
  const dd = String(d.getDate()).padStart(2, '0');
  return `${yyyy}-${mm}-${dd}`;
}

export const INITIAL_CUSTOMERS: CustomerModel[] = [
  {
    phone: '9848012345',
    primaryContactName: 'లక్ష్మి గారు',
    updatedAt: new Date().toISOString(),
    familyMembers: [
      {
        memberId: 'fam_lakshmi_1',
        name: 'లక్ష్మి',
        relationLabel: 'స్వయం',
        savedGarments: [
          {
            id: 'g_seed_1',
            garmentTypeAndModel: 'మగ్గం పని పట్టుబ్లౌజు',
            useSampleGarment: true,
            samplePhotoUrl: '/src/assets/images/sample_maggam_blouse_1796119139354.jpg',
            measurements: { chest: '36', waist: '30', length: '14.5', sleeve: '10' },
            price: 1200,
          },
        ],
      },
      {
        memberId: 'fam_lakshmi_2',
        name: 'హారిక',
        relationLabel: 'కుమార్తె',
        savedGarments: [
          {
            id: 'g_seed_2',
            garmentTypeAndModel: 'నీలి అనార్కలీ దుస్తులు',
            useSampleGarment: true,
            samplePhotoUrl: '/src/assets/images/sample_anarkali_dress_1796119138998.jpg',
            measurements: { chest: '34', waist: '28', length: '48', sleeve: '16' },
            price: 850,
          },
        ],
      },
    ],
  },
  {
    phone: '9912345678',
    primaryContactName: 'సుబ్బారావు గారు',
    updatedAt: new Date().toISOString(),
    familyMembers: [
      {
        memberId: 'fam_subba_1',
        name: 'సుబ్బారావు',
        relationLabel: 'స్వయం',
        savedGarments: [
          {
            id: 'g_seed_3',
            garmentTypeAndModel: 'చేనేత పత్తి చొక్కా బిగింపు',
            useSampleGarment: true,
            samplePhotoUrl: '/src/assets/images/sample_cotton_shirt_1796119140712.jpg',
            measurements: { chest: '40', waist: '36', length: '29', sleeve: '24' },
            price: 180,
            alterationType: 'బిగింపు',
          },
        ],
      },
    ],
  },
  {
    phone: '9701122334',
    primaryContactName: 'పద్మావతి గారు',
    updatedAt: new Date().toISOString(),
    familyMembers: [
      {
        memberId: 'fam_padma_1',
        name: 'పద్మావతి',
        relationLabel: 'స్వయం',
        savedGarments: [
          {
            id: 'g_seed_4',
            garmentTypeAndModel: 'పట్టు చీర అంచు మరియు పికో',
            useSampleGarment: false,
            measurements: { chest: '', waist: '', length: '', sleeve: '' },
            price: 150,
            alterationType: 'ఫాల్ మరియు పికో',
          },
        ],
      },
    ],
  },
];

export const INITIAL_ORDERS: OrderModel[] = [
  {
    id: 'ord_101',
    phone: '9848012345',
    familyMemberId: 'fam_lakshmi_1',
    customerName: 'లక్ష్మి',
    category: 'new_stitching',
    createdAt: offsetIsoDate(-3),
    deadlineDate: offsetIsoDate(0), // Due Today (Red)
    status: 'pending',
    paidAmount: 500,
    garments: [
      {
        id: 'og_1',
        garmentTypeAndModel: 'మగ్గం పని పట్టుబ్లౌజు',
        useSampleGarment: true,
        samplePhotoUrl: '/src/assets/images/sample_maggam_blouse_1796119139354.jpg',
        measurements: { chest: '36', waist: '30', length: '14.5', sleeve: '10' },
        price: 1200,
      },
    ],
  },
  {
    id: 'ord_102',
    phone: '9701122334',
    familyMemberId: 'fam_padma_1',
    customerName: 'పద్మావతి',
    category: 'alteration',
    createdAt: offsetIsoDate(-2),
    deadlineDate: offsetIsoDate(-1), // Overdue (Red)
    status: 'pending',
    paidAmount: 0,
    garments: [
      {
        id: 'og_2',
        garmentTypeAndModel: 'పట్టు చీర అంచు, పికో మరియు జిప్ మార్పు',
        useSampleGarment: false,
        measurements: { chest: '', waist: '', length: '', sleeve: '' },
        price: 220,
        alterationType: 'ఫాల్ మరియు పికో',
      },
    ],
  },
  {
    id: 'ord_103',
    phone: '9848012345',
    familyMemberId: 'fam_lakshmi_2',
    customerName: 'హారిక',
    category: 'new_stitching',
    createdAt: offsetIsoDate(-1),
    deadlineDate: offsetIsoDate(2), // 2 days (Yellow)
    status: 'pending',
    paidAmount: 300,
    garments: [
      {
        id: 'og_3',
        garmentTypeAndModel: 'నీలి అనార్కలీ పొడవు దుస్తులు',
        useSampleGarment: true,
        samplePhotoUrl: '/src/assets/images/sample_anarkali_dress_1796119138998.jpg',
        measurements: { chest: '34', waist: '28', length: '48', sleeve: '16' },
        price: 850,
      },
      {
        id: 'og_4',
        garmentTypeAndModel: 'లైనింగ్ పడవ మెడ బ్లౌజు',
        useSampleGarment: false,
        measurements: { chest: '34', waist: '28', length: '14', sleeve: '9' },
        price: 550,
      },
    ],
  },
  {
    id: 'ord_104',
    phone: '9912345678',
    familyMemberId: 'fam_subba_1',
    customerName: 'సుబ్బారావు',
    category: 'alteration',
    createdAt: offsetIsoDate(0),
    deadlineDate: offsetIsoDate(5), // 5 days (Green)
    status: 'pending',
    paidAmount: 180,
    garments: [
      {
        id: 'og_5',
        garmentTypeAndModel: 'చేనేత పత్తి చొక్కా బిగింపు',
        useSampleGarment: true,
        samplePhotoUrl: '/src/assets/images/sample_cotton_shirt_1796119140712.jpg',
        measurements: { chest: '40', waist: '36', length: '29', sleeve: '24' },
        price: 180,
        alterationType: 'బిగింపు',
      },
    ],
  },
  {
    id: 'ord_100',
    phone: '9848012345',
    familyMemberId: 'fam_lakshmi_1',
    customerName: 'లక్ష్మి',
    category: 'new_stitching',
    createdAt: offsetIsoDate(-5),
    deadlineDate: offsetIsoDate(-1),
    completedAt: offsetIsoDate(0),
    pickedUpAt: offsetIsoDate(0),
    status: 'completed',
    paidAmount: 750,
    garments: [
      {
        id: 'og_0',
        garmentTypeAndModel: 'ప్రిన్సెస్ కట్ బ్లౌజు',
        useSampleGarment: false,
        measurements: { chest: '36', waist: '30', length: '14.5', sleeve: '10' },
        price: 750,
      },
    ],
  },
  {
    id: 'ord_099',
    phone: '9912345678',
    familyMemberId: 'fam_subba_1',
    customerName: 'సుబ్బారావు',
    category: 'alteration',
    createdAt: offsetIsoDate(-6),
    deadlineDate: offsetIsoDate(-3),
    completedAt: offsetIsoDate(-2),
    pickedUpAt: offsetIsoDate(-2),
    status: 'completed',
    paidAmount: 250,
    garments: [
      {
        id: 'og_99',
        garmentTypeAndModel: 'ప్యాంటు జిప్ మార్పు మరియు పొడవు తగ్గింపు',
        useSampleGarment: false,
        measurements: { chest: '', waist: '36', length: '40', sleeve: '' },
        price: 250,
        alterationType: 'జిప్ మార్పు',
      },
    ],
  },
];

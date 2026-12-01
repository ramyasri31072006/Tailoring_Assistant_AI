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
    primaryContactName: 'లక్ష్మి గారు (Lakshmi)',
    updatedAt: new Date().toISOString(),
    familyMembers: [
      {
        memberId: 'fam_lakshmi_1',
        name: 'లక్ష్మి (Lakshmi)',
        relationLabel: 'Self (స్వయం)',
        savedGarments: [
          {
            id: 'g_seed_1',
            garmentTypeAndModel: '1. Maggam Work Silk Blouse (మగ్గం బ్లౌజ్)',
            useSampleGarment: true,
            samplePhotoUrl: '/src/assets/images/sample_maggam_blouse_1796119139354.jpg',
            measurements: { chest: '36', waist: '30', length: '14.5', sleeve: '10' },
            price: 1200,
          },
        ],
      },
      {
        memberId: 'fam_lakshmi_2',
        name: 'హారిక (Harika)',
        relationLabel: 'Daughter (కూతురు)',
        savedGarments: [
          {
            id: 'g_seed_2',
            garmentTypeAndModel: '2. Teal Anarkali Dress (అనార్కలీ డ్రెస్)',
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
    primaryContactName: 'సుబ్బారావు గారు (Subba Rao)',
    updatedAt: new Date().toISOString(),
    familyMembers: [
      {
        memberId: 'fam_subba_1',
        name: 'సుబ్బారావు (Subba Rao)',
        relationLabel: 'Self (స్వయం)',
        savedGarments: [
          {
            id: 'g_seed_3',
            garmentTypeAndModel: 'Handloom Cotton Shirt Tightening',
            useSampleGarment: true,
            samplePhotoUrl: '/src/assets/images/sample_cotton_shirt_1796119140712.jpg',
            measurements: { chest: '40', waist: '36', length: '29', sleeve: '24' },
            price: 180,
            alterationType: 'Tightening',
          },
        ],
      },
    ],
  },
  {
    phone: '9701122334',
    primaryContactName: 'పద్మావతి గారు (Padmavathi)',
    updatedAt: new Date().toISOString(),
    familyMembers: [
      {
        memberId: 'fam_padma_1',
        name: 'పద్మావతి (Padmavathi)',
        relationLabel: 'Self (స్వయం)',
        savedGarments: [
          {
            id: 'g_seed_4',
            garmentTypeAndModel: 'Pattu Saree Fall & Pico (ఫాల్ & పికో)',
            useSampleGarment: false,
            measurements: { chest: '', waist: '', length: '', sleeve: '' },
            price: 150,
            alterationType: 'Fall & Pico',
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
    customerName: 'లక్ష్మి (Lakshmi)',
    category: 'new_stitching',
    createdAt: offsetIsoDate(-3),
    deadlineDate: offsetIsoDate(0), // Due Today (Red)
    status: 'pending',
    paidAmount: 500,
    garments: [
      {
        id: 'og_1',
        garmentTypeAndModel: '1. Maggam Work Silk Blouse (మగ్గం బ్లౌజ్)',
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
    customerName: 'పద్మావతి (Padmavathi)',
    category: 'alteration',
    createdAt: offsetIsoDate(-2),
    deadlineDate: offsetIsoDate(-1), // Overdue (Red)
    status: 'pending',
    paidAmount: 0,
    garments: [
      {
        id: 'og_2',
        garmentTypeAndModel: 'Pattu Saree Fall & Pico + Zip Change',
        useSampleGarment: false,
        measurements: { chest: '', waist: '', length: '', sleeve: '' },
        price: 220,
        alterationType: 'Fall & Pico',
      },
    ],
  },
  {
    id: 'ord_103',
    phone: '9848012345',
    familyMemberId: 'fam_lakshmi_2',
    customerName: 'హారిక (Harika)',
    category: 'new_stitching',
    createdAt: offsetIsoDate(-1),
    deadlineDate: offsetIsoDate(2), // 2 days (Yellow)
    status: 'pending',
    paidAmount: 300,
    garments: [
      {
        id: 'og_3',
        garmentTypeAndModel: '1. Teal Anarkali Long Dress (అనార్కలీ డ్రెస్)',
        useSampleGarment: true,
        samplePhotoUrl: '/src/assets/images/sample_anarkali_dress_1796119138998.jpg',
        measurements: { chest: '34', waist: '28', length: '48', sleeve: '16' },
        price: 850,
      },
      {
        id: 'og_4',
        garmentTypeAndModel: '2. Lining Boat Neck Blouse (బోట్ నెక్)',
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
    customerName: 'సుబ్బారావు (Subba Rao)',
    category: 'alteration',
    createdAt: offsetIsoDate(0),
    deadlineDate: offsetIsoDate(5), // 5 days (Green)
    status: 'pending',
    paidAmount: 180,
    garments: [
      {
        id: 'og_5',
        garmentTypeAndModel: 'Handloom Cotton Shirt Tightening (టైట్ చేయడం)',
        useSampleGarment: true,
        samplePhotoUrl: '/src/assets/images/sample_cotton_shirt_1796119140712.jpg',
        measurements: { chest: '40', waist: '36', length: '29', sleeve: '24' },
        price: 180,
        alterationType: 'Tightening',
      },
    ],
  },
  {
    id: 'ord_100',
    phone: '9848012345',
    familyMemberId: 'fam_lakshmi_1',
    customerName: 'లక్ష్మి (Lakshmi)',
    category: 'new_stitching',
    createdAt: offsetIsoDate(-5),
    deadlineDate: offsetIsoDate(-1),
    completedAt: offsetIsoDate(0),
    status: 'completed',
    paidAmount: 750,
    garments: [
      {
        id: 'og_0',
        garmentTypeAndModel: 'Princess Cut Blouse (ప్రిన్సెస్ కట్)',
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
    customerName: 'సుబ్బారావు (Subba Rao)',
    category: 'alteration',
    createdAt: offsetIsoDate(-6),
    deadlineDate: offsetIsoDate(-3),
    completedAt: offsetIsoDate(-2),
    status: 'completed',
    paidAmount: 250,
    garments: [
      {
        id: 'og_99',
        garmentTypeAndModel: 'Trouser Zip Change & Length Hemming',
        useSampleGarment: false,
        measurements: { chest: '', waist: '36', length: '40', sleeve: '' },
        price: 250,
        alterationType: 'Zip Change',
      },
    ],
  },
];

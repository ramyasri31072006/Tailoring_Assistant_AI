export interface GarmentMeasurements {
  chest: string;
  waist: string;
  length: string;
  sleeve: string;
  // Bottom-wear measurements (optional for backwards compatibility)
  hip?: string;
  bottomLength?: string;
  thigh?: string;
  knee?: string;
  ankle?: string;
  inseam?: string;
}

export interface GarmentItem {
  id: string;
  garmentTypeAndModel: string;
  useSampleGarment: boolean;
  samplePhotoUrl?: string;
  measurements: GarmentMeasurements;
  price: number;
  alterationType?: string;
}

export interface FamilyMemberProfile {
  memberId: string;
  name: string;
  relationLabel: string;
  savedGarments: GarmentItem[];
}

export interface CustomerModel {
  phone: string;
  primaryContactName: string;
  familyMembers: FamilyMemberProfile[];
  updatedAt: string;
}

export type OrderCategory = 'new_stitching' | 'alteration';
export type OrderStatus = 'pending' | 'completed';
export type PriorityUrgency = 'red' | 'yellow' | 'green';

export function toLocalDateIso(date = new Date()): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

export interface OrderModel {
  id: string;
  phone: string;
  familyMemberId: string;
  customerName: string;
  category: OrderCategory;
  garments: GarmentItem[];
  createdAt: string;
  deadlineDate: string; // YYYY-MM-DD
  completedAt?: string;
  pickedUpAt?: string;
  status: OrderStatus;
  paidAmount: number;
}

export function getDaysRemaining(deadlineDateIso: string): number {
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const parts = deadlineDateIso.split('-').map(Number);
  const due =
    parts.length === 3
      ? new Date(parts[0], parts[1] - 1, parts[2])
      : new Date(deadlineDateIso);
  const diffMs = due.getTime() - today.getTime();
  return Math.round(diffMs / (1000 * 60 * 60 * 24));
}

export function getOrderUrgency(deadlineDateIso: string): PriorityUrgency {
  const days = getDaysRemaining(deadlineDateIso);
  if (days <= 1) return 'red';
  if (days <= 3) return 'yellow';
  return 'green';
}

export function getOrderTotalPrice(order: OrderModel): number {
  return order.garments.reduce((sum, g) => sum + (Number(g.price) || 0), 0);
}

export function getPickedUpIncome(
  orders: OrderModel[],
  startDateIso: string,
  endDateExclusiveIso: string
): number {
  return orders
    .filter(
      (order) =>
        order.pickedUpAt !== undefined &&
        order.pickedUpAt >= startDateIso &&
        order.pickedUpAt < endDateExclusiveIso
    )
    .reduce((sum, order) => sum + getOrderTotalPrice(order), 0);
}

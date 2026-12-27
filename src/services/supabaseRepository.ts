import { SupabaseClient } from '@supabase/supabase-js';
import {
  CustomerModel,
  FamilyMemberProfile,
  GarmentItem,
  OrderModel,
} from '../types/tailor';

export interface TailorData {
  customers: CustomerModel[];
  orders: OrderModel[];
}

type CompatibleGarment = GarmentItem & { samplePhotoPathOrUrl?: string | null };
type CompatibleFamilyMember = Omit<FamilyMemberProfile, 'savedGarments'> & {
  savedGarments: CompatibleGarment[];
};

function throwIfError(error: { message: string } | null): void {
  if (error) throw new Error(error.message);
}

function normalizeGarment(garment: CompatibleGarment): GarmentItem {
  const { samplePhotoPathOrUrl, ...fields } = garment;
  const samplePhotoUrl = fields.samplePhotoUrl ?? samplePhotoPathOrUrl;
  return samplePhotoUrl === undefined || samplePhotoUrl === null
    ? fields
    : { ...fields, samplePhotoUrl };
}

function normalizeFamilyMember(
  member: CompatibleFamilyMember
): FamilyMemberProfile {
  return {
    ...member,
    savedGarments: member.savedGarments.map(normalizeGarment),
  };
}

function orderToRow(order: OrderModel, ownerId: string) {
  const row = {
    owner_id: ownerId,
    id: order.id,
    phone: order.phone,
    family_member_id: order.familyMemberId,
    customer_name: order.customerName,
    category: order.category,
    garments: order.garments,
    created_at: order.createdAt,
    deadline_date: order.deadlineDate,
    completed_at: order.completedAt ?? null,
    status: order.status,
    paid_amount: order.paidAmount,
  };
  return order.pickedUpAt
    ? { ...row, picked_up_at: order.pickedUpAt }
    : row;
}

function rowToOrder(row: Record<string, unknown>): OrderModel {
  return {
    id: String(row.id),
    phone: String(row.phone),
    familyMemberId: String(row.family_member_id),
    customerName: String(row.customer_name),
    category: row.category === 'alteration' ? 'alteration' : 'new_stitching',
    garments: (row.garments as CompatibleGarment[]).map(normalizeGarment),
    createdAt: String(row.created_at),
    deadlineDate: String(row.deadline_date),
    completedAt: row.completed_at ? String(row.completed_at) : undefined,
    pickedUpAt: row.picked_up_at ? String(row.picked_up_at) : undefined,
    status: row.status === 'completed' ? 'completed' : 'pending',
    paidAmount: Number(row.paid_amount) || 0,
  };
}

function customerToRow(customer: CustomerModel, ownerId: string) {
  return {
    owner_id: ownerId,
    phone: customer.phone,
    primary_contact_name: customer.primaryContactName,
    family_members: customer.familyMembers,
    updated_at: customer.updatedAt,
  };
}

function rowToCustomer(row: Record<string, unknown>): CustomerModel {
  return {
    phone: String(row.phone),
    primaryContactName: String(row.primary_contact_name),
    familyMembers: (row.family_members as CompatibleFamilyMember[]).map(
      normalizeFamilyMember
    ),
    updatedAt: String(row.updated_at),
  };
}

export async function loadTailorData(
  client: SupabaseClient,
  ownerId: string
): Promise<TailorData> {
  const [customersResult, ordersResult] = await Promise.all([
    client.from('customers').select('*').eq('owner_id', ownerId),
    client.from('orders').select('*').eq('owner_id', ownerId),
  ]);
  throwIfError(customersResult.error);
  throwIfError(ordersResult.error);
  return {
    customers: (customersResult.data ?? []).map(rowToCustomer),
    orders: (ordersResult.data ?? []).map(rowToOrder),
  };
}

export async function saveOrderAndCustomer(
  client: SupabaseClient,
  ownerId: string,
  order: OrderModel,
  customer: CustomerModel
): Promise<void> {
  const { error: orderError } = await client
    .from('orders')
    .upsert(orderToRow(order, ownerId), { onConflict: 'owner_id,id' });
  throwIfError(orderError);

  const { error: customerError } = await client
    .from('customers')
    .upsert(customerToRow(customer, ownerId), {
      onConflict: 'owner_id,phone',
    });
  throwIfError(customerError);
}

export async function saveOrder(
  client: SupabaseClient,
  ownerId: string,
  order: OrderModel
): Promise<void> {
  const { error } = await client
    .from('orders')
    .upsert(orderToRow(order, ownerId), { onConflict: 'owner_id,id' });
  throwIfError(error);
}

export const SAMPLE_PHOTOS_BUCKET = 'sample-photos';

export async function uploadSamplePhoto(
  client: SupabaseClient,
  ownerId: string,
  orderId: string,
  file: File
): Promise<string> {
  const safeOrder = orderId.replace(/[^a-zA-Z0-9_-]/g, '_').slice(0, 64) || 'order';
  const extFromName = file.name.split('.').pop()?.toLowerCase() ?? '';
  const ext = ['jpg', 'jpeg', 'png', 'webp'].includes(extFromName)
    ? extFromName === 'jpeg'
      ? 'jpg'
      : extFromName
    : file.type === 'image/png'
      ? 'png'
      : file.type === 'image/webp'
        ? 'webp'
        : 'jpg';
  const storagePath = `${ownerId}/${safeOrder}/${Date.now()}.${ext}`;

  const { error } = await client.storage
    .from(SAMPLE_PHOTOS_BUCKET)
    .upload(storagePath, file, {
      contentType: file.type || 'image/jpeg',
      upsert: true,
    });
  if (error) {
    throw new Error(error.message);
  }
  const { data } = client.storage
    .from(SAMPLE_PHOTOS_BUCKET)
    .getPublicUrl(storagePath);
  return data.publicUrl;
}

export async function saveCustomer(
  client: SupabaseClient,
  ownerId: string,
  customer: CustomerModel
): Promise<void> {
  const { error } = await client
    .from('customers')
    .upsert(customerToRow(customer, ownerId), {
      onConflict: 'owner_id,phone',
    });
  throwIfError(error);
}

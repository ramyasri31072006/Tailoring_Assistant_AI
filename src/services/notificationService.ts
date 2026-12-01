import { OrderModel, getOrderTotalPrice } from '../types/tailor';

export function buildWhatsAppMessage(order: OrderModel): string {
  const garmentNames = order.garments
    .map((g) => g.garmentTypeAndModel)
    .join(', ');
  const total = getOrderTotalPrice(order);
  const balance = Math.max(0, total - (order.paidAmount || 0));
  const balanceNote =
    balance > 0 ? `బాకీ మొత్తం: ₹${balance}` : 'పూర్తిగా చెల్లించబడింది';

  return `నమస్కారం ${order.customerName} గారు! మీ ${garmentNames} కుట్టు పని పూర్తయింది. మొత్తం బిల్లు: ₹${total} (${balanceNote}). దయచేసి షాప్ నుండి తీసుకెళ్లగలరు. ధన్యవాదాలు!`;
}

export function buildWhatsAppUrl(order: OrderModel): string {
  const digits = order.phone.replace(/\D/g, '').slice(-10);
  const msg = buildWhatsAppMessage(order);
  return `https://wa.me/91${digits}?text=${encodeURIComponent(msg)}`;
}

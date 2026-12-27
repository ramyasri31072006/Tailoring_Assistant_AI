import { OrderModel, getOrderTotalPrice } from '../types/tailor';
import type { AppLanguage } from '../i18n/translations';

export function buildWhatsAppMessage(
  order: OrderModel,
  lang: AppLanguage = 'te'
): string {
  const garmentNames = order.garments
    .map((g) => g.garmentTypeAndModel)
    .join(', ');
  const total = getOrderTotalPrice(order);
  const balance = Math.max(0, total - (order.paidAmount || 0));

  if (lang === 'en') {
    const balanceNote =
      balance > 0 ? `Balance due: ₹${balance}` : 'Paid in full';
    return `Hello ${order.customerName}! Your ${garmentNames} stitching order is ready. Total bill: ₹${total} (${balanceNote}). Please collect it from the shop. Thank you!`;
  }

  const balanceNote =
    balance > 0 ? `బాకీ మొత్తం: ₹${balance}` : 'పూర్తిగా చెల్లించబడింది';

  return `నమస్కారం ${order.customerName} గారు! మీ ${garmentNames} కుట్టు పని పూర్తయింది. మొత్తం బిల్లు: ₹${total} (${balanceNote}). దయచేసి షాప్ నుండి తీసుకెళ్లగలరు. ధన్యవాదాలు!`;
}

export function buildWhatsAppUrl(
  order: OrderModel,
  lang: AppLanguage = 'te'
): string {
  const digits = order.phone.replace(/\D/g, '').slice(-10);
  const msg = buildWhatsAppMessage(order, lang);
  return `https://wa.me/91${digits}?text=${encodeURIComponent(msg)}`;
}

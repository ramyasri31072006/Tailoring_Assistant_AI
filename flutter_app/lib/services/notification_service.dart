import 'package:url_launcher/url_launcher.dart';
import '../models/order_model.dart';
import 'app_language.dart';

class NotificationService {
  static String buildWhatsAppMessage(
    OrderModel order, {
    AppLanguage lang = AppLanguage.te,
  }) {
    final garmentList =
        order.garments.map((g) => g.garmentTypeAndModel).join(', ');
    final total = order.totalPrice;
    final paid = order.paidAmount;
    final balance = (total - paid) > 0 ? (total - paid) : 0.0;

    if (lang == AppLanguage.en) {
      final balanceNote = balance > 0
          ? 'Balance due: ₹${balance.toStringAsFixed(0)}'
          : 'Paid in full';
      return 'Hello ${order.customerName}! Your $garmentList stitching order is ready. Total bill: ₹${total.toStringAsFixed(0)} ($balanceNote). Please collect it from the shop. Thank you!';
    }

    final balanceNote = balance > 0
        ? 'బాకీ మొత్తం: ₹${balance.toStringAsFixed(0)}'
        : 'పూర్తిగా చెల్లించబడింది';

    return 'నమస్కారం ${order.customerName} గారు! మీ $garmentList కుట్టు పని పూర్తయింది. మొత్తం బిల్లు: ₹${total.toStringAsFixed(0)} ($balanceNote). దయచేసి షాప్ నుండి తీసుకెళ్లగలరు. ధన్యవాదాలు!';
  }

  static Uri buildWhatsAppCompletionUri(
    OrderModel order, {
    AppLanguage lang = AppLanguage.te,
  }) {
    var cleanPhone = order.phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length > 10) {
      cleanPhone = cleanPhone.substring(cleanPhone.length - 10);
    }
    final encoded =
        Uri.encodeComponent(buildWhatsAppMessage(order, lang: lang));
    return Uri.parse('https://wa.me/91$cleanPhone?text=$encoded');
  }

  static Future<bool> sendWhatsAppCompletionAlert(
    OrderModel order, {
    AppLanguage lang = AppLanguage.te,
  }) async {
    final uri = buildWhatsAppCompletionUri(order, lang: lang);
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

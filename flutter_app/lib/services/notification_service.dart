import 'package:url_launcher/url_launcher.dart';
import '../models/order_model.dart';

class NotificationService {
  static Uri buildWhatsAppCompletionUri(OrderModel order) {
    final cleanPhone = order.phone.replaceAll(RegExp(r'\D'), '');
    final garmentList =
        order.garments.map((g) => g.garmentTypeAndModel).join(', ');
    final message =
        'నమస్కారం ${order.customerName} గారు! మీ $garmentList కుట్టు పని పూర్తయింది. మొత్తం బిల్లు: ₹${order.totalPrice.toStringAsFixed(0)}. దయచేసి షాప్ నుండి తీసుకెళ్లగలరు. ధన్యవాదాలు!';
    final encoded = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/91$cleanPhone?text=$encoded');
  }

  static Future<bool> sendWhatsAppCompletionAlert(OrderModel order) async {
    final uri = buildWhatsAppCompletionUri(order);
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}

import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/supabase_service.dart';
import '../services/voice_service.dart';

class IncomeDashboardScreen extends StatelessWidget {
  final SupabaseService supabaseService;
  final VoiceService voiceService;

  const IncomeDashboardScreen({
    super.key,
    required this.supabaseService,
    required this.voiceService,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: supabaseService,
      builder: (context, _) {
        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        final tomorrowStart = DateTime(now.year, now.month, now.day + 1);
        final weekStart = todayStart.subtract(const Duration(days: 7));
        final monthStart = DateTime(now.year, now.month, 1);

        final orders = supabaseService.allOrders
            .where((order) => order.pickedUpAt != null)
            .toList();
        double sumWhere(bool Function(OrderModel) test) =>
            orders.where(test).fold(0.0, (s, o) => s + o.totalPrice);
        bool pickedUpSince(DateTime? pickedUpAt, DateTime start) =>
            pickedUpAt != null &&
            !pickedUpAt.isBefore(start) &&
            pickedUpAt.isBefore(tomorrowStart);

        final todayIncome =
            sumWhere((o) => pickedUpSince(o.pickedUpAt, todayStart));
        final weekIncome =
            sumWhere((o) => pickedUpSince(o.pickedUpAt, weekStart));
        final monthIncome =
            sumWhere((o) => pickedUpSince(o.pickedUpAt, monthStart));

        final stitchingTotal = sumWhere((o) =>
            o.category == OrderCategory.newStitching);
        final alterationTotal = sumWhere((o) =>
            o.category == OrderCategory.alteration);

        final paidTotal = orders.fold(
          0.0,
          (s, o) => s + o.paidAmount.clamp(0.0, o.totalPrice).toDouble(),
        );
        final pendingTotal = orders.fold(
          0.0,
          (s, o) =>
              s +
              o.totalPrice -
              o.paidAmount.clamp(0.0, o.totalPrice).toDouble(),
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            SizedBox(
              height: 58,
              child: FilledButton.icon(
                onPressed: () {
                  final speech =
                      'ఈరోజు ఆదాయం ${todayIncome.toStringAsFixed(0)} రూపాయలు. ఈ వారం ఆదాయం ${weekIncome.toStringAsFixed(0)} రూపాయలు. కస్టమర్ల నుండి రావాల్సిన బాకీ ${pendingTotal.toStringAsFixed(0)} రూపాయలు.';
                  voiceService.speakTelugu(speech);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1E3A8A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.volume_up_rounded),
                label: const Text(
                  'ఆదాయం వినిపించు',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _IncomeCard(
              title: 'ఈరోజు ఆదాయం',
              amount: todayIncome,
              color: const Color(0xFF059669),
            ),
            _IncomeCard(
              title: 'ఈ వారం ఆదాయం',
              amount: weekIncome,
              color: const Color(0xFF1E3A8A),
            ),
            _IncomeCard(
              title: 'ఈ నెల ఆదాయం',
              amount: monthIncome,
              color: const Color(0xFF0F766E),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _IncomeCard(
                    title: 'కొత్త కుట్టు',
                    amount: stitchingTotal,
                    color: const Color(0xFF141824),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _IncomeCard(
                    title: 'మార్పులు',
                    amount: alterationTotal,
                    color: const Color(0xFFD97706),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _IncomeCard(
                    title: 'వసూలైంది',
                    amount: paidTotal,
                    color: const Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _IncomeCard(
                    title: 'బాకీ',
                    amount: pendingTotal,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'తీసుకెళ్లిన ఆర్డర్లు (${orders.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (orders.isEmpty)
              const Text('ఇంకా తీసుకెళ్లిన ఆర్డర్లు లేవు.')
            else
              ...orders.map((order) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        order.customerName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(order.garments
                          .map((garment) => garment.garmentTypeAndModel)
                          .join(', ')),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '₹${order.totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            order.pickedUpAt!
                                .toIso8601String()
                                .split('T')
                                .first,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )),
          ],
        );
      },
    );
  }
}

class _IncomeCard extends StatelessWidget {
  final String title;
  final double amount;
  final Color color;

  const _IncomeCard({
    required this.title,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '₹${amount.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

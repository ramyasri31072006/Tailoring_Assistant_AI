import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/firestore_service.dart';
import '../services/voice_service.dart';

class IncomeDashboardScreen extends StatelessWidget {
  final FirestoreService firestoreService;
  final VoiceService voiceService;

  const IncomeDashboardScreen({
    super.key,
    required this.firestoreService,
    required this.voiceService,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: firestoreService,
      builder: (context, _) {
        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        final weekStart = todayStart.subtract(const Duration(days: 7));
        final monthStart = DateTime(now.year, now.month, 1);

        final orders = firestoreService.allOrders;
        double sumWhere(bool Function(OrderModel) test) =>
            orders.where(test).fold(0.0, (s, o) => s + o.totalPrice);

        final todayIncome = sumWhere((o) =>
            o.status == OrderStatus.completed &&
            (o.completedAt ?? o.createdAt).isAfter(todayStart.subtract(const Duration(seconds: 1))));
        final weekIncome = sumWhere((o) =>
            o.status == OrderStatus.completed &&
            (o.completedAt ?? o.createdAt).isAfter(weekStart));
        final monthIncome = sumWhere((o) =>
            o.status == OrderStatus.completed &&
            (o.completedAt ?? o.createdAt).isAfter(monthStart));

        final stitchingTotal = sumWhere((o) =>
            o.status == OrderStatus.completed &&
            o.category == OrderCategory.newStitching);
        final alterationTotal = sumWhere((o) =>
            o.status == OrderStatus.completed &&
            o.category == OrderCategory.alteration);

        final paidTotal = orders.fold(0.0, (s, o) => s + o.paidAmount);
        final pendingTotal = orders.fold(0.0, (s, o) => s + o.balanceDue);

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
                  'ఆదాయం చెప్పు · Speak Earnings',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _IncomeCard(
              teluguTitle: 'ఈరోజు ఆదాయం',
              englishTitle: "Today's Income",
              amount: todayIncome,
              color: const Color(0xFF059669),
            ),
            _IncomeCard(
              teluguTitle: 'ఈ వారం ఆదాయం',
              englishTitle: 'Weekly Income',
              amount: weekIncome,
              color: const Color(0xFF1E3A8A),
            ),
            _IncomeCard(
              teluguTitle: 'ఈ నెల ఆదాయం',
              englishTitle: 'Monthly Income',
              amount: monthIncome,
              color: const Color(0xFF0F766E),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _IncomeCard(
                    teluguTitle: 'కొత్త కుట్టు',
                    englishTitle: 'New Stitching',
                    amount: stitchingTotal,
                    color: const Color(0xFF141824),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _IncomeCard(
                    teluguTitle: 'ఆల్టరేషన్',
                    englishTitle: 'Alterations',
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
                    teluguTitle: 'వసూలైంది',
                    englishTitle: 'Paid',
                    amount: paidTotal,
                    color: const Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _IncomeCard(
                    teluguTitle: 'బాకీ',
                    englishTitle: 'Pending',
                    amount: pendingTotal,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _IncomeCard extends StatelessWidget {
  final String teluguTitle;
  final String englishTitle;
  final double amount;
  final Color color;

  const _IncomeCard({
    required this.teluguTitle,
    required this.englishTitle,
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
              teluguTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              englishTitle,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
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

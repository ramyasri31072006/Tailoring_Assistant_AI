import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/app_language.dart';
import '../services/supabase_service.dart';
import '../services/voice_service.dart';

class IncomeDashboardScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final VoiceService voiceService;
  final AppLanguage lang;

  const IncomeDashboardScreen({
    super.key,
    required this.supabaseService,
    required this.voiceService,
    this.lang = AppLanguage.te,
  });

  @override
  State<IncomeDashboardScreen> createState() => _IncomeDashboardScreenState();
}

class _IncomeDashboardScreenState extends State<IncomeDashboardScreen> {
  bool _isSpeaking = false;

  AppLanguage get _lang => widget.lang;

  Future<void> _speakIncome(
    double todayIncome,
    double weekIncome,
    double monthIncome,
    double pendingTotal,
  ) async {
    if (_isSpeaking) {
      await widget.voiceService.stopSpeaking();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }
    setState(() => _isSpeaking = true);
    try {
      final speech = _lang == AppLanguage.en
          ? 'Income summary. Today ${todayIncome.toStringAsFixed(0)} rupees. This week ${weekIncome.toStringAsFixed(0)} rupees. This month ${monthIncome.toStringAsFixed(0)} rupees. Balance due ${pendingTotal.toStringAsFixed(0)} rupees.'
          : 'ఈరోజు ఆదాయం ${todayIncome.toStringAsFixed(0)} రూపాయలు. ఈ వారం ఆదాయం ${weekIncome.toStringAsFixed(0)} రూపాయలు. ఈ నెల ఆదాయం ${monthIncome.toStringAsFixed(0)} రూపాయలు. కస్టమర్ల నుండి రావాల్సిన బాకీ ${pendingTotal.toStringAsFixed(0)} రూపాయలు.';
      await widget.voiceService.speakTelugu(speech, lang: _lang);
    } finally {
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.supabaseService,
      builder: (context, _) {
        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        final tomorrowStart = DateTime(now.year, now.month, now.day + 1);
        final weekStart = todayStart.subtract(const Duration(days: 7));
        final monthStart = DateTime(now.year, now.month, 1);

        final orders = widget.supabaseService.allOrders
            .where((order) => order.pickedUpAt != null)
            .toList()
          ..sort((a, b) => b.pickedUpAt!.compareTo(a.pickedUpAt!));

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

        final stitchingTotal = sumWhere(
          (o) => o.category == OrderCategory.newStitching,
        );
        final alterationTotal = sumWhere(
          (o) => o.category == OrderCategory.alteration,
        );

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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A),
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(
                      _lang,
                      'ఆదాయం మరియు బాకీ వివరాలు',
                      'Income & Balance Summary',
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr(
                      _lang,
                      'ఈ రోజు, ఈ వారం ఆదాయం మరియు రావాల్సిన బాకీ వివరాలను వినండి.',
                      'Listen to today, weekly income, and pending balance.',
                    ),
                    style: const TextStyle(
                      color: Color(0xFFDBEAFE),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: () => _speakIncome(
                        todayIncome,
                        weekIncome,
                        monthIncome,
                        pendingTotal,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E3A8A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(_isSpeaking
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded),
                      label: Text(
                        _isSpeaking
                            ? tr(_lang, 'ఆపండి', 'Stop')
                            : tr(_lang, 'ఆదాయం వినిపించు', 'Speak Income'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _IncomeCard(
              title: tr(_lang, 'ఈరోజు ఆదాయం', "Today's Income"),
              amount: todayIncome,
              color: const Color(0xFF059669),
            ),
            _IncomeCard(
              title: tr(_lang, 'ఈ వారం ఆదాయం', "This Week's Income"),
              amount: weekIncome,
              color: const Color(0xFF1E3A8A),
            ),
            _IncomeCard(
              title: tr(_lang, 'ఈ నెల ఆదాయం', "This Month's Income"),
              amount: monthIncome,
              color: const Color(0xFF0F766E),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: _IncomeCard(
                    title: tr(_lang, 'కొత్త కుట్టు', 'New Stitching'),
                    amount: stitchingTotal,
                    color: const Color(0xFF141824),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _IncomeCard(
                    title: tr(_lang, 'మార్పులు', 'Alterations'),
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
                    title: tr(_lang, 'వసూలైంది', 'Collected'),
                    amount: paidTotal,
                    color: const Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _IncomeCard(
                    title: tr(_lang, 'బాకీ ఉంది', 'Balance Due'),
                    amount: pendingTotal,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${tr(_lang, 'తీసుకెళ్లిన ఆర్డర్లు', 'Picked-Up Orders')} (${orders.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (orders.isEmpty)
              Text(
                tr(
                  _lang,
                  'ఇంకా తీసుకెళ్లిన ఆర్డర్లు లేవు.',
                  'No picked-up orders yet.',
                ),
              )
            else
              ...orders.map((order) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    child: ListTile(
                      title: Text(
                        order.customerName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${order.garments.map((g) => g.garmentTypeAndModel).join(', ')} · ${order.category == OrderCategory.alteration ? tr(_lang, 'మార్పులు', 'Alteration') : tr(_lang, 'కొత్త కుట్టు', 'New Stitching')}',
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '₹${order.totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF059669),
                            ),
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
      color: Colors.white,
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
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '₹${amount.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 25,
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

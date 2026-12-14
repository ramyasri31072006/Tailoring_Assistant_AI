import 'dart:io';
import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/supabase_service.dart';
import '../services/gemini_agent_service.dart';
import '../services/notification_service.dart';
import '../services/voice_service.dart';

class PriorityDashboardScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final GeminiAgentService geminiService;
  final VoiceService voiceService;

  const PriorityDashboardScreen({
    super.key,
    required this.supabaseService,
    required this.geminiService,
    required this.voiceService,
  });

  @override
  State<PriorityDashboardScreen> createState() =>
      _PriorityDashboardScreenState();
}

class _PriorityDashboardScreenState extends State<PriorityDashboardScreen> {
  String _filter = 'all'; // 'all' | 'new_stitching' | 'alteration'
  bool _isSpeakingBriefing = false;
  final Set<String> _completingOrderIds = {};
  final Set<String> _pickingUpOrderIds = {};

  Future<void> _speakMorningBriefing() async {
    setState(() => _isSpeakingBriefing = true);
    try {
      final text = await widget.geminiService
          .generateMorningBriefing(widget.supabaseService.activeOrdersSorted);
      await widget.voiceService.speakTelugu(text);
    } catch (error) {
      debugPrint('Unable to generate morning briefing: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ఉదయపు వివరాలను తెచ్చుకోలేకపోయాము. మళ్లీ ప్రయత్నించండి.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSpeakingBriefing = false);
    }
  }

  Future<void> _completeOrder(OrderModel order) async {
    if (!_completingOrderIds.add(order.id)) return;
    setState(() {});
    try {
      final completed =
          await widget.supabaseService.markOrderCompleted(order.id);
      if (completed == null) return;
      try {
        await widget.voiceService.speakTelugu(
          '${completed.customerName} గారి కుట్టు పని పూర్తయింది. వాట్సాప్ సందేశం పంపడానికి సిద్ధంగా ఉంది.',
        );
      } catch (error) {
        debugPrint('Unable to speak order completion: $error');
      }
      final whatsappOpened =
          await NotificationService.sendWhatsAppCompletionAlert(completed);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              whatsappOpened
                  ? 'కుట్టడం పూర్తయింది. గ్రాహకుడు తీసుకెళ్లిన తర్వాతే ఆదాయంలో చేరుతుంది.'
                  : 'కుట్టడం పూర్తయింది. వాట్సాప్ సందేశాన్ని తెరవలేకపోయాము.',
            ),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      }
    } catch (error) {
      debugPrint('Unable to complete order: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ఆర్డర్ పూర్తయినట్లు నమోదు చేయలేకపోయాము.'),
          ),
        );
      }
    } finally {
      _completingOrderIds.remove(order.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _markPickedUp(OrderModel order) async {
    if (!_pickingUpOrderIds.add(order.id)) return;
    setState(() {});
    try {
      final pickedUp =
          await widget.supabaseService.markOrderPickedUp(order.id);
      if (pickedUp == null) {
        throw StateError('తీసుకెళ్లిన ఆర్డర్ కనుగొనబడలేదు.');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${pickedUp.customerName} గారు బట్టను తీసుకెళ్లారు. ₹${pickedUp.totalPrice.toStringAsFixed(0)} ఆదాయంలో చేరింది.',
            ),
          ),
        );
      }
    } catch (error) {
      debugPrint('Unable to record order pickup: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().contains('picked_up_at')
                  ? 'తీసుకెళ్లిన తేదీ నమోదు కోసం Supabase లో కొత్త డేటాబేస్ మార్పును అమలు చేయండి.'
                  : 'తీసుకెళ్లిన వివరాన్ని భద్రపరచలేకపోయాము.',
            ),
          ),
        );
      }
    } finally {
      _pickingUpOrderIds.remove(order.id);
      if (mounted) setState(() {});
    }
  }

  Color _urgencyBg(PriorityUrgency u) {
    switch (u) {
      case PriorityUrgency.redUrgent:
        return const Color(0xFFFEF2F2);
      case PriorityUrgency.yellowSoon:
        return const Color(0xFFFFFBEB);
      case PriorityUrgency.greenNormal:
        return const Color(0xFFECFDF5);
    }
  }

  Color _urgencyBorder(PriorityUrgency u) {
    switch (u) {
      case PriorityUrgency.redUrgent:
        return const Color(0xFFDC2626);
      case PriorityUrgency.yellowSoon:
        return const Color(0xFFD97706);
      case PriorityUrgency.greenNormal:
        return const Color(0xFF059669);
    }
  }

  String _urgencyLabel(OrderModel order) {
    final days = order.daysRemaining;
    if (days < 0) return 'ఆలస్యం · ${days.abs()} రోజులు';
    if (days == 0) return 'ఈరోజు ఇవ్వాలి';
    if (days == 1) return 'రేపు ఇవ్వాలి';
    return '$days రోజుల్లో ఇవ్వాలి';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.supabaseService,
      builder: (context, _) {
        final orders = widget.supabaseService.activeOrdersSorted.where((o) {
          if (_filter == 'new_stitching') {
            return o.category == OrderCategory.newStitching;
          }
          if (_filter == 'alteration') {
            return o.category == OrderCategory.alteration;
          }
          return true;
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            // Morning Agentic Briefing Banner
            Material(
              color: const Color(0xFF1E3A8A),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: _isSpeakingBriefing ? null : _speakMorningBriefing,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          _isSpeakingBriefing
                              ? Icons.graphic_eq_rounded
                              : Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ఉదయం వివరాలు వినండి',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'ఈ రోజు పనుల వివరాలను వినండి',
                              style: TextStyle(
                                color: Color(0xFFDBEAFE),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterButton(
                    label: 'అన్నీ',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  _FilterButton(
                    label: 'కొత్త కుట్టు',
                    selected: _filter == 'new_stitching',
                    onTap: () => setState(() => _filter = 'new_stitching'),
                  ),
                  const SizedBox(width: 8),
                  _FilterButton(
                    label: 'మార్పులు',
                    selected: _filter == 'alteration',
                    onTap: () => setState(() => _filter = 'alteration'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    'పెండింగ్ ఆర్డర్లు లేవు',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              )
            else
              ...orders.map((order) {
                final bg = _urgencyBg(order.urgency);
                final border = _urgencyBorder(order.urgency);
                final samplePath = order.garments
                    .map((g) => g.samplePhotoPathOrUrl)
                    .firstWhere((p) => p != null && p.isNotEmpty, orElse: () => null);

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: border.withOpacity(0.55), width: 1.5),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              order.customerName,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF141824),
                              ),
                            ),
                          ),
                          Text(
                            _urgencyLabel(order),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: border,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${order.phone} · ${order.category == OrderCategory.alteration ? 'మార్పులు' : 'కొత్త కుట్టు'}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (samplePath != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: samplePath.startsWith('http')
                                    ? Image.network(samplePath,
                                        width: 68, height: 68, fit: BoxFit.cover)
                                    : Image.file(File(samplePath),
                                        width: 68, height: 68, fit: BoxFit.cover),
                              ),
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: order.garments
                                  .map((g) => Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          '• ${g.garmentTypeAndModel} — ₹${g.price.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'మొత్తం: ₹${order.totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(
                            height: 52,
                            child: FilledButton.icon(
                              onPressed: _completingOrderIds.contains(order.id)
                                  ? null
                                  : () => _completeOrder(order),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.check_circle_rounded),
                              label: const Text(
                                'కుట్టడం పూర్తయింది',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            if (widget.supabaseService.allOrders.any(
              (order) =>
                  order.status == OrderStatus.completed &&
                  order.pickedUpAt == null,
            )) ...[
              const SizedBox(height: 8),
              const Text(
                'తీసుకెళ్లాల్సిన బట్టలు',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ...widget.supabaseService.allOrders
                  .where((order) =>
                      order.status == OrderStatus.completed &&
                      order.pickedUpAt == null)
                  .map((order) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${order.customerName} · ${order.phone}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(order.garments
                                  .map((garment) => garment.garmentTypeAndModel)
                                  .join(', ')),
                              Text(
                                'మొత్తం: ₹${order.totalPrice.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _pickingUpOrderIds.contains(order.id)
                                      ? null
                                      : () => _markPickedUp(order),
                                  icon: const Icon(Icons.shopping_bag_outlined),
                                  label: const Text('గ్రాహకుడు తీసుకెళ్లారు'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )),
            ],
          ],
        );
      },
    );
  }
}

class _FilterButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? const Color(0xFF141824) : Colors.white,
          foregroundColor: selected ? Colors.white : const Color(0xFF141824),
          side: BorderSide(
            color: selected ? const Color(0xFF141824) : Colors.grey.shade300,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

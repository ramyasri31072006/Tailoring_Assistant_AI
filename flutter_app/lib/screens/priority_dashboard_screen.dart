import 'dart:io';
import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/app_language.dart';
import '../services/supabase_service.dart';
import '../services/gemini_agent_service.dart';
import '../services/notification_service.dart';
import '../services/voice_service.dart';

class PriorityDashboardScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final GeminiAgentService geminiService;
  final VoiceService voiceService;
  final AppLanguage lang;

  const PriorityDashboardScreen({
    super.key,
    required this.supabaseService,
    required this.geminiService,
    required this.voiceService,
    this.lang = AppLanguage.te,
  });

  @override
  State<PriorityDashboardScreen> createState() =>
      _PriorityDashboardScreenState();
}

class _PriorityDashboardScreenState extends State<PriorityDashboardScreen> {
  String _filter = 'all';
  bool _briefingLoading = false;
  bool _isSpeakingBriefing = false;
  String? _briefingText;
  String? _briefingError;
  final Set<String> _completingOrderIds = {};
  final Set<String> _pickingUpOrderIds = {};

  AppLanguage get _lang => widget.lang;

  Future<void> _handleMorningBriefing(
    int redCount,
    int yellowCount,
    int greenCount,
  ) async {
    if (_isSpeakingBriefing) {
      await widget.voiceService.stopSpeaking();
      if (mounted) setState(() => _isSpeakingBriefing = false);
      return;
    }

    setState(() {
      _briefingError = null;
      _briefingLoading = true;
    });
    try {
      String speechText;
      if (_lang == AppLanguage.en) {
        final pending = widget.supabaseService.activeOrdersSorted;
        final topNames = pending.take(2).map((o) => o.customerName).join(', ');
        speechText = pending.isEmpty
            ? 'Good morning! You have no pending orders right now.'
            : 'Order counts: $redCount urgent, $yellowCount due soon, $greenCount later. Please prioritize $topNames first.';
      } else {
        final aiText = await widget.geminiService
            .generateMorningBriefing(widget.supabaseService.activeOrdersSorted);
        speechText =
            'ఆర్డర్ల సంఖ్యలు: అత్యవసర ఆర్డర్లు $redCount. త్వరలో ఇవ్వాల్సిన ఆర్డర్లు $yellowCount. తర్వాత ఇవ్వాల్సిన ఆర్డర్లు $greenCount. $aiText';
      }
      if (!mounted) return;
      setState(() {
        _briefingText = speechText;
        _briefingLoading = false;
        _isSpeakingBriefing = true;
      });
      await widget.voiceService.speakTelugu(speechText, lang: _lang);
    } catch (error) {
      debugPrint('Unable to generate morning briefing: $error');
      if (mounted) {
        setState(() {
          _briefingError = tr(
            _lang,
            'ఉదయపు వివరాలను తెచ్చుకోలేకపోయాము. మళ్లీ ప్రయత్నించండి.',
            'Could not load morning briefing. Please try again.',
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _briefingLoading = false;
          _isSpeakingBriefing = false;
        });
      }
    }
  }

  Future<void> _sendWhatsApp(OrderModel order) async {
    final opened = await NotificationService.sendWhatsAppCompletionAlert(
      order,
      lang: _lang,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              _lang,
              'వాట్సాప్ సందేశాన్ని తెరవలేకపోయాము.',
              'Could not open WhatsApp.',
            ),
          ),
        ),
      );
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
          _lang == AppLanguage.en
              ? 'Order completed for ${completed.customerName}. Ready to send WhatsApp message.'
              : '${completed.customerName} గారి కుట్టు పని పూర్తయింది. వాట్సాప్ సందేశం పంపడానికి సిద్ధంగా ఉంది.',
          lang: _lang,
        );
      } catch (error) {
        debugPrint('Unable to speak order completion: $error');
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr(_lang, 'కుట్టడం పూర్తయింది', 'Order Completed')),
          content: Text(
            NotificationService.buildWhatsAppMessage(completed, lang: _lang),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(_lang, 'మూసివేయి', 'Close')),
            ),
            FilledButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                await _sendWhatsApp(completed);
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
              ),
              icon: const Icon(Icons.chat_rounded),
              label: Text(
                tr(_lang, 'వాట్సాప్ సమాచారం పంపండి', 'Send WhatsApp'),
              ),
            ),
          ],
        ),
      );
    } catch (error) {
      debugPrint('Unable to complete order: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                _lang,
                'ఆర్డర్ పూర్తయినట్లు నమోదు చేయలేకపోయాము.',
                'Could not mark order completed.',
              ),
            ),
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
        throw StateError('Order not found');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _lang == AppLanguage.en
                  ? '${pickedUp.customerName} picked up the order. ₹${pickedUp.totalPrice.toStringAsFixed(0)} added to income.'
                  : '${pickedUp.customerName} గారు బట్టను తీసుకెళ్లారు. ₹${pickedUp.totalPrice.toStringAsFixed(0)} ఆదాయంలో చేరింది.',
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
              tr(
                _lang,
                'తీసుకెళ్లిన వివరాన్ని భద్రపరచలేకపోయాము.',
                'Could not save pickup status.',
              ),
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
    if (days < 0) {
      return tr(_lang, 'ఆలస్యం · ${days.abs()} రోజులు', 'Overdue · ${days.abs()}d');
    }
    if (days == 0) return tr(_lang, 'ఈరోజు ఇవ్వాలి', 'Due Today');
    if (days == 1) return tr(_lang, 'రేపు ఇవ్వాలి', 'Due Tomorrow');
    return tr(_lang, '$days రోజుల్లో ఇవ్వాలి', 'In $days days');
  }

  Widget _buildSampleThumbnail(String samplePath) {
    if (samplePath.startsWith('data:')) {
      return const SizedBox.shrink();
    }
    final image = samplePath.startsWith('http')
        ? Image.network(
            samplePath,
            width: 68,
            height: 68,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          )
        : Image.file(
            File(samplePath),
            width: 68,
            height: 68,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          );
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: image,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.supabaseService,
      builder: (context, _) {
        final allPending = widget.supabaseService.activeOrdersSorted;
        final redCount = allPending
            .where((o) => o.urgency == PriorityUrgency.redUrgent)
            .length;
        final yellowCount = allPending
            .where((o) => o.urgency == PriorityUrgency.yellowSoon)
            .length;
        final greenCount = allPending
            .where((o) => o.urgency == PriorityUrgency.greenNormal)
            .length;

        final orders = allPending.where((o) {
          if (_filter == 'new_stitching') {
            return o.category == OrderCategory.newStitching;
          }
          if (_filter == 'alteration') {
            return o.category == OrderCategory.alteration;
          }
          return true;
        }).toList();

        final readyOrders = widget.supabaseService.allOrders
            .where((order) =>
                order.status == OrderStatus.completed &&
                order.pickedUpAt == null)
            .toList()
          ..sort((a, b) => (a.completedAt ?? DateTime(2000))
              .compareTo(b.completedAt ?? DateTime(2000)));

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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      InkWell(
                        onTap: _briefingLoading
                            ? null
                            : () => _handleMorningBriefing(
                                  redCount,
                                  yellowCount,
                                  greenCount,
                                ),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            _isSpeakingBriefing
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(
                                _lang,
                                'ఉదయం వివరాలు వినండి',
                                'Morning Briefing',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              tr(
                                _lang,
                                'అత్యవసరం $redCount · త్వరలో ఇవ్వాల్సినవి $yellowCount · తర్వాత ఇవ్వాల్సినవి $greenCount',
                                'Urgent $redCount · Soon $yellowCount · Later $greenCount',
                              ),
                              style: const TextStyle(
                                color: Color(0xFFDBEAFE),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: _briefingLoading
                          ? null
                          : () => _handleMorningBriefing(
                                redCount,
                                yellowCount,
                                greenCount,
                              ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E3A8A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _briefingLoading
                            ? tr(_lang, 'సిద్ధం అవుతోంది...', 'Loading...')
                            : _isSpeakingBriefing
                                ? tr(_lang, 'ఆపండి', 'Stop')
                                : tr(
                                    _lang,
                                    'వివరాలు వినిపించు',
                                    'Play Briefing',
                                  ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  if (_briefingText != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '“$_briefingText”',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                  if (_briefingError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade900.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.red.shade200.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        _briefingError!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _FilterButton(
                  label: tr(_lang, 'అన్నీ', 'All'),
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                _FilterButton(
                  label: tr(_lang, 'కొత్త కుట్టు', 'New Stitching'),
                  selected: _filter == 'new_stitching',
                  onTap: () => setState(() => _filter = 'new_stitching'),
                ),
                _FilterButton(
                  label: tr(_lang, 'మార్పులు', 'Alteration'),
                  selected: _filter == 'alteration',
                  onTap: () => setState(() => _filter = 'alteration'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                _lang,
                '${orders.length} పెండింగ్ · గడువు తేదీ ప్రకారం',
                '${orders.length} pending · sorted by due date',
              ),
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),

            if (orders.isEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.content_cut_rounded,
                      size: 36,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr(_lang, 'పెండింగ్ ఆర్డర్లు లేవు', 'No pending orders'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr(
                        _lang,
                        'ఈ వడపోతలో పెండింగ్ ఆర్డర్లు లేవు. కొత్త ఆర్డర్‌ను నమోదు చేయండి.',
                        'No pending orders in this filter. Add a new order.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...orders.map((order) {
                final bg = _urgencyBg(order.urgency);
                final border = _urgencyBorder(order.urgency);
                final samplePath = order.garments
                    .map((g) => g.samplePhotoPathOrUrl)
                    .firstWhere(
                      (p) => p != null && p.isNotEmpty,
                      orElse: () => null,
                    );

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: border.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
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
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF141824),
                              ),
                            ),
                          ),
                          Text(
                            _urgencyLabel(order),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: border,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${order.phone} · ${order.category == OrderCategory.alteration ? tr(_lang, 'మార్పులు', 'Alteration') : tr(_lang, 'కొత్త కుట్టు', 'New Stitching')}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (samplePath != null)
                            _buildSampleThumbnail(samplePath),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: order.garments
                                  .map((g) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          '• ${g.garmentTypeAndModel} — ₹${g.price.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: 14,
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
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            '${tr(_lang, 'మొత్తం', 'Total')}: ₹${order.totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _completingOrderIds.contains(order.id)
                                ? null
                                : () => _completeOrder(order),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.check_circle_rounded),
                            label: Text(
                              tr(
                                _lang,
                                'కుట్టడం పూర్తయింది',
                                'Mark Completed',
                              ),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),

            if (readyOrders.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                '${tr(_lang, 'తీసుకెళ్లాల్సిన బట్టలు', 'Ready for Pickup')} (${readyOrders.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ...readyOrders.map((order) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.customerName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${order.garments.map((g) => g.garmentTypeAndModel).join(', ')} · ${order.phone}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${tr(_lang, 'మొత్తం', 'Total')}: ₹${order.totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: () => _sendWhatsApp(order),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.chat_rounded),
                              label: Text(
                                tr(
                                  _lang,
                                  'వాట్సాప్ సమాచారం పంపండి',
                                  'Send WhatsApp',
                                ),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: _pickingUpOrderIds.contains(order.id)
                                  ? null
                                  : () => _markPickedUp(order),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF1E3A8A),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.shopping_bag_outlined),
                              label: Text(
                                tr(
                                  _lang,
                                  'గ్రాహకుడు తీసుకెళ్లారు',
                                  'Picked Up',
                                ),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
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
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? const Color(0xFF141824) : Colors.white,
          foregroundColor: selected ? Colors.white : const Color(0xFF141824),
          side: BorderSide(
            color: selected ? const Color(0xFF141824) : Colors.grey.shade300,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

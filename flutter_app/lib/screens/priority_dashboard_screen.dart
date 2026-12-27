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
  bool _briefingLoading = false;
  bool _isSpeakingBriefing = false;
  String? _briefingText;
  String? _briefingError;
  final Set<String> _completingOrderIds = {};
  final Set<String> _pickingUpOrderIds = {};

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
      final aiText = await widget.geminiService
          .generateMorningBriefing(widget.supabaseService.activeOrdersSorted);
      final fullSpeech =
          'ఆర్డర్ల సంఖ్యలు: అత్యవసర ఆర్డర్లు $redCount. త్వరలో ఇవ్వాల్సిన ఆర్డర్లు $yellowCount. తర్వాత ఇవ్వాల్సిన ఆర్డర్లు $greenCount. $aiText';
      if (!mounted) return;
      setState(() {
        _briefingText = fullSpeech;
        _briefingLoading = false;
        _isSpeakingBriefing = true;
      });
      await widget.voiceService.speakTelugu(fullSpeech);
    } catch (error) {
      debugPrint('Unable to generate morning briefing: $error');
      if (mounted) {
        setState(() {
          _briefingError =
              'ఉదయపు వివరాలను తెచ్చుకోలేకపోయాము. మళ్లీ ప్రయత్నించండి.';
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
    final opened = await NotificationService.sendWhatsAppCompletionAlert(order);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('వాట్సాప్ సందేశాన్ని తెరవలేకపోయాము.'),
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
          '${completed.customerName} గారి కుట్టు పని పూర్తయింది. వాట్సాప్ సందేశం పంపడానికి సిద్ధంగా ఉంది.',
        );
      } catch (error) {
        debugPrint('Unable to speak order completion: $error');
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('కుట్టడం పూర్తయింది'),
          content: Text(NotificationService.buildWhatsAppMessage(completed)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('మూసివేయి'),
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
              label: const Text('వాట్సాప్ సమాచారం పంపండి'),
            ),
          ],
        ),
      );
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
            // Morning Briefing Banner (matches Web app)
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
                            const Text(
                              'ఉదయం వివరాలు వినండి',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'అత్యవసరం $redCount · త్వరలో ఇవ్వాల్సినవి $yellowCount · తర్వాత ఇవ్వాల్సినవి $greenCount',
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
                            ? 'సిద్ధం అవుతోంది...'
                            : _isSpeakingBriefing
                                ? 'ఆపండి'
                                : 'వివరాలు వినిపించు',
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

            // Filter Chips + pending count
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _FilterButton(
                  label: 'అన్నీ',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                _FilterButton(
                  label: 'కొత్త కుట్టు',
                  selected: _filter == 'new_stitching',
                  onTap: () => setState(() => _filter = 'new_stitching'),
                ),
                _FilterButton(
                  label: 'మార్పులు',
                  selected: _filter == 'alteration',
                  onTap: () => setState(() => _filter = 'alteration'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${orders.length} పెండింగ్ · గడువు తేదీ ప్రకారం',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),

            if (orders.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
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
                    const Text(
                      'పెండింగ్ ఆర్డర్లు లేవు',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ఈ వడపోతలో పెండింగ్ ఆర్డర్లు లేవు. కొత్త ఆర్డర్‌ను నమోదు చేయండి.',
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
                        '${order.phone} · ${order.category == OrderCategory.alteration ? 'మార్పులు' : 'కొత్త కుట్టు'}',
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
                            'మొత్తం: ₹${order.totalPrice.toStringAsFixed(0)}',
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
                            label: const Text(
                              'కుట్టడం పూర్తయింది',
                              style: TextStyle(fontWeight: FontWeight.w700),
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
                'తీసుకెళ్లాల్సిన బట్టలు (${readyOrders.length})',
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
                            'మొత్తం: ₹${order.totalPrice.toStringAsFixed(0)}',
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
                              label: const Text(
                                'వాట్సాప్ సమాచారం పంపండి',
                                style: TextStyle(fontWeight: FontWeight.w700),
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
                              label: const Text(
                                'గ్రాహకుడు తీసుకెళ్లారు',
                                style: TextStyle(fontWeight: FontWeight.w700),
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

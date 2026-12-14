import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';
import '../services/supabase_service.dart';
import '../services/gemini_agent_service.dart';
import '../services/voice_service.dart';
import '../widgets/voice_text_field.dart';

class _GarmentDraft {
  final String id;
  final TextEditingController modelCtrl;
  final TextEditingController chestCtrl;
  final TextEditingController waistCtrl;
  final TextEditingController lengthCtrl;
  final TextEditingController sleeveCtrl;
  final TextEditingController priceCtrl;
  bool useSampleGarment;
  String? samplePhotoPath;
  String? alterationType;

  _GarmentDraft({
    required this.id,
    String model = '',
    String chest = '',
    String waist = '',
    String length = '',
    String sleeve = '',
    String price = '',
    this.useSampleGarment = false,
    this.samplePhotoPath,
    this.alterationType,
  })  : modelCtrl = TextEditingController(text: model),
        chestCtrl = TextEditingController(text: chest),
        waistCtrl = TextEditingController(text: waist),
        lengthCtrl = TextEditingController(text: length),
        sleeveCtrl = TextEditingController(text: sleeve),
        priceCtrl = TextEditingController(text: price);

  void dispose() {
    modelCtrl.dispose();
    chestCtrl.dispose();
    waistCtrl.dispose();
    lengthCtrl.dispose();
    sleeveCtrl.dispose();
    priceCtrl.dispose();
  }
}

class OrderFormScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final GeminiAgentService geminiService;
  final VoiceService voiceService;
  final VoidCallback onOrderSaved;

  const OrderFormScreen({
    super.key,
    required this.supabaseService,
    required this.geminiService,
    required this.voiceService,
    required this.onOrderSaved,
  });

  @override
  State<OrderFormScreen> createState() => _OrderFormScreenState();
}

class _OrderFormScreenState extends State<OrderFormScreen> {
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _deadlineCtrl = TextEditingController(text: '3 రోజులు');
  final _picker = ImagePicker();

  CustomerModel? _matchedCustomer;
  String? _selectedMemberId;
  OrderCategory _category = OrderCategory.newStitching;
  DateTime _deadlineDate = DateTime.now().add(const Duration(days: 3));
  bool _isSmartListening = false;
  bool _isSubmitting = false;
  String? _pendingOrderId;
  final List<_GarmentDraft> _drafts = [_GarmentDraft(id: 'g_1')];

  double get _totalOrderPrice => _drafts.fold(
        0.0,
        (total, draft) =>
            total + (double.tryParse(draft.priceCtrl.text.trim()) ?? 0),
      );

  static const _quickAlterations = [
    'జిప్ మార్పు',
    'బిగింపు',
    'ఫాల్ మరియు పికో',
    'పొడవు తగ్గించడం',
  ];

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    _deadlineCtrl.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  void _onPhoneChanged(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      final normalizedPhone = digits.substring(digits.length - 10);
      final found =
          widget.supabaseService.findCustomerByPhone(normalizedPhone);
      setState(() {
        _matchedCustomer = found;
        if (found != null && found.familyMembers.isNotEmpty) {
          _selectedMemberId = found.familyMembers.first.memberId;
          _nameCtrl.text = found.familyMembers.first.name;
        }
      });
    } else if (_matchedCustomer != null) {
      setState(() {
        _matchedCustomer = null;
        _selectedMemberId = null;
      });
    }
  }

  Future<void> _parseDeadlineVoice(String spoken) async {
    try {
      final result = await widget.geminiService.parseSpokenDeadline(spoken);
      if (!mounted) return;
      setState(() {
        _deadlineDate = result.deadlineDate;
        _deadlineCtrl.text = DateFormat('dd-MM-yyyy').format(result.deadlineDate);
      });
      await widget.voiceService.speakTelugu(result.teluguConfirmation);
    } catch (error) {
      if (!mounted) return;
      final message = error is FormatException
          ? error.message
          : 'గడువు తేదీని గుర్తించలేకపోయాము. మళ్లీ ప్రయత్నించండి.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _smartVoiceAddGarment() async {
    setState(() => _isSmartListening = true);
    String captured = '';
    var processed = false;
    await widget.voiceService.startListening(
      onResult: (words) => captured = words,
      onDone: () async {
        if (processed) return;
        processed = true;
        if (!mounted) return;
        setState(() => _isSmartListening = false);
        if (captured.trim().isEmpty) return;
        ParsedGarmentsResult parsed;
        try {
          parsed = await widget.geminiService.parseVoiceGarments(captured);
        } catch (error) {
          debugPrint('Unable to parse spoken garment details: $error');
          if (!mounted) return;
          final spokenDetails = captured.trim();
          setState(() {
            final emptyDraftIndex = _drafts.indexWhere((draft) =>
                draft.modelCtrl.text.trim().isEmpty &&
                draft.priceCtrl.text.trim().isEmpty &&
                draft.chestCtrl.text.trim().isEmpty &&
                draft.waistCtrl.text.trim().isEmpty &&
                draft.lengthCtrl.text.trim().isEmpty &&
                draft.sleeveCtrl.text.trim().isEmpty);
            if (emptyDraftIndex >= 0) {
              _drafts[emptyDraftIndex].modelCtrl.text = spokenDetails;
            } else {
              _drafts.add(_GarmentDraft(
                id: 'g_${DateTime.now().millisecondsSinceEpoch}_fallback',
                model: spokenDetails,
              ));
            }
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'కృత్రిమ మేధ సేవ అందుబాటులో లేదు. చెప్పిన మాటలను బట్ట పేరుగా చేర్చాం; ధర, కొలతలను సరిచూడండి.',
              ),
            ),
          );
          return;
        }
        if (!mounted) return;
        setState(() {
          for (final g in parsed.garments) {
            _drafts.add(_GarmentDraft(
              id: g.id,
              model: g.garmentTypeAndModel,
              chest: g.measurements.chest,
              waist: g.measurements.waist,
              length: g.measurements.length,
              sleeve: g.measurements.sleeve,
              price: g.price > 0 ? g.price.toStringAsFixed(0) : '',
              useSampleGarment: g.useSampleGarment,
              alterationType: g.alterationType,
            ));
          }
        });
        try {
          await widget.voiceService.speakTelugu(parsed.teluguReply);
        } catch (error) {
          debugPrint('Unable to speak garment confirmation: $error');
        }
      },
    );
  }

  Future<void> _pickSamplePhoto(_GarmentDraft draft) async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 75,
    );
    if (picked != null && mounted) {
      setState(() => draft.samplePhotoPath = picked.path);
    }
  }

  Future<void> _submitOrder() async {
    if (_isSubmitting) return;
    final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    final phone = digits.length > 10
        ? digits.substring(digits.length - 10)
        : digits;
    final name = _nameCtrl.text.trim();
    if (phone.length < 10 || name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('దయచేసి 10 అంకెల ఫోన్ నంబర్ మరియు పేరు ఇవ్వండి'),
        ),
      );
      return;
    }
    if (_drafts.any((draft) => draft.modelCtrl.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ప్రతి బట్టకు రకం లేదా పేరు నమోదు చేయండి.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final orderId = _pendingOrderId ??=
          'ord_${DateTime.now().millisecondsSinceEpoch}';
      final garments = <GarmentItem>[];
      for (var i = 0; i < _drafts.length; i++) {
        final d = _drafts[i];
        String? photoUrl = d.samplePhotoPath;
        if (photoUrl != null) {
          photoUrl =
              await widget.supabaseService.uploadSamplePhoto(photoUrl, orderId);
        }
        garments.add(GarmentItem(
          id: d.id,
          garmentTypeAndModel: d.modelCtrl.text.trim().isEmpty
              ? 'బట్ట సంఖ్య ${i + 1}'
              : d.modelCtrl.text.trim(),
          useSampleGarment: d.useSampleGarment,
          samplePhotoPathOrUrl: photoUrl,
          measurements: GarmentMeasurements(
            chest: d.chestCtrl.text.trim(),
            waist: d.waistCtrl.text.trim(),
            length: d.lengthCtrl.text.trim(),
            sleeve: d.sleeveCtrl.text.trim(),
          ),
          price: double.tryParse(d.priceCtrl.text.trim()) ?? 0,
          alterationType: d.alterationType,
        ));
      }

      final order = OrderModel(
        id: orderId,
        phone: phone,
        familyMemberId:
            _selectedMemberId ?? 'fam_${DateTime.now().millisecondsSinceEpoch}',
        customerName: name,
        category: _category,
        garments: garments,
        createdAt: DateTime.now(),
        deadlineDate: _deadlineDate,
      );

      await widget.supabaseService.saveOrder(order);
      _pendingOrderId = null;
      await widget.voiceService
          .speakTelugu('$name గారి ఆర్డర్ సేవ్ చేయబడింది.');
      widget.onOrderSaved();
    } catch (error) {
      debugPrint('Unable to save order: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ఆర్డర్‌ను భద్రపరచలేకపోయాము.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        VoiceTextField(
          controller: _phoneCtrl,
          teluguLabel: 'మొబైల్ నంబర్',
          englishLabel: 'Mobile Number',
          hintText: '98480 12345',
          keyboardType: TextInputType.phone,
          voiceService: widget.voiceService,
          onChanged: _onPhoneChanged,
          onVoiceCompleted: _onPhoneChanged,
        ),
        if (_matchedCustomer != null) ...[
          const SizedBox(height: 12),
          const Text(
            'కుటుంబ సభ్యులు',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._matchedCustomer!.familyMembers.map((m) {
                final active = _selectedMemberId == m.memberId;
                return ChoiceChip(
                  label: Text(m.name),
                  selected: active,
                  onSelected: (_) => setState(() {
                    _selectedMemberId = m.memberId;
                    _nameCtrl.text = m.name;
                  }),
                );
              }),
              ActionChip(
                label: const Text('+ కొత్త వ్యక్తి'),
                onPressed: () => setState(() {
                  _selectedMemberId = null;
                  _nameCtrl.clear();
                }),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        VoiceTextField(
          controller: _nameCtrl,
          teluguLabel: 'కస్టమర్ పేరు',
          englishLabel: 'Customer Name',
          hintText: 'ఉదా: లక్ష్మి',
          voiceService: widget.voiceService,
        ),
        const SizedBox(height: 16),

        // Category Toggle
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: () =>
                      setState(() => _category = OrderCategory.newStitching),
                  style: FilledButton.styleFrom(
                    backgroundColor: _category == OrderCategory.newStitching
                        ? const Color(0xFF1E3A8A)
                        : Colors.grey.shade200,
                    foregroundColor: _category == OrderCategory.newStitching
                        ? Colors.white
                        : Colors.black87,
                  ),
                  child: const Text('కొత్త కుట్టు'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: () =>
                      setState(() => _category = OrderCategory.alteration),
                  style: FilledButton.styleFrom(
                    backgroundColor: _category == OrderCategory.alteration
                        ? const Color(0xFFD97706)
                        : Colors.grey.shade200,
                    foregroundColor: _category == OrderCategory.alteration
                        ? Colors.white
                        : Colors.black87,
                  ),
                  child: const Text('మార్పులు'),
                ),
              ),
            ),
          ],
        ),
        if (_category == OrderCategory.alteration) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickAlterations
                .map((alt) => ActionChip(
                      label: Text(alt),
                      onPressed: () => setState(() {
                        _drafts.first.modelCtrl.text = alt;
                        _drafts.first.alterationType = alt;
                      }),
                    ))
                .toList(),
          ),
        ],
        const SizedBox(height: 16),

        VoiceTextField(
          controller: _deadlineCtrl,
          teluguLabel: 'డెలివరీ తేదీ',
          englishLabel: 'Deadline (Speak "3 రోజులు")',
          voiceService: widget.voiceService,
          onVoiceCompleted: _parseDeadlineVoice,
        ),
        const SizedBox(height: 20),

        // Dynamic Isolated Garment Cards
        ..._drafts.asMap().entries.map((entry) {
          final idx = entry.key;
          final d = entry.value;
          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: Colors.grey.shade300, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'బట్ట సంఖ్య ${idx + 1}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_drafts.length > 1)
                        IconButton(
                          onPressed: () => setState(() => _drafts.removeAt(idx)),
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  VoiceTextField(
                    controller: d.modelCtrl,
                    teluguLabel: 'బట్ట రకం & మోడల్',
                    englishLabel: 'Garment & Design',
                    hintText: '1. పూర్తి చేతుల బ్లౌజు',
                    voiceService: widget.voiceService,
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'పాత బట్ట ఇచ్చారు',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: d.useSampleGarment,
                    onChanged: (v) => setState(() => d.useSampleGarment = v),
                  ),
                  if (d.useSampleGarment) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: () => _pickSamplePhoto(d),
                        icon: const Icon(Icons.camera_alt_rounded),
                        label: const Text('నమూనా బట్ట ఫోటో తీయండి'),
                      ),
                    ),
                    if (d.samplePhotoPath != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(d.samplePhotoPath!),
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: VoiceTextField(
                            controller: d.chestCtrl,
                            teluguLabel: 'ఛాతీ',
                            englishLabel: 'Chest',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VoiceTextField(
                            controller: d.waistCtrl,
                            teluguLabel: 'నడుము',
                            englishLabel: 'Waist',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: VoiceTextField(
                            controller: d.lengthCtrl,
                            teluguLabel: 'పొడవు',
                            englishLabel: 'Length',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VoiceTextField(
                            controller: d.sleeveCtrl,
                            teluguLabel: 'చేతులు',
                            englishLabel: 'Sleeve',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  VoiceTextField(
                    controller: d.priceCtrl,
                    teluguLabel: 'కుట్టు ధర (₹)',
                    englishLabel: 'Price',
                    keyboardType: TextInputType.number,
                    voiceService: widget.voiceService,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          );
        }),

        // Dynamic Expansion Buttons
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _drafts.add(
                        _GarmentDraft(
                            id: 'g_${DateTime.now().millisecondsSinceEpoch}'),
                      )),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('+ మరో బట్ట'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: _isSmartListening ? null : _smartVoiceAddGarment,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                  ),
                  icon: Icon(_isSmartListening
                      ? Icons.hearing_rounded
                      : Icons.auto_awesome_rounded),
                  label: Text(
                      _isSmartListening ? 'వినబడుతోంది...' : 'మాటతో జోడించు'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        Card(
          margin: EdgeInsets.zero,
          color: const Color(0xFFEFF6FF),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'మొత్తం బిల్లు',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${_drafts.length} బట్టలు',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
                Text(
                  '₹${_totalOrderPrice.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        SizedBox(
          height: 58,
          child: FilledButton.icon(
            onPressed: _isSubmitting ? null : _submitOrder,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF141824),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.save_rounded),
            label: Text(
              _isSubmitting ? 'భద్రపరుస్తున్నాము...' : 'ఆర్డర్ భద్రపరచండి',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

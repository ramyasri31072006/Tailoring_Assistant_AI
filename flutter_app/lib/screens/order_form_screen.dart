import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';
import '../services/app_language.dart';
import '../services/supabase_service.dart';
import '../services/voice_service.dart';
import '../widgets/voice_text_field.dart';

class _GarmentDraft {
  final String id;
  final TextEditingController modelCtrl;
  // Upper-body measurements
  final TextEditingController chestCtrl;
  final TextEditingController waistCtrl;
  final TextEditingController lengthCtrl;
  final TextEditingController sleeveCtrl;
  // Bottom-wear measurements
  final TextEditingController hipCtrl;
  final TextEditingController bottomLengthCtrl;
  final TextEditingController thighCtrl;
  final TextEditingController kneeCtrl;
  final TextEditingController ankleCtrl;
  final TextEditingController inseamCtrl;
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
    String hip = '',
    String bottomLength = '',
    String thigh = '',
    String knee = '',
    String ankle = '',
    String inseam = '',
    String price = '',
    this.useSampleGarment = false,
    this.samplePhotoPath,
    this.alterationType,
  })  : modelCtrl = TextEditingController(text: model),
        chestCtrl = TextEditingController(text: chest),
        waistCtrl = TextEditingController(text: waist),
        lengthCtrl = TextEditingController(text: length),
        sleeveCtrl = TextEditingController(text: sleeve),
        hipCtrl = TextEditingController(text: hip),
        bottomLengthCtrl = TextEditingController(text: bottomLength),
        thighCtrl = TextEditingController(text: thigh),
        kneeCtrl = TextEditingController(text: knee),
        ankleCtrl = TextEditingController(text: ankle),
        inseamCtrl = TextEditingController(text: inseam),
        priceCtrl = TextEditingController(text: price);

  void dispose() {
    modelCtrl.dispose();
    chestCtrl.dispose();
    waistCtrl.dispose();
    lengthCtrl.dispose();
    sleeveCtrl.dispose();
    hipCtrl.dispose();
    bottomLengthCtrl.dispose();
    thighCtrl.dispose();
    kneeCtrl.dispose();
    ankleCtrl.dispose();
    inseamCtrl.dispose();
    priceCtrl.dispose();
  }
}

class OrderFormScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final VoiceService voiceService;
  final VoidCallback onOrderSaved;
  final AppLanguage lang;

  const OrderFormScreen({
    super.key,
    required this.supabaseService,
    required this.voiceService,
    required this.onOrderSaved,
    this.lang = AppLanguage.te,
  });

  @override
  State<OrderFormScreen> createState() => _OrderFormScreenState();
}

class _OrderFormScreenState extends State<OrderFormScreen> {
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _deadlineCtrl = TextEditingController(text: '3 రోజుల్లో');
  final _paidCtrl = TextEditingController(text: '0');
  final _picker = ImagePicker();

  CustomerModel? _matchedCustomer;
  String? _selectedMemberId;
  OrderCategory _category = OrderCategory.newStitching;
  DateTime _deadlineDate = DateTime.now().add(const Duration(days: 3));
  String? _deadlineStatus;
  bool _isSubmitting = false;
  String? _pendingOrderId;
  final List<_GarmentDraft> _drafts = [_GarmentDraft(id: 'g_1')];

  AppLanguage get _lang => widget.lang;

  static const _teluguNumbers = <String, int>{
    'ఒకటి': 1,
    'ఒక': 1,
    'రెండు': 2,
    'మూడు': 3,
    'నాలుగు': 4,
    'ఐదు': 5,
    'అయిదు': 5,
    'ఆరు': 6,
    'ఏడు': 7,
    'ఎనిమిది': 8,
    'తొమ్మిది': 9,
    'పది': 10,
    'పదకొండు': 11,
    'పన్నెండు': 12,
    'పదమూడు': 13,
    'పద్నాలుగు': 14,
    'పదిహేను': 15,
    'పదహారు': 16,
    'పదిహేడు': 17,
    'పద్దెనిమిది': 18,
    'పద్ధెనిమిది': 18,
    'పంతొమ్మిది': 19,
    'ఇరవై': 20,
    'ముప్పై': 30,
  };

  double get _totalOrderPrice => _drafts.fold(
        0.0,
        (total, draft) =>
            total + (double.tryParse(draft.priceCtrl.text.trim()) ?? 0),
      );

  double get _paidAmount =>
      (double.tryParse(_paidCtrl.text.trim()) ?? 0).clamp(0.0, double.infinity);

  double get _balanceDue => (_totalOrderPrice - _paidAmount) > 0
      ? (_totalOrderPrice - _paidAmount)
      : 0.0;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    _deadlineCtrl.dispose();
    _paidCtrl.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  /// Deterministic local deadline parser (NO AI dependency on New Order page).
  DateTime? _parseRelativeDeadlineLocally(String spokenText) {
    final normalized = spokenText
        .toLowerCase()
        .replaceAllMapped(
          RegExp(r'[౦-౯]'),
          (match) => String.fromCharCode(
            match.group(0)!.runes.first - '౦'.runes.first + '0'.codeUnitAt(0),
          ),
        )
        .replaceAll(RegExp(r'[.,!?]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) return null;

    int? days;
    if (RegExp(r'ఎల్లుండి|మరునాడు|day after tomorrow').hasMatch(normalized)) {
      days = 2;
    } else if (RegExp(r'రేపు|రేపటికి|tomorrow').hasMatch(normalized)) {
      days = 1;
    } else if (RegExp(r'ఈ రోజు|ఈరోజు|today').hasMatch(normalized)) {
      days = 0;
    } else if (RegExp(r'వచ్చే వారం|తర్వాతి వారం|next week')
        .hasMatch(normalized)) {
      days = 7;
    } else {
      final unit = RegExp(
        r'రోజు(?:లు|ల్లో|లకు)?|రోజుల|వారం(?:లు|ల్లో|లకు|లో|కి)?|వారాల|\bdays?\b|\bweeks?\b',
      ).firstMatch(normalized);
      if (unit != null) {
        final prefix = normalized.substring(0, unit.start);
        final digitMatch = RegExp(r'\d+').firstMatch(prefix);
        int? count = digitMatch == null
            ? null
            : int.tryParse(digitMatch.group(0)!);
        if (count == null) {
          var total = 0;
          var found = false;
          for (final token in prefix.split(RegExp(r'\s+'))) {
            final value = _teluguNumbers[token];
            if (value == null) continue;
            total += value;
            found = true;
          }
          if (found) count = total;
        }
        if (count != null) {
          days = count *
              (RegExp(r'వారం|వారాల|weeks?').hasMatch(unit.group(0)!) ? 7 : 1);
        }
      }
    }

    if (days == null || days < 0 || days > 3650) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days);
  }

  void _onDeadlineChanged(String value, {bool speak = false}) {
    final autoDate = _parseRelativeDeadlineLocally(value);
    if (autoDate != null) {
      final formatted = DateFormat('dd/MM/yyyy').format(autoDate);
      final msg = _lang == AppLanguage.en
          ? 'Delivery date set to $formatted.'
          : 'గడువు తేదీ $formattedగా సెట్ చేయబడింది.';
      setState(() {
        _deadlineDate = autoDate;
        _deadlineStatus = msg;
      });
      if (speak) {
        widget.voiceService.speakTelugu(msg, lang: _lang);
      }
    } else if (speak && value.trim().isNotEmpty) {
      setState(() {
        _deadlineStatus = tr(
          _lang,
          'తేదీని గుర్తించలేకపోయాము. "రేపు" లేదా "3 రోజుల్లో" అని రాయండి, లేదా క్యాలెండర్‌లో ఎంచుకోండి.',
          'Could not parse date. Type e.g. "tomorrow" or "3 days", or pick from the calendar.',
        );
      });
    }
  }

  Future<void> _pickDeadlineDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _deadlineDate.isBefore(today) ? today : _deadlineDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 3650)),
    );
    if (picked != null && mounted) {
      final formatted = DateFormat('dd/MM/yyyy').format(picked);
      setState(() {
        _deadlineDate = picked;
        _deadlineStatus = _lang == AppLanguage.en
            ? 'Delivery date set to $formatted.'
            : 'గడువు తేదీ $formattedగా సెట్ చేయబడింది.';
      });
    }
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

  Future<void> _pickSamplePhoto(_GarmentDraft draft, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
      );
      if (picked != null && mounted) {
        setState(() => draft.samplePhotoPath = picked.path);
      }
    } catch (error) {
      debugPrint('Unable to pick sample photo: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                _lang,
                'ఫోటోను తీసుకోలేకపోయాము. కెమెరా/గ్యాలరీ అనుమతి తనిఖీ చేయండి.',
                'Could not capture photo. Check camera/gallery permissions.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _submitOrder() async {
    if (_isSubmitting) return;
    final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    final phone =
        digits.length > 10 ? digits.substring(digits.length - 10) : digits;
    final name = _nameCtrl.text.trim();
    if (phone.length < 10 || name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              _lang,
              'దయచేసి 10 అంకెల ఫోన్ నంబర్ మరియు పేరు ఇవ్వండి',
              'Please enter a 10-digit mobile number and name.',
            ),
          ),
        ),
      );
      return;
    }
    if (_drafts.any((draft) => draft.modelCtrl.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              _lang,
              'ప్రతి బట్టకు రకం లేదా పేరు నమోదు చేయండి.',
              'Please enter a type or name for every garment.',
            ),
          ),
        ),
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
        if (photoUrl != null && !photoUrl.startsWith('http')) {
          photoUrl =
              await widget.supabaseService.uploadSamplePhoto(photoUrl, orderId);
        }
        garments.add(GarmentItem(
          id: d.id,
          garmentTypeAndModel: d.modelCtrl.text.trim(),
          useSampleGarment: d.useSampleGarment,
          samplePhotoPathOrUrl: photoUrl,
          measurements: GarmentMeasurements(
            chest: d.chestCtrl.text.trim(),
            waist: d.waistCtrl.text.trim(),
            length: d.lengthCtrl.text.trim(),
            sleeve: d.sleeveCtrl.text.trim(),
            hip: d.hipCtrl.text.trim(),
            bottomLength: d.bottomLengthCtrl.text.trim(),
            thigh: d.thighCtrl.text.trim(),
            knee: d.kneeCtrl.text.trim(),
            ankle: d.ankleCtrl.text.trim(),
            inseam: d.inseamCtrl.text.trim(),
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
        paidAmount: _paidAmount,
      );

      await widget.supabaseService.saveOrder(
        order,
        relationLabel: tr(_lang, 'కుటుంబ సభ్యుడు', 'Family Member'),
      );
      _pendingOrderId = null;
      await widget.voiceService.speakTelugu(
        _lang == AppLanguage.en
            ? 'Order saved for $name.'
            : '$name గారి ఆర్డర్ సేవ్ చేయబడింది.',
        lang: _lang,
      );
      widget.onOrderSaved();
    } catch (error) {
      debugPrint('Unable to save order: $error');
      final lower = error.toString().toLowerCase();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              lower.contains('bucket')
                  ? tr(
                      _lang,
                      'Supabase లో "sample-photos" స్టోరేజ్ బకెట్ లేదు. దయచేసి Storage SQL అమలు చేయండి.',
                      'Supabase Storage bucket "sample-photos" is missing. Please run the Storage SQL migration.',
                    )
                  : tr(
                      _lang,
                      'ఆర్డర్‌ను భద్రపరచలేకపోయాము. మళ్లీ ప్రయత్నించండి.',
                      'Could not save order. Please try again.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedDeadline = DateFormat('dd/MM/yyyy').format(_deadlineDate);
    final quickAlterations = _lang == AppLanguage.en
        ? ['Zip Change', 'Tightening', 'Fall & Pico', 'Length Hemming']
        : ['జిప్ మార్పు', 'బిగింపు', 'ఫాల్ మరియు పికో', 'పొడవు తగ్గించడం'];
    final quickDeadlineChips = _lang == AppLanguage.en
        ? ['tomorrow', '3 days', 'next week']
        : ['రేపు', '3 రోజుల్లో', 'వచ్చే వారం'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          tr(_lang, '1. కస్టమర్ వివరాలు', '1. Customer Details'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        VoiceTextField(
          controller: _phoneCtrl,
          teluguLabel: 'మొబైల్ నంబర్',
          englishLabel: 'Mobile Number (10 digits)',
          hintText: '9848012345',
          keyboardType: TextInputType.phone,
          voiceService: widget.voiceService,
          lang: _lang,
          onChanged: _onPhoneChanged,
          onVoiceCompleted: _onPhoneChanged,
        ),
        if (_matchedCustomer != null) ...[
          const SizedBox(height: 12),
          Text(
            tr(_lang, 'కుటుంబ సభ్యులు', 'Family Members'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
                label: Text(tr(_lang, '+ కొత్త వ్యక్తి', '+ New Person')),
                onPressed: () => setState(() {
                  _selectedMemberId = null;
                  _nameCtrl.clear();
                }),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        VoiceTextField(
          controller: _nameCtrl,
          teluguLabel: 'కస్టమర్ పేరు',
          englishLabel: 'Customer Name',
          hintText: tr(_lang, 'ఉదా: లక్ష్మి', 'e.g. Lakshmi'),
          voiceService: widget.voiceService,
          lang: _lang,
        ),
        const SizedBox(height: 16),

        Text(
          tr(_lang, 'పని రకం', 'Order Type'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50,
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
                  child: Text(tr(_lang, 'కొత్త కుట్టు', 'New Stitching')),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 50,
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
                  child: Text(tr(_lang, 'మార్పులు', 'Alteration')),
                ),
              ),
            ),
          ],
        ),
        if (_category == OrderCategory.alteration) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: quickAlterations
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

        // Deterministic local deadline parser + live calendar (NO AI!)
        VoiceTextField(
          controller: _deadlineCtrl,
          teluguLabel: 'ఇవ్వాల్సిన తేదీ (ఉదా: 3 రోజుల్లో)',
          englishLabel: 'Delivery In (e.g. 3 days)',
          hintText: tr(_lang, 'ఉదా: 3 రోజుల్లో', 'e.g. 3 days'),
          voiceService: widget.voiceService,
          lang: _lang,
          onChanged: (v) => _onDeadlineChanged(v, speak: false),
          onVoiceCompleted: (v) => _onDeadlineChanged(v, speak: true),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: quickDeadlineChips
              .map((chip) => ActionChip(
                    label: Text(chip),
                    onPressed: () {
                      _deadlineCtrl.text = chip;
                      _onDeadlineChanged(chip, speak: false);
                    },
                  ))
              .toList(),
        ),
        const SizedBox(height: 12),

        Text(
          tr(_lang, 'ఖచ్చితమైన గడువు తేదీ', 'Exact Delivery Date'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickDeadlineDate,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade400, width: 1.2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formattedDeadline,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF141824),
                  ),
                ),
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 20,
                  color: Color(0xFF1E3A8A),
                ),
              ],
            ),
          ),
        ),
        if (_deadlineStatus != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Text(
              _deadlineStatus!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF065F46),
              ),
            ),
          ),
        ],

        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              tr(_lang, '2. బట్టల వివరాలు', '2. Garment Details'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Text(
                '${tr(_lang, 'మొత్తం ధర', 'Total')}: ₹${_totalOrderPrice.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF065F46),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        ..._drafts.asMap().entries.map((entry) {
          final idx = entry.key;
          final d = entry.value;
          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            elevation: 0,
            color: Colors.white,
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
                        tr(_lang, 'బట్ట సంఖ్య ${idx + 1}', 'Garment #${idx + 1}'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_drafts.length > 1)
                        IconButton(
                          onPressed: () => setState(() {
                            final removed = _drafts.removeAt(idx);
                            removed.dispose();
                          }),
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  VoiceTextField(
                    controller: d.modelCtrl,
                    teluguLabel: 'బట్ట రకం & మోడల్',
                    englishLabel: 'Garment Type & Model',
                    hintText: tr(
                      _lang,
                      '1. బ్లౌజ్ / డ్రెస్ / ప్యాంట్',
                      '1. Blouse / Dress / Pant',
                    ),
                    voiceService: widget.voiceService,
                    lang: _lang,
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      tr(_lang, 'పాత బట్ట ఇచ్చారు', 'Sample Garment Given'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: d.useSampleGarment,
                    onChanged: (v) => setState(() => d.useSampleGarment = v),
                  ),
                  if (d.useSampleGarment) ...[
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _pickSamplePhoto(d, ImageSource.camera),
                              icon: const Icon(Icons.camera_alt_rounded),
                              label: Text(tr(_lang, 'కెమెరా', 'Camera')),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _pickSamplePhoto(d, ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_rounded),
                              label: Text(tr(_lang, 'గ్యాలరీ', 'Gallery')),
                            ),
                          ),
                        ),
                      ],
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
                    Text(
                      tr(
                        _lang,
                        'పై బట్ట కొలతలు (టాప్ / బ్లౌజ్)',
                        'Upper Measurements (Top / Blouse)',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: VoiceTextField(
                            controller: d.chestCtrl,
                            teluguLabel: 'ఛాతీ',
                            englishLabel: 'Chest',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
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
                            lang: _lang,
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
                            lang: _lang,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VoiceTextField(
                            controller: d.sleeveCtrl,
                            teluguLabel: 'చేతి పొడవు',
                            englishLabel: 'Sleeve',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 28),
                    Text(
                      tr(
                        _lang,
                        'బాటమ్ కొలతలు (ప్యాంట్ / సల్వార్ / లెహెంగా)',
                        'Bottom Measurements (Pant / Salwar / Lehenga)',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: VoiceTextField(
                            controller: d.hipCtrl,
                            teluguLabel: 'హిప్',
                            englishLabel: 'Hip',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VoiceTextField(
                            controller: d.bottomLengthCtrl,
                            teluguLabel: 'బాటమ్ పొడవు',
                            englishLabel: 'Bottom Length',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: VoiceTextField(
                            controller: d.thighCtrl,
                            teluguLabel: 'తొడ',
                            englishLabel: 'Thigh',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VoiceTextField(
                            controller: d.kneeCtrl,
                            teluguLabel: 'మోకాలు',
                            englishLabel: 'Knee',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: VoiceTextField(
                            controller: d.ankleCtrl,
                            teluguLabel: 'అంకుల్ / మోరి',
                            englishLabel: 'Ankle / Opening',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VoiceTextField(
                            controller: d.inseamCtrl,
                            teluguLabel: 'ఇన్‌సీమ్ / క్రాచ్',
                            englishLabel: 'Inseam / Crotch',
                            keyboardType: TextInputType.number,
                            voiceService: widget.voiceService,
                            lang: _lang,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  VoiceTextField(
                    controller: d.priceCtrl,
                    teluguLabel: 'కుట్టు ధర (₹)',
                    englishLabel: 'Stitching Price (₹)',
                    keyboardType: TextInputType.number,
                    voiceService: widget.voiceService,
                    lang: _lang,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          );
        }),

        // Single clean full-width button (AI button removed per request!)
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _drafts.add(
                  _GarmentDraft(
                    id: 'g_${DateTime.now().millisecondsSinceEpoch}',
                  ),
                )),
            icon: const Icon(Icons.add_rounded),
            label: Text(
              tr(_lang, 'మరో బట్ట జోడించు', 'Add Another Garment'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 20),

        VoiceTextField(
          controller: _paidCtrl,
          teluguLabel: 'ముందస్తు చెల్లింపు (₹)',
          englishLabel: 'Advance Paid (₹)',
          hintText: '0',
          keyboardType: TextInputType.number,
          voiceService: widget.voiceService,
          lang: _lang,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),

        Card(
          margin: EdgeInsets.zero,
          color: const Color(0xFFEFF6FF),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFBFDBFE)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(
                        _lang,
                        'మొత్తం బిల్లు · ${_drafts.length} బట్టలు',
                        'Total Bill · ${_drafts.length} items',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '₹${_totalOrderPrice.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      tr(_lang, 'బాకీ', 'Balance'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    Text(
                      '₹${_balanceDue.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        SizedBox(
          height: 56,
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
              _isSubmitting
                  ? tr(_lang, 'భద్రపరుస్తున్నాము...', 'Saving...')
                  : tr(_lang, 'ఆర్డర్ భద్రపరచండి', 'Save Order'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

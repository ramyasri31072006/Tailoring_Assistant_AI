import 'package:flutter/material.dart';
import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../services/app_language.dart';
import '../services/supabase_service.dart';
import '../services/voice_service.dart';
import '../widgets/voice_text_field.dart';

class CustomerEditScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final VoiceService voiceService;
  final AppLanguage lang;

  const CustomerEditScreen({
    super.key,
    required this.supabaseService,
    required this.voiceService,
    this.lang = AppLanguage.te,
  });

  @override
  State<CustomerEditScreen> createState() => _CustomerEditScreenState();
}

class _CustomerEditScreenState extends State<CustomerEditScreen> {
  final _searchCtrl = TextEditingController();

  AppLanguage get _lang => widget.lang;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _valOrDash(String value) => value.trim().isEmpty ? '-' : value.trim();

  void _openEditDialog(
    CustomerModel customer,
    FamilyMemberProfile member,
    GarmentItem garment,
  ) {
    final modelCtrl = TextEditingController(text: garment.garmentTypeAndModel);
    final chestCtrl = TextEditingController(text: garment.measurements.chest);
    final waistCtrl = TextEditingController(text: garment.measurements.waist);
    final lengthCtrl = TextEditingController(text: garment.measurements.length);
    final sleeveCtrl = TextEditingController(text: garment.measurements.sleeve);
    final hipCtrl = TextEditingController(text: garment.measurements.hip);
    final bottomLengthCtrl =
        TextEditingController(text: garment.measurements.bottomLength);
    final thighCtrl = TextEditingController(text: garment.measurements.thigh);
    final kneeCtrl = TextEditingController(text: garment.measurements.knee);
    final ankleCtrl = TextEditingController(text: garment.measurements.ankle);
    final inseamCtrl = TextEditingController(text: garment.measurements.inseam);
    final priceCtrl = TextEditingController(
      text: garment.price > 0 ? garment.price.toStringAsFixed(0) : '0',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          20,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  tr(
                    _lang,
                    '${member.name} కొలతలు మార్చండి',
                    'Edit ${member.name} Measurements',
                  ),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 16),
              VoiceTextField(
                controller: modelCtrl,
                teluguLabel: 'మోడల్',
                englishLabel: 'Garment Model',
                voiceService: widget.voiceService,
                lang: _lang,
              ),
              const SizedBox(height: 14),
              Text(
                tr(_lang, 'పై బట్ట కొలతలు', 'Upper Measurements'),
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
                      controller: chestCtrl,
                      teluguLabel: 'ఛాతీ',
                      englishLabel: 'Chest',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: waistCtrl,
                      teluguLabel: 'నడుము',
                      englishLabel: 'Waist',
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
                      controller: lengthCtrl,
                      teluguLabel: 'పొడవు',
                      englishLabel: 'Length',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: sleeveCtrl,
                      teluguLabel: 'చేతి పొడవు',
                      englishLabel: 'Sleeve',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                tr(_lang, 'బాటమ్ కొలతలు', 'Bottom Measurements'),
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
                      controller: hipCtrl,
                      teluguLabel: 'హిప్',
                      englishLabel: 'Hip',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: bottomLengthCtrl,
                      teluguLabel: 'బాటమ్ పొడవు',
                      englishLabel: 'Bottom Length',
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
                      controller: thighCtrl,
                      teluguLabel: 'తొడ',
                      englishLabel: 'Thigh',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: kneeCtrl,
                      teluguLabel: 'మోకాలు',
                      englishLabel: 'Knee',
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
                      controller: ankleCtrl,
                      teluguLabel: 'అంకుల్ / మోరి',
                      englishLabel: 'Ankle / Opening',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: inseamCtrl,
                      teluguLabel: 'ఇన్‌సీమ్ / క్రాచ్',
                      englishLabel: 'Inseam / Crotch',
                      voiceService: widget.voiceService,
                      lang: _lang,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              VoiceTextField(
                controller: priceCtrl,
                teluguLabel: 'కుట్టు ధర (₹)',
                englishLabel: 'Price (₹)',
                keyboardType: TextInputType.number,
                voiceService: widget.voiceService,
                lang: _lang,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () async {
                    final updatedGarment = garment.copyWith(
                      garmentTypeAndModel: modelCtrl.text.trim(),
                      price: double.tryParse(priceCtrl.text.trim()) ??
                          garment.price,
                      measurements: GarmentMeasurements(
                        chest: chestCtrl.text.trim(),
                        waist: waistCtrl.text.trim(),
                        length: lengthCtrl.text.trim(),
                        sleeve: sleeveCtrl.text.trim(),
                        hip: hipCtrl.text.trim(),
                        bottomLength: bottomLengthCtrl.text.trim(),
                        thigh: thighCtrl.text.trim(),
                        knee: kneeCtrl.text.trim(),
                        ankle: ankleCtrl.text.trim(),
                        inseam: inseamCtrl.text.trim(),
                      ),
                    );
                    final updatedMembers = customer.familyMembers.map((m) {
                      if (m.memberId != member.memberId) return m;
                      return m.copyWith(
                        savedGarments: m.savedGarments
                            .map((g) => g.id == garment.id ? updatedGarment : g)
                            .toList(),
                      );
                    }).toList();
                    try {
                      await widget.supabaseService.updateCustomer(
                        customer.copyWith(familyMembers: updatedMembers),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (error) {
                      debugPrint('Unable to save customer changes: $error');
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(
                              tr(
                                _lang,
                                'మార్పులను భద్రపరచలేకపోయాము.',
                                'Could not save changes.',
                              ),
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: Text(
                    tr(_lang, 'మార్పులను భద్రపరచండి', 'Save Changes'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.supabaseService,
      builder: (context, _) {
        final customers =
            widget.supabaseService.searchCustomers(_searchCtrl.text);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            VoiceTextField(
              controller: _searchCtrl,
              teluguLabel: 'మొబైల్ నంబర్‌తో వెతకండి',
              englishLabel: 'Search by Mobile Number',
              hintText: '9848012345',
              keyboardType: TextInputType.phone,
              voiceService: widget.voiceService,
              lang: _lang,
              onChanged: (_) => setState(() {}),
              onVoiceCompleted: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            if (customers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    tr(
                      _lang,
                      'ఈ మొబైల్ నంబర్‌తో కస్టమర్లు కనుగొనబడలేదు.',
                      'No customer found for this mobile number.',
                    ),
                  ),
                ),
              )
            else
              ...customers.map((customer) => Card(
                    margin: const EdgeInsets.only(bottom: 14),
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
                            customer.primaryContactName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${customer.phone} · ${customer.familyMembers.length} ${tr(_lang, 'కుటుంబ సభ్యులు', 'family members')}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...customer.familyMembers.map((member) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${member.name} · ${member.relationLabel}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ...member.savedGarments.map((g) => Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 8),
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF8F7F4),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: Colors.grey.shade200,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              if (g.samplePhotoPathOrUrl !=
                                                      null &&
                                                  g.samplePhotoPathOrUrl!
                                                      .startsWith('http'))
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          right: 10),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                    child: Image.network(
                                                      g.samplePhotoPathOrUrl!,
                                                      width: 48,
                                                      height: 48,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, __,
                                                              ___) =>
                                                          const SizedBox
                                                              .shrink(),
                                                    ),
                                                  ),
                                                ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      g.garmentTypeAndModel,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      '${tr(_lang, 'ఛాతీ', 'Chest')}: ${_valOrDash(g.measurements.chest)} · ${tr(_lang, 'నడుము', 'Waist')}: ${_valOrDash(g.measurements.waist)} · ${tr(_lang, 'పొడవు', 'Length')}: ${_valOrDash(g.measurements.length)} · ${tr(_lang, 'చేతి పొడవు', 'Sleeve')}: ${_valOrDash(g.measurements.sleeve)}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors
                                                            .grey.shade700,
                                                      ),
                                                    ),
                                                    if (g.measurements
                                                        .hasBottomMeasurements) ...[
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${tr(_lang, 'హిప్', 'Hip')}: ${_valOrDash(g.measurements.hip)} · ${tr(_lang, 'బాటమ్', 'Bot.Len')}: ${_valOrDash(g.measurements.bottomLength)} · ${tr(_lang, 'తొడ', 'Thigh')}: ${_valOrDash(g.measurements.thigh)} · ${tr(_lang, 'మోకాలు', 'Knee')}: ${_valOrDash(g.measurements.knee)} · ${tr(_lang, 'మోరి', 'Ankle')}: ${_valOrDash(g.measurements.ankle)} · ${tr(_lang, 'ఇన్‌సీమ్', 'Inseam')}: ${_valOrDash(g.measurements.inseam)}',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color:
                                                              Color(0xFF0F766E),
                                                        ),
                                                      ),
                                                    ],
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      '₹${g.price.toStringAsFixed(0)}',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            Color(0xFF059669),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.edit_rounded),
                                                onPressed: () =>
                                                    _openEditDialog(
                                                        customer, member, g),
                                              ),
                                            ],
                                          ),
                                        )),
                                  ],
                                ),
                              )),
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

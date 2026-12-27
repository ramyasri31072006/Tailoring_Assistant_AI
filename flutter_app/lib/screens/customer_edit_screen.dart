import 'package:flutter/material.dart';
import '../models/customer_model.dart';
import '../models/garment_item.dart';
import '../services/supabase_service.dart';
import '../services/voice_service.dart';
import '../widgets/voice_text_field.dart';

class CustomerEditScreen extends StatefulWidget {
  final SupabaseService supabaseService;
  final VoiceService voiceService;

  const CustomerEditScreen({
    super.key,
    required this.supabaseService,
    required this.voiceService,
  });

  @override
  State<CustomerEditScreen> createState() => _CustomerEditScreenState();
}

class _CustomerEditScreenState extends State<CustomerEditScreen> {
  final _searchCtrl = TextEditingController();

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
            children: [
              Text(
                '${member.name} కొలతలు మార్చండి',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              VoiceTextField(
                controller: modelCtrl,
                teluguLabel: 'మోడల్',
                englishLabel: 'Garment Model',
                voiceService: widget.voiceService,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: VoiceTextField(
                      controller: chestCtrl,
                      teluguLabel: 'ఛాతీ',
                      englishLabel: 'Chest',
                      voiceService: widget.voiceService,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: waistCtrl,
                      teluguLabel: 'నడుము',
                      englishLabel: 'Waist',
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
                      controller: lengthCtrl,
                      teluguLabel: 'పొడవు',
                      englishLabel: 'Length',
                      voiceService: widget.voiceService,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoiceTextField(
                      controller: sleeveCtrl,
                      teluguLabel: 'చేతి పొడవు',
                      englishLabel: 'Sleeve',
                      voiceService: widget.voiceService,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              VoiceTextField(
                controller: priceCtrl,
                teluguLabel: 'కుట్టు ధర (₹)',
                englishLabel: 'Price',
                keyboardType: TextInputType.number,
                voiceService: widget.voiceService,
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
                          const SnackBar(
                              content: Text('మార్పులను భద్రపరచలేకపోయాము.')),
                        );
                      }
                    }
                  },
                  child: const Text('మార్పులను భద్రపరచండి'),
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
              teluguLabel: 'కస్టమర్ పేరు లేదా ఫోన్ చెప్పండి',
              englishLabel: 'Search Customer',
              hintText: 'ఉదా: లక్ష్మి లేదా 98480...',
              voiceService: widget.voiceService,
              onChanged: (_) => setState(() {}),
              onVoiceCompleted: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            if (customers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text('కస్టమర్లు కనుగొనబడలేదు.'),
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
                            '${customer.phone} · ${customer.familyMembers.length} కుటుంబ సభ్యులు',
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
                                                      'ఛాతీ: ${_valOrDash(g.measurements.chest)} · నడుము: ${_valOrDash(g.measurements.waist)} · పొడవు: ${_valOrDash(g.measurements.length)} · చేతి పొడవు: ${_valOrDash(g.measurements.sleeve)}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors
                                                            .grey.shade700,
                                                      ),
                                                    ),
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

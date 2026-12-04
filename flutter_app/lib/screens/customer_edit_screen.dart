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
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              VoiceTextField(
                controller: modelCtrl,
                teluguLabel: 'మోడల్',
                englishLabel: 'Model',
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
                      teluguLabel: 'చేతులు',
                      englishLabel: 'Sleeve',
                      voiceService: widget.voiceService,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () async {
                    final updatedGarment = garment.copyWith(
                      garmentTypeAndModel: modelCtrl.text.trim(),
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
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Could not save changes: $error')),
                        );
                      }
                    }
                  },
                  child: const Text('సేవ్ చేయి · Save Changes'),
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            VoiceTextField(
              controller: _searchCtrl,
              teluguLabel: 'కస్టమర్ వెతకండి',
              englishLabel: 'Speak Name or Phone',
              hintText: 'లక్ష్మి లేదా 98480...',
              voiceService: widget.voiceService,
              onChanged: (_) => setState(() {}),
              onVoiceCompleted: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            ...customers.map((customer) => Card(
                  margin: const EdgeInsets.only(bottom: 14),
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
                          '${customer.primaryContactName} · ${customer.phone}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...customer.familyMembers.map((member) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${member.name} (${member.relationLabel})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  ...member.savedGarments.map((g) => ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(g.garmentTypeAndModel),
                                        subtitle: Text(
                                          'Chest: ${g.measurements.chest} | Waist: ${g.measurements.waist} | Len: ${g.measurements.length} | Slv: ${g.measurements.sleeve}',
                                        ),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.edit_rounded),
                                          onPressed: () => _openEditDialog(
                                              customer, member, g),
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

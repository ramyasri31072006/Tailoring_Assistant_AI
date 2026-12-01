import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/garment_item.dart';
import '../models/order_model.dart';

class ParsedDeadlineResult {
  final DateTime deadlineDate;
  final String teluguConfirmation;

  const ParsedDeadlineResult({
    required this.deadlineDate,
    required this.teluguConfirmation,
  });
}

class ParsedGarmentsResult {
  final List<GarmentItem> garments;
  final String teluguReply;

  const ParsedGarmentsResult({
    required this.garments,
    required this.teluguReply,
  });
}

class GeminiAgentService {
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  late final GenerativeModel _model;

  GeminiAgentService() {
    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: _apiKey,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
      ),
    );
  }

  bool get isConfigured => _apiKey.isNotEmpty;

  /// Converts spoken Telugu/English deadline phrases ("3 రోజుల్లో", "రేపు") into exact DateTime.
  Future<ParsedDeadlineResult> parseSpokenDeadline(String spokenText) async {
    final now = DateTime.now();
    if (!isConfigured) {
      // Safe offline fallback when API key is not passed via --dart-define
      final match = RegExp(r'\d+').firstMatch(spokenText);
      final days = match != null
          ? int.tryParse(match.group(0)!) ?? 3
          : (spokenText.contains('రేపు') ? 1 : 3);
      final target = DateTime(now.year, now.month, now.day + days);
      return ParsedDeadlineResult(
        deadlineDate: target,
        teluguConfirmation: '$days రోజుల్లో డెలివరీ సెట్ చేయబడింది.',
      );
    }

    final prompt = '''
Today is ${now.toIso8601String().split('T').first}.
Parse this Telugu/English tailor deadline phrase: "$spokenText".
Return JSON: {"deadlineIso": "YYYY-MM-DD", "teluguConfirmation": "..."}
''';

    final response = await _model.generateContent([Content.text(prompt)]);
    final map = jsonDecode(response.text ?? '{}') as Map<String, dynamic>;
    final date = DateTime.tryParse((map['deadlineIso'] ?? '').toString()) ??
        now.add(const Duration(days: 3));
    return ParsedDeadlineResult(
      deadlineDate: date,
      teluguConfirmation:
          (map['teluguConfirmation'] ?? 'డెలివరీ తేదీ సెట్ చేయబడింది.').toString(),
    );
  }

  /// Splits multi-garment Telugu voice commands into isolated GarmentItem cards.
  Future<ParsedGarmentsResult> parseVoiceGarments(String spokenText) async {
    if (!isConfigured) {
      return ParsedGarmentsResult(
        garments: [
          GarmentItem(
            id: 'g_${DateTime.now().millisecondsSinceEpoch}',
            garmentTypeAndModel: spokenText.trim(),
            useSampleGarment: spokenText.contains('పాత బట్ట'),
          ),
        ],
        teluguReply: 'కొత్త బట్ట వివరాలు జతచేయబడ్డాయి.',
      );
    }

    final prompt = '''
You are a Telugu Tailor Shop Assistant.
Convert this spoken Telugu/English command into structured garments JSON: "$spokenText"
Return JSON:
{
  "garments": [
    {
      "garmentTypeAndModel": "string",
      "useSampleGarment": false,
      "chest": "",
      "waist": "",
      "length": "",
      "sleeve": "",
      "price": 0,
      "alterationType": ""
    }
  ],
  "teluguReply": "spoken confirmation in Telugu"
}
''';

    final response = await _model.generateContent([Content.text(prompt)]);
    final map = jsonDecode(response.text ?? '{}') as Map<String, dynamic>;
    final rawList = (map['garments'] as List<dynamic>? ?? []);
    final items = rawList.asMap().entries.map((entry) {
      final g = entry.value as Map<String, dynamic>;
      return GarmentItem(
        id: 'g_${DateTime.now().millisecondsSinceEpoch}_${entry.key}',
        garmentTypeAndModel: (g['garmentTypeAndModel'] ?? '').toString(),
        useSampleGarment: g['useSampleGarment'] == true,
        measurements: GarmentMeasurements(
          chest: (g['chest'] ?? '').toString(),
          waist: (g['waist'] ?? '').toString(),
          length: (g['length'] ?? '').toString(),
          sleeve: (g['sleeve'] ?? '').toString(),
        ),
        price: (g['price'] is num) ? (g['price'] as num).toDouble() : 0.0,
        alterationType: (g['alterationType'] ?? '').toString().isEmpty
            ? null
            : g['alterationType'].toString(),
      );
    }).toList();

    return ParsedGarmentsResult(
      garments: items,
      teluguReply:
          (map['teluguReply'] ?? 'బట్ట వివరాలు జతచేయబడ్డాయి.').toString(),
    );
  }

  /// Generates a morning Telugu voice briefing from urgent pending orders.
  Future<String> generateMorningBriefing(List<OrderModel> orders) async {
    final urgent = orders.where((o) => o.status == OrderStatus.pending).toList()
      ..sort((a, b) => a.deadlineDate.compareTo(b.deadlineDate));

    final dueToday = urgent.where((o) => o.daysRemaining <= 0).length;
    final alterations =
        urgent.where((o) => o.category == OrderCategory.alteration).length;

    if (!isConfigured || urgent.isEmpty) {
      if (urgent.isEmpty) {
        return 'శుభోదయం! ఈరోజు పెండింగ్ ఆర్డర్లు ఏమీ లేవు.';
      }
      final topNames = urgent.take(2).map((o) => o.customerName).join(', ');
      return 'శుభోదయం! ఈరోజు $dueToday అత్యవసర డెలివరీలు మరియు $alterations ఆల్టరేషన్ పనులు ఉన్నాయి. మొదట $topNames గారి బట్టలు పూర్తి చేయండి.';
    }

    final summaryPayload = urgent
        .take(5)
        .map((o) => {
              'name': o.customerName,
              'days': o.daysRemaining,
              'category': o.category.name,
              'garments':
                  o.garments.map((g) => g.garmentTypeAndModel).join(', '),
            })
        .toList();

    final prompt = '''
Generate a warm 2-sentence morning briefing in Telugu script for a tailor.
Pending urgent orders: ${jsonEncode(summaryPayload)}
Return JSON: {"teluguSpeech": "..."}
''';

    final response = await _model.generateContent([Content.text(prompt)]);
    final map = jsonDecode(response.text ?? '{}') as Map<String, dynamic>;
    return (map['teluguSpeech'] ?? '').toString();
  }
}

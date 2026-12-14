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
  static const Map<String, int> _teluguNumbers = {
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
    'నలభై': 40,
    'యాభై': 50,
    'అరవై': 60,
    'డెబ్బై': 70,
    'ఎనభై': 80,
    'తొంభై': 90,
    'వంద': 100,
  };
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

  DateTime? _parseRelativeDeadlineLocally(String spokenText, DateTime now) {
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
          final tokens = prefix.split(RegExp(r'\s+'));
          var total = 0;
          var found = false;
          for (final token in tokens) {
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
    return DateTime(now.year, now.month, now.day + days);
  }

  /// Converts spoken Telugu/English deadline phrases ("3 రోజుల్లో", "రేపు") into exact DateTime.
  Future<ParsedDeadlineResult> parseSpokenDeadline(String spokenText) async {
    final now = DateTime.now();
    final localDeadline = _parseRelativeDeadlineLocally(spokenText, now);
    if (localDeadline != null) {
      final formattedDate =
          '${localDeadline.day.toString().padLeft(2, '0')}/${localDeadline.month.toString().padLeft(2, '0')}/${localDeadline.year}';
      return ParsedDeadlineResult(
        deadlineDate: localDeadline,
        teluguConfirmation: 'గడువు తేదీ $formattedDateగా సెట్ చేయబడింది.',
      );
    }

    if (!isConfigured) {
      throw const FormatException(
        'గడువు తేదీని గుర్తించలేకపోయాము. ఉదాహరణకు “ఐదు రోజులు” లేదా “రేపు” అని చెప్పండి.',
      );
    }

    final prompt = '''
Today is ${now.toIso8601String().split('T').first}.
Parse this Telugu/English tailor deadline phrase: "$spokenText".
Return JSON: {"deadlineIso": "YYYY-MM-DD", "teluguConfirmation": "..."}
''';

    final response = await _model.generateContent([Content.text(prompt)]);
    final map = jsonDecode(response.text ?? '{}') as Map<String, dynamic>;
    final date = DateTime.tryParse((map['deadlineIso'] ?? '').toString());
    if (date == null) {
      throw const FormatException('గడువు తేదీని గుర్తించలేకపోయాము.');
    }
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
Write garment names, alteration descriptions, and the reply in Telugu script only. Do not include English words.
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
Generate a warm 2-sentence morning briefing in Telugu script only for a tailor. Do not include English words.
Pending urgent orders: ${jsonEncode(summaryPayload)}
Return JSON: {"teluguSpeech": "..."}
''';

    final response = await _model.generateContent([Content.text(prompt)]);
    final map = jsonDecode(response.text ?? '{}') as Map<String, dynamic>;
    return (map['teluguSpeech'] ?? '').toString();
  }
}

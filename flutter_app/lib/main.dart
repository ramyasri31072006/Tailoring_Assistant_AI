import 'package:flutter/material.dart';
import 'screens/customer_edit_screen.dart';
import 'screens/income_dashboard_screen.dart';
import 'screens/order_form_screen.dart';
import 'screens/priority_dashboard_screen.dart';
import 'services/firestore_service.dart';
import 'services/gemini_agent_service.dart';
import 'services/notification_service.dart';
import 'services/voice_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TeluguTailorApp());
}

class TeluguTailorApp extends StatelessWidget {
  const TeluguTailorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'టైలర్ అసిస్టెంట్ · Telugu Tailor AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A),
          surface: const Color(0xFFF8F7F4),
        ),
      ),
      home: const TailorHomeShell(),
    );
  }
}

class TailorHomeShell extends StatefulWidget {
  const TailorHomeShell({super.key});

  @override
  State<TailorHomeShell> createState() => _TailorHomeShellState();
}

class _TailorHomeShellState extends State<TailorHomeShell> {
  int _tabIndex = 0;
  bool _globalMicActive = false;

  final _voiceService = VoiceService();
  final _geminiService = GeminiAgentService();
  final _firestoreService = FirestoreService(demoMode: true);

  Future<void> _handleGlobalVoiceCommand() async {
    setState(() => _globalMicActive = true);
    String spoken = '';
    await _voiceService.startListening(
      onResult: (words) => spoken = words,
      onDone: () async {
        if (!mounted) return;
        setState(() => _globalMicActive = false);
        if (spoken.contains('పూర్తయింది') ||
            spoken.toLowerCase().contains('finish')) {
          final topOrder = _firestoreService.activeOrdersSorted.firstOrNull;
          if (topOrder != null) {
            final completed =
                await _firestoreService.markOrderCompleted(topOrder.id);
            if (completed != null) {
              await _voiceService.speakTelugu(
                '${completed.customerName} గారి ఆర్డర్ పూర్తయింది.',
              );
              await NotificationService.sendWhatsAppCompletionAlert(completed);
            }
          }
        } else if (spoken.contains('కొత్త ఆర్డర్')) {
          setState(() => _tabIndex = 1);
        } else if (spoken.contains('ఆదాయం')) {
          setState(() => _tabIndex = 3);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      PriorityDashboardScreen(
        firestoreService: _firestoreService,
        geminiService: _geminiService,
        voiceService: _voiceService,
      ),
      OrderFormScreen(
        firestoreService: _firestoreService,
        geminiService: _geminiService,
        voiceService: _voiceService,
        onOrderSaved: () => setState(() => _tabIndex = 0),
      ),
      CustomerEditScreen(
        firestoreService: _firestoreService,
        voiceService: _voiceService,
      ),
      IncomeDashboardScreen(
        firestoreService: _firestoreService,
        voiceService: _voiceService,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F4),
      appBar: AppBar(
        title: const Text(
          'టైలర్ షాప్ · Tailor AI',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: IndexedStack(index: _tabIndex, children: screens),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _handleGlobalVoiceCommand,
        backgroundColor: _globalMicActive
            ? const Color(0xFFDC2626)
            : const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        icon: Icon(_globalMicActive ? Icons.graphic_eq : Icons.mic_rounded),
        label: Text(_globalMicActive ? 'వినబడుతోంది...' : 'మాట్లాడండి (Voice)'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_rounded),
            label: 'ప్రాధాన్యత\nDashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_rounded),
            label: 'కొత్త ఆర్డర్\nNew Order',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_alt_rounded),
            label: 'కస్టమర్లు\nCustomers',
          ),
          NavigationDestination(
            icon: Icon(Icons.currency_rupee_rounded),
            label: 'ఆదాయం\nIncome',
          ),
        ],
      ),
    );
  }
}

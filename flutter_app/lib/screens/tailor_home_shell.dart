import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../services/gemini_agent_service.dart';
import '../services/voice_service.dart';
import 'customer_edit_screen.dart';
import 'income_dashboard_screen.dart';
import 'order_form_screen.dart';
import 'priority_dashboard_screen.dart';

class TailorHomeShell extends StatefulWidget {
  final SupabaseService supabaseService;

  const TailorHomeShell({super.key, required this.supabaseService});

  @override
  State<TailorHomeShell> createState() => _TailorHomeShellState();
}

class _TailorHomeShellState extends State<TailorHomeShell> {
  int _tabIndex = 0;

  final _voiceService = VoiceService();
  final _geminiService = GeminiAgentService();

  Future<void> _signOut() async {
    try {
      await _voiceService.stopSpeaking();
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      debugPrint('Unable to sign out: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ఖాతా నుంచి నిష్క్రమించలేకపోయాము.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.supabaseService;
    final screens = [
      PriorityDashboardScreen(
        supabaseService: service,
        geminiService: _geminiService,
        voiceService: _voiceService,
      ),
      OrderFormScreen(
        supabaseService: service,
        geminiService: _geminiService,
        voiceService: _voiceService,
        onOrderSaved: () => setState(() => _tabIndex = 0),
      ),
      CustomerEditScreen(
        supabaseService: service,
        voiceService: _voiceService,
      ),
      IncomeDashboardScreen(
        supabaseService: service,
        voiceService: _voiceService,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F4),
      appBar: AppBar(
        title: const Text(
          'టైలర్ అసిస్టెంట్',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'నిష్క్రమించండి',
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_rounded),
            label: 'ప్రాధాన్యత',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_rounded),
            label: 'కొత్త ఆర్డర్',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_alt_rounded),
            label: 'కస్టమర్లు',
          ),
          NavigationDestination(
            icon: Icon(Icons.currency_rupee_rounded),
            label: 'ఆదాయం',
          ),
        ],
      ),
    );
  }
}

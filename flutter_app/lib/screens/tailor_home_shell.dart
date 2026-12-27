import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/app_language.dart';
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
  AppLanguage _lang = AppLanguage.te;

  final _voiceService = VoiceService();
  final _geminiService = GeminiAgentService();

  void _toggleLanguage() {
    setState(() {
      _lang = _lang == AppLanguage.te ? AppLanguage.en : AppLanguage.te;
    });
  }

  Future<void> _signOut() async {
    try {
      await _voiceService.stopSpeaking();
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      debugPrint('Unable to sign out: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                _lang,
                'ఖాతా నుంచి నిష్క్రమించలేకపోయాము.',
                'Could not sign out.',
              ),
            ),
          ),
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
        lang: _lang,
      ),
      OrderFormScreen(
        supabaseService: service,
        voiceService: _voiceService,
        lang: _lang,
        onOrderSaved: () => setState(() => _tabIndex = 0),
      ),
      CustomerEditScreen(
        supabaseService: service,
        voiceService: _voiceService,
        lang: _lang,
      ),
      IncomeDashboardScreen(
        supabaseService: service,
        voiceService: _voiceService,
        lang: _lang,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F4),
      appBar: AppBar(
        title: Text(
          tr(_lang, 'టైలర్ అసిస్టెంట్', 'Tailor Assistant'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: OutlinedButton(
              onPressed: _toggleLanguage,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 34),
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                _lang == AppLanguage.te ? 'EN' : 'తెలుగు',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: tr(_lang, 'నిష్క్రమించండి', 'Sign out'),
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_rounded),
            label: tr(_lang, 'ప్రాధాన్యత', 'Priority'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_rounded),
            label: tr(_lang, 'కొత్త ఆర్డర్', 'New Order'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_alt_rounded),
            label: tr(_lang, 'కస్టమర్లు', 'Customers'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.currency_rupee_rounded),
            label: tr(_lang, 'ఆదాయం', 'Income'),
          ),
        ],
      ),
    );
  }
}

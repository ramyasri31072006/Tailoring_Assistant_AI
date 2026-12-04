import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../services/gemini_agent_service.dart';
import '../services/notification_service.dart';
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
  bool _globalMicActive = false;

  final _voiceService = VoiceService();
  final _geminiService = GeminiAgentService();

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
          final topOrder = widget.supabaseService.activeOrdersSorted.firstOrNull;
          if (topOrder != null) {
            try {
              final completed =
                  await widget.supabaseService.markOrderCompleted(topOrder.id);
              if (completed != null) {
                await _voiceService.speakTelugu(
                  '${completed.customerName} గారి ఆర్డర్ పూర్తయింది.',
                );
                await NotificationService.sendWhatsAppCompletionAlert(completed);
              }
            } catch (error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not complete order: $error')),
                );
              }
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

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not sign out: $error')),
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
          'టైలర్ షాప్ · Tailor AI',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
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

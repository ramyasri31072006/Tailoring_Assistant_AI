import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/supabase_auth_gate.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_supabaseUrl.isEmpty || _supabaseAnonKey.isEmpty) {
    runApp(const SupabaseConfigurationApp());
    return;
  }

  try {
    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseAnonKey,
    );
    runApp(const TeluguTailorApp());
  } catch (error) {
    runApp(SupabaseConfigurationApp(error: error.toString()));
  }
}

class SupabaseConfigurationApp extends StatelessWidget {
  final String? error;

  const SupabaseConfigurationApp({super.key, this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              error ??
                  'Supabase is not configured. Run Flutter with SUPABASE_URL and SUPABASE_ANON_KEY dart-defines.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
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
      home: const SupabaseAuthGate(),
    );
  }
}

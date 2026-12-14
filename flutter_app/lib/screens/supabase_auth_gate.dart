import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import 'tailor_home_shell.dart';

class SupabaseAuthGate extends StatefulWidget {
  const SupabaseAuthGate({super.key});

  @override
  State<SupabaseAuthGate> createState() => _SupabaseAuthGateState();
}

class _SupabaseAuthGateState extends State<SupabaseAuthGate> {
  late final SupabaseClient _client;
  StreamSubscription<AuthState>? _authSubscription;
  User? _user;
  Future<SupabaseService>? _serviceFuture;

  @override
  void initState() {
    super.initState();
    _client = Supabase.instance.client;
    _user = _client.auth.currentUser;
    if (_user != null) _serviceFuture = _loadService(_user!.id);
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() {
        _user = state.session?.user;
        _serviceFuture =
            _user == null ? null : _loadService(_user!.id);
      });
    });
  }

  Future<SupabaseService> _loadService(String ownerId) async {
    final service = SupabaseService(client: _client, ownerId: ownerId);
    await service.load();
    return service;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) return _SupabaseAuthScreen(client: _client);

    return FutureBuilder<SupabaseService>(
      future: _serviceFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Unable to load shop data: ${snapshot.error}');
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('దుకాణ వివరాలను తెచ్చుకోలేకపోయాము.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(
                        () => _serviceFuture = _loadService(_user!.id),
                      ),
                      child: const Text('మళ్లీ ప్రయత్నించండి'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return TailorHomeShell(supabaseService: snapshot.data!);
      },
    );
  }
}

class _SupabaseAuthScreen extends StatefulWidget {
  final SupabaseClient client;

  const _SupabaseAuthScreen({required this.client});

  @override
  State<_SupabaseAuthScreen> createState() => _SupabaseAuthScreenState();
}

class _SupabaseAuthScreenState extends State<_SupabaseAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _busy = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      if (_isSignUp) {
        final response = await widget.client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
        if (response.session == null && mounted) {
          setState(() {
            _message = 'మీ ఖాతాను నిర్ధారించడానికి వచ్చిన సందేశాన్ని చూడండి. ఆ తర్వాత ప్రవేశించండి.';
          });
        }
      } else {
        await widget.client.auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }
    } on AuthException catch (error) {
      debugPrint('Unable to authenticate: $error');
      if (mounted) {
        setState(() {
          _message = 'ఖాతా వివరాలను ధృవీకరించలేకపోయాము. మళ్లీ ప్రయత్నించండి.';
          _isError = true;
        });
      }
    } catch (error) {
      debugPrint('Unexpected authentication error: $error');
      if (mounted) {
        setState(() {
          _message = 'ఖాతా వివరాలను ధృవీకరించలేకపోయాము. మళ్లీ ప్రయత్నించండి.';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'టైలర్ అసిస్టెంట్',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isSignUp
                        ? 'మీ దుకాణం కోసం కొత్త ఖాతాను సృష్టించండి.'
                        : 'మీ దుకాణ వివరాలను చూడటానికి ప్రవేశించండి.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'ఈమెయిల్ చిరునామా',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null ||
                            !value.trim().contains('@')
                        ? 'సరైన ఈమెయిల్ చిరునామా నమోదు చేయండి.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    autofillHints: [
                      _isSignUp
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'రహస్య సంకేతం',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || value.length < 6
                        ? 'కనీసం ఆరు అక్షరాలు నమోదు చేయండి.'
                        : null,
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      style: TextStyle(
                        color: _isError ? Colors.red.shade800 : Colors.indigo,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(
                      _busy
                          ? 'దయచేసి వేచి ఉండండి...'
                          : _isSignUp
                              ? 'ఖాతా సృష్టించండి'
                              : 'ప్రవేశించండి',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _isSignUp = !_isSignUp;
                              _message = null;
                              _isError = false;
                            }),
                    child: Text(
                      _isSignUp
                          ? 'ఇప్పటికే ఖాతా ఉందా? ప్రవేశించండి'
                          : 'కొత్తవారా? ఖాతా సృష్టించండి',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

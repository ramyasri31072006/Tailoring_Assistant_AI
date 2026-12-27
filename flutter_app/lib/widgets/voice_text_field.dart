import 'package:flutter/material.dart';
import '../services/app_language.dart';
import '../services/voice_service.dart';

class VoiceTextField extends StatefulWidget {
  final TextEditingController controller;
  final String teluguLabel;
  final String englishLabel;
  final String? hintText;
  final VoiceService voiceService;
  final TextInputType keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onVoiceCompleted;
  final int maxLines;
  final AppLanguage lang;

  const VoiceTextField({
    super.key,
    required this.controller,
    required this.teluguLabel,
    required this.englishLabel,
    required this.voiceService,
    this.hintText,
    this.keyboardType = TextInputType.text,
    this.onChanged,
    this.onVoiceCompleted,
    this.maxLines = 1,
    this.lang = AppLanguage.te,
  });

  @override
  State<VoiceTextField> createState() => _VoiceTextFieldState();
}

class _VoiceTextFieldState extends State<VoiceTextField>
    with SingleTickerProviderStateMixin {
  bool _isListening = false;
  int _listeningSession = 0;
  int? _completedSession;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      final session = _listeningSession;
      await widget.voiceService.stopListening();
      if (!mounted) return;
      _pulseController.stop();
      setState(() => _isListening = false);
      _completeOnce(session);
      return;
    }

    final session = ++_listeningSession;
    _completedSession = null;
    setState(() => _isListening = true);
    _pulseController.repeat(reverse: true);

    await widget.voiceService.startListening(
      lang: widget.lang,
      onResult: (words) {
        if (!mounted) return;
        widget.controller.text = words;
        widget.controller.selection = TextSelection.fromPosition(
          TextPosition(offset: words.length),
        );
        widget.onChanged?.call(words);
      },
      onDone: () {
        if (!mounted) return;
        _pulseController.stop();
        setState(() => _isListening = false);
        _completeOnce(session);
      },
    );
  }

  void _completeOnce(int session) {
    if (session != _listeningSession || _completedSession == session) return;
    _completedSession = session;
    widget.onVoiceCompleted?.call(widget.controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label =
        widget.lang == AppLanguage.en ? widget.englishLabel : widget.teluguLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF141824),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextFormField(
                controller: widget.controller,
                keyboardType: widget.keyboardType,
                maxLines: widget.maxLines,
                onChanged: widget.onChanged,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: _isListening
                      ? tr(
                          widget.lang,
                          'వినబడుతోంది... మాట్లాడండి',
                          'Listening... speak now',
                        )
                      : widget.hintText,
                  filled: true,
                  fillColor:
                      _isListening ? const Color(0xFFEEF2FF) : Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        BorderSide(color: Colors.grey.shade300, width: 1.5),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: _isListening
                          ? theme.colorScheme.primary
                          : Colors.grey.shade300,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale =
                    _isListening ? 1.0 + (_pulseController.value * 0.1) : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: IconButton.filled(
                      onPressed: _toggleMic,
                      style: IconButton.styleFrom(
                        backgroundColor: _isListening
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 26,
                      ),
                      tooltip: tr(widget.lang, 'మాట్లాడండి', 'Speak'),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

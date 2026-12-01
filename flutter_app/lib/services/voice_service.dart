import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttInitialized = false;
  bool isListening = false;

  Future<void> initTts() async {
    await _tts.setLanguage('te-IN');
    await _tts.setSpeechRate(0.46); // Slightly slower for clear Telugu comprehension
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
  }

  Future<void> speakTelugu(String text) async {
    if (text.trim().isEmpty) return;
    await initTts();
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }

  Future<bool> ensureSttReady() async {
    if (_sttInitialized) return true;
    _sttInitialized = await _stt.initialize(
      onError: (err) => debugPrint('STT Error: ${err.errorMsg}'),
      onStatus: (status) => debugPrint('STT Status: $status'),
    );
    return _sttInitialized;
  }

  Future<void> startListening({
    required ValueChanged<String> onResult,
    VoidCallback? onDone,
  }) async {
    final ready = await ensureSttReady();
    if (!ready) {
      onDone?.call();
      return;
    }
    if (isListening) {
      await stopListening();
    }
    isListening = true;
    await _stt.listen(
      localeId: 'te_IN',
      listenMode: ListenMode.dictation,
      partialResults: true,
      onResult: (result) {
        onResult(result.recognizedWords);
        if (result.finalResult) {
          isListening = false;
          onDone?.call();
        }
      },
    );
  }

  Future<void> stopListening() async {
    isListening = false;
    await _stt.stop();
  }
}

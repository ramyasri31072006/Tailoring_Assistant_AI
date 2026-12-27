import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'app_language.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttInitialized = false;
  bool isListening = false;

  Future<void> initTts({AppLanguage lang = AppLanguage.te}) async {
    await _tts.setLanguage(lang == AppLanguage.en ? 'en-IN' : 'te-IN');
    await _tts.setSpeechRate(lang == AppLanguage.en ? 0.5 : 0.46);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
  }

  Future<void> speakTelugu(
    String text, {
    AppLanguage lang = AppLanguage.te,
  }) async {
    if (text.trim().isEmpty) return;
    await initTts(lang: lang);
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
    AppLanguage lang = AppLanguage.te,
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
      localeId: lang == AppLanguage.en ? 'en_IN' : 'te_IN',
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

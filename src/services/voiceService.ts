import { apiUrl } from './apiConfig';

interface SpeechRecognitionAlternative {
  transcript: string;
}

interface SpeechRecognitionResult {
  readonly isFinal: boolean;
  readonly length: number;
  [index: number]: SpeechRecognitionAlternative;
}

interface SpeechRecognitionResultList {
  readonly length: number;
  [index: number]: SpeechRecognitionResult;
}

interface SpeechRecognitionEvent extends Event {
  readonly results: SpeechRecognitionResultList;
}

interface SpeechRecognitionInstance extends EventTarget {
  lang: string;
  interimResults: boolean;
  continuous: boolean;
  maxAlternatives: number;
  onresult: ((event: SpeechRecognitionEvent) => void) | null;
  onerror: ((event: Event & { error?: string }) => void) | null;
  onend: (() => void) | null;
  start: () => void;
  stop: () => void;
}

type SpeechRecognitionConstructor = new () => SpeechRecognitionInstance;

export function isSpeechRecognitionSupported(): boolean {
  const w = window as unknown as {
    SpeechRecognition?: SpeechRecognitionConstructor;
    webkitSpeechRecognition?: SpeechRecognitionConstructor;
  };
  return Boolean(w.SpeechRecognition || w.webkitSpeechRecognition);
}

export function startTeluguVoiceRecognition(callbacks: {
  onTranscript: (text: string, isFinal: boolean) => void;
  onError: (message: string) => void;
  onEnd: () => void;
  lang?: 'te' | 'en';
}): () => void {
  const w = window as unknown as {
    SpeechRecognition?: SpeechRecognitionConstructor;
    webkitSpeechRecognition?: SpeechRecognitionConstructor;
  };
  const Ctor = w.SpeechRecognition || w.webkitSpeechRecognition;
  if (!Ctor) {
    callbacks.onError(
      callbacks.lang === 'en'
        ? 'Speech recognition is unavailable in this browser. You can type instead.'
        : 'ఈ బ్రౌజర్‌లో మైక్ సపోర్ట్ లేదు (Speech recognition unavailable). మీరు వాయిస్ టెక్స్ట్ టైప్ చేయవచ్చు.'
    );
    callbacks.onEnd();
    return () => {};
  }

  const recognition = new Ctor();
  recognition.lang = callbacks.lang === 'en' ? 'en-IN' : 'te-IN';
  recognition.interimResults = true;
  recognition.continuous = false;
  recognition.maxAlternatives = 1;

  let latestTranscript = '';

  recognition.onresult = (event) => {
    let combined = '';
    let isFinal = false;
    for (let i = 0; i < event.results.length; i++) {
      combined += event.results[i][0].transcript;
      if (event.results[i].isFinal) {
        isFinal = true;
      }
    }
    latestTranscript = combined.trim();
    callbacks.onTranscript(latestTranscript, isFinal);
  };

  recognition.onerror = (ev) => {
    const code = ev.error || 'mic-error';
    if (code === 'not-allowed') {
      callbacks.onError('మైక్రోఫోన్ అనుమతి ఇవ్వండి (Please allow microphone permission).');
    } else if (code !== 'no-speech' && code !== 'aborted') {
      callbacks.onError(`Voice error: ${code}`);
    }
  };

  recognition.onend = () => {
    callbacks.onEnd();
  };

  try {
    recognition.start();
  } catch {
    callbacks.onError('మైక్రోఫోన్ ప్రారంభించలేకపోయాము.');
    callbacks.onEnd();
  }

  return () => {
    try {
      recognition.stop();
    } catch {
      // ignore stop errors
    }
  };
}

let activeAudio: HTMLAudioElement | null = null;
let activeAudioUrl: string | null = null;
let activeAbortController: AbortController | null = null;
let activePlaybackResolve: (() => void) | null = null;
let activeRequestId = 0;

function cleanupAudio(): void {
  if (activeAudio) {
    activeAudio.onended = null;
    activeAudio.onerror = null;
    activeAudio.pause();
    activeAudio.src = '';
    activeAudio = null;
  }
  if (activeAudioUrl) {
    URL.revokeObjectURL(activeAudioUrl);
    activeAudioUrl = null;
  }
  if (activeAbortController) {
    activeAbortController.abort();
    activeAbortController = null;
  }
  if (activePlaybackResolve) {
    const resolve = activePlaybackResolve;
    activePlaybackResolve = null;
    resolve();
  }
}

function getBrowserVoice(lang: 'te' | 'en'): Promise<SpeechSynthesisVoice | null> {
  return new Promise((resolve) => {
    if (!('speechSynthesis' in window)) {
      resolve(null);
      return;
    }

    const matcher = (v: SpeechSynthesisVoice) =>
      lang === 'en'
        ? v.lang.toLowerCase().startsWith('en')
        : v.lang.toLowerCase().startsWith('te') ||
          v.name.toLowerCase().includes('telugu');

    const existing = window.speechSynthesis.getVoices();
    const matched = existing.find(matcher) ?? null;
    if (matched) {
      resolve(matched);
      return;
    }

    let settled = false;
    const finish = (voice: SpeechSynthesisVoice | null) => {
      if (settled) return;
      settled = true;
      window.speechSynthesis.removeEventListener('voiceschanged', onVoicesChanged);
      resolve(voice);
    };

    const onVoicesChanged = () => {
      finish(window.speechSynthesis.getVoices().find(matcher) ?? null);
    };

    window.speechSynthesis.addEventListener('voiceschanged', onVoicesChanged);
    window.setTimeout(() => {
      finish(window.speechSynthesis.getVoices().find(matcher) ?? null);
    }, 350);
  });
}

async function speakWithBackendTts(
  text: string,
  requestId: number,
  lang: 'te' | 'en'
): Promise<boolean> {
  const controller = new AbortController();
  activeAbortController = controller;

  try {
    const res = await fetch(apiUrl('/api/agent/tts'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text, lang }),
      signal: controller.signal,
    });

    if (!res.ok) {
      return false;
    }

    const blob = await res.blob();
    if (requestId !== activeRequestId || blob.size === 0) {
      return requestId !== activeRequestId;
    }

    const audioUrl = URL.createObjectURL(blob);
    activeAudioUrl = audioUrl;
    activeAbortController = null;

    await new Promise<void>((resolve) => {
      if (requestId !== activeRequestId) {
        URL.revokeObjectURL(audioUrl);
        resolve();
        return;
      }

      const audio = new Audio(audioUrl);
      activeAudio = audio;
      activePlaybackResolve = resolve;

      const done = () => {
        if (activeAudio === audio) {
          cleanupAudio();
        } else {
          resolve();
        }
      };

      audio.onended = done;
      audio.onerror = done;

      const playPromise = audio.play();
      if (playPromise && typeof playPromise.catch === 'function') {
        playPromise.catch((err) => {
          console.error('Unable to play Telugu audio:', err);
          done();
        });
      }
    });

    return true;
  } catch (err) {
    if (controller.signal.aborted) {
      return true;
    }
    console.warn('Backend Telugu TTS unavailable, checking browser voices:', err);
    return false;
  } finally {
    if (activeAbortController === controller) {
      activeAbortController = null;
    }
  }
}

export async function speakTelugu(
  text: string,
  lang: 'te' | 'en' = 'te'
): Promise<void> {
  const cleaned = text.trim();
  if (!cleaned) return;

  stopSpeaking();
  const requestId = ++activeRequestId;

  // Prefer backend MP3 so full sentences play cleanly on every browser.
  const playedByBackend = await speakWithBackendTts(cleaned, requestId, lang);
  if (playedByBackend || requestId !== activeRequestId) {
    return;
  }

  // Fallback to browser SpeechSynthesis ONLY if a matching voice exists.
  const browserVoice = await getBrowserVoice(lang);
  if (!browserVoice || requestId !== activeRequestId) {
    if (!browserVoice) {
      console.warn(
        `No ${lang} browser voice is installed and backend TTS is unreachable.`
      );
    }
    return;
  }

  await new Promise<void>((resolve) => {
    window.speechSynthesis.cancel();
    const utterance = new SpeechSynthesisUtterance(cleaned);
    utterance.lang = browserVoice.lang || (lang === 'en' ? 'en-IN' : 'te-IN');
    utterance.voice = browserVoice;
    utterance.rate = 0.92;
    utterance.pitch = 1.0;

    activePlaybackResolve = resolve;
    const done = () => {
      if (activePlaybackResolve === resolve) {
        activePlaybackResolve = null;
      }
      resolve();
    };

    utterance.onend = done;
    utterance.onerror = done;
    window.speechSynthesis.speak(utterance);
  });
}

export function stopSpeaking(): void {
  activeRequestId += 1;
  cleanupAudio();
  if ('speechSynthesis' in window) {
    window.speechSynthesis.cancel();
  }
}

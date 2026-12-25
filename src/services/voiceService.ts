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
}): () => void {
  const w = window as unknown as {
    SpeechRecognition?: SpeechRecognitionConstructor;
    webkitSpeechRecognition?: SpeechRecognitionConstructor;
  };
  const Ctor = w.SpeechRecognition || w.webkitSpeechRecognition;
  if (!Ctor) {
    callbacks.onError(
      'ఈ బ్రౌజర్‌లో మైక్ సపోర్ట్ లేదు (Speech recognition unavailable). మీరు వాయిస్ టెక్స్ట్ టైప్ చేయవచ్చు.'
    );
    callbacks.onEnd();
    return () => {};
  }

  const recognition = new Ctor();
  recognition.lang = 'te-IN';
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

function getTeluguBrowserVoice(): Promise<SpeechSynthesisVoice | null> {
  return new Promise((resolve) => {
    if (!('speechSynthesis' in window)) {
      resolve(null);
      return;
    }

    const findTelugu = (list: SpeechSynthesisVoice[]) =>
      list.find(
        (v) =>
          v.lang.toLowerCase().startsWith('te') ||
          v.name.toLowerCase().includes('telugu')
      ) ?? null;

    const existing = window.speechSynthesis.getVoices();
    const matched = findTelugu(existing);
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
      finish(findTelugu(window.speechSynthesis.getVoices()));
    };

    window.speechSynthesis.addEventListener('voiceschanged', onVoicesChanged);
    window.setTimeout(() => {
      finish(findTelugu(window.speechSynthesis.getVoices()));
    }, 350);
  });
}

async function speakWithBackendTts(
  text: string,
  requestId: number
): Promise<boolean> {
  const controller = new AbortController();
  activeAbortController = controller;

  try {
    const res = await fetch(apiUrl('/api/agent/tts'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text, lang: 'te' }),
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

export async function speakTelugu(text: string): Promise<void> {
  const cleaned = text.trim();
  if (!cleaned) return;

  stopSpeaking();
  const requestId = ++activeRequestId;

  // Prefer backend neural Telugu MP3 so full sentences play even when the
  // user's OS/browser has no local Telugu voice (otherwise English voices
  // skip Telugu script and read only digits).
  const playedByBackend = await speakWithBackendTts(cleaned, requestId);
  if (playedByBackend || requestId !== activeRequestId) {
    return;
  }

  // Fallback to browser SpeechSynthesis ONLY if a real Telugu voice exists.
  const teluguVoice = await getTeluguBrowserVoice();
  if (!teluguVoice || requestId !== activeRequestId) {
    if (!teluguVoice) {
      console.warn(
        'No Telugu browser voice is installed and backend TTS is unreachable; skipping English-voice fallback to avoid reading only digits.'
      );
    }
    return;
  }

  await new Promise<void>((resolve) => {
    window.speechSynthesis.cancel();
    const utterance = new SpeechSynthesisUtterance(cleaned);
    utterance.lang = teluguVoice.lang || 'te-IN';
    utterance.voice = teluguVoice;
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

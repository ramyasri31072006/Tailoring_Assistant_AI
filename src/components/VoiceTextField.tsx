import React, { useRef, useState } from 'react';
import { Mic, Square } from 'lucide-react';
import { startTeluguVoiceRecognition } from '../services/voiceService';
import type { AppLanguage } from '../i18n/translations';

interface VoiceTextFieldProps {
  value: string;
  onChange: (value: string) => void;
  onVoiceCompleted?: (finalText: string) => void;
  teluguLabel: string;
  englishLabel: string;
  placeholder?: string;
  inputMode?: React.HTMLAttributes<HTMLInputElement>['inputMode'];
  type?: string;
  mono?: boolean;
  quickVoiceExamples?: string[];
  disabled?: boolean;
  lang?: AppLanguage;
}

export const VoiceTextField: React.FC<VoiceTextFieldProps> = ({
  value,
  onChange,
  onVoiceCompleted,
  teluguLabel,
  englishLabel,
  placeholder,
  inputMode = 'text',
  type = 'text',
  mono = false,
  quickVoiceExamples,
  disabled = false,
  lang = 'te',
}) => {
  const displayLabel = lang === 'en' ? englishLabel : teluguLabel;
  const [isListening, setIsListening] = useState(false);
  const [micError, setMicError] = useState<string | null>(null);
  const stopRef = useRef<(() => void) | null>(null);

  const handleToggleMic = () => {
    if (disabled) return;
    setMicError(null);

    if (isListening) {
      stopRef.current?.();
      setIsListening(false);
      return;
    }

    setIsListening(true);
    let captured = value;
    let completed = false;
    const complete = (text: string) => {
      if (completed) return;
      completed = true;
      onVoiceCompleted?.(text);
    };

    stopRef.current = startTeluguVoiceRecognition({
      lang,
      onTranscript: (text, isFinal) => {
        captured = text;
        onChange(text);
        if (isFinal) {
          setIsListening(false);
          complete(text);
        }
      },
      onError: (msg) => {
        console.error('Voice recognition error:', msg);
        setMicError(
          lang === 'en'
            ? 'Could not recognize speech. Please try again.'
            : 'మాటలను గుర్తించలేకపోయాము. మళ్లీ ప్రయత్నించండి.'
        );
        setIsListening(false);
      },
      onEnd: () => {
        setIsListening(false);
        if (captured && captured !== value) {
          complete(captured);
        }
      },
    });
  };

  return (
    <div className="space-y-1.5">
      <div className="flex flex-wrap items-baseline gap-x-2 gap-y-0.5">
        <label className="font-telugu text-[15px] font-bold text-[#141824]">
          {displayLabel}
        </label>
      </div>

      <div className="flex items-stretch gap-2.5">
        <input
          type={type}
          inputMode={inputMode}
          value={value}
          disabled={disabled}
          onChange={(e) => onChange(e.target.value)}
          placeholder={
            isListening
              ? lang === 'en'
                ? 'Listening... speak now'
                : 'వినబడుతోంది... మాట్లాడండి'
              : placeholder
          }
          className={`min-h-[52px] w-full flex-1 rounded-xl border px-3.5 py-2.5 text-base font-semibold text-[#141824] placeholder:font-normal placeholder:text-slate-400 focus:border-indigo-700 focus:outline-none focus:ring-2 focus:ring-indigo-700/20 transition-colors ${
            isListening
              ? 'border-indigo-600 bg-indigo-50/70'
              : 'border-slate-300 bg-white'
          } ${mono ? 'font-mono-num' : ''}`}
        />

        <button
          type="button"
          onClick={handleToggleMic}
          disabled={disabled}
          aria-label={isListening ? 'మాట్లాడటం ఆపండి' : `${teluguLabel}ను మాట్లాడి నమోదు చేయండి`}
          title={isListening ? 'ఆపండి' : 'మాట్లాడండి'}
          className={`flex min-h-[52px] min-w-[52px] shrink-0 items-center justify-center rounded-xl text-white transition-transform active:scale-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 ${
            isListening
              ? 'bg-red-600 hover:bg-red-700 focus-visible:ring-red-600'
              : 'bg-[#1E3A8A] hover:bg-[#172D6E] focus-visible:ring-[#1E3A8A]'
          }`}
        >
          {isListening ? (
            <Square className="h-5 w-5 animate-pulse fill-current" />
          ) : (
            <Mic className="h-6 w-6" />
          )}
        </button>
      </div>

      {micError && (
        <p className="text-xs font-medium text-amber-800 bg-amber-50 border border-amber-200 rounded-lg px-2.5 py-1.5">
          {micError}
        </p>
      )}

      {quickVoiceExamples && quickVoiceExamples.length > 0 && (
        <div className="flex flex-wrap items-center gap-1.5 pt-0.5">
          <span className="text-[11px] font-medium text-slate-500">
            నమూనా మాటలు:
          </span>
          {quickVoiceExamples.map((sample) => (
            <button
              key={sample}
              type="button"
              onClick={() => {
                onChange(sample);
                onVoiceCompleted?.(sample);
              }}
              className="rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-100 active:scale-95 transition-colors"
            >
              “{sample}”
            </button>
          ))}
        </div>
      )}
    </div>
  );
};

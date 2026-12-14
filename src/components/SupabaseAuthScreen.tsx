import React, { FormEvent, useState } from 'react';
import { SupabaseClient } from '@supabase/supabase-js';

interface SupabaseAuthScreenProps {
  client: SupabaseClient;
}

export const SupabaseAuthScreen: React.FC<SupabaseAuthScreenProps> = ({
  client,
}) => {
  const [mode, setMode] = useState<'sign_in' | 'sign_up'>('sign_in');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setMessage(null);
    try {
      if (mode === 'sign_in') {
        const { error } = await client.auth.signInWithPassword({
          email,
          password,
        });
        if (error) throw error;
      } else {
        const { data, error } = await client.auth.signUp({ email, password });
        if (error) throw error;
        if (!data.session) {
          setMessage('మీ ఖాతాను నిర్ధారించడానికి వచ్చిన సందేశాన్ని చూడండి. ఆ తర్వాత ప్రవేశించండి.');
        }
      }
    } catch (error) {
      console.error('Authentication failed:', error);
      const detail =
        error && typeof error === 'object' && 'message' in error
          ? String(error.message)
          : '';
      const code =
        error && typeof error === 'object' && 'code' in error
          ? String(error.code)
          : '';

      if (
        code === 'invalid_credentials' ||
        /invalid login credentials/i.test(detail)
      ) {
        setMessage(
          'ఈమెయిల్ లేదా రహస్య సంకేతం సరిగా లేదు. ఖాతా సృష్టించకపోతే "కొత్త ఖాతా సృష్టించండి"ను ఎంచుకుని నమోదు చేయండి.'
        );
      } else if (
        code === 'email_not_confirmed' ||
        /email not confirmed/i.test(detail)
      ) {
        setMessage(
          'ఈమెయిల్ నిర్ధారణ పూర్తి కాలేదు. మీ ఇన్‌బాక్స్‌లో వచ్చిన లింక్‌ను తెరిచి, తర్వాత ప్రవేశించండి.'
        );
      } else if (/email address.*invalid/i.test(detail)) {
        setMessage('దయచేసి సరైన ఈమెయిల్ చిరునామాను నమోదు చేయండి.');
      } else if (/signup.*disabled/i.test(detail)) {
        setMessage('కొత్త ఖాతా నమోదు నిలిపివేయబడింది.');
      } else {
        setMessage(detail || 'ఖాతా వివరాలను ధృవీకరించలేకపోయాము. మళ్లీ ప్రయత్నించండి.');
      }
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="flex min-h-screen items-center justify-center bg-[#F8F7F4] px-4 py-10">
      <form
        onSubmit={submit}
        className="w-full max-w-md space-y-5 rounded-2xl border border-slate-200 bg-white p-6 shadow-sm"
      >
        <div>
          <h1 className="font-telugu text-2xl font-bold text-[#141824]">
            టైలర్ అసిస్టెంట్
          </h1>
          <p className="mt-1 text-sm text-slate-600">
            {mode === 'sign_in'
              ? 'మీ దుకాణ వివరాలను చూడటానికి ప్రవేశించండి.'
              : 'మీ దుకాణం కోసం కొత్త ఖాతాను సృష్టించండి.'}
          </p>
        </div>
        <label className="block space-y-1.5 text-sm font-semibold text-slate-700">
          ఈమెయిల్ చిరునామా
          <input
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            className="min-h-12 w-full rounded-xl border border-slate-300 px-3"
          />
        </label>
        <label className="block space-y-1.5 text-sm font-semibold text-slate-700">
          రహస్య సంకేతం
          <input
            type="password"
            autoComplete={
              mode === 'sign_in' ? 'current-password' : 'new-password'
            }
            minLength={6}
            required
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            className="min-h-12 w-full rounded-xl border border-slate-300 px-3"
          />
        </label>
        {message && (
          <p role="status" className="rounded-lg bg-indigo-50 p-3 text-sm text-indigo-900">
            {message}
          </p>
        )}
        <button
          type="submit"
          disabled={busy}
          className="min-h-12 w-full rounded-xl bg-[#1E3A8A] px-4 font-bold text-white disabled:opacity-60"
        >
          {busy
            ? 'దయచేసి వేచి ఉండండి...'
            : mode === 'sign_in'
              ? 'ప్రవేశించండి'
              : 'ఖాతా సృష్టించండి'}
        </button>
        <button
          type="button"
          onClick={() => {
            setMode(mode === 'sign_in' ? 'sign_up' : 'sign_in');
            setMessage(null);
          }}
          className="w-full text-sm font-semibold text-[#1E3A8A] hover:underline"
        >
          {mode === 'sign_in'
            ? 'కొత్తవారా? ఖాతా సృష్టించండి'
            : 'ఇప్పటికే ఖాతా ఉందా? ప్రవేశించండి'}
        </button>
      </form>
    </main>
  );
};

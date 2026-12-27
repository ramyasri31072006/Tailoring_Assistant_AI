import React, { useState } from 'react';
import { Volume2, VolumeX } from 'lucide-react';
import {
  OrderModel,
  getOrderTotalPrice,
  getPickedUpIncome,
} from '../types/tailor';
import { speakTelugu, stopSpeaking } from '../services/voiceService';
import { AppLanguage, tr } from '../i18n/translations';

interface IncomeDashboardProps {
  orders: OrderModel[];
  lang: AppLanguage;
}

function dateOffsetIso(days: number): string {
  const d = new Date();
  d.setDate(d.getDate() + days);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

export const IncomeDashboard: React.FC<IncomeDashboardProps> = ({
  orders,
  lang,
}) => {
  const [isSpeaking, setIsSpeaking] = useState(false);

  const todayIso = dateOffsetIso(0);
  const tomorrowIso = dateOffsetIso(1);
  const weekStartIso = dateOffsetIso(-7);
  const monthStartIso = todayIso.slice(0, 8) + '01';

  const pickedUp = orders.filter((o) => o.pickedUpAt);

  const todayIncome = getPickedUpIncome(orders, todayIso, tomorrowIso);
  const weeklyIncome = getPickedUpIncome(orders, weekStartIso, tomorrowIso);
  const monthlyIncome = getPickedUpIncome(orders, monthStartIso, tomorrowIso);

  const stitchingIncome = pickedUp
    .filter((o) => o.category === 'new_stitching')
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const alterationIncome = pickedUp
    .filter((o) => o.category === 'alteration')
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const paidTotal = pickedUp.reduce((sum, o) => {
    const total = getOrderTotalPrice(o);
    const paid = Math.min(Math.max(o.paidAmount || 0, 0), total);
    return sum + paid;
  }, 0);
  const pendingBalance = pickedUp.reduce(
    (sum, o) => {
      const total = getOrderTotalPrice(o);
      const paid = Math.min(Math.max(o.paidAmount || 0, 0), total);
      return sum + total - paid;
    },
    0
  );

  const handleSpeakIncome = async () => {
    if (isSpeaking) {
      stopSpeaking();
      setIsSpeaking(false);
      return;
    }
    setIsSpeaking(true);
    const speech =
      lang === 'en'
        ? `Income summary. Today ${todayIncome} rupees. This week ${weeklyIncome} rupees. This month ${monthlyIncome} rupees. New stitching ${stitchingIncome} rupees. Alterations ${alterationIncome} rupees. Collected ${paidTotal} rupees. Balance due ${pendingBalance} rupees.`
        : `ఆదాయం వివరాలు. ఈరోజు ఆదాయం ${todayIncome} రూపాయలు. ఈ వారం మొత్తం ఆదాయం ${weeklyIncome} రూపాయలు. ఈ నెల మొత్తం ఆదాయం ${monthlyIncome} రూపాయలు. కొత్త కుట్టు ఆర్డర్ల ద్వారా వచ్చిన మొత్తం ${stitchingIncome} రూపాయలు. బట్టల మార్పుల ద్వారా వచ్చిన మొత్తం ${alterationIncome} రూపాయలు. ఇప్పటివరకు వసూలైన మొత్తం ${paidTotal} రూపాయలు. కస్టమర్ల నుంచి ఇంకా రావాల్సిన బాకీ ${pendingBalance} రూపాయలు.`;
    await speakTelugu(speech, lang);
    setIsSpeaking(false);
  };

  return (
    <div className="space-y-6">
      {/* Speak Earnings Action */}
      <div className="flex flex-col gap-3 rounded-2xl bg-[#1E3A8A] p-5 text-white sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="font-telugu text-xl font-bold">
            {tr(lang, 'ఆదాయం మరియు బాకీ వివరాలు', 'Income & Balance Summary')}
          </h2>
          <p className="mt-0.5 text-sm text-blue-100">
            {tr(
              lang,
              'ఈ రోజు, ఈ వారం ఆదాయం మరియు రావాల్సిన బాకీ వివరాలను వినండి.',
              'Listen to today, weekly income, and pending balance.'
            )}
          </p>
        </div>

        <button
          type="button"
          onClick={handleSpeakIncome}
          className="flex min-h-[52px] shrink-0 items-center justify-center gap-2 rounded-xl bg-white px-5 py-3 text-sm font-bold text-[#1E3A8A] hover:bg-blue-50 active:scale-[0.98] whitespace-nowrap"
        >
          {isSpeaking ? (
            <>
              <VolumeX className="h-5 w-5" />
              <span>{tr(lang, 'ఆపండి', 'Stop')}</span>
            </>
          ) : (
            <>
              <Volume2 className="h-5 w-5" />
              <span>{tr(lang, 'ఆదాయం వినిపించు', 'Speak Income')}</span>
            </>
          )}
        </button>
      </div>

      {/* Primary Timeframe Income Cards */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <div className="rounded-2xl border border-emerald-200 bg-[#ECFDF5] p-5">
          <p className="font-telugu text-base font-bold text-[#141824]">
            {tr(lang, 'ఈరోజు ఆదాయం', "Today's Income")}
          </p>
          <p className="mt-3 font-mono-num text-3xl font-bold text-emerald-800">
            ₹{todayIncome}
          </p>
        </div>

        <div className="rounded-2xl border border-indigo-200 bg-indigo-50/70 p-5">
          <p className="font-telugu text-base font-bold text-[#141824]">
            {tr(lang, 'ఈ వారం ఆదాయం', "This Week's Income")}
          </p>
          <p className="mt-3 font-mono-num text-3xl font-bold text-[#1E3A8A]">
            ₹{weeklyIncome}
          </p>
        </div>

        <div className="rounded-2xl border border-teal-200 bg-teal-50/70 p-5">
          <p className="font-telugu text-base font-bold text-[#141824]">
            {tr(lang, 'ఈ నెల ఆదాయం', "This Month's Income")}
          </p>
          <p className="mt-3 font-mono-num text-3xl font-bold text-teal-800">
            ₹{monthlyIncome}
          </p>
        </div>
      </div>

      {/* Category & Collection Breakdown */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <div className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
          <h3 className="font-telugu text-base font-bold text-[#141824]">
            {tr(lang, 'పని రకం వారీగా ఆదాయం', 'Income by Category')}
          </h3>
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-slate-200 bg-[#F8F7F4] p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                {tr(lang, 'కొత్త కుట్టు', 'New Stitching')}
              </p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-[#141824]">
                ₹{stitchingIncome}
              </p>
            </div>
            <div className="rounded-xl border border-amber-200 bg-amber-50/70 p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                {tr(lang, 'బట్ట మార్పులు', 'Alterations')}
              </p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-amber-800">
                ₹{alterationIncome}
              </p>
            </div>
          </div>
        </div>

        <div className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
          <h3 className="font-telugu text-base font-bold text-[#141824]">
            {tr(lang, 'చెల్లింపుల వివరాలు', 'Payment Details')}
          </h3>
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-emerald-200 bg-emerald-50/70 p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                {tr(lang, 'వసూలైంది', 'Collected')}
              </p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-emerald-800">
                ₹{paidTotal}
              </p>
            </div>
            <div className="rounded-xl border border-red-200 bg-red-50/70 p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                {tr(lang, 'బాకీ ఉంది', 'Balance Due')}
              </p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-red-700">
                ₹{pendingBalance}
              </p>
            </div>
          </div>
        </div>
      </div>

      {/* Recent Completed Ledger */}
      <section className="rounded-2xl border border-slate-200 bg-white p-5">
        <h3 className="font-telugu text-base font-bold text-[#141824]">
          {tr(lang, 'తీసుకెళ్లిన ఆర్డర్లు', 'Picked-Up Orders')} ({pickedUp.length})
        </h3>
        <div className="mt-3 divide-y divide-slate-100">
          {pickedUp.length === 0 ? (
            <p className="py-3 text-sm text-slate-600">
              ఇంకా తీసుకెళ్లిన ఆర్డర్లు లేవు.
            </p>
          ) : pickedUp.map((o) => (
            <div
              key={o.id}
              className="flex flex-wrap items-center justify-between gap-2 py-3"
            >
              <div>
                <p className="font-telugu text-sm font-bold text-[#141824]">
                  {o.customerName}
                </p>
                <p className="text-xs text-slate-600">
                  {o.garments.map((g) => g.garmentTypeAndModel).join(', ')} ·{' '}
                  {o.category === 'alteration' ? 'బట్ట మార్పులు' : 'కొత్త కుట్టు'}
                </p>
              </div>
              <div className="text-right">
                <p className="font-mono-num text-base font-bold text-emerald-700">
                  ₹{getOrderTotalPrice(o)}
                </p>
                <p className="font-mono-num text-[11px] text-slate-500">
                  {o.pickedUpAt}
                </p>
              </div>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
};

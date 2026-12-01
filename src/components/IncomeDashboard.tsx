import React, { useState } from 'react';
import { Volume2, VolumeX } from 'lucide-react';
import { OrderModel, getOrderTotalPrice } from '../types/tailor';
import { speakTelugu, stopSpeaking } from '../services/voiceService';

interface IncomeDashboardProps {
  orders: OrderModel[];
  speakTriggerRef?: React.MutableRefObject<(() => void) | null>;
}

function daysAgoIso(days: number): string {
  const d = new Date();
  d.setDate(d.getDate() - days);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

export const IncomeDashboard: React.FC<IncomeDashboardProps> = ({
  orders,
  speakTriggerRef,
}) => {
  const [isSpeaking, setIsSpeaking] = useState(false);

  const todayIso = daysAgoIso(0);
  const weekStartIso = daysAgoIso(7);
  const monthStartIso = todayIso.slice(0, 8) + '01';

  const completed = orders.filter((o) => o.status === 'completed');

  const todayIncome = completed
    .filter((o) => (o.completedAt || o.createdAt) >= todayIso)
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const weeklyIncome = completed
    .filter((o) => (o.completedAt || o.createdAt) >= weekStartIso)
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const monthlyIncome = completed
    .filter((o) => (o.completedAt || o.createdAt) >= monthStartIso)
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const stitchingIncome = completed
    .filter((o) => o.category === 'new_stitching')
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const alterationIncome = completed
    .filter((o) => o.category === 'alteration')
    .reduce((sum, o) => sum + getOrderTotalPrice(o), 0);

  const paidTotal = orders.reduce(
    (sum, o) => sum + Math.min(o.paidAmount || 0, getOrderTotalPrice(o)),
    0
  );
  const pendingBalance = orders.reduce(
    (sum, o) => sum + Math.max(0, getOrderTotalPrice(o) - (o.paidAmount || 0)),
    0
  );

  const handleSpeakIncome = async () => {
    if (isSpeaking) {
      stopSpeaking();
      setIsSpeaking(false);
      return;
    }
    setIsSpeaking(true);
    const speech = `ఈరోజు ఆదాయం ${todayIncome} రూపాయలు. ఈ వారం ఆదాయం ${weeklyIncome} రూపాయలు. ఈ నెల మొత్తం ఆదాయం ${monthlyIncome} రూపాయలు. ఇంకా రావాల్సిన బాకీ ${pendingBalance} రూపాయలు.`;
    await speakTelugu(speech);
    setIsSpeaking(false);
  };

  if (speakTriggerRef) {
    speakTriggerRef.current = handleSpeakIncome;
  }

  return (
    <div className="space-y-6">
      {/* Speak Earnings Action */}
      <div className="flex flex-col gap-3 rounded-2xl bg-[#1E3A8A] p-5 text-white sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="font-telugu text-xl font-bold">
            ఆదాయం & బాకీ వివరాలు · Income Summary
          </h2>
          <p className="mt-0.5 text-sm text-blue-100">
            Tap to hear today&apos;s, weekly, and pending balance summary aloud in Telugu.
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
              <span>ఆపండి (Stop)</span>
            </>
          ) : (
            <>
              <Volume2 className="h-5 w-5" />
              <span>ఆదాయం చెప్పు · Speak Earnings</span>
            </>
          )}
        </button>
      </div>

      {/* Primary Timeframe Income Cards */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <div className="rounded-2xl border border-emerald-200 bg-[#ECFDF5] p-5">
          <p className="font-telugu text-base font-bold text-[#141824]">
            ఈరోజు ఆదాయం
          </p>
          <p className="text-xs font-medium text-emerald-900">Today&apos;s Income</p>
          <p className="mt-3 font-mono-num text-3xl font-bold text-emerald-800">
            ₹{todayIncome}
          </p>
        </div>

        <div className="rounded-2xl border border-indigo-200 bg-indigo-50/70 p-5">
          <p className="font-telugu text-base font-bold text-[#141824]">
            ఈ వారం ఆదాయం
          </p>
          <p className="text-xs font-medium text-indigo-900">Weekly Income</p>
          <p className="mt-3 font-mono-num text-3xl font-bold text-[#1E3A8A]">
            ₹{weeklyIncome}
          </p>
        </div>

        <div className="rounded-2xl border border-teal-200 bg-teal-50/70 p-5">
          <p className="font-telugu text-base font-bold text-[#141824]">
            ఈ నెల ఆదాయం
          </p>
          <p className="text-xs font-medium text-teal-900">Monthly Income</p>
          <p className="mt-3 font-mono-num text-3xl font-bold text-teal-800">
            ₹{monthlyIncome}
          </p>
        </div>
      </div>

      {/* Category & Collection Breakdown */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <div className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
          <h3 className="font-telugu text-base font-bold text-[#141824]">
            పని వారీగా ఆదాయం · Stitching vs. Alterations
          </h3>
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-slate-200 bg-[#F8F7F4] p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                కొత్త కుట్టు
              </p>
              <p className="text-xs text-slate-600">New Stitching</p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-[#141824]">
                ₹{stitchingIncome}
              </p>
            </div>
            <div className="rounded-xl border border-amber-200 bg-amber-50/70 p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                ఆల్టరేషన్
              </p>
              <p className="text-xs text-amber-900">Alterations</p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-amber-800">
                ₹{alterationIncome}
              </p>
            </div>
          </div>
        </div>

        <div className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
          <h3 className="font-telugu text-base font-bold text-[#141824]">
            చెల్లింపులు · Paid vs. Pending Balances
          </h3>
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-emerald-200 bg-emerald-50/70 p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                వసూలైంది
              </p>
              <p className="text-xs text-emerald-900">Paid Received</p>
              <p className="mt-2 font-mono-num text-2xl font-bold text-emerald-800">
                ₹{paidTotal}
              </p>
            </div>
            <div className="rounded-xl border border-red-200 bg-red-50/70 p-4">
              <p className="font-telugu text-sm font-bold text-[#141824]">
                బాకీ ఉంది
              </p>
              <p className="text-xs text-red-900">Pending Balance</p>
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
          పూర్తయిన ఆర్డర్లు · Completed Ledger ({completed.length})
        </h3>
        <div className="mt-3 divide-y divide-slate-100">
          {completed.map((o) => (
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
                  {o.category === 'alteration' ? 'ఆల్టరేషన్' : 'కొత్త కుట్టు'}
                </p>
              </div>
              <div className="text-right">
                <p className="font-mono-num text-base font-bold text-emerald-700">
                  ₹{getOrderTotalPrice(o)}
                </p>
                <p className="font-mono-num text-[11px] text-slate-500">
                  {o.completedAt || o.createdAt}
                </p>
              </div>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
};

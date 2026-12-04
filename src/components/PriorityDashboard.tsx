import React, { useState } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  Clock,
  Image as ImageIcon,
  MessageCircle,
  Scissors,
  Sparkles,
  Volume2,
  VolumeX,
  X,
} from 'lucide-react';
import {
  OrderModel,
  getDaysRemaining,
  getOrderTotalPrice,
  getOrderUrgency,
} from '../types/tailor';
import { generateMorningBriefing } from '../services/agentApi';
import { speakTelugu, stopSpeaking } from '../services/voiceService';
import { buildWhatsAppMessage, buildWhatsAppUrl } from '../services/notificationService';

interface PriorityDashboardProps {
  orders: OrderModel[];
  onCompleteOrder: (orderId: string) => Promise<void>;
  briefingTriggerRef?: React.MutableRefObject<(() => void) | null>;
}

type FilterMode = 'all' | 'new_stitching' | 'alteration';

export const PriorityDashboard: React.FC<PriorityDashboardProps> = ({
  orders,
  onCompleteOrder,
  briefingTriggerRef,
}) => {
  const [filter, setFilter] = useState<FilterMode>('all');
  const [briefingLoading, setBriefingLoading] = useState(false);
  const [isSpeaking, setIsSpeaking] = useState(false);
  const [briefingText, setBriefingText] = useState<{
    teluguSpeech: string;
    englishSummary: string;
  } | null>(null);
  const [briefingError, setBriefingError] = useState<string | null>(null);
  const [previewPhoto, setPreviewPhoto] = useState<{ url: string; title: string } | null>(null);
  const [completedAlertOrder, setCompletedAlertOrder] = useState<OrderModel | null>(null);
  const [copiedMsg, setCopiedMsg] = useState(false);
  const [completionError, setCompletionError] = useState<string | null>(null);

  const pendingOrders = orders
    .filter((o) => o.status === 'pending')
    .filter((o) => (filter === 'all' ? true : o.category === filter))
    .slice()
    .sort((a, b) => a.deadlineDate.localeCompare(b.deadlineDate));

  const handleMorningBriefing = async () => {
    if (isSpeaking) {
      stopSpeaking();
      setIsSpeaking(false);
      return;
    }

    setBriefingError(null);
    setBriefingLoading(true);
    try {
      const result = await generateMorningBriefing(orders);
      setBriefingText(result);
      setIsSpeaking(true);
      await speakTelugu(result.teluguSpeech);
    } catch (err) {
      setBriefingError(
        err instanceof Error
          ? err.message
          : 'Unable to fetch AI morning briefing right now.'
      );
    } finally {
      setBriefingLoading(false);
      setIsSpeaking(false);
    }
  };

  if (briefingTriggerRef) {
    briefingTriggerRef.current = handleMorningBriefing;
  }

  const handleMarkFinished = async (order: OrderModel) => {
    setCompletionError(null);
    try {
      await onCompleteOrder(order.id);
      setCompletedAlertOrder(order);
      setCopiedMsg(false);
      const total = getOrderTotalPrice(order);
      await speakTelugu(
        `${order.customerName} గారి ఆర్డర్ పూర్తయింది. ${total} రూపాయలు ఆదాయంలో జతచేయబడింది. వాట్సాప్ మెసేజ్ సిద్ధంగా ఉంది.`
      );
    } catch (error) {
      setCompletionError(
        error instanceof Error ? error.message : 'Unable to complete order.'
      );
    }
  };

  const urgencyStyles = (urgency: 'red' | 'yellow' | 'green') => {
    if (urgency === 'red') {
      return {
        card: 'bg-[#FEF2F2] border-red-300',
        badgeText: 'text-red-800',
        icon: <AlertTriangle className="h-4 w-4 text-red-700 shrink-0" />,
      };
    }
    if (urgency === 'yellow') {
      return {
        card: 'bg-[#FFFBEB] border-amber-300',
        badgeText: 'text-amber-900',
        icon: <Clock className="h-4 w-4 text-amber-700 shrink-0" />,
      };
    }
    return {
      card: 'bg-[#ECFDF5] border-emerald-300',
      badgeText: 'text-emerald-900',
      icon: <CheckCircle2 className="h-4 w-4 text-emerald-700 shrink-0" />,
    };
  };

  const formatCountdown = (deadlineIso: string) => {
    const days = getDaysRemaining(deadlineIso);
    if (days < 0) return `ఆలస్యం · ${Math.abs(days)}d Overdue`;
    if (days === 0) return 'ఈరోజు డెలివరీ · Due Today';
    if (days === 1) return 'రేపు డెలివరీ · Due Tomorrow';
    return `${days} రోజుల్లో · In ${days} Days`;
  };

  const redCount = orders.filter(
    (o) => o.status === 'pending' && getOrderUrgency(o.deadlineDate) === 'red'
  ).length;
  const yellowCount = orders.filter(
    (o) => o.status === 'pending' && getOrderUrgency(o.deadlineDate) === 'yellow'
  ).length;
  const greenCount = orders.filter(
    (o) => o.status === 'pending' && getOrderUrgency(o.deadlineDate) === 'green'
  ).length;

  return (
    <div className="space-y-6">
      {/* Morning Agentic Briefing Banner */}
      <section className="rounded-2xl bg-[#1E3A8A] p-5 text-white shadow-sm">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-3.5">
            <button
              type="button"
              onClick={handleMorningBriefing}
              disabled={briefingLoading}
              aria-label="Speak Morning Briefing in Telugu"
              className="flex h-14 w-14 shrink-0 items-center justify-center rounded-xl bg-white/15 text-white hover:bg-white/25 active:scale-95 transition-colors"
            >
              {isSpeaking ? (
                <VolumeX className="h-7 w-7" />
              ) : (
                <Volume2 className="h-7 w-7" />
              )}
            </button>
            <div>
              <h2 className="font-telugu text-lg sm:text-xl font-bold leading-snug">
                ఉదయం వివరాలు వినండి · Morning AI Briefing
              </h2>
              <p className="mt-1 text-sm text-blue-100">
                {redCount} urgent today/overdue · {yellowCount} due in 2–3 days · {greenCount} scheduled later
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={handleMorningBriefing}
            disabled={briefingLoading}
            className="min-h-[48px] shrink-0 rounded-xl bg-white px-5 py-2.5 text-sm font-bold text-[#1E3A8A] hover:bg-blue-50 active:scale-[0.98] transition-all whitespace-nowrap"
          >
            {briefingLoading
              ? 'సిద్ధం అవుతోంది...'
              : isSpeaking
                ? 'ఆపండి (Stop Audio)'
                : 'మాట్లాడు (Speak Summary)'}
          </button>
        </div>

        {briefingText && (
          <div className="mt-4 rounded-xl bg-white/10 p-3.5 text-sm leading-relaxed">
            <p className="font-telugu font-semibold text-white">
              “{briefingText.teluguSpeech}”
            </p>
            <p className="mt-1 text-xs text-blue-100">
              {briefingText.englishSummary}
            </p>
          </div>
        )}

        {briefingError && (
          <div className="mt-3 rounded-xl bg-red-900/50 border border-red-300/40 px-3.5 py-2 text-xs text-red-100">
            {briefingError}
          </div>
        )}
      </section>

      {/* Filter Controls */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div
          role="tablist"
          aria-label="Order category filter"
          className="flex flex-wrap items-center gap-2"
        >
          {(
            [
              { id: 'all', label: 'అన్నీ (All)' },
              { id: 'new_stitching', label: 'కొత్త కుట్టు (New Stitching)' },
              { id: 'alteration', label: 'ఆల్టరేషన్ (Alterations)' },
            ] as const
          ).map((tab) => {
            const active = filter === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                role="tab"
                aria-selected={active}
                onClick={() => setFilter(tab.id)}
                className={`min-h-[44px] rounded-xl border px-4 py-2 text-sm font-semibold transition-colors whitespace-nowrap ${
                  active
                    ? 'border-[#141824] bg-[#141824] text-white'
                    : 'border-slate-300 bg-white text-[#141824] hover:bg-slate-50'
                }`}
              >
                {tab.label}
              </button>
            );
          })}
        </div>

        <p className="text-xs font-medium text-slate-600 font-mono-num">
          {pendingOrders.length} active · sorted by deadline
        </p>
      </div>

      {/* Priority Order Cards Grid */}
      {pendingOrders.length === 0 ? (
        <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center">
          <Scissors className="mx-auto h-10 w-10 text-slate-400" />
          <p className="mt-3 font-telugu text-lg font-bold text-[#141824]">
            పెండింగ్ ఆర్డర్లు లేవు
          </p>
          <p className="mt-1 text-sm text-slate-600">
            No pending orders in this filter. Switch to “కొత్త ఆర్డర్” to add one.
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          {pendingOrders.map((order) => {
            const urgency = getOrderUrgency(order.deadlineDate);
            const style = urgencyStyles(urgency);
            const total = getOrderTotalPrice(order);
            const balance = Math.max(0, total - (order.paidAmount || 0));
            const sampleGarment = order.garments.find((g) => g.samplePhotoUrl);

            return (
              <article
                key={order.id}
                className={`flex flex-col justify-between rounded-2xl border p-5 transition-shadow hover:shadow-sm ${style.card}`}
              >
                <div>
                  {/* Header Row: Name + Explicit Urgency Label */}
                  <div className="flex flex-wrap items-start justify-between gap-2">
                    <div>
                      <h3 className="font-telugu text-xl font-bold text-[#141824]">
                        {order.customerName}
                      </h3>
                      <div className="mt-0.5 flex flex-wrap items-center gap-2 text-xs font-medium text-slate-700">
                        <span className="font-mono-num">{order.phone}</span>
                        <span aria-hidden="true">·</span>
                        <span>
                          {order.category === 'alteration'
                            ? 'ఆల్టరేషన్ (Alteration)'
                            : 'కొత్త కుట్టు (New Stitching)'}
                        </span>
                      </div>
                    </div>

                    <div
                      className={`flex items-center gap-1.5 text-xs font-bold ${style.badgeText}`}
                    >
                      {style.icon}
                      <span className="whitespace-nowrap">
                        {formatCountdown(order.deadlineDate)}
                      </span>
                    </div>
                  </div>

                  {/* Garments List + Optional Sample Photo Thumbnail */}
                  <div className="mt-4 flex items-start gap-3.5">
                    {sampleGarment?.samplePhotoUrl && (
                      <button
                        type="button"
                        onClick={() =>
                          setPreviewPhoto({
                            url: sampleGarment.samplePhotoUrl!,
                            title: `${order.customerName} — ${sampleGarment.garmentTypeAndModel}`,
                          })
                        }
                        className="group relative h-20 w-20 shrink-0 overflow-hidden rounded-xl border border-black/10 bg-white"
                        title="నమూనా ఫోటో చూడండి (View Sample Photo)"
                      >
                        <img
                          src={sampleGarment.samplePhotoUrl}
                          alt={sampleGarment.garmentTypeAndModel}
                          referrerPolicy="no-referrer"
                          className="h-full w-full object-cover transition-transform group-hover:scale-105"
                        />
                        <span className="sr-only">View sample garment photo</span>
                      </button>
                    )}
                    {completionError && (
                      <p role="alert" className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm font-semibold text-red-800">
                        Could not save order completion: {completionError}
                      </p>
                    )}

                    <div className="min-w-0 flex-1 space-y-2">
                      {order.garments.map((g, idx) => (
                        <div
                          key={g.id}
                          className="rounded-xl bg-white/80 px-3 py-2 border border-black/5"
                        >
                          <div className="flex items-baseline justify-between gap-2">
                            <p className="font-telugu text-sm font-bold text-[#141824]">
                              {g.garmentTypeAndModel || `బట్ట #${idx + 1}`}
                            </p>
                            <span className="font-mono-num text-sm font-bold text-[#141824] shrink-0">
                              ₹{g.price}
                            </span>
                          </div>
                          {g.useSampleGarment ? (
                            <p className="mt-0.5 flex items-center gap-1 text-xs font-medium text-indigo-800">
                              <ImageIcon className="h-3.5 w-3.5" />
                              పాత బట్ట ఇచ్చారు (Sample Garment)
                            </p>
                          ) : (
                            (g.measurements.chest ||
                              g.measurements.waist ||
                              g.measurements.length ||
                              g.measurements.sleeve) && (
                              <p className="mt-0.5 font-mono-num text-xs text-slate-600">
                                C:{g.measurements.chest || '-'} · W:{g.measurements.waist || '-'} · L:{g.measurements.length || '-'} · Slv:{g.measurements.sleeve || '-'}
                              </p>
                            )
                          )}
                        </div>
                      ))}
                    </div>
                  </div>
                </div>

                {/* Footer Row: Total Price + Finished CTA */}
                <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-black/10 pt-3.5">
                  <div>
                    <div className="font-mono-num text-xl font-bold text-[#141824]">
                      ₹{total}
                    </div>
                    <div className="text-xs font-medium text-slate-700 font-mono-num">
                      {balance > 0
                        ? `బాకీ (Due): ₹${balance}`
                        : 'పూర్తిగా చెల్లించారు (Paid)'}
                    </div>
                  </div>

                  <button
                    type="button"
                    onClick={() => handleMarkFinished(order)}
                    className="flex min-h-[48px] items-center justify-center gap-2 rounded-xl bg-[#059669] px-5 py-2.5 text-sm font-bold text-white hover:bg-[#047857] active:scale-[0.98] transition-all whitespace-nowrap"
                  >
                    <CheckCircle2 className="h-5 w-5" />
                    <span>పూర్తయింది / Finished</span>
                  </button>
                </div>
              </article>
            );
          })}
        </div>
      )}

      {/* Photo Preview Modal */}
      {previewPhoto && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4"
          onClick={() => setPreviewPhoto(null)}
        >
          <div
            className="w-full max-w-lg overflow-hidden rounded-2xl bg-white shadow-xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b border-slate-200 px-4 py-3">
              <p className="font-telugu text-sm font-bold text-[#141824] truncate">
                {previewPhoto.title}
              </p>
              <button
                type="button"
                onClick={() => setPreviewPhoto(null)}
                className="flex h-10 w-10 items-center justify-center rounded-lg hover:bg-slate-100"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <img
              src={previewPhoto.url}
              alt={previewPhoto.title}
              referrerPolicy="no-referrer"
              className="max-h-[70vh] w-full object-contain bg-slate-100"
            />
          </div>
        </div>
      )}

      {/* WhatsApp Completion Alert Sheet */}
      {completedAlertOrder && (
        <div
          className="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/60 p-0 sm:p-4"
          onClick={() => setCompletedAlertOrder(null)}
        >
          <div
            className="w-full sm:max-w-lg rounded-t-3xl sm:rounded-2xl bg-white p-6 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-start justify-between gap-3">
              <div className="flex items-center gap-3">
                <div className="flex h-12 w-12 items-center justify-center rounded-xl bg-emerald-100 text-emerald-700">
                  <Sparkles className="h-6 w-6" />
                </div>
                <div>
                  <h3 className="font-telugu text-lg font-bold text-[#141824]">
                    ఆర్డర్ పూర్తయింది! · Order Completed
                  </h3>
                  <p className="text-xs text-slate-600">
                    ₹{getOrderTotalPrice(completedAlertOrder)} logged to Income ledger
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setCompletedAlertOrder(null)}
                className="flex h-10 w-10 items-center justify-center rounded-lg hover:bg-slate-100"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <div className="mt-4 rounded-xl border border-slate-200 bg-slate-50 p-3.5">
              <p className="text-xs font-semibold text-slate-500">
                WhatsApp Pickup Alert (+91 {completedAlertOrder.phone})
              </p>
              <p className="mt-1.5 font-telugu text-sm font-medium leading-relaxed text-[#141824]">
                {buildWhatsAppMessage(completedAlertOrder)}
              </p>
            </div>

            <div className="mt-5 flex flex-col sm:flex-row gap-2.5">
              <a
                href={buildWhatsAppUrl(completedAlertOrder)}
                target="_blank"
                rel="noopener noreferrer"
                className="flex min-h-[50px] flex-1 items-center justify-center gap-2 rounded-xl bg-[#16A34A] px-5 py-3 text-sm font-bold text-white hover:bg-[#15803D]"
              >
                <MessageCircle className="h-5 w-5" />
                <span>వాట్సాప్‌లో పంపండి · Send WhatsApp</span>
              </a>
              <button
                type="button"
                onClick={() => {
                  navigator.clipboard?.writeText(
                    buildWhatsAppMessage(completedAlertOrder)
                  );
                  setCopiedMsg(true);
                }}
                className="min-h-[50px] rounded-xl border border-slate-300 bg-white px-4 py-3 text-sm font-semibold text-[#141824] hover:bg-slate-50"
              >
                {copiedMsg ? 'కాపీ అయింది ✓' : 'కాపీ (Copy)'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

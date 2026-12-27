import React, { useRef, useState } from 'react';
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
import { AgentApiError, generateMorningBriefing } from '../services/agentApi';
import { speakTelugu, stopSpeaking } from '../services/voiceService';
import { buildWhatsAppMessage, buildWhatsAppUrl } from '../services/notificationService';
import { AppLanguage, tr } from '../i18n/translations';

interface PriorityDashboardProps {
  orders: OrderModel[];
  lang: AppLanguage;
  onCompleteOrder: (orderId: string) => Promise<void>;
  onPickupOrder: (orderId: string) => Promise<void>;
}

type FilterMode = 'all' | 'new_stitching' | 'alteration';

export const PriorityDashboard: React.FC<PriorityDashboardProps> = ({
  orders,
  lang,
  onCompleteOrder,
  onPickupOrder,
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
  const [pickupError, setPickupError] = useState<string | null>(null);
  const [pickupSavingId, setPickupSavingId] = useState<string | null>(null);
  const [completionSavingIds, setCompletionSavingIds] = useState<Set<string>>(
    new Set()
  );
  const completionSavingIdsRef = useRef<Set<string>>(new Set());
  const pickupSavingIdsRef = useRef<Set<string>>(new Set());

  const pendingOrders = orders
    .filter((o) => o.status === 'pending')
    .filter((o) => (filter === 'all' ? true : o.category === filter))
    .slice()
    .sort((a, b) => a.deadlineDate.localeCompare(b.deadlineDate));
  const readyOrders = orders
    .filter((order) => order.status === 'completed' && !order.pickedUpAt)
    .slice()
    .sort((a, b) => (a.completedAt ?? '').localeCompare(b.completedAt ?? ''));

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
      const speechText =
        lang === 'en'
          ? `Order counts: ${redCount} urgent, ${yellowCount} due soon, ${greenCount} later. ${result.englishSummary}`
          : `ఆర్డర్ల సంఖ్యలు: అత్యవసర ఆర్డర్లు ${redCount}. త్వరలో ఇవ్వాల్సిన ఆర్డర్లు ${yellowCount}. తర్వాత ఇవ్వాల్సిన ఆర్డర్లు ${greenCount}. ${result.teluguSpeech}`;
      const briefing = { ...result, teluguSpeech: speechText };
      setBriefingText(briefing);
      setBriefingLoading(false);
      setIsSpeaking(true);
      await speakTelugu(speechText, lang);
    } catch (err) {
      console.error('Unable to generate morning briefing:', err);
      setBriefingError(
        err instanceof AgentApiError && err.status === 429
          ? tr(
              lang,
              'కృత్రిమ మేధ సేవ పరిమితి పూర్తయింది. కొంతసేపటి తర్వాత మళ్లీ ప్రయత్నించండి.',
              'AI request limit reached. Please try again later.'
            )
          : tr(
              lang,
              'ఉదయపు వివరాలను తెచ్చుకోలేకపోయాము. మళ్లీ ప్రయత్నించండి.',
              'Could not load morning briefing. Please try again.'
            )
      );
    } finally {
      setBriefingLoading(false);
      setIsSpeaking(false);
    }
  };

  const handleMarkFinished = async (order: OrderModel) => {
    if (completionSavingIdsRef.current.has(order.id)) return;
    const savingIds = new Set(completionSavingIdsRef.current).add(order.id);
    completionSavingIdsRef.current = savingIds;
    setCompletionSavingIds(savingIds);
    setCompletionError(null);
    try {
      await onCompleteOrder(order.id);
      setCompletedAlertOrder(order);
      setCopiedMsg(false);
      const total = getOrderTotalPrice(order);
      await speakTelugu(
        lang === 'en'
          ? `Order completed for ${order.customerName}. Total bill ${total} rupees. Ready to send WhatsApp message.`
          : `${order.customerName} గారి బట్ట కుట్టడం పూర్తయింది. ${total} రూపాయలు. వాట్సాప్ ద్వారా సమాచారం పంపడానికి సిద్ధంగా ఉంది.`,
        lang
      );
    } catch (error) {
      console.error('Unable to complete order:', error);
      setCompletionError('ఆర్డర్ పూర్తయినట్లు నమోదు చేయలేకపోయాము.');
    } finally {
      const savingIds = new Set(completionSavingIdsRef.current);
      savingIds.delete(order.id);
      completionSavingIdsRef.current = savingIds;
      setCompletionSavingIds(savingIds);
    }
  };

  const handlePickup = async (order: OrderModel) => {
    if (pickupSavingIdsRef.current.has(order.id)) return;
    pickupSavingIdsRef.current = new Set(pickupSavingIdsRef.current).add(order.id);
    setPickupError(null);
    setPickupSavingId(order.id);
    try {
      await onPickupOrder(order.id);
    } catch (error) {
      console.error('Unable to record order pickup:', error);
      const errorMessage =
        error instanceof Error ? error.message.toLowerCase() : '';
      setPickupError(
        errorMessage.includes('picked_up_at')
          ? 'తీసుకెళ్లిన తేదీ నమోదు కోసం Supabase లో కొత్త డేటాబేస్ మార్పును అమలు చేయండి.'
          : 'తీసుకెళ్లిన వివరాన్ని భద్రపరచలేకపోయాము.'
      );
    } finally {
      const savingIds = new Set(pickupSavingIdsRef.current);
      savingIds.delete(order.id);
      pickupSavingIdsRef.current = savingIds;
      setPickupSavingId(null);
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
    if (days < 0) {
      return tr(lang, `ఆలస్యం · ${Math.abs(days)} రోజులు`, `Overdue · ${Math.abs(days)}d`);
    }
    if (days === 0) return tr(lang, 'ఈరోజు ఇవ్వాలి', 'Due Today');
    if (days === 1) return tr(lang, 'రేపు ఇవ్వాలి', 'Due Tomorrow');
    return tr(lang, `${days} రోజుల్లో ఇవ్వాలి`, `In ${days} days`);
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
      {/* ఉదయపు పనుల వివరాలు */}
      <section className="rounded-2xl bg-[#1E3A8A] p-5 text-white shadow-sm">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-3.5">
            <button
              type="button"
              onClick={handleMorningBriefing}
              disabled={briefingLoading}
              aria-label="తెలుగులో ఉదయపు వివరాలు వినిపించు"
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
                {tr(lang, 'ఉదయం వివరాలు వినండి', 'Morning Briefing')}
              </h2>
              <p className="mt-1 text-sm text-blue-100">
                {tr(
                  lang,
                  `అత్యవసరం ${redCount} · త్వరలో ఇవ్వాల్సినవి ${yellowCount} · తర్వాత ఇవ్వాల్సినవి ${greenCount}`,
                  `Urgent ${redCount} · Soon ${yellowCount} · Later ${greenCount}`
                )}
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
              ? tr(lang, 'సిద్ధం అవుతోంది...', 'Loading...')
              : isSpeaking
                ? tr(lang, 'ఆపండి', 'Stop')
                : tr(lang, 'వివరాలు వినిపించు', 'Play Briefing')}
          </button>
        </div>

        {briefingText && (
          <div className="mt-4 rounded-xl bg-white/10 p-3.5 text-sm leading-relaxed">
            <p className="font-telugu font-semibold text-white">
              “{briefingText.teluguSpeech}”
            </p>
          </div>
        )}

        {briefingError && (
          <div className="mt-3 rounded-xl bg-red-900/50 border border-red-300/40 px-3.5 py-2 text-xs text-red-100">
            {briefingError}
          </div>
        )}
      </section>

      {/* వడపోత ఎంపికలు */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div
          role="tablist"
          aria-label="పని రకం వడపోత"
          className="flex flex-wrap items-center gap-2"
        >
          {(
            [
              { id: 'all', label: tr(lang, 'అన్నీ', 'All') },
              { id: 'new_stitching', label: tr(lang, 'కొత్త కుట్టు', 'New Stitching') },
              { id: 'alteration', label: tr(lang, 'మార్పులు', 'Alteration') },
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
          {pendingOrders.length} పెండింగ్ · గడువు తేదీ ప్రకారం
        </p>
      </div>

      {/* ప్రాధాన్యత ఆర్డర్లు */}
      {pendingOrders.length === 0 ? (
        <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center">
          <Scissors className="mx-auto h-10 w-10 text-slate-400" />
          <p className="mt-3 font-telugu text-lg font-bold text-[#141824]">
            పెండింగ్ ఆర్డర్లు లేవు
          </p>
          <p className="mt-1 text-sm text-slate-600">
            ఈ వడపోతలో పెండింగ్ ఆర్డర్లు లేవు. కొత్త ఆర్డర్‌ను నమోదు చేయండి.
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
                  {/* కస్టమర్ వివరాలు మరియు గడువు */}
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
                            ? 'మార్పులు'
                            : 'కొత్త కుట్టు'}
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

                  {/* బట్టల వివరాలు మరియు నమూనా చిత్రం */}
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
                        title="నమూనా ఫోటో చూడండి"
                      >
                        <img
                          src={sampleGarment.samplePhotoUrl}
                          alt={sampleGarment.garmentTypeAndModel}
                          referrerPolicy="no-referrer"
                          className="h-full w-full object-cover transition-transform group-hover:scale-105"
                        />
                        <span className="sr-only">నమూనా బట్ట ఫోటో చూడండి</span>
                      </button>
                    )}
                    {completionError && (
                      <p role="alert" className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm font-semibold text-red-800">
                        ఆర్డర్ పూర్తయినట్లు భద్రపరచలేకపోయాము: {completionError}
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
                              పాత బట్ట ఇచ్చారు
                            </p>
                          ) : (
                            (g.measurements.chest ||
                              g.measurements.waist ||
                              g.measurements.length ||
                              g.measurements.sleeve) && (
                              <p className="mt-0.5 font-mono-num text-xs text-slate-600">
                                ఛాతీ:{g.measurements.chest || '-'} · నడుము:{g.measurements.waist || '-'} · పొడవు:{g.measurements.length || '-'} · చేతి పొడవు:{g.measurements.sleeve || '-'}
                              </p>
                            )
                          )}
                        </div>
                      ))}
                    </div>
                  </div>
                </div>

                {/* మొత్తం మరియు కుట్టడం పూర్తయిన బటన్ */}
                <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-black/10 pt-3.5">
                  <div>
                    <div className="font-mono-num text-xl font-bold text-[#141824]">
                      ₹{total}
                    </div>
                    <div className="text-xs font-medium text-slate-700 font-mono-num">
                      {balance > 0
                        ? `బాకీ: ₹${balance}`
                        : 'చెల్లింపు పూర్తయింది'}
                    </div>
                  </div>

                  <button
                    type="button"
                    onClick={() => handleMarkFinished(order)}
                    disabled={completionSavingIds.has(order.id)}
                    className="flex min-h-[48px] items-center justify-center gap-2 rounded-xl bg-[#059669] px-5 py-2.5 text-sm font-bold text-white hover:bg-[#047857] active:scale-[0.98] transition-all whitespace-nowrap"
                  >
                    <CheckCircle2 className="h-5 w-5" />
                    <span>
                      {completionSavingIds.has(order.id)
                        ? 'భద్రపరుస్తున్నాము...'
                        : 'కుట్టడం పూర్తయింది'}
                    </span>
                  </button>
                </div>
              </article>
            );
          })}
        </div>
      )}

      {readyOrders.length > 0 && (
        <section className="space-y-3">
          <h2 className="font-telugu text-lg font-bold text-[#141824]">
            {tr(lang, 'తీసుకెళ్లాల్సిన బట్టలు', 'Ready for Pickup')} ({readyOrders.length})
          </h2>
          {pickupError && (
            <p role="alert" className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm font-semibold text-red-800">
              {pickupError}
            </p>
          )}
          {readyOrders.map((order) => (
            <article key={order.id} className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-sky-200 bg-white p-4">
              <div>
                <h3 className="font-telugu font-bold text-[#141824]">{order.customerName}</h3>
                <p className="text-sm text-slate-600">{order.garments.map((g) => g.garmentTypeAndModel).join(', ')} · {order.phone}</p>
                <p className="font-mono-num text-sm font-bold">₹{getOrderTotalPrice(order)}</p>
              </div>
              <div className="flex flex-wrap gap-2">
                <a
                  href={buildWhatsAppUrl(order, lang)}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label={`${order.customerName}కు వాట్సాప్ సమాచారం పంపండి`}
                  className="flex min-h-[44px] items-center justify-center gap-2 rounded-xl bg-[#16A34A] px-4 py-2 text-sm font-bold text-white"
                >
                  <MessageCircle className="h-4 w-4" />
                  {tr(lang, 'వాట్సాప్ సమాచారం పంపండి', 'Send WhatsApp')}
                </a>
                <button
                  type="button"
                  onClick={() => handlePickup(order)}
                  disabled={pickupSavingId === order.id}
                  className="min-h-[44px] rounded-xl bg-[#1E3A8A] px-4 py-2 text-sm font-bold text-white disabled:opacity-60"
                >
                  {pickupSavingId === order.id
                    ? tr(lang, 'భద్రపరుస్తున్నాము...', 'Saving...')
                    : tr(lang, 'గ్రాహకుడు తీసుకెళ్లారు', 'Picked Up')}
                </button>
              </div>
            </article>
          ))}
        </section>
      )}

      {/* ఫోటోను పెద్దగా చూడటం */}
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

      {/* వాట్సాప్ సమాచారం */}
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
                    కుట్టడం పూర్తయింది
                  </h3>
                  <p className="text-xs text-slate-600">
                    గ్రాహకుడు బట్టను తీసుకెళ్లిన తర్వాతే ఆదాయంలో చేరుతుంది.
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
                వాట్సాప్ సమాచారం · +91 {completedAlertOrder.phone}
              </p>
              <p className="mt-1.5 font-telugu text-sm font-medium leading-relaxed text-[#141824]">
                {buildWhatsAppMessage(completedAlertOrder, lang)}
              </p>
            </div>

            <div className="mt-5 flex flex-col sm:flex-row gap-2.5">
              <a
                href={buildWhatsAppUrl(completedAlertOrder, lang)}
                target="_blank"
                rel="noopener noreferrer"
                className="flex min-h-[50px] flex-1 items-center justify-center gap-2 rounded-xl bg-[#16A34A] px-5 py-3 text-sm font-bold text-white hover:bg-[#15803D]"
              >
                <MessageCircle className="h-5 w-5" />
                <span>{tr(lang, 'వాట్సాప్‌లో పంపండి', 'Send on WhatsApp')}</span>
              </a>
              <button
                type="button"
                onClick={() => {
                  navigator.clipboard?.writeText(
                    buildWhatsAppMessage(completedAlertOrder, lang)
                  );
                  setCopiedMsg(true);
                }}
                className="min-h-[50px] rounded-xl border border-slate-300 bg-white px-4 py-3 text-sm font-semibold text-[#141824] hover:bg-slate-50"
              >
                {copiedMsg
                  ? tr(lang, 'కాపీ అయింది ✓', 'Copied ✓')
                  : tr(lang, 'సందేశాన్ని కాపీ చేయండి', 'Copy Message')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

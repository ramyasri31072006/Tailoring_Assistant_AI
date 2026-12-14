import React, { useRef, useState } from 'react';
import {
  Camera,
  Mic,
  Plus,
  Sparkles,
  Square,
  Trash2,
  UserPlus,
  Users,
} from 'lucide-react';
import {
  CustomerModel,
  GarmentItem,
  OrderCategory,
  OrderModel,
  toLocalDateIso,
} from '../types/tailor';
import { VoiceTextField } from './VoiceTextField';
import {
  AgentApiError,
  parseDeadlineWithAgent,
  parseGarmentsWithAgent,
} from '../services/agentApi';
import { parseRelativeDeadline } from '../services/deadlineParser';
import {
  speakTelugu,
  startTeluguVoiceRecognition,
} from '../services/voiceService';

interface OrderFormScreenProps {
  customers: CustomerModel[];
  onSaveOrder: (order: OrderModel, relationLabel: string) => Promise<void>;
}

const QUICK_ALTERATIONS = [
  { label: 'జిప్ మార్పు', price: '100' },
  { label: 'బిగింపు', price: '150' },
  { label: 'ఫాల్ మరియు పికో', price: '150' },
  { label: 'పొడవు తగ్గించడం', price: '120' },
];

function defaultDeadlineIso(daysOffset = 3): string {
  const d = new Date();
  d.setDate(d.getDate() + daysOffset);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

function createEmptyGarment(index: number): GarmentItem {
  return {
    id: `g_${Date.now()}_${index}`,
    garmentTypeAndModel: '',
    useSampleGarment: false,
    measurements: { chest: '', waist: '', length: '', sleeve: '' },
    price: 0,
  };
}

export const OrderFormScreen: React.FC<OrderFormScreenProps> = ({
  customers,
  onSaveOrder,
}) => {
  const [phone, setPhone] = useState('');
  const [selectedMemberId, setSelectedMemberId] = useState<string | null>(null);
  const [isNewPerson, setIsNewPerson] = useState(false);
  const [customerName, setCustomerName] = useState('');
  const [relationLabel, setRelationLabel] = useState('స్వయం');
  const [category, setCategory] = useState<OrderCategory>('new_stitching');

  const [deadlineSpoken, setDeadlineSpoken] = useState('3 రోజులు');
  const [deadlineDate, setDeadlineDate] = useState(defaultDeadlineIso(3));
  const [deadlineStatus, setDeadlineStatus] = useState<string | null>(null);
  const [deadlineLoading, setDeadlineLoading] = useState(false);

  const [garments, setGarments] = useState<GarmentItem[]>([
    createEmptyGarment(0),
  ]);
  const [paidAmount, setPaidAmount] = useState('0');
  const [formError, setFormError] = useState<string | null>(null);
  const [isSavingOrder, setIsSavingOrder] = useState(false);
  const submitInProgressRef = useRef(false);
  const pendingOrderIdRef = useRef<string | null>(null);

  // Smart Voice Add state
  const [smartListening, setSmartListening] = useState(false);
  const [smartLoading, setSmartLoading] = useState(false);
  const [smartCommandText, setSmartCommandText] = useState('');
  const [smartFeedback, setSmartFeedback] = useState<string | null>(null);
  const smartStopRef = useRef<(() => void) | null>(null);
  const smartParseInProgressRef = useRef(false);

  const normalizedPhone = phone.replace(/\D/g, '').slice(-10);
  const matchedCustomer =
    normalizedPhone.length === 10
      ? customers.find((c) => c.phone === normalizedPhone) ?? null
      : null;

  const handlePhoneChange = (val: string) => {
    setPhone(val);
    const digits = val.replace(/\D/g, '').slice(-10);
    if (digits.length === 10) {
      const found = customers.find((c) => c.phone === digits);
      if (found && found.familyMembers.length > 0 && !isNewPerson) {
        const first = found.familyMembers[0];
        setSelectedMemberId(first.memberId);
        setCustomerName(first.name);
        setRelationLabel(first.relationLabel);
      }
    } else {
      setSelectedMemberId(null);
      setIsNewPerson(false);
    }
  };

  const handleSelectFamilyMember = (memberId: string) => {
    if (!matchedCustomer) return;
    const member = matchedCustomer.familyMembers.find(
      (m) => m.memberId === memberId
    );
    if (!member) return;
    setIsNewPerson(false);
    setSelectedMemberId(member.memberId);
    setCustomerName(member.name);
    setRelationLabel(member.relationLabel);
  };

  const handleNewFamilyPerson = () => {
    setIsNewPerson(true);
    setSelectedMemberId(null);
    setCustomerName('');
    setRelationLabel('కుటుంబ సభ్యులు');
  };

  const handleParseDeadline = async (spoken: string) => {
    if (!spoken.trim()) return;
    setDeadlineLoading(true);
    setDeadlineStatus(null);
    try {
      const localResult = parseRelativeDeadline(spoken);
      if (localResult) {
        setDeadlineDate(localResult.deadlineIso);
        setDeadlineStatus(localResult.teluguConfirmation);
        await speakTelugu(localResult.teluguConfirmation);
        return;
      }

      const res = await parseDeadlineWithAgent(spoken);
      setDeadlineDate(res.deadlineIso);
      setDeadlineStatus(res.teluguConfirmation);
      await speakTelugu(res.teluguConfirmation);
    } catch (err) {
      console.error('Unable to parse deadline:', err);
      setDeadlineStatus(
        err instanceof AgentApiError && err.status === 429
          ? 'కృత్రిమ మేధ సేవ పరిమితి పూర్తయింది. తేదీని కింద నేరుగా ఎంచుకోండి.'
          : 'గడువు తేదీని గుర్తించలేకపోయాము. మళ్లీ ప్రయత్నించండి.'
      );
    } finally {
      setDeadlineLoading(false);
    }
  };

  const runSmartGarmentParse = async (spoken: string) => {
    if (!spoken.trim() || smartParseInProgressRef.current) return;
    smartParseInProgressRef.current = true;
    setSmartLoading(true);
    setSmartFeedback(null);
    try {
      const parsed = await parseGarmentsWithAgent(spoken, category);
      setGarments((prev) => {
        // Replace first empty garment card if user hasn't filled it yet
        const onlyEmptyFirst =
          prev.length === 1 &&
          !prev[0].garmentTypeAndModel.trim() &&
          prev[0].price === 0;
        return onlyEmptyFirst ? parsed.garments : [...prev, ...parsed.garments];
      });
      setSmartFeedback(parsed.teluguReply);
      await speakTelugu(parsed.teluguReply);
    } catch (err) {
      console.error('Unable to parse garment details:', err);
      setSmartFeedback(
        err instanceof AgentApiError && err.status === 429
          ? 'కృత్రిమ మేధ సేవ పరిమితి పూర్తయింది. మాటల వివరాలు పై పెట్టెలో ఉన్నాయి; బట్టల వివరాలను చేతితో నమోదు చేయండి.'
          : 'బట్టల వివరాలను గుర్తించలేకపోయాము. మళ్లీ ప్రయత్నించండి.'
      );
    } finally {
      smartParseInProgressRef.current = false;
      setSmartLoading(false);
    }
  };

  const handleSmartVoiceButton = () => {
    if (smartListening) {
      smartStopRef.current?.();
      setSmartListening(false);
      return;
    }

    setSmartListening(true);
    setSmartFeedback(null);
    let latest = '';
    let processed = false;
    const processOnce = (text: string) => {
      if (processed || !text.trim()) return;
      processed = true;
      setSmartListening(false);
      void runSmartGarmentParse(text);
    };
    smartStopRef.current = startTeluguVoiceRecognition({
      onTranscript: (text, isFinal) => {
        latest = text;
        setSmartCommandText(text);
        if (isFinal) {
          processOnce(text);
        }
      },
      onError: (msg) => {
        processed = true;
        setSmartFeedback(msg);
        setSmartListening(false);
      },
      onEnd: () => {
        setSmartListening(false);
        processOnce(latest);
      },
    });
  };

  const updateGarment = (index: number, patch: Partial<GarmentItem>) => {
    setGarments((prev) =>
      prev.map((item, i) => (i === index ? { ...item, ...patch } : item))
    );
  };

  const updateMeasurement = (
    index: number,
    key: 'chest' | 'waist' | 'length' | 'sleeve',
    value: string
  ) => {
    setGarments((prev) =>
      prev.map((item, i) =>
        i === index
          ? {
              ...item,
              measurements: { ...item.measurements, [key]: value },
            }
          : item
      )
    );
  };

  const handlePhotoFile = (
    index: number,
    event: React.ChangeEvent<HTMLInputElement>
  ) => {
    const file = event.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === 'string') {
        updateGarment(index, {
          useSampleGarment: true,
          samplePhotoUrl: reader.result,
        });
      }
    };
    reader.readAsDataURL(file);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (submitInProgressRef.current) return;
    setFormError(null);

    if (normalizedPhone.length !== 10) {
      setFormError(
        'దయచేసి సరైన పది అంకెల ఫోన్ నంబర్ నమోదు చేయండి.'
      );
      return;
    }
    if (!customerName.trim()) {
      setFormError(
        'దయచేసి కస్టమర్ పేరు నమోదు చేయండి.'
      );
      return;
    }
    if (garments.some((garment) => !garment.garmentTypeAndModel.trim())) {
      setFormError('ప్రతి బట్టకు రకం లేదా పేరు నమోదు చేయండి.');
      return;
    }

    submitInProgressRef.current = true;
    setIsSavingOrder(true);

    const sanitizedGarments = garments.map((g, idx) => ({
      ...g,
      garmentTypeAndModel:
        g.garmentTypeAndModel.trim() || `${idx + 1}. బట్ట`,
      price: Number(g.price) || 0,
    }));

    const newOrder: OrderModel = {
      id: pendingOrderIdRef.current ?? `ord_${Date.now()}`,
      phone: normalizedPhone,
      familyMemberId: selectedMemberId || `fam_${Date.now()}`,
      customerName: customerName.trim(),
      category,
      garments: sanitizedGarments,
      createdAt: toLocalDateIso(),
      deadlineDate,
      status: 'pending',
      paidAmount: Number(paidAmount) || 0,
    };
    pendingOrderIdRef.current = newOrder.id;

    try {
      await onSaveOrder(newOrder, relationLabel);
      pendingOrderIdRef.current = null;
      await speakTelugu(`${customerName} గారి ఆర్డర్ సేవ్ చేయబడింది.`);
    } catch (err) {
      console.error('Unable to save order:', err);
      setFormError('ఆర్డర్‌ను భద్రపరచలేకపోయాము. మళ్లీ ప్రయత్నించండి.');
    } finally {
      submitInProgressRef.current = false;
      setIsSavingOrder(false);
    }
  };

  const totalOrderPrice = garments.reduce(
    (sum, g) => sum + (Number(g.price) || 0),
    0
  );

  return (
    <form onSubmit={handleSubmit} className="space-y-6">
      {/* Section 1: Customer Lookup & Family Profiles */}
      <section className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
        <div className="flex items-center justify-between gap-2">
          <h2 className="font-telugu text-lg font-bold text-[#141824]">
            1. కస్టమర్ వివరాలు
          </h2>
          {matchedCustomer && (
            <span className="text-xs font-bold text-emerald-700">
              {matchedCustomer.familyMembers.length} కుటుంబ సభ్యులు
            </span>
          )}
        </div>

        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          <VoiceTextField
            value={phone}
            onChange={handlePhoneChange}
            onVoiceCompleted={handlePhoneChange}
            teluguLabel="మొబైల్ నంబర్"
            englishLabel="Mobile Number (10 digits)"
            placeholder="9848012345"
            inputMode="tel"
            mono
            quickVoiceExamples={['9848012345', '9912345678']}
          />

          <VoiceTextField
            value={customerName}
            onChange={setCustomerName}
            teluguLabel="కస్టమర్ పేరు"
            englishLabel="Customer Name"
            placeholder="ఉదా: లక్ష్మి"
          />
        </div>

        {/* Multi-Family Profile Selector */}
        {matchedCustomer && (
          <div className="rounded-xl border border-indigo-200 bg-indigo-50/60 p-3.5">
            <div className="flex items-center gap-2 text-xs font-bold text-indigo-900">
              <Users className="h-4 w-4" />
              <span>
                ఈ నంబర్‌పై ఉన్న కుటుంబ సభ్యులు · {matchedCustomer.phone}
              </span>
            </div>
            <div className="mt-2.5 flex flex-wrap gap-2">
              {matchedCustomer.familyMembers.map((member) => {
                const active = selectedMemberId === member.memberId && !isNewPerson;
                return (
                  <button
                    key={member.memberId}
                    type="button"
                    onClick={() => handleSelectFamilyMember(member.memberId)}
                    className={`min-h-[44px] rounded-xl border px-3.5 py-2 text-sm font-semibold transition-colors ${
                      active
                        ? 'border-[#1E3A8A] bg-[#1E3A8A] text-white'
                        : 'border-indigo-200 bg-white text-[#141824] hover:bg-indigo-100/50'
                    }`}
                  >
                    {member.name} · {member.relationLabel}
                  </button>
                );
              })}

              <button
                type="button"
                onClick={handleNewFamilyPerson}
                className={`flex min-h-[44px] items-center gap-1.5 rounded-xl border px-3.5 py-2 text-sm font-semibold transition-colors ${
                  isNewPerson
                    ? 'border-[#059669] bg-[#059669] text-white'
                    : 'border-dashed border-indigo-400 bg-white text-indigo-900 hover:bg-indigo-50'
                }`}
              >
                <UserPlus className="h-4 w-4" />
                <span>+ కొత్త వ్యక్తి</span>
              </button>
            </div>
          </div>
        )}

        {/* Order Category Toggle */}
        <div className="space-y-2 pt-1">
          <span className="block font-telugu text-sm font-bold text-[#141824]">
            పని రకం
          </span>
          <div className="grid grid-cols-2 gap-3">
            <button
              type="button"
              onClick={() => setCategory('new_stitching')}
              className={`min-h-[54px] rounded-xl border px-4 py-3 text-base font-bold transition-colors ${
                category === 'new_stitching'
                  ? 'border-[#1E3A8A] bg-[#1E3A8A] text-white'
                  : 'border-slate-300 bg-slate-50 text-[#141824] hover:bg-slate-100'
              }`}
            >
              కొత్త కుట్టు
            </button>
            <button
              type="button"
              onClick={() => setCategory('alteration')}
              className={`min-h-[54px] rounded-xl border px-4 py-3 text-base font-bold transition-colors ${
                category === 'alteration'
                  ? 'border-[#D97706] bg-[#D97706] text-white'
                  : 'border-slate-300 bg-slate-50 text-[#141824] hover:bg-slate-100'
              }`}
            >
              మార్పులు
            </button>
          </div>

          {category === 'alteration' && (
            <div className="flex flex-wrap gap-2 pt-1">
              {QUICK_ALTERATIONS.map((alt) => (
                <button
                  key={alt.label}
                  type="button"
                  onClick={() => {
                    updateGarment(0, {
                      garmentTypeAndModel: alt.label,
                      alterationType: alt.label,
                      price: Number(alt.price),
                    });
                  }}
                  className="min-h-[40px] rounded-xl border border-amber-300 bg-amber-50 px-3 py-1.5 text-xs font-bold text-amber-950 hover:bg-amber-100"
                >
                  + {alt.label} (₹{alt.price})
                </button>
              ))}
            </div>
          )}
        </div>

        {/* Deadline with Gemini AI Phrase Parser + Date Picker */}
        <div className="grid grid-cols-1 gap-4 pt-1 md:grid-cols-2">
          <div>
            <VoiceTextField
              value={deadlineSpoken}
              onChange={setDeadlineSpoken}
              onVoiceCompleted={handleParseDeadline}
              teluguLabel="ఇవ్వాల్సిన తేదీ ఎప్పుడు? మాటతో చెప్పండి"
              englishLabel="గడువు తేదీ"
              placeholder='ఉదా: "3 రోజుల్లో", "రేపు"'
              quickVoiceExamples={['రేపు', '3 రోజుల్లో', 'వచ్చే వారం']}
            />
            <div className="mt-2 flex items-center gap-2">
              <button
                type="button"
                onClick={() => handleParseDeadline(deadlineSpoken)}
                disabled={deadlineLoading}
                className="min-h-[40px] rounded-lg bg-slate-900 px-3 py-1.5 text-xs font-bold text-white hover:bg-slate-800"
              >
                {deadlineLoading
                  ? 'లెక్కిస్తోంది...'
                  : 'చెప్పిన తేదీని గుర్తించు'}
              </button>
              {deadlineStatus && (
                <span className="text-xs font-semibold text-indigo-800">
                  {deadlineStatus}
                </span>
              )}
            </div>
          </div>

          <div className="space-y-1.5">
            <label className="block font-telugu text-[15px] font-bold text-[#141824]">
              ఖచ్చితమైన గడువు తేదీ
            </label>
            <input
              type="date"
              value={deadlineDate}
              onChange={(e) => setDeadlineDate(e.target.value)}
              className="font-mono-num min-h-[52px] w-full rounded-xl border border-slate-300 bg-white px-3.5 py-2.5 text-base font-semibold text-[#141824] focus:border-indigo-700 focus:outline-none"
            />
          </div>
        </div>
      </section>

      {/* Section 2: Dynamic Multi-Garment Builder */}
      <section className="space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-telugu text-lg font-bold text-[#141824]">
              2. బట్టల వివరాలు
            </h2>
            <p className="text-xs text-slate-600">
              ప్రతి బట్ట వివరాన్ని విడిగా నమోదు చేయండి.
            </p>
          </div>
        </div>

        {/* Smart Voice Add Bar */}
        <div className="rounded-2xl border border-teal-200 bg-teal-50/70 p-4 space-y-3">
          <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
            <div>
              <p className="font-telugu text-sm font-bold text-teal-950">
                మాటతో కొత్త బట్ట జతచేయండి
              </p>
              <p className="text-xs text-teal-800">
                ఉదాహరణ: “ఇంకో డ్రెస్ అనార్కలీ మోడల్ 850 రూపాయలు”
              </p>
            </div>

            <button
              type="button"
              onClick={handleSmartVoiceButton}
              disabled={smartLoading}
              className={`flex min-h-[48px] shrink-0 items-center justify-center gap-2 rounded-xl px-4 py-2.5 text-sm font-bold text-white transition-colors whitespace-nowrap ${
                smartListening
                  ? 'bg-red-600 hover:bg-red-700'
                  : 'bg-teal-700 hover:bg-teal-800'
              }`}
            >
              {smartListening ? (
                <Square className="h-4 w-4 animate-pulse fill-current" />
              ) : (
                <Mic className="h-5 w-5" />
              )}
              <span>
                {smartListening
                  ? 'ఆపండి'
                  : smartLoading
                    ? 'విశ్లేషిస్తోంది...'
                    : 'మాటతో జోడించు'}
              </span>
            </button>
          </div>

          <div className="flex flex-col gap-2 sm:flex-row">
            <input
              type="text"
              value={smartCommandText}
              onChange={(e) => setSmartCommandText(e.target.value)}
              placeholder='ఉదా: "ఇంకో డ్రెస్ అనార్కలీ మోడల్ 850 రూపాయలు"'
              className="min-h-[44px] flex-1 rounded-xl border border-teal-300 bg-white px-3.5 text-sm font-medium text-[#141824] focus:outline-none focus:ring-2 focus:ring-teal-600/30"
            />
            <button
              type="button"
              onClick={() => runSmartGarmentParse(smartCommandText)}
              disabled={smartLoading || !smartCommandText.trim()}
              className="flex min-h-[44px] items-center justify-center gap-1.5 rounded-xl bg-teal-900 px-4 text-xs font-bold text-white hover:bg-teal-950 disabled:opacity-50 whitespace-nowrap"
            >
              <Sparkles className="h-4 w-4" />
              <span>వివరాలతో బట్టను జోడించు</span>
            </button>
          </div>

          <div className="flex flex-wrap gap-1.5">
            {[
              'ఇంకో డ్రెస్ అనార్కలీ మోడల్ 850 రూపాయలు',
              '1 బ్లౌజ్ బోట్ నెక్ 650, 2 పట్టు సారీ ఫాల్ పికో 150',
            ].map((sample) => (
              <button
                key={sample}
                type="button"
                onClick={() => {
                  setSmartCommandText(sample);
                  runSmartGarmentParse(sample);
                }}
                className="rounded-lg border border-teal-200 bg-white px-2.5 py-1 text-xs font-medium text-teal-900 hover:bg-teal-100/60"
              >
                ఉదాహరణ: “{sample}”
              </button>
            ))}
          </div>

          {smartFeedback && (
            <p className="text-xs font-bold text-teal-950 bg-white/80 rounded-lg px-3 py-2 border border-teal-200">
              {smartFeedback}
            </p>
          )}
        </div>

        {/* Isolated Garment Cards */}
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          {garments.map((g, idx) => (
            <div
              key={g.id}
              className="rounded-2xl border border-slate-300 bg-white p-5 space-y-4"
            >
              <div className="flex items-center justify-between">
                <h3 className="font-telugu text-base font-bold text-[#141824]">
                  బట్ట సంఖ్య {idx + 1}
                </h3>
                {garments.length > 1 && (
                  <button
                    type="button"
                    onClick={() =>
                      setGarments((prev) => prev.filter((_, i) => i !== idx))
                    }
                    className="flex h-10 w-10 items-center justify-center rounded-lg text-red-600 hover:bg-red-50"
                    title="తొలగించు"
                  >
                    <Trash2 className="h-5 w-5" />
                  </button>
                )}
              </div>

              <VoiceTextField
                value={g.garmentTypeAndModel}
                onChange={(val) =>
                  updateGarment(idx, { garmentTypeAndModel: val })
                }
                teluguLabel="బట్ట రకం & మోడల్"
                englishLabel="బట్ట రకం మరియు రూపం"
                placeholder={`${idx + 1}. బ్లౌజు పూర్తి చేతులతో`}
              />

              {/* Measurement Mode Switch */}
              <div className="grid grid-cols-2 gap-2 rounded-xl bg-slate-100 p-1">
                <button
                  type="button"
                  onClick={() =>
                    updateGarment(idx, { useSampleGarment: false })
                  }
                  className={`min-h-[42px] rounded-lg px-3 py-1.5 text-xs font-bold transition-colors ${
                    !g.useSampleGarment
                      ? 'bg-white text-[#141824] shadow-sm'
                      : 'text-slate-600 hover:text-[#141824]'
                  }`}
                >
                  కొలతలు
                </button>
                <button
                  type="button"
                  onClick={() => updateGarment(idx, { useSampleGarment: true })}
                  className={`min-h-[42px] rounded-lg px-3 py-1.5 text-xs font-bold transition-colors ${
                    g.useSampleGarment
                      ? 'bg-white text-[#1E3A8A] shadow-sm'
                      : 'text-slate-600 hover:text-[#141824]'
                  }`}
                >
                  పాత బట్ట ఇచ్చారు
                </button>
              </div>

              {g.useSampleGarment ? (
                <div className="space-y-3 rounded-xl border border-dashed border-indigo-300 bg-indigo-50/40 p-4">
                  <label className="flex min-h-[52px] cursor-pointer items-center justify-center gap-2 rounded-xl bg-[#1E3A8A] px-4 py-3 text-sm font-bold text-white hover:bg-[#172D6E]">
                    <Camera className="h-5 w-5" />
                    <span>నమూనా బట్ట ఫోటో తీయండి</span>
                    <input
                      type="file"
                      accept="image/*"
                      capture="environment"
                      onChange={(e) => handlePhotoFile(idx, e)}
                      className="sr-only"
                    />
                  </label>
                  {g.samplePhotoUrl && (
                    <img
                      src={g.samplePhotoUrl}
                      alt="నమూనా బట్ట"
                      referrerPolicy="no-referrer"
                      className="h-40 w-full rounded-xl object-cover border border-slate-200"
                    />
                  )}
                </div>
              ) : (
                <div className="grid grid-cols-2 gap-3">
                  <VoiceTextField
                    value={g.measurements.chest}
                    onChange={(v) => updateMeasurement(idx, 'chest', v)}
                    teluguLabel="ఛాతీ"
                    englishLabel="ఛాతీ"
                    placeholder="36"
                    inputMode="decimal"
                    mono
                  />
                  <VoiceTextField
                    value={g.measurements.waist}
                    onChange={(v) => updateMeasurement(idx, 'waist', v)}
                    teluguLabel="నడుము"
                    englishLabel="నడుము"
                    placeholder="30"
                    inputMode="decimal"
                    mono
                  />
                  <VoiceTextField
                    value={g.measurements.length}
                    onChange={(v) => updateMeasurement(idx, 'length', v)}
                    teluguLabel="పొడవు"
                    englishLabel="పొడవు"
                    placeholder="14.5"
                    inputMode="decimal"
                    mono
                  />
                  <VoiceTextField
                    value={g.measurements.sleeve}
                    onChange={(v) => updateMeasurement(idx, 'sleeve', v)}
                    teluguLabel="చేతి పొడవు"
                    englishLabel="చేతి పొడవు"
                    placeholder="10"
                    inputMode="decimal"
                    mono
                  />
                </div>
              )}

              <VoiceTextField
                value={g.price ? String(g.price) : ''}
                onChange={(v) =>
                  updateGarment(idx, {
                    price: Number(v.replace(/[^\d.]/g, '')) || 0,
                  })
                }
                teluguLabel="కుట్టు ధర (₹)"
                englishLabel="కుట్టు ధర"
                placeholder="650"
                inputMode="numeric"
                mono
              />
            </div>
          ))}
        </div>

        <button
          type="button"
          onClick={() =>
            setGarments((prev) => [...prev, createEmptyGarment(prev.length)])
          }
          className="flex min-h-[52px] w-full items-center justify-center gap-2 rounded-xl border-2 border-dashed border-slate-300 bg-white px-4 py-3 text-sm font-bold text-[#141824] hover:border-slate-400 hover:bg-slate-50"
        >
          <Plus className="h-5 w-5" />
          <span>+ మరో బట్ట జోడించు</span>
        </button>
      </section>

      {/* Section 3: Payment Summary & Save */}
      <section className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 sm:items-end">
          <VoiceTextField
            value={paidAmount}
            onChange={(v) => setPaidAmount(v.replace(/[^\d.]/g, ''))}
            teluguLabel="ముందస్తు చెల్లింపు (₹)"
            englishLabel="ముందస్తు చెల్లింపు"
            placeholder="0"
            inputMode="numeric"
            mono
          />

          <div className="rounded-xl bg-slate-50 border border-slate-200 p-3.5 flex items-center justify-between">
            <div>
              <p className="text-xs font-semibold text-slate-600">
                మొత్తం బిల్లు · {garments.length} బట్టలు
              </p>
              <p className="font-mono-num text-2xl font-bold text-[#141824]">
                ₹{totalOrderPrice}
              </p>
            </div>
            <div className="text-right">
              <p className="text-xs font-semibold text-slate-600">బాకీ</p>
              <p className="font-mono-num text-lg font-bold text-amber-700">
                ₹{Math.max(0, totalOrderPrice - (Number(paidAmount) || 0))}
              </p>
            </div>
          </div>
        </div>

        {formError && (
          <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm font-semibold text-red-800">
            {formError}
          </div>
        )}

        <button
          type="submit"
          disabled={isSavingOrder}
          className="flex min-h-[56px] w-full items-center justify-center gap-2 rounded-xl bg-[#141824] px-6 py-3.5 text-base font-bold text-white hover:bg-slate-800 active:scale-[0.99] transition-all"
        >
          <span>{isSavingOrder ? 'భద్రపరుస్తున్నాము...' : 'ఆర్డర్ భద్రపరచండి'}</span>
        </button>
      </section>
    </form>
  );
};
